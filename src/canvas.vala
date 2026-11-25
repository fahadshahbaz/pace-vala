namespace Pace {
    public enum CaretStyle { BLOCK, LINE, UNDERLINE }
    public enum TextAlign { LEFT, CENTER, RIGHT, JUSTIFY }
    public enum TestWidth { NORMAL, WIDE, MAX }
    public class CanvasLine : Object {
        public int line_index;
        public int start_word_index;
        public int end_word_index;
        public double width;
        public int char_count;

        // Cached Layout & Metrics (Ticket 01)
        public Pango.Layout? cached_layout = null;
        public Pango.Layout? cached_layout_inverted = null;
        public int caret_byte_in_line = -1;
        public double caret_pos_x = 0.0;
        public double caret_pos_y = 0.0;
        public double caret_char_width = 0.0;
        public int active_char_byte_start = -1;
        public int active_char_byte_end = -1;

        public CanvasLine (int line_index, int start_word_index, int end_word_index, double width, int char_count) {
            this.line_index = line_index;
            this.start_word_index = start_word_index;
            this.end_word_index = end_word_index;
            this.width = width;
            this.char_count = char_count;
        }

        public inline bool contains_word (int word_idx) {
            return word_idx >= start_word_index && word_idx <= end_word_index;
        }

        public void clear_cache () {
            cached_layout = null;
            cached_layout_inverted = null;
            caret_byte_in_line = -1;
            caret_pos_x = 0.0;
            caret_pos_y = 0.0;
            caret_char_width = 0.0;
            active_char_byte_start = -1;
            active_char_byte_end = -1;
        }
    }

    public class Canvas : Gtk.Widget {
        public Engine engine { get; construct set; }

        // Font & Metrics
        private Pango.FontDescription font_desc;
        private double char_width = 0.0;
        private double line_height = 0.0;
        private double line_spacing = 0.0;
        private double line_pitch = 0.0;
        private double margin_x = 8.0;
        private double effective_margin_x = 8.0;

        // Line Partitioning Cache
        private GenericArray<CanvasLine> lines;
        private int[]? word_to_line = null;
        private double cached_available_width = 0.0;
        private int cached_word_count = 0;
        private bool layout_dirty = true;

        // Camera Scroll State (Vertical Roll-Up)
        private double current_scroll_y = 0.0;
        private double target_scroll_y = 0.0;

        // Caret State & Dynamics
        private double current_caret_x = 0.0;
        private double current_caret_y = 0.0;
        private double target_caret_x = 0.0;
        private double target_caret_y = 0.0;
        public bool smooth_caret { get; private set; default = true; }
        public CaretStyle caret_style { get; private set; default = CaretStyle.BLOCK; }
        public TextAlign text_align { get; private set; default = TextAlign.LEFT; }
        public TestWidth test_width { get; private set; default = TestWidth.NORMAL; }
        public const int WIDTH_NORMAL = 960;
        public const int WIDTH_WIDE = 1250;
        public const int WIDTH_MAX = 1600;
        public int font_size { get; private set; default = 0; }
        public const int[] PRESET_FONT_SIZES = { 26, 30, 36, 42, 52 };
        public const int DEFAULT_FONT_SIZE = 30;
        public const int MIN_FONT_SIZE = 26;
        public const int MAX_FONT_SIZE = 52;
        private double max_line_w = 0.0;

        public int get_effective_font_size () {
            return font_size > 0 ? font_size : DEFAULT_FONT_SIZE;
        }
        public signal void margin_changed (double margin_x);
        private bool caret_visible = true;
        private uint blink_timer_id = 0;
        private uint tick_id = 0;
        private int64 last_tick_time_us = 0;
        private int last_active_line = -1;

        // Color Palette (Authentic Monkeytype Dark Theme)
        private Gdk.RGBA color_text_default;
        private Gdk.RGBA color_text_correct;
        private Gdk.RGBA color_text_error;
        private Gdk.RGBA color_text_overflow;
        private Gdk.RGBA color_caret;
        private Gdk.RGBA color_caret_inverted;

        public Canvas (Engine engine) {
            Object (
                engine: engine,
                hexpand: true,
                vexpand: false
            );
        }

        public override void dispose () {
            stop_blinking ();
            if (tick_id != 0) {
                remove_tick_callback (tick_id);
                tick_id = 0;
            }
            base.dispose ();
        }

        construct {
            // Colors matching Monkeytype Serika Dark & modern GNOME palette
            color_text_default   = Gdk.RGBA () { red = 0.392f, green = 0.400f, blue = 0.412f, alpha = 1.0f }; // #646669 Muted Gray
            color_text_correct   = Gdk.RGBA () { red = 0.902f, green = 0.902f, blue = 0.902f, alpha = 1.0f }; // #e6e6e6 Clean White
            color_text_error     = Gdk.RGBA () { red = 0.878f, green = 0.424f, blue = 0.459f, alpha = 1.0f }; // #e06c75 Soft Red
            color_text_overflow  = Gdk.RGBA () { red = 0.792f, green = 0.278f, blue = 0.329f, alpha = 1.0f }; // #ca4754 Deep Red
            color_caret          = Gdk.RGBA () { red = 0.886f, green = 0.718f, blue = 0.078f, alpha = 1.0f }; // #e2b714 Accent Gold
            color_caret_inverted = Gdk.RGBA () { red = 0.118f, green = 0.118f, blue = 0.118f, alpha = 1.0f }; // #1e1e1e Dark Charcoal

            font_desc = Pango.FontDescription.from_string ("JetBrainsMono Nerd Font, JetBrains Mono, monospace 30");
            margin_x = 4.0;
            effective_margin_x = 4.0;

            lines = new GenericArray<CanvasLine> ();
            word_to_line = null;

            engine.text_changed.connect (on_engine_text_changed);
            engine.state_changed.connect (on_engine_state_changed);

            start_blinking ();
        }

        public void invalidate_layout_cache () {
            if (lines != null) {
                for (int i = 0; i < (int) lines.length; i++) {
                    lines[i].clear_cache ();
                }
            }
        }

        public void change_smooth_caret (bool enabled) {
            smooth_caret = enabled;
            if (!enabled) {
                current_caret_x = target_caret_x;
                current_caret_y = target_caret_y;
            }
            queue_draw ();
        }

        public void change_caret_style (CaretStyle style) {
            caret_style = style;
            queue_draw ();
        }

        public void change_text_align (TextAlign align) {
            if (text_align == align) return;
            text_align = align;
            invalidate_layout_cache ();
            update_caret_target ();
            if (!smooth_caret || engine.state == EngineState.IDLE) {
                current_caret_x = target_caret_x;
                current_caret_y = target_caret_y;
            }
            queue_draw ();
        }

        public double get_line_x (CanvasLine line) {
            switch (text_align) {
                case TextAlign.CENTER:
                    double diff = max_line_w - line.width;
                    return diff > 0.0 ? Math.floor (effective_margin_x + diff / 2.0) : effective_margin_x;
                case TextAlign.RIGHT:
                    double diff = max_line_w - line.width;
                    return diff > 0.0 ? Math.floor (effective_margin_x + diff) : effective_margin_x;
                case TextAlign.JUSTIFY:
                case TextAlign.LEFT:
                default:
                    return effective_margin_x;
            }
        }

        public int get_target_width () {
            switch (test_width) {
                case TestWidth.WIDE:
                    return WIDTH_WIDE;
                case TestWidth.MAX:
                    return WIDTH_MAX;
                case TestWidth.NORMAL:
                default:
                    return WIDTH_NORMAL;
            }
        }

        public void change_test_width (TestWidth width) {
            if (test_width == width) return;
            test_width = width;
            layout_dirty = true;
            invalidate_layout_cache ();
            int w = get_width ();
            if (w > 0) {
                double available_width = compute_available_width (w);
                partition_lines (available_width);
                update_scroll_target ();
                update_caret_target ();
                if (!smooth_caret || engine.state == EngineState.IDLE) {
                    current_caret_x = target_caret_x;
                    current_caret_y = target_caret_y;
                }
            }
            queue_resize ();
            queue_draw ();
        }

        public void change_font_size (int pixels) {
            if (pixels != 0 && (pixels < MIN_FONT_SIZE || pixels > MAX_FONT_SIZE)) return;
            font_size = pixels;
            font_desc = Pango.FontDescription.from_string ("JetBrainsMono Nerd Font, JetBrains Mono, monospace 30");
            if (pixels > 0) font_desc.set_absolute_size (pixels * Pango.SCALE);
            char_width = 0;
            line_height = 0;
            layout_dirty = true;
            invalidate_layout_cache ();
            update_font_metrics ();
            queue_resize ();
            queue_draw ();
        }

        public void set_theme (Theme theme) {
            color_text_default = theme.color_text_default;
            color_text_correct = theme.color_text_correct;
            color_text_error = theme.color_text_error;
            color_text_overflow = theme.color_text_overflow;
            color_caret = theme.color_caret;
            color_caret_inverted = theme.color_caret_inverted;
            invalidate_layout_cache ();
            queue_draw ();
        }

        ~Canvas () {
            stop_blinking ();
            if (tick_id != 0) {
                remove_tick_callback (tick_id);
                tick_id = 0;
            }
        }

        public override void realize () {
            base.realize ();
            update_font_metrics ();
        }

        public override void measure (Gtk.Orientation orientation, int for_size,
                                      out int minimum, out int natural,
                                      out int minimum_baseline, out int natural_baseline) {
            minimum_baseline = -1;
            natural_baseline = -1;

            if (orientation == Gtk.Orientation.VERTICAL) {
                update_font_metrics ();
                int total_h = (int) Math.ceil (3 * line_height + 2 * line_spacing);
                if (total_h <= 0) {
                    total_h = 160;
                }
                minimum = total_h;
                natural = total_h;
            } else {
                minimum = 320;
                natural = get_target_width ();
            }
        }

        public override void size_allocate (int width, int height, int baseline) {
            base.size_allocate (width, height, baseline);
            if (char_width <= 0.0) {
                update_font_metrics ();
            }
            invalidate_layout_cache ();
            double available_width = compute_available_width (width);
            partition_lines (available_width);
            update_scroll_target ();
            update_caret_target ();
            if (engine.state == EngineState.IDLE) {
                current_scroll_y = target_scroll_y;
                current_caret_x = target_caret_x;
                current_caret_y = target_caret_y;
            } else {
                start_glide ();
            }
        }

        private void update_font_metrics () {
            if (char_width > 0.0 && line_height > 0.0) {
                return;
            }

            var layout = create_pango_layout ("Mgjpqy123");
            layout.set_font_description (font_desc);
            int w, h;
            layout.get_pixel_size (out w, out h);
            if (h > 0) {
                line_height = (double) h;
            }

            var single_layout = create_pango_layout ("M");
            single_layout.set_font_description (font_desc);
            Pango.Rectangle p = single_layout.index_to_pos (0);
            if (p.width > 0) {
                char_width = (double) p.width / Pango.SCALE;
            } else {
                single_layout.get_pixel_size (out w, out h);
                if (w > 0) {
                    char_width = (double) w;
                }
            }

            line_spacing = Math.round (line_height * 0.26);
            line_pitch = line_height + line_spacing;
        }

        private void start_blinking () {
            if (blink_timer_id == 0 && engine.state == EngineState.IDLE) {
                caret_visible = true;
                blink_timer_id = GLib.Timeout.add (530, on_blink_tick);
            }
        }

        private void stop_blinking () {
            if (blink_timer_id != 0) {
                GLib.Source.remove (blink_timer_id);
                blink_timer_id = 0;
            }
        }

        private bool on_blink_tick () {
            if (engine.state == EngineState.IDLE) {
                caret_visible = !caret_visible;
                queue_draw ();
                return Source.CONTINUE;
            }
            blink_timer_id = 0;
            return Source.REMOVE;
        }

        private void on_engine_state_changed (EngineState state) {
            invalidate_layout_cache ();
            if (state == EngineState.IDLE) {
                if (tick_id != 0) {
                    remove_tick_callback (tick_id);
                    tick_id = 0;
                }
                last_tick_time_us = 0;
                last_active_line = -1;
                current_scroll_y = 0.0;
                target_scroll_y = 0.0;
                layout_dirty = true;
                int w = get_width ();
                if (w > 0) {
                    update_font_metrics ();
                    partition_lines (compute_available_width (w));
                }
                update_caret_target ();
                current_caret_x = target_caret_x;
                current_caret_y = target_caret_y;
                start_blinking ();
            } else if (state == EngineState.RUNNING) {
                stop_blinking ();
                caret_visible = true;
            } else if (state == EngineState.COMPLETED || state == EngineState.FAILED) {
                stop_blinking ();
                caret_visible = false;
            }
            queue_draw ();
        }

        private void on_engine_text_changed () {
            update_font_metrics ();
            int w = get_width ();
            bool repartitioned = false;
            if (w > 0 && (layout_dirty || lines.length == 0 || (int) engine.words.length != cached_word_count)) {
                partition_lines (compute_available_width (w));
                repartitioned = true;
            }
            int active_k = get_active_line_index ();
            if (repartitioned || lines == null) {
                invalidate_layout_cache ();
            } else {
                if (active_k >= 0 && active_k < (int) lines.length) {
                    lines[active_k].clear_cache ();
                }
                if (last_active_line >= 0 && last_active_line < (int) lines.length && last_active_line != active_k) {
                    lines[last_active_line].clear_cache ();
                }
            }
            last_active_line = active_k;
            update_scroll_target ();
            update_caret_target ();
            start_glide ();
            queue_draw ();
        }

        private void update_caret_target () {
            if (engine.words.length == 0 || char_width <= 0.0) {
                return;
            }

            int w = get_width ();
            if (w > 0 && (lines.length == 0 || layout_dirty)) {
                double avail_w = compute_available_width (w);
                partition_lines (avail_w);
            }

            if (lines.length == 0 || word_to_line == null) {
                return;
            }

            int k = get_active_line_index ();
            if (k < 0 || k >= (int) lines.length) {
                return;
            }

            CanvasLine line = lines[k];
            target_caret_y = (double) k * line_pitch;

            double line_x = get_line_x (line);

            int cur_idx = engine.current_word_index;
            int char_offset = 0;

            for (int i = line.start_word_index; i < cur_idx && i <= line.end_word_index; i++) {
                var pw = engine.words[i];
                int word_len = int.max ((int) pw.text.char_count (), (int) pw.typed.char_count ());
                char_offset += word_len + 1;
            }

            if (cur_idx >= line.start_word_index && cur_idx <= line.end_word_index) {
                var cw = engine.words[cur_idx];
                int typed_len = (int) cw.typed.char_count ();
                char_offset += typed_len;
            }

            double extra_caret_x = 0.0;
            if (text_align == TextAlign.JUSTIFY && line.line_index < (int) lines.length - 1) {
                int num_spaces = line.end_word_index - line.start_word_index;
                double extra_space = max_line_w - line.width;
                if (num_spaces > 0 && extra_space > 0.0) {
                    double space_add = extra_space / (double) num_spaces;
                    int spaces_before = int.max (0, int.min (cur_idx, line.end_word_index) - line.start_word_index);
                    extra_caret_x = spaces_before * space_add;
                }
            }

            target_caret_x = line_x + ((double) char_offset * char_width) + extra_caret_x;

            if (!smooth_caret || Math.fabs (target_caret_y - current_caret_y) > 1.0 || engine.state == EngineState.IDLE) {
                current_caret_x = target_caret_x;
                current_caret_y = target_caret_y;
            }
        }

        private int get_active_line_index () {
            int cur = engine.current_word_index;
            if (word_to_line != null && cur >= 0 && cur < word_to_line.length) {
                return word_to_line[cur];
            }
            if (lines.length > 0) {
                return (int) lines.length - 1;
            }
            return 0;
        }

        private void update_scroll_target () {
            int k = get_active_line_index ();
            target_scroll_y = (k <= 1) ? 0.0 : (double)(k - 1) * line_pitch;
        }

        private void start_glide () {
            if (tick_id == 0) {
                last_tick_time_us = 0;
                tick_id = add_tick_callback (on_tick);
            }
        }

        private bool on_tick (Gtk.Widget widget, Gdk.FrameClock frame_clock) {
            bool moving = false;

            int64 frame_time = frame_clock.get_frame_time ();
            double dt = (last_tick_time_us > 0 && frame_time > last_tick_time_us)
                ? ((double) (frame_time - last_tick_time_us) / 1000000.0).clamp (0.001, 0.05)
                : (1.0 / 60.0);
            last_tick_time_us = frame_time;

            double scroll_alpha = 1.0 - Math.exp (-19.71 * dt);
            double caret_alpha = 1.0 - Math.exp (-32.69 * dt);

            // 1. Smooth vertical camera scroll (exponential decay)
            double diff_y = target_scroll_y - current_scroll_y;
            if (Math.fabs (diff_y) < 0.3) {
                current_scroll_y = target_scroll_y;
            } else {
                current_scroll_y += diff_y * scroll_alpha;
                moving = true;
            }

            // 2. Smooth horizontal caret glide within line
            if (Math.fabs (target_caret_y - current_caret_y) < 1.0) {
                double diff_x = target_caret_x - current_caret_x;
                if (!smooth_caret || Math.fabs (diff_x) < 0.3) {
                    current_caret_x = target_caret_x;
                } else {
                    current_caret_x += diff_x * caret_alpha;
                    moving = true;
                }
            } else {
                // Line wrap: instant snap, never lerp diagonally across lines
                current_caret_x = target_caret_x;
                current_caret_y = target_caret_y;
            }

            queue_draw ();

            if (!moving) {
                tick_id = 0;
                last_tick_time_us = 0;
                return Source.REMOVE; // 0% CPU consumption when idle/settled
            }
            return Source.CONTINUE;
        }

        private inline double compute_available_width (int width) {
            double buffer = (char_width > 0.0) ? (char_width * 2.5) : 60.0;
            double avail = (double) width - (2.0 * margin_x) - buffer;
            if (avail <= char_width * 4) {
                return (double) width;
            }
            return avail;
        }

        private void partition_lines (double available_width) {
            int total_words = (int) engine.words.length;
            if (total_words == 0 || available_width <= char_width * 4) {
                lines = new GenericArray<CanvasLine> ();
                word_to_line = null;
                if (effective_margin_x != margin_x) {
                    effective_margin_x = margin_x;
                    margin_changed (effective_margin_x);
                }
                return;
            }

            if (!layout_dirty &&
                Math.fabs (available_width - cached_available_width) < 1.0 &&
                total_words == cached_word_count) {
                return; // Cache hit: O(1)
            }

            lines = new GenericArray<CanvasLine> ();
            word_to_line = new int[total_words];
            cached_available_width = available_width;
            cached_word_count = total_words;
            layout_dirty = false;

            int line_idx = 0;
            int line_start = 0;
            double cur_w = 0.0;
            int cur_c = 0;

            for (int i = 0; i < total_words; i++) {
                var w = engine.words[i];
                int w_len = (int) w.text.char_count ();
                double w_width = w_len * char_width;

                if (i == line_start) {
                    cur_w = w_width;
                    cur_c = w_len;
                    word_to_line[i] = line_idx;
                } else {
                    double needed = char_width + w_width;
                    if (cur_w + needed <= available_width) {
                        cur_w += needed;
                        cur_c += 1 + w_len;
                        word_to_line[i] = line_idx;
                    } else {
                        lines.add (new CanvasLine (line_idx, line_start, i - 1, cur_w, cur_c));
                        line_idx++;
                        line_start = i;
                        cur_w = w_width;
                        cur_c = w_len;
                        word_to_line[i] = line_idx;
                    }
                }
            }

            if (line_start < total_words) {
                lines.add (new CanvasLine (line_idx, line_start, total_words - 1, cur_w, cur_c));
            }

            // Optically center the text block within the canvas:
            max_line_w = 0.0;
            for (int k = 0; k < (int) lines.length; k++) {
                if (lines[k].width > max_line_w) {
                    max_line_w = lines[k].width;
                }
            }
            int canvas_w = get_width ();
            double total_w = (canvas_w > 0) ? (double) canvas_w : (available_width + (2.0 * margin_x));
            double remaining_space = total_w - max_line_w;
            double old_effective_margin_x = effective_margin_x;
            if (remaining_space > 0.0 && max_line_w > 0.0) {
                effective_margin_x = double.max (margin_x, Math.floor (remaining_space / 2.0));
            } else {
                effective_margin_x = margin_x;
            }

            if (Math.fabs (effective_margin_x - old_effective_margin_x) >= 0.5) {
                margin_changed (effective_margin_x);
            }
        }

        public override void snapshot (Gtk.Snapshot snapshot) {
            int width = get_width ();
            int height = get_height ();

            if (engine.words.length == 0 || width <= 0 || height <= 0) return;

            if (lines.length == 0) return;

            int k = get_active_line_index ();
            float box_h = (float)(3 * line_height + 2 * line_spacing);
            float origin_y = (height > box_h) ? (float) Math.floor ((height - box_h) / 2.0f) : 0.0f;

            // 1. Hardware GPU Clipping: strictly prevent text bleeding outside the 3-line viewport vertically,
            // while providing generous horizontal headroom so glyphs/carets are never clipped at right boundary.
            var clip_bounds = Graphene.Rect ();
            clip_bounds.init (-64.0f, origin_y, (float) width + 128.0f, box_h);
            snapshot.push_clip (clip_bounds);

            // 2. Translated camera space for smooth vertical roll-up
            snapshot.save ();
            var scroll_pt = Graphene.Point ();
            scroll_pt.init (0.0f, (float)(origin_y - current_scroll_y));
            snapshot.translate (scroll_pt);

            // 3. Render visible lines within sliding window
            int first_visible = int.max (0, (int) Math.floor (current_scroll_y / line_pitch) - 1);
            int last_visible = int.min ((int) lines.length - 1, first_visible + 4);

            for (int l = first_visible; l <= last_visible; l++) {
                render_line (snapshot, lines[l], get_line_x (lines[l]), l * line_pitch, (l == k));
            }

            // 4. Pop translation matrix and hardware clip
            snapshot.restore ();
            snapshot.pop ();
        }

        private void ensure_line_layout (CanvasLine line, bool is_active_line) {
            if (line.cached_layout != null) {
                return;
            }

            var layout = create_pango_layout ("");
            layout.set_font_description (font_desc);

            var text_builder = new StringBuilder ();
            var attr_list = new Pango.AttrList ();
            int caret_byte_in_line = -1;
            int active_char_byte_start = -1;
            int active_char_byte_end = -1;

            int num_spaces = line.end_word_index - line.start_word_index;
            double extra_space = max_line_w - line.width;
            double space_add = (num_spaces > 0 && extra_space > 0.0) ? (extra_space / (double) num_spaces) : 0.0;
            bool justify_line = text_align == TextAlign.JUSTIFY && line.line_index < (int) lines.length - 1 && space_add > 0.0;

            for (int i = line.start_word_index; i <= line.end_word_index; i++) {
                var w = engine.words[i];
                int word_start_byte = (int) text_builder.len;

                if (i < engine.current_word_index) {
                    // Completed word in the past
                    if (w.is_perfect ()) {
                        text_builder.append (w.text);
                        add_color_attr (attr_list, color_text_correct, word_start_byte, (int) text_builder.len);
                    } else {
                        // Mistyped completed word: per-character matching & error underline
                        int text_offset = 0;
                        int typed_offset = 0;
                        unichar tc, yc;

                        while (w.text.get_next_char (ref text_offset, out tc)) {
                            int char_start = (int) text_builder.len;
                            text_builder.append_unichar (tc);
                            int char_end = (int) text_builder.len;

                            bool has_typed = w.typed.get_next_char (ref typed_offset, out yc);
                            var col = (has_typed && yc == tc) ? color_text_correct : color_text_error;
                            add_color_attr (attr_list, col, char_start, char_end);
                        }

                        if (w.has_overflow ()) {
                            int of_start = (int) text_builder.len;
                            string ov = w.get_overflow_string ();
                            text_builder.append (ov);
                            int of_end = (int) text_builder.len;
                            add_color_attr (attr_list, color_text_overflow, of_start, of_end);
                        }

                        int word_end_byte = (int) text_builder.len;
                        add_error_underline (attr_list, word_start_byte, word_end_byte);
                    }

                    if (i < line.end_word_index) {
                        int sp_start = (int) text_builder.len;
                        text_builder.append (" ");
                        int sp_end = (int) text_builder.len;
                        if (justify_line) {
                            var sp_attr = Pango.attr_letter_spacing_new ((int)(space_add * Pango.SCALE));
                            sp_attr.start_index = (uint) sp_start;
                            sp_attr.end_index = (uint) sp_end;
                            attr_list.insert ((owned) sp_attr);
                        }
                    }
                } else if (i == engine.current_word_index) {
                    // Active word currently being typed
                    int text_len = (int) w.text.char_count ();
                    int typed_len = (int) w.typed.char_count ();
                    int text_offset = 0;
                    int typed_offset = 0;
                    unichar tc, yc;
                    int c = 0;

                    while (w.text.get_next_char (ref text_offset, out tc)) {
                        int c_start = (int) text_builder.len;
                        text_builder.append_unichar (tc);
                        int c_end = (int) text_builder.len;

                        if (c < typed_len) {
                            w.typed.get_next_char (ref typed_offset, out yc);
                            var col = (yc == tc) ? color_text_correct : color_text_error;
                            add_color_attr (attr_list, col, c_start, c_end);
                        } else if (c == typed_len) {
                            caret_byte_in_line = c_start;
                            active_char_byte_start = c_start;
                            active_char_byte_end = c_end;
                        } else {
                            add_color_attr (attr_list, color_text_default, c_start, c_end);
                        }
                        c++;
                    }

                    // Overflow characters
                    if (typed_len > text_len) {
                        int of_start = (int) text_builder.len;
                        string ov = w.get_overflow_string ();
                        text_builder.append (ov);
                        int of_end = (int) text_builder.len;
                        add_color_attr (attr_list, color_text_overflow, of_start, of_end);
                        caret_byte_in_line = of_end;
                    }

                    // Trailing space handling
                    if (i < line.end_word_index) {
                        int sp_start = (int) text_builder.len;
                        text_builder.append (" ");
                        int sp_end = (int) text_builder.len;
                        if (justify_line) {
                            var sp_attr = Pango.attr_letter_spacing_new ((int)(space_add * Pango.SCALE));
                            sp_attr.start_index = (uint) sp_start;
                            sp_attr.end_index = (uint) sp_end;
                            attr_list.insert ((owned) sp_attr);
                        }
                        if (typed_len == text_len) {
                            caret_byte_in_line = sp_start; // Caret sits over trailing space
                            active_char_byte_start = sp_start;
                            active_char_byte_end = sp_end;
                        }
                    } else {
                        if (typed_len == text_len) {
                            int sp_start = (int) text_builder.len;
                            text_builder.append (" ");
                            caret_byte_in_line = sp_start;
                            active_char_byte_start = sp_start;
                            active_char_byte_end = (int) text_builder.len;
                        }
                    }
                } else {
                    // Future word
                    int f_start = (int) text_builder.len;
                    text_builder.append (w.text);
                    int f_end = (int) text_builder.len;
                    add_color_attr (attr_list, color_text_default, f_start, f_end);

                    if (i < line.end_word_index) {
                        int sp_start = (int) text_builder.len;
                        text_builder.append (" ");
                        int sp_end = (int) text_builder.len;
                        if (justify_line) {
                            var sp_attr = Pango.attr_letter_spacing_new ((int)(space_add * Pango.SCALE));
                            sp_attr.start_index = (uint) sp_start;
                            sp_attr.end_index = (uint) sp_end;
                            attr_list.insert ((owned) sp_attr);
                        }
                    }
                }
            }

            layout.set_text (text_builder.str, (int) text_builder.len);

            line.caret_byte_in_line = caret_byte_in_line;
            line.active_char_byte_start = active_char_byte_start;
            line.active_char_byte_end = active_char_byte_end;

            if (is_active_line && active_char_byte_start >= 0 && active_char_byte_end > active_char_byte_start) {
                var attr_list_normal = attr_list.copy ();
                add_color_attr (attr_list_normal, color_text_default, active_char_byte_start, active_char_byte_end);
                layout.set_attributes (attr_list_normal);
                line.cached_layout = layout;

                var layout_inv = create_pango_layout (text_builder.str);
                layout_inv.set_font_description (font_desc);
                var attr_list_inverted = attr_list.copy ();
                add_color_attr (attr_list_inverted, color_caret_inverted, active_char_byte_start, active_char_byte_end);
                layout_inv.set_attributes (attr_list_inverted);
                line.cached_layout_inverted = layout_inv;
            } else {
                if (active_char_byte_start >= 0 && active_char_byte_end > active_char_byte_start) {
                    add_color_attr (attr_list, color_text_default, active_char_byte_start, active_char_byte_end);
                }
                layout.set_attributes (attr_list);
                line.cached_layout = layout;
                line.cached_layout_inverted = null;
            }

            if (is_active_line && caret_byte_in_line >= 0) {
                Pango.Rectangle pos = layout.index_to_pos (caret_byte_in_line);
                line.caret_pos_x = pos.x / (double) Pango.SCALE;
                line.caret_pos_y = pos.y / (double) Pango.SCALE;
                line.caret_char_width = pos.width / (double) Pango.SCALE;
            }
        }

        private void render_line (Gtk.Snapshot snapshot, CanvasLine line, double line_x, double line_y, bool is_active_line) {
            ensure_line_layout (line, is_active_line);

            // Active Caret Positioning & Block Caret Rendering
            bool caret_encloses = false;
            if (is_active_line && line.caret_byte_in_line >= 0) {
                // Defensive active glyph contrast guard:
                // Active character only inverts to #1e1e1e when block caret encloses it
                if (line.active_char_byte_start >= 0 && line.active_char_byte_end > line.active_char_byte_start) {
                    double threshold = (char_width > 0.0) ? (char_width * 0.5) : 8.0;
                    caret_encloses = caret_style == CaretStyle.BLOCK && caret_visible &&
                                     engine.state != EngineState.COMPLETED &&
                                     engine.state != EngineState.FAILED &&
                                     (Math.fabs (current_caret_x - target_caret_x) < threshold);
                }

                if (caret_visible && engine.state != EngineState.COMPLETED && engine.state != EngineState.FAILED) {
                    double cw = line.caret_char_width;
                    double cw_draw = (cw > 0) ? cw : char_width;
                    if (caret_style == CaretStyle.BLOCK && cw_draw > char_width) {
                        cw_draw = char_width;
                    }

                    float caret_top = (float) current_caret_y + 2.0f;
                    float caret_width = (float) cw_draw;
                    float caret_height = (float) line_height - 4.0f;
                    if (caret_style == CaretStyle.LINE) caret_width = 3.0f;
                    if (caret_style == CaretStyle.UNDERLINE) {
                        caret_top += caret_height - 3.0f;
                        caret_height = 3.0f;
                    }
                    var caret_rect = Graphene.Rect ();
                    caret_rect.init ((float) current_caret_x, caret_top, caret_width, caret_height);

                    var rounded = Gsk.RoundedRect ();
                    rounded.init_from_rect (caret_rect, 3.0f);

                    snapshot.push_rounded_clip (rounded);
                    snapshot.append_color (color_caret, caret_rect);
                    snapshot.pop ();
                }
            }

            var draw_layout = (caret_encloses && line.cached_layout_inverted != null)
                              ? line.cached_layout_inverted
                              : line.cached_layout;

            // Draw line text layout over background / block caret
            snapshot.save ();
            var pt = Graphene.Point ();
            pt.init ((float) line_x, (float) line_y);
            snapshot.translate (pt);
            snapshot.append_layout (draw_layout, color_text_default);
            snapshot.restore ();
        }

        private void add_color_attr (Pango.AttrList list, Gdk.RGBA col, int start, int end) {
            if (start >= end) return;
            var attr = Pango.attr_foreground_new (
                (uint16)(col.red * 65535),
                (uint16)(col.green * 65535),
                (uint16)(col.blue * 65535)
            );
            attr.start_index = (uint) start;
            attr.end_index = (uint) end;
            list.insert ((owned) attr);
        }

        private void add_error_underline (Pango.AttrList list, int start, int end) {
            if (start >= end) return;
            var attr_ul = Pango.attr_underline_new (Pango.Underline.ERROR);
            attr_ul.start_index = (uint) start;
            attr_ul.end_index = (uint) end;
            list.insert ((owned) attr_ul);

            var attr_col = Pango.attr_underline_color_new (
                (uint16)(color_text_error.red * 65535),
                (uint16)(color_text_error.green * 65535),
                (uint16)(color_text_error.blue * 65535)
            );
            attr_col.start_index = (uint) start;
            attr_col.end_index = (uint) end;
            list.insert ((owned) attr_col);
        }

        // --- Test & Inspection Accessors ---
        public double get_target_caret_x () { return target_caret_x; }
        public double get_target_caret_y () { return target_caret_y; }
        public double get_current_caret_x () { return current_caret_x; }
        public double get_current_caret_y () { return current_caret_y; }
        public double get_target_scroll_y () { return target_scroll_y; }
        public double get_current_scroll_y () { return current_scroll_y; }
        public double get_margin_x () { return effective_margin_x; }
        public double get_effective_margin_x () { return effective_margin_x; }
        public double get_base_margin_x () { return margin_x; }
        public double get_line_pitch () { return line_pitch; }
        public double get_char_width () { return char_width; }
        public double get_line_height () { return line_height; }
        public unowned GenericArray<CanvasLine> get_lines () { return lines; }
        public int get_line_for_word (int word_index) {
            if (word_to_line != null && word_index >= 0 && word_index < word_to_line.length) {
                return word_to_line[word_index];
            }
            return -1;
        }
        public Gdk.RGBA get_caret_color () { return color_caret; }
        public Gdk.RGBA get_correct_color () { return color_text_correct; }
        public bool is_gliding () { return tick_id != 0; }
    }
}
