namespace Pace {
    public class Canvas : Gtk.Widget {
        public Engine engine { get; construct set; }

        private double current_scroll_x = 0.0;
        private double target_scroll_x = 0.0;
        private uint tick_id = 0;

        // Visual styling colors (Catppuccin / Modern Linux Dark Palette)
        private Gdk.RGBA color_text_default;
        private Gdk.RGBA color_text_correct;
        private Gdk.RGBA color_text_error;
        private Gdk.RGBA color_text_overflow;
        private Gdk.RGBA color_caret;
        private Gdk.RGBA color_crosshair;

        private Pango.FontDescription font_desc;

        public Canvas (Engine engine) {
            Object (
                engine: engine,
                hexpand: true,
                vexpand: true
            );
        }

        construct {
            // Initialize colors
            color_text_default = Gdk.RGBA () { red = 0.45f, green = 0.47f, blue = 0.52f, alpha = 1.0f }; // Muted Gray
            color_text_correct = Gdk.RGBA () { red = 0.93f, green = 0.94f, blue = 0.96f, alpha = 1.0f }; // Clean White
            color_text_error   = Gdk.RGBA () { red = 0.95f, green = 0.35f, blue = 0.38f, alpha = 1.0f }; // Soft Red
            color_text_overflow= Gdk.RGBA () { red = 0.85f, green = 0.20f, blue = 0.25f, alpha = 1.0f }; // Deep Red
            color_caret        = Gdk.RGBA () { red = 0.95f, green = 0.75f, blue = 0.25f, alpha = 1.0f }; // Warm Gold Caret
            color_crosshair    = Gdk.RGBA () { red = 0.95f, green = 0.75f, blue = 0.25f, alpha = 0.35f };// Subtle guide

            font_desc = Pango.FontDescription.from_string ("JetBrains Mono, Fira Code, Source Code Pro, monospace 28");

            engine.text_changed.connect (on_engine_text_changed);
            engine.state_changed.connect (on_engine_state_changed);
        }

        private void on_engine_state_changed (EngineState state) {
            if (state == EngineState.IDLE) {
                current_scroll_x = 0.0;
                target_scroll_x = 0.0;
            }
            queue_draw ();
        }

        private void on_engine_text_changed () {
            start_glide ();
            queue_draw ();
        }

        private void start_glide () {
            if (tick_id == 0) {
                tick_id = add_tick_callback (on_tick);
            }
        }

        private bool on_tick (Gtk.Widget widget, Gdk.FrameClock frame_clock) {
            double diff = target_scroll_x - current_scroll_x;
            if (Math.fabs (diff) < 0.3) {
                current_scroll_x = target_scroll_x;
                tick_id = 0;
                queue_draw ();
                return Source.REMOVE; // Turn off tick callback: 0% CPU!
            }

            // Smooth exponential interpolation
            current_scroll_x += diff * 0.32;
            queue_draw ();
            return Source.CONTINUE;
        }

        public override void snapshot (Gtk.Snapshot snapshot) {
            int width = get_width ();
            int height = get_height ();

            if (engine.words.length == 0 || width <= 0 || height <= 0) return;

            float center_x = width / 2.0f;
            float center_y = height / 2.0f;

            // Build Pango layout with formatted ribbon text
            var layout = create_pango_layout ("");
            layout.set_font_description (font_desc);

            var attr_list = new Pango.AttrList ();
            var text_builder = new StringBuilder ();

            int target_byte_index = 0;
            int word_count = (int) engine.words.length;

            for (int i = 0; i < word_count; i++) {
                var w = engine.words[i];
                int word_start_byte = (int) text_builder.len;

                if (i < engine.current_word_index) {
                    // Past completed words
                    text_builder.append (w.text);
                    text_builder.append (" ");

                    bool is_perfect = (w.typed == w.text);
                    var color = is_perfect ? color_text_correct : color_text_error;
                    var attr = Pango.attr_foreground_new (
                        (uint16)(color.red * 65535),
                        (uint16)(color.green * 65535),
                        (uint16)(color.blue * 65535)
                    );
                    attr.start_index = word_start_byte;
                    attr.end_index = (int) text_builder.len;
                    attr_list.insert ((owned) attr);
                } else if (i == engine.current_word_index) {
                    // Currently active word being typed
                    int text_len = (int) w.text.char_count ();
                    int typed_len = (int) w.typed.char_count ();

                    // 1. Matched and mistyped letters inside text length
                    for (int c = 0; c < text_len; c++) {
                        int char_byte_start = (int) text_builder.len;
                        unichar target_c = w.text.get_char (w.text.index_of_nth_char (c));
                        text_builder.append_unichar (target_c);
                        int char_byte_end = (int) text_builder.len;

                        if (c < typed_len) {
                            unichar typed_c = w.typed.get_char (w.typed.index_of_nth_char (c));
                            var col = (typed_c == target_c) ? color_text_correct : color_text_error;
                            var attr = Pango.attr_foreground_new (
                                (uint16)(col.red * 65535),
                                (uint16)(col.green * 65535),
                                (uint16)(col.blue * 65535)
                            );
                            attr.start_index = char_byte_start;
                            attr.end_index = char_byte_end;
                            attr_list.insert ((owned) attr);
                        } else {
                            var attr = Pango.attr_foreground_new (
                                (uint16)(color_text_default.red * 65535),
                                (uint16)(color_text_default.green * 65535),
                                (uint16)(color_text_default.blue * 65535)
                            );
                            attr.start_index = char_byte_start;
                            attr.end_index = char_byte_end;
                            attr_list.insert ((owned) attr);
                        }
                    }

                    // 2. Extra overflow letters
                    if (typed_len > text_len) {
                        int overflow_start = (int) text_builder.len;
                        int byte_offset = w.typed.index_of_nth_char (text_len);
                        string overflow_str = w.typed.substring (byte_offset);
                        text_builder.append (overflow_str);
                        int overflow_end = (int) text_builder.len;

                        var attr = Pango.attr_foreground_new (
                            (uint16)(color_text_overflow.red * 65535),
                            (uint16)(color_text_overflow.green * 65535),
                            (uint16)(color_text_overflow.blue * 65535)
                        );
                        attr.start_index = overflow_start;
                        attr.end_index = overflow_end;
                        attr_list.insert ((owned) attr);
                    }

                    // Calculate target cursor position
                    if (typed_len <= text_len) {
                        target_byte_index = word_start_byte + (int) w.text.index_of_nth_char (typed_len);
                    } else {
                        target_byte_index = (int) text_builder.len;
                    }

                    // Trailing space after active word
                    text_builder.append (" ");
                } else {
                    // Future words
                    int future_start = (int) text_builder.len;
                    text_builder.append (w.text);
                    text_builder.append (" ");
                    int future_end = (int) text_builder.len;

                    var attr = Pango.attr_foreground_new (
                        (uint16)(color_text_default.red * 65535),
                        (uint16)(color_text_default.green * 65535),
                        (uint16)(color_text_default.blue * 65535)
                    );
                    attr.start_index = future_start;
                    attr.end_index = future_end;
                    attr_list.insert ((owned) attr);
                }
            }

            layout.set_text (text_builder.str, (int) text_builder.len);
            layout.set_attributes (attr_list);

            // Find exact pixel position of the active target character
            Pango.Rectangle char_pos = layout.index_to_pos (target_byte_index);
            double active_char_x = char_pos.x / (double) Pango.SCALE;
            double line_height = char_pos.height / (double) Pango.SCALE;

            // Target scroll offset places active character right at center_x
            target_scroll_x = (double) center_x - active_char_x;

            if (engine.state == EngineState.IDLE) {
                current_scroll_x = target_scroll_x;
            }

            float text_y = (float)(center_y - (line_height / 2.0));

            // Render ribbon text
            snapshot.save ();
            var point = Graphene.Point ();
            point.init ((float) current_scroll_x, text_y);
            snapshot.translate (point);
            snapshot.append_layout (layout, color_text_default);
            snapshot.restore ();

            // Render Center Crosshair / Caret
            draw_crosshair (snapshot, center_x, center_y, (float) line_height);
        }

        private void draw_crosshair (Gtk.Snapshot snapshot, float cx, float cy, float line_height) {
            float half_h = line_height / 2.0f;
            float top_y = cy - half_h;
            float bottom_y = cy + half_h;

            // 1. Caret vertical bar (2.5px wide)
            var caret_rect = Graphene.Rect ();
            caret_rect.init (cx - 1.25f, top_y, 2.5f, line_height);
            snapshot.append_color (color_caret, caret_rect);

            // 2. Subtle top guide tick (6px horizontal mark)
            var top_tick = Graphene.Rect ();
            top_tick.init (cx - 4.0f, top_y - 3.0f, 8.0f, 2.0f);
            snapshot.append_color (color_crosshair, top_tick);

            // 3. Subtle bottom guide tick (6px horizontal mark)
            var bottom_tick = Graphene.Rect ();
            bottom_tick.init (cx - 4.0f, bottom_y + 1.0f, 8.0f, 2.0f);
            snapshot.append_color (color_crosshair, bottom_tick);
        }
    }
}
