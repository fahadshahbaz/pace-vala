#include "sound_backend.h"
#include <gio/gio.h>
#include <string.h>
#include <stdlib.h>
#include <stdint.h>

#ifdef HAVE_PULSEAUDIO
#include <pulse/pulseaudio.h>
#include <pulse/glib-mainloop.h>

#define MAX_VOICES 16
#define TARGET_LATENCY_MS 20
#define IDLE_CORK_SECONDS 3

typedef struct {
    int16_t *pcm;
    size_t sample_count; // total int16_t samples (frames * 2 for stereo)
} PreloadedSample;

typedef struct {
    const char *name;
    const char *res_prefix;
    int sample_count;
    PreloadedSample *samples;
    gboolean loaded;
} SoundPack;

static SoundPack g_sound_packs[] = {
    { "nk_creams", "/com/github/fahadshahbaz/pace/sounds/nk_creams", 6, NULL, FALSE },
    { "akko_lavenders", "/com/github/fahadshahbaz/pace/sounds/akko_lavenders", 10, NULL, FALSE },
};

typedef struct {
    const int16_t *pcm;
    size_t total_samples;
    size_t pos;
    float volume;
    gboolean active;
} Voice;

static Voice g_voices[MAX_VOICES];
static pa_glib_mainloop *g_mainloop = NULL;
static pa_context *g_ctx = NULL;
static pa_stream *g_stream = NULL;
static gboolean g_stream_corked = TRUE;
static gboolean g_samples_loaded = FALSE;
static guint64 g_idle_silence_frames = 0;

static gboolean parse_wav (GBytes *bytes, const void **pcm_data, size_t *pcm_size, int *out_channels, int *out_rate) {
    gsize total_size = 0;
    const guint8 *data = g_bytes_get_data (bytes, &total_size);
    if (total_size < 44 || memcmp (data, "RIFF", 4) != 0 || memcmp (data + 8, "WAVE", 4) != 0) {
        return FALSE;
    }

    gsize offset = 12;
    gboolean found_fmt = FALSE;
    gboolean found_data = FALSE;
    int audio_format = 1;
    int channels = 2;
    int rate = 44100;
    int bits_per_sample = 16;

    while (offset + 8 <= total_size) {
        const char *chunk_id = (const char *)(data + offset);
        guint32 chunk_size = data[offset + 4] | (data[offset + 5] << 8) | (data[offset + 6] << 16) | (data[offset + 7] << 24);
        offset += 8;

        if (memcmp (chunk_id, "fmt ", 4) == 0 && chunk_size >= 16 && offset + chunk_size <= total_size) {
            audio_format = (int)(data[offset] | (data[offset + 1] << 8));
            channels = (int)(data[offset + 2] | (data[offset + 3] << 8));
            rate = (int)(data[offset + 4] | (data[offset + 5] << 8) | (data[offset + 6] << 16) | (data[offset + 7] << 24));
            bits_per_sample = (int)(data[offset + 14] | (data[offset + 15] << 8));
            found_fmt = TRUE;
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

    if (!found_fmt || !found_data) return FALSE;
    if (audio_format != 1 || bits_per_sample != 16 || (channels != 1 && channels != 2) || rate != 44100) {
        g_warning ("Unsupported WAV format (fmt=%d, bits=%d, ch=%d, rate=%d)", audio_format, bits_per_sample, channels, rate);
        return FALSE;
    }

    if (out_channels) *out_channels = channels;
    if (out_rate) *out_rate = rate;
    return TRUE;
}

static void free_all_samples (void) {
    for (size_t p = 0; p < G_N_ELEMENTS (g_sound_packs); p++) {
        SoundPack *pack = &g_sound_packs[p];
        if (pack->samples != NULL) {
            for (int i = 0; i < pack->sample_count; i++) {
                g_free (pack->samples[i].pcm);
            }
            g_free (pack->samples);
            pack->samples = NULL;
        }
        pack->loaded = FALSE;
    }
    g_samples_loaded = FALSE;
}

static void load_all_samples (void) {
    if (g_samples_loaded) return;

    for (size_t p = 0; p < G_N_ELEMENTS (g_sound_packs); p++) {
        SoundPack *pack = &g_sound_packs[p];
        pack->samples = g_new0 (PreloadedSample, pack->sample_count);

        for (int i = 1; i <= pack->sample_count; i++) {
            char resource_path[128];
            g_snprintf (resource_path, sizeof (resource_path), "%s/%d.wav", pack->res_prefix, i);

            GError *err = NULL;
            GBytes *bytes = g_resources_lookup_data (resource_path, G_RESOURCE_LOOKUP_FLAGS_NONE, &err);
            if (!bytes) {
                if (err) g_error_free (err);
                continue;
            }

            const void *pcm = NULL;
            size_t pcm_size = 0;
            int channels = 2;
            int rate = 44100;
            if (parse_wav (bytes, &pcm, &pcm_size, &channels, &rate) && pcm_size > 0) {
                PreloadedSample *s = &pack->samples[i - 1];
                if (channels == 1) {
                    size_t mono_samples = pcm_size / sizeof (int16_t);
                    s->sample_count = mono_samples * 2;
                    s->pcm = g_new (int16_t, s->sample_count);
                    const int16_t *src = (const int16_t *) pcm;
                    for (size_t m = 0; m < mono_samples; m++) {
                        s->pcm[m * 2] = src[m];
                        s->pcm[m * 2 + 1] = src[m];
                    }
                } else {
                    s->sample_count = pcm_size / sizeof (int16_t);
                    s->pcm = (int16_t *) g_memdup2 (pcm, pcm_size);
                }
            }
            g_bytes_unref (bytes);
        }
        pack->loaded = TRUE;
    }
    g_samples_loaded = TRUE;
}

static void stream_write_cb (pa_stream *s, size_t nbytes, void *userdata) {
    (void) userdata;
    if (nbytes == 0) return;

    // 16-bit stereo = 4 bytes per frame
    size_t num_frames = nbytes / 4;
    if (num_frames == 0) return;
    size_t bytes_to_write = num_frames * 4;

    void *dest = NULL;
    size_t writable = bytes_to_write;
    gboolean using_begin_write = FALSE;

    if (pa_stream_begin_write (s, &dest, &writable) == 0 && dest != NULL) {
        using_begin_write = TRUE;
        num_frames = writable / 4;
        bytes_to_write = num_frames * 4;
    } else {
        dest = g_malloc0 (bytes_to_write);
    }

    int16_t *out = (int16_t *) dest;

    gboolean any_active = FALSE;
    for (int v = 0; v < MAX_VOICES; v++) {
        if (g_voices[v].active) {
            any_active = TRUE;
            break;
        }
    }

    if (!any_active) {
        memset (dest, 0, bytes_to_write);
        g_idle_silence_frames += num_frames;

        // Cork stream if inactive for 3 seconds to conserve resources
        if (!g_stream_corked && g_idle_silence_frames > (44100 * IDLE_CORK_SECONDS)) {
            g_stream_corked = TRUE;
            pa_stream_cork (s, 1, NULL, NULL);
        }
    } else {
        g_idle_silence_frames = 0;

        for (size_t f = 0; f < num_frames; f++) {
            int32_t mix_l = 0;
            int32_t mix_r = 0;

            for (int v = 0; v < MAX_VOICES; v++) {
                Voice *voice = &g_voices[v];
                if (!voice->active) continue;

                if (voice->pos + 1 < voice->total_samples) {
                    mix_l += (int32_t) (voice->pcm[voice->pos] * voice->volume);
                    mix_r += (int32_t) (voice->pcm[voice->pos + 1] * voice->volume);
                    voice->pos += 2;
                } else {
                    voice->active = FALSE;
                }
            }

            // Saturation clamping
            if (mix_l > 32767) mix_l = 32767;
            else if (mix_l < -32768) mix_l = -32768;

            if (mix_r > 32767) mix_r = 32767;
            else if (mix_r < -32768) mix_r = -32768;

            out[f * 2] = (int16_t) mix_l;
            out[f * 2 + 1] = (int16_t) mix_r;
        }
    }

    if (using_begin_write) {
        pa_stream_write (s, dest, bytes_to_write, NULL, 0, PA_SEEK_RELATIVE);
    } else {
        pa_stream_write (s, dest, bytes_to_write, g_free, 0, PA_SEEK_RELATIVE);
    }
}

static void stream_state_cb (pa_stream *s, void *userdata) {
    (void) userdata;
    pa_stream_state_t st = pa_stream_get_state (s);
    if (st == PA_STREAM_READY) {
        g_stream_corked = TRUE;
    }
}

static void create_stream (void) {
    if (g_stream != NULL) return;

    pa_sample_spec ss;
    ss.format = PA_SAMPLE_S16LE;
    ss.rate = 44100;
    ss.channels = 2;

    pa_proplist *proplist = pa_proplist_new ();
    pa_proplist_sets (proplist, PA_PROP_APPLICATION_NAME, "Pace");
    pa_proplist_sets (proplist, PA_PROP_APPLICATION_ID, "dev.fahadshahbaz.pace");
    pa_proplist_sets (proplist, PA_PROP_APPLICATION_ICON_NAME, "dev.fahadshahbaz.pace");
    pa_proplist_sets (proplist, PA_PROP_MEDIA_ROLE, "event");
    pa_proplist_sets (proplist, PA_PROP_MEDIA_NAME, "Typing Sound");

    g_stream = pa_stream_new_with_proplist (g_ctx, "Keypress Sound", &ss, NULL, proplist);
    pa_proplist_free (proplist);

    if (!g_stream) return;

    pa_stream_set_state_callback (g_stream, stream_state_cb, NULL);
    pa_stream_set_write_callback (g_stream, stream_write_cb, NULL);

    pa_buffer_attr attr;
    attr.maxlength = (uint32_t) -1;
    attr.tlength = (uint32_t) pa_usec_to_bytes (TARGET_LATENCY_MS * PA_USEC_PER_MSEC, &ss);
    attr.prebuf = (uint32_t) -1;
    attr.minreq = (uint32_t) pa_usec_to_bytes (5 * PA_USEC_PER_MSEC, &ss);
    attr.fragsize = (uint32_t) -1;

    pa_stream_flags_t flags = PA_STREAM_ADJUST_LATENCY | PA_STREAM_AUTO_TIMING_UPDATE | PA_STREAM_START_CORKED;
    if (pa_stream_connect_playback (g_stream, NULL, &attr, flags, NULL, NULL) < 0) {
        pa_stream_unref (g_stream);
        g_stream = NULL;
    }
}

static void context_state_cb (pa_context *c, void *userdata) {
    (void) userdata;
    pa_context_state_t state = pa_context_get_state (c);
    if (state == PA_CONTEXT_READY) {
        load_all_samples ();
        create_stream ();
    } else if (!PA_CONTEXT_IS_GOOD (state)) {
        if (g_stream) {
            pa_stream_disconnect (g_stream);
            pa_stream_unref (g_stream);
            g_stream = NULL;
        }
    }
}

void pace_sound_backend_init (void) {
    if (g_ctx != NULL) return;

    load_all_samples ();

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
    if (g_stream) {
        pa_stream_disconnect (g_stream);
        pa_stream_unref (g_stream);
        g_stream = NULL;
    }
    if (g_ctx) {
        pa_context_disconnect (g_ctx);
        pa_context_unref (g_ctx);
        g_ctx = NULL;
    }
    if (g_mainloop) {
        pa_glib_mainloop_free (g_mainloop);
        g_mainloop = NULL;
    }
    for (int v = 0; v < MAX_VOICES; v++) {
        g_voices[v].active = FALSE;
        g_voices[v].pcm = NULL;
    }
    free_all_samples ();
    g_idle_silence_frames = 0;
    g_stream_corked = TRUE;
}

void pace_sound_backend_play_click (const char *pack_name, double volume) {
    if (!g_stream || pa_stream_get_state (g_stream) != PA_STREAM_READY) return;
    if (volume <= 0.001) return;
    if (volume > 1.0) volume = 1.0;

    SoundPack *pack = NULL;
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
    if (!pack->loaded || pack->sample_count <= 0) return;

    int idx = g_random_int_range (0, pack->sample_count);
    PreloadedSample *sample = &pack->samples[idx];
    if (!sample->pcm || sample->sample_count == 0) return;

    int chosen_voice = -1;
    size_t max_pos = 0;
    int oldest_voice = 0;

    for (int v = 0; v < MAX_VOICES; v++) {
        if (!g_voices[v].active) {
            chosen_voice = v;
            break;
        }
        if (g_voices[v].pos > max_pos) {
            max_pos = g_voices[v].pos;
            oldest_voice = v;
        }
    }
    if (chosen_voice == -1) {
        chosen_voice = oldest_voice;
    }

    Voice *v = &g_voices[chosen_voice];
    v->pcm = sample->pcm;
    v->total_samples = sample->sample_count;
    v->pos = 0;
    v->volume = (float) volume;
    v->active = TRUE;

    if (g_stream_corked) {
        g_stream_corked = FALSE;
        g_idle_silence_frames = 0;
        pa_stream_cork (g_stream, 0, NULL, NULL);
    }
}

gboolean pace_sound_backend_is_ready (void) {
    return g_stream != NULL && pa_stream_get_state (g_stream) == PA_STREAM_READY;
}

#else

void pace_sound_backend_init (void) {}
void pace_sound_backend_cleanup (void) {}
void pace_sound_backend_play_click (const char *pack_name, double volume) { (void)pack_name; (void)volume; }
gboolean pace_sound_backend_is_ready (void) { return FALSE; }

#endif
