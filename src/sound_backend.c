#include "sound_backend.h"
#include <gio/gio.h>
#include <string.h>
#include <stdlib.h>

#ifdef HAVE_PULSEAUDIO
#include <pulse/pulseaudio.h>
#include <pulse/glib-mainloop.h>

static pa_glib_mainloop *g_mainloop = NULL;
static pa_context *g_ctx = NULL;
static volatile int g_uploaded_count = 0;
static gboolean g_upload_started = FALSE;

typedef struct {
    const char *name;
    const char *res_prefix;
    int sample_count;
    volatile int uploaded_count;
} SoundPackInfo;

static SoundPackInfo g_sound_packs[] = {
    { "nk_creams", "/com/github/fahadshahbaz/pace/sounds/nk_creams", 6, 0 },
    { "akko_lavenders", "/com/github/fahadshahbaz/pace/sounds/akko_lavenders", 10, 0 },
};

typedef struct {
    char *name;
    void *pcm_data;
    size_t pcm_size;
    SoundPackInfo *pack;
} SampleUpload;

static gboolean parse_wav (GBytes *bytes, pa_sample_spec *ss, const void **pcm_data, size_t *pcm_size) {
    gsize total_size = 0;
    const guint8 *data = g_bytes_get_data (bytes, &total_size);
    if (total_size < 44 || memcmp (data, "RIFF", 4) != 0 || memcmp (data + 8, "WAVE", 4) != 0) {
        return FALSE;
    }

    ss->format = PA_SAMPLE_S16LE;
    ss->channels = 2;
    ss->rate = 44100;

    gsize offset = 12;
    gboolean found_data = FALSE;

    while (offset + 8 <= total_size) {
        const char *chunk_id = (const char *)(data + offset);
        guint32 chunk_size = data[offset + 4] | (data[offset + 5] << 8) | (data[offset + 6] << 16) | (data[offset + 7] << 24);
        offset += 8;

        if (memcmp (chunk_id, "fmt ", 4) == 0 && chunk_size >= 16 && offset + chunk_size <= total_size) {
            guint16 channels = data[offset + 2] | (data[offset + 3] << 8);
            guint32 sample_rate = data[offset + 4] | (data[offset + 5] << 8) | (data[offset + 6] << 16) | (data[offset + 7] << 24);
            guint16 bits = data[offset + 14] | (data[offset + 15] << 8);

            ss->channels = (guint8) channels;
            ss->rate = sample_rate;
            if (bits == 16) ss->format = PA_SAMPLE_S16LE;
            else if (bits == 8) ss->format = PA_SAMPLE_U8;
        } else if (memcmp (chunk_id, "data", 4) == 0) {
            if (offset + chunk_size > total_size) {
                chunk_size = (guint32) (total_size - offset);
            }
            *pcm_data = data + offset;
            *pcm_size = chunk_size;
            found_data = TRUE;
            break;
        }

        offset += chunk_size;
        if (chunk_size % 2 != 0) offset++;
    }

    return found_data;
}

static void upload_stream_state_cb (pa_stream *s, void *userdata) {
    SampleUpload *u = (SampleUpload *)userdata;
    pa_stream_state_t st = pa_stream_get_state (s);
    if (st == PA_STREAM_READY) {
        pa_stream_write (s, u->pcm_data, u->pcm_size, g_free, 0, PA_SEEK_RELATIVE);
        u->pcm_data = NULL; // freed by pa_stream_write via g_free
        pa_stream_finish_upload (s);
    } else if (st == PA_STREAM_TERMINATED || st == PA_STREAM_FAILED) {
        if (st == PA_STREAM_TERMINATED) {
            if (u->pack) {
                g_atomic_int_inc (&u->pack->uploaded_count);
            }
            g_atomic_int_inc (&g_uploaded_count);
        }
        if (u->pcm_data) {
            g_free (u->pcm_data);
            u->pcm_data = NULL;
        }
        g_free (u->name);
        g_free (u);
        pa_stream_unref (s);
    }
}

static void upload_gresource_sample (const char *sample_name, const char *resource_path, SoundPackInfo *pack) {
    GError *err = NULL;
    GBytes *bytes = g_resources_lookup_data (resource_path, G_RESOURCE_LOOKUP_FLAGS_NONE, &err);
    if (!bytes) {
        if (err) g_error_free (err);
        return;
    }

    pa_sample_spec ss;
    const void *pcm = NULL;
    size_t pcm_size = 0;
    if (!parse_wav (bytes, &ss, &pcm, &pcm_size) || pcm_size == 0) {
        g_bytes_unref (bytes);
        return;
    }

    void *buf_copy = g_memdup2 (pcm, pcm_size);
    g_bytes_unref (bytes);
    if (!buf_copy) return;

    pa_stream *s = pa_stream_new (g_ctx, sample_name, &ss, NULL);
    if (!s) {
        g_free (buf_copy);
        return;
    }

    SampleUpload *u = g_new0 (SampleUpload, 1);
    u->name = g_strdup (sample_name);
    u->pcm_data = buf_copy;
    u->pcm_size = pcm_size;
    u->pack = pack;

    pa_stream_set_state_callback (s, upload_stream_state_cb, u);
    pa_stream_connect_upload (s, pcm_size);
}

static void context_state_cb (pa_context *c, void *userdata) {
    pa_context_state_t state = pa_context_get_state (c);
    if (state == PA_CONTEXT_READY) {
        if (!g_upload_started) {
            g_upload_started = TRUE;
            for (size_t p = 0; p < G_N_ELEMENTS (g_sound_packs); p++) {
                g_atomic_int_set (&g_sound_packs[p].uploaded_count, 0);
                for (int i = 1; i <= g_sound_packs[p].sample_count; i++) {
                    char sample_name[64];
                    char resource_path[128];
                    g_snprintf (sample_name, sizeof (sample_name), "pace_%s_%d", g_sound_packs[p].name, i);
                    g_snprintf (resource_path, sizeof (resource_path), "%s/%d.wav", g_sound_packs[p].res_prefix, i);
                    upload_gresource_sample (sample_name, resource_path, &g_sound_packs[p]);
                }
            }
        }
    } else if (!PA_CONTEXT_IS_GOOD (state)) {
        g_upload_started = FALSE;
        g_atomic_int_set (&g_uploaded_count, 0);
        for (size_t p = 0; p < G_N_ELEMENTS (g_sound_packs); p++) {
            g_atomic_int_set (&g_sound_packs[p].uploaded_count, 0);
        }
    }
}

void pace_sound_backend_init (void) {
    if (g_ctx != NULL) return;

    g_mainloop = pa_glib_mainloop_new (NULL);
    if (!g_mainloop) return;

    g_ctx = pa_context_new (pa_glib_mainloop_get_api (g_mainloop), "Pace");
    if (!g_ctx) {
        pa_glib_mainloop_free (g_mainloop);
        g_mainloop = NULL;
        return;
    }

    pa_context_set_state_callback (g_ctx, context_state_cb, NULL);
    if (pa_context_connect (g_ctx, NULL, PA_CONTEXT_NOFAIL, NULL) < 0) {
        pa_context_unref (g_ctx);
        g_ctx = NULL;
        pa_glib_mainloop_free (g_mainloop);
        g_mainloop = NULL;
    }
}

void pace_sound_backend_cleanup (void) {
    if (g_ctx) {
        for (size_t p = 0; p < G_N_ELEMENTS (g_sound_packs); p++) {
            int count = g_atomic_int_get (&g_sound_packs[p].uploaded_count);
            for (int i = 1; i <= count && i <= g_sound_packs[p].sample_count; i++) {
                char sample_name[64];
                g_snprintf (sample_name, sizeof (sample_name), "pace_%s_%d", g_sound_packs[p].name, i);
                pa_operation *op = pa_context_remove_sample (g_ctx, sample_name, NULL, NULL);
                if (op) pa_operation_unref (op);
            }
            g_atomic_int_set (&g_sound_packs[p].uploaded_count, 0);
        }
        pa_context_disconnect (g_ctx);
        pa_context_unref (g_ctx);
        g_ctx = NULL;
    }
    if (g_mainloop) {
        pa_glib_mainloop_free (g_mainloop);
        g_mainloop = NULL;
    }
    g_upload_started = FALSE;
    g_atomic_int_set (&g_uploaded_count, 0);
}

void pace_sound_backend_play_click (const char *pack_name, double volume) {
    if (!g_ctx) return;

    SoundPackInfo *pack = NULL;
    if (pack_name != NULL) {
        for (size_t p = 0; p < G_N_ELEMENTS (g_sound_packs); p++) {
            if (strcmp (pack_name, g_sound_packs[p].name) == 0) {
                pack = &g_sound_packs[p];
                break;
            }
        }
    }
    if (!pack) {
        pack = &g_sound_packs[0];
    }

    int count = g_atomic_int_get (&pack->uploaded_count);
    if (count <= 0) return;

    if (volume < 0.0) volume = 0.0;
    else if (volume > 1.0) volume = 1.0;
    if (volume <= 0.001) return;

    int max_idx = count > pack->sample_count ? pack->sample_count : count;
    int idx = g_random_int_range (1, max_idx + 1);
    char sample_name[64];
    g_snprintf (sample_name, sizeof (sample_name), "pace_%s_%d", pack->name, idx);

    pa_volume_t vol = (pa_volume_t) (volume * PA_VOLUME_NORM);
    pa_operation *op = pa_context_play_sample (g_ctx, sample_name, NULL, vol, NULL, NULL);
    if (op) {
        pa_operation_unref (op);
    }
}

gboolean pace_sound_backend_is_ready (void) {
    return g_atomic_int_get (&g_uploaded_count) > 0;
}

#else

// Stubs when PulseAudio is not present
void pace_sound_backend_init (void) {}
void pace_sound_backend_cleanup (void) {}
void pace_sound_backend_play_click (const char *pack_name, double volume) { (void)pack_name; (void)volume; }
gboolean pace_sound_backend_is_ready (void) { return FALSE; }

#endif
