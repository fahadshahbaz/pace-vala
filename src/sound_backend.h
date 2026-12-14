#pragma once

#include <glib.h>

G_BEGIN_DECLS

void pace_sound_backend_init (void);
void pace_sound_backend_cleanup (void);
void pace_sound_backend_play_click (const char *pack_name, double volume);

G_END_DECLS
