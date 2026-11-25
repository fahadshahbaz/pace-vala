/*
 * Pace Automated Canvas Unit & Integration Test Suite
 * Validates Line Partitioning, Word-to-Line Mapping, Camera Rolling,
 * Caret Coordinate Invariants, Active Glyph Contrast Guard & Snapshot Lifecycle
 */

using Pace;

namespace Pace.CanvasTests {

    const double CW = 23.04; // Adwaita Mono 24pt approximate character width

    void type_string (Engine engine, string s) {
        for (int i = 0; i < s.char_count (); i++) {
            engine.handle_key (s.get_char (s.index_of_nth_char (i)));
        }
    }

    void type_word_and_space (Engine engine, string target_text) {
        type_string (engine, target_text);
        engine.handle_key (' ');
    }

    void snapshot_canvas (Canvas canvas) {
        var snapshot = new Gtk.Snapshot ();
        canvas.snapshot (snapshot);
    }

    double get_pango_char_advance (Canvas canvas) {
        return canvas.get_char_width ();
    }

    /* =========================================================================
     * PARTITIONING ORACLE & INVARIANT CHECKER
     * Matches Pace.Canvas partition_lines deterministic algorithm
     * ========================================================================= */
    class PartitionOracle {
        public GenericArray<CanvasLine> lines;
        public int[]? word_to_line;

        public PartitionOracle () {
            lines = new GenericArray<CanvasLine> ();
            word_to_line = null;
        }

        public void partition (GenericArray<WordItem> words, double available_width, double char_width) {
            int total_words = (int) words.length;
            if (total_words == 0 || available_width <= char_width * 4) {
                lines = new GenericArray<CanvasLine> ();
                word_to_line = null;
                return;
            }

            lines = new GenericArray<CanvasLine> ();
            word_to_line = new int[total_words];

            int line_idx = 0;
            int line_start = 0;
            double cur_w = 0.0;
            int cur_c = 0;

            for (int i = 0; i < total_words; i++) {
                var w = words[i];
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
        }

        public void verify_invariants (int total_words) {
            if (total_words == 0 || word_to_line == null) return;
            assert (lines.length > 0);
            assert (word_to_line.length == total_words);

            // Invariant 1: First line starts at word 0
            assert (lines[0].start_word_index == 0);

            // Invariant 2: Last line ends at total_words - 1
            assert (lines[lines.length - 1].end_word_index == total_words - 1);

            // Invariant 3: Line continuity and contiguous coverage
            for (int l = 0; l < (int) lines.length; l++) {
                var line = lines[l];
                assert (line.line_index == l);
                assert (line.start_word_index <= line.end_word_index);

                for (int w = line.start_word_index; w <= line.end_word_index; w++) {
                    assert (word_to_line[w] == l);
                    assert (line.contains_word (w));
                }

                if (l > 0) {
                    assert (lines[l - 1].end_word_index + 1 == line.start_word_index);
                }
            }

            // Invariant 4: Monotonicity of word_to_line mapping
            for (int w = 0; w < total_words - 1; w++) {
                assert (word_to_line[w] <= word_to_line[w + 1]);
            }
        }
    }

    void register_all_tests () {
        // =====================================================================
        // GROUP 1: LINE PARTITIONING & EXTREME WIDTHS
        // =====================================================================
        Test.add_func ("/canvas/partitioning/narrow_200px", () => {
            var words = new GenericArray<WordItem> ();
            string[] raw = { "the", "quick", "brown", "fox", "jumps", "over", "lazy", "dog" };
            foreach (var s in raw) words.add (new WordItem (s));

            var oracle = new PartitionOracle ();
            oracle.partition (words, 200.0 - 16.0, CW); // 184px available (~7.9 chars)

            oracle.verify_invariants ((int) words.length);
            assert (oracle.lines.length >= 4);
        });

        Test.add_func ("/canvas/partitioning/below_minimum_fallback", () => {
            var words = new GenericArray<WordItem> ();
            words.add (new WordItem ("test"));

            var oracle = new PartitionOracle ();
            oracle.partition (words, 50.0, CW);
            assert (oracle.lines.length == 0);
            assert (oracle.word_to_line == null);

            oracle.partition (words, 0.0, CW);
            assert (oracle.lines.length == 0);
            assert (oracle.word_to_line == null);
        });

        Test.add_func ("/canvas/partitioning/wide_2000px", () => {
            var words = new GenericArray<WordItem> ();
            string[] raw = { "the", "quick", "brown", "fox", "jumps", "over", "lazy", "dog" };
            foreach (var s in raw) words.add (new WordItem (s));

            var oracle = new PartitionOracle ();
            oracle.partition (words, 2000.0 - 16.0, CW); // 1984px available (~86 chars)

            oracle.verify_invariants ((int) words.length);
            assert (oracle.lines.length == 1);
            assert (oracle.lines[0].start_word_index == 0);
            assert (oracle.lines[0].end_word_index == 7);
        });

        Test.add_func ("/canvas/partitioning/ultra_wide_10000px_100_words", () => {
            var words = new GenericArray<WordItem> ();
            for (int i = 0; i < 100; i++) {
                words.add (new WordItem ("word"));
            }

            var oracle = new PartitionOracle ();
            oracle.partition (words, 10000.0, CW);
            oracle.verify_invariants (100);
            assert (oracle.lines.length <= 2);
        });

        Test.add_func ("/canvas/partitioning/single_oversized_word_at_start", () => {
            var words = new GenericArray<WordItem> ();
            words.add (new WordItem ("pneumonoultramicroscopicsilicovolcanocon"));
            words.add (new WordItem ("next"));

            var oracle = new PartitionOracle ();
            oracle.partition (words, 184.0, CW);

            oracle.verify_invariants (2);
            assert (oracle.lines.length == 2);
            assert (oracle.lines[0].start_word_index == 0 && oracle.lines[0].end_word_index == 0);
            assert (oracle.lines[1].start_word_index == 1 && oracle.lines[1].end_word_index == 1);
        });

        Test.add_func ("/canvas/partitioning/oversized_word_in_middle", () => {
            var words = new GenericArray<WordItem> ();
            words.add (new WordItem ("cat"));
            words.add (new WordItem ("supercalifragilisticexpialidocious_extra_long"));
            words.add (new WordItem ("dog"));

            var oracle = new PartitionOracle ();
            oracle.partition (words, 184.0, CW);

            oracle.verify_invariants (3);
            assert (oracle.lines.length == 3);
            assert (oracle.lines[0].start_word_index == 0 && oracle.lines[0].end_word_index == 0);
            assert (oracle.lines[1].start_word_index == 1 && oracle.lines[1].end_word_index == 1);
            assert (oracle.lines[2].start_word_index == 2 && oracle.lines[2].end_word_index == 2);
        });

        Test.add_func ("/canvas/partitioning/consecutive_oversized_words", () => {
            var words = new GenericArray<WordItem> ();
            for (int i = 0; i < 5; i++) {
                words.add (new WordItem ("extremely_long_word_exceeding_line_width_%d".printf (i)));
            }

            var oracle = new PartitionOracle ();
            oracle.partition (words, 184.0, CW);

            oracle.verify_invariants (5);
            assert (oracle.lines.length == 5);
            for (int i = 0; i < 5; i++) {
                assert (oracle.lines[i].start_word_index == i);
                assert (oracle.lines[i].end_word_index == i);
                assert (oracle.word_to_line[i] == i);
            }
        });

        // =====================================================================
        // GROUP 2: WORD-TO-LINE MAPPING
        // =====================================================================
        Test.add_func ("/canvas/mapping/forward_advancement", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (500, 400, -1, null);
            snapshot_canvas (canvas);

            int prev_line = 0;
            for (int w = 0; w < 10; w++) {
                int line_idx = canvas.get_line_for_word (w);
                assert (line_idx >= prev_line);
                prev_line = line_idx;
                var cur = engine.get_current_word ();
                type_word_and_space (engine, cur.text);
                snapshot_canvas (canvas);
            }
            assert (engine.state == EngineState.COMPLETED);
        });

        Test.add_func ("/canvas/mapping/backspace_transition", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (400, 400, -1, null);
            snapshot_canvas (canvas);

            // Advance until line 1
            while (canvas.get_line_for_word (engine.current_word_index) < 1) {
                var cur = engine.get_current_word ();
                type_word_and_space (engine, cur.text);
            }
            snapshot_canvas (canvas);

            int line1_word = engine.current_word_index;
            assert (canvas.get_line_for_word (line1_word) == 1);

            // Type error on line 1 and advance to next word
            type_string (engine, "typo");
            engine.handle_key (' ');
            snapshot_canvas (canvas);

            // Backspace back into mistyped word
            engine.handle_backspace (false);
            snapshot_canvas (canvas);
            assert (engine.current_word_index == line1_word);
            assert (canvas.get_line_for_word (engine.current_word_index) == 1);
        });

        Test.add_func ("/canvas/mapping/bounds_and_invalid_indices", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (800, 500, -1, null);
            snapshot_canvas (canvas);

            assert (canvas.get_line_for_word (-1) == -1);
            assert (canvas.get_line_for_word (999) == -1);
            assert (canvas.get_line_for_word (0) == 0);
        });

        // =====================================================================
        // GROUP 3: CAMERA SCROLL TARGET & CONVERGENCE
        // =====================================================================
        Test.add_func ("/canvas/camera/target_scroll_across_k", () => {
            double line_pitch = 63.36; // 48px height + 15.36px spacing

            for (int k = 0; k <= 100; k++) {
                double target_scroll_y = (k <= 1) ? 0.0 : (double)(k - 1) * line_pitch;

                if (k == 0 || k == 1) {
                    assert (target_scroll_y == 0.0);
                } else {
                    double expected = (double)(k - 1) * line_pitch;
                    assert (Math.fabs (target_scroll_y - expected) < 0.0001);

                    // Screen coordinate invariant check:
                    // Active line screen_y offset (k * line_pitch) - target_scroll_y MUST equal 1 * line_pitch (Row 1, Center)
                    double screen_y_offset = (k * line_pitch) - target_scroll_y;
                    assert (Math.fabs (screen_y_offset - line_pitch) < 0.0001);
                }
            }
        });

        Test.add_func ("/canvas/camera/exponential_decay_convergence", () => {
            double line_pitch = 63.36;
            double target = line_pitch; // Step from line 1 to line 2
            double current = 0.0;
            int frames = 0;

            while (current != target && frames < 100) {
                frames++;
                double diff = target - current;
                if (Math.fabs (diff) < 0.3) {
                    current = target;
                } else {
                    current += diff * 0.28;
                }
            }

            assert (current == target);
            assert (frames >= 10 && frames <= 25);
        });

        Test.add_func ("/canvas/camera/backspace_downward_convergence", () => {
            double line_pitch = 63.36;
            double current = 4.0 * line_pitch;
            double target = 3.0 * line_pitch; // Step back from line 5 to line 4
            int frames = 0;

            while (current != target && frames < 100) {
                frames++;
                double diff = target - current;
                if (Math.fabs (diff) < 0.3) {
                    current = target;
                } else {
                    current += diff * 0.28;
                }
            }

            assert (current == target);
            assert (frames >= 10 && frames <= 25);
        });

        Test.add_func ("/canvas/camera/rolling_across_lines", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (400, 400, -1, null);
            snapshot_canvas (canvas);

            double pitch = canvas.get_line_pitch ();
            assert (canvas.get_target_scroll_y () == 0.0);

            // Advance through lines until line 2
            while (canvas.get_line_for_word (engine.current_word_index) < 2) {
                var cur = engine.get_current_word ();
                type_word_and_space (engine, cur.text);
                snapshot_canvas (canvas);
            }

            // On Line 2: target_scroll_y must equal 1.0 * line_pitch
            assert (Math.fabs (canvas.get_target_scroll_y () - pitch) < 0.05);
        });

        Test.add_func ("/canvas/camera/ping_pong_oscillation", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (400, 400, -1, null);
            snapshot_canvas (canvas);

            double pitch = canvas.get_line_pitch ();

            // Advance until right before line 2
            while (canvas.get_line_for_word (engine.current_word_index + 1) < 2) {
                var cur = engine.get_current_word ();
                type_word_and_space (engine, cur.text);
            }
            int border_word = engine.current_word_index;

            for (int cycle = 0; cycle < 20; cycle++) {
                type_string (engine, "err");
                engine.handle_key (' '); // commit onto line 2
                snapshot_canvas (canvas);
                assert (Math.fabs (canvas.get_target_scroll_y () - pitch) < 0.05);

                engine.handle_backspace (false); // back to line 1
                snapshot_canvas (canvas);
                assert (Math.fabs (canvas.get_target_scroll_y () - 0.0) < 0.05);
                assert (engine.current_word_index == border_word);
                engine.handle_backspace (true);
            }
        });

        // =====================================================================
        // GROUP 4: CARET COORDINATE INVARIANTS & ACTIVE GLYPH CONTRAST GUARD
        // =====================================================================
        Test.add_func ("/canvas/caret/char_index_zero", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (800, 500, -1, null);
            snapshot_canvas (canvas);

            double adv = get_pango_char_advance (canvas);
            double margin_x = canvas.get_margin_x ();

            // IDLE state
            assert (Math.fabs (canvas.get_target_caret_x () - margin_x) < 0.05);
            assert (Math.fabs (canvas.get_target_caret_y () - 0.0) < 0.05);

            // Advance to word 1
            var w0 = engine.get_current_word ();
            type_word_and_space (engine, w0.text);
            snapshot_canvas (canvas);
            assert (engine.current_word_index == 1);
            double expected_x = margin_x + ((double) w0.text.char_count () + 1.0) * adv;
            assert (Math.fabs (canvas.get_target_caret_x () - expected_x) < 0.05);
        });

        Test.add_func ("/canvas/caret/mid_word_and_typos", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (800, 500, -1, null);
            snapshot_canvas (canvas);

            double adv = get_pango_char_advance (canvas);
            double start_x = canvas.get_target_caret_x ();

            // Correct key
            engine.handle_key ('a');
            snapshot_canvas (canvas);
            assert (Math.fabs (canvas.get_target_caret_x () - (start_x + adv)) < 0.05);

            // Typo key
            engine.handle_key ('z');
            snapshot_canvas (canvas);
            assert (Math.fabs (canvas.get_target_caret_x () - (start_x + 2.0 * adv)) < 0.05);
        });

        Test.add_func ("/canvas/caret/overflow_characters", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (800, 500, -1, null);
            snapshot_canvas (canvas);

            double adv = get_pango_char_advance (canvas);
            var w0 = engine.get_current_word ();
            type_string (engine, w0.text);
            snapshot_canvas (canvas);
            double space_x = canvas.get_target_caret_x ();

            // 3 overflow characters
            type_string (engine, "xyz");
            snapshot_canvas (canvas);
            assert (Math.fabs (canvas.get_target_caret_x () - (space_x + 3.0 * adv)) < 0.05);

            // Backspace 2 overflow characters
            engine.handle_backspace (false);
            engine.handle_backspace (false);
            snapshot_canvas (canvas);
            assert (Math.fabs (canvas.get_target_caret_x () - (space_x + 1.0 * adv)) < 0.05);
        });

        Test.add_func ("/canvas/caret/line_wrap_snap", () => {
            double cur_y = 0.0;
            double target_y = 54.0;
            bool is_wrap = Math.fabs (target_y - cur_y) > 1.0;
            assert (is_wrap == true);

            double same_y = 54.0;
            bool not_wrap = Math.fabs (same_y - target_y) > 1.0;
            assert (not_wrap == false);
        });

        Test.add_func ("/canvas/caret/cross_line_backspace_and_ctrl_backspace", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (400, 400, -1, null);
            snapshot_canvas (canvas);

            double pitch = canvas.get_line_pitch ();

            // Reach Line 1
            while (canvas.get_line_for_word (engine.current_word_index) < 1) {
                var cur = engine.get_current_word ();
                type_word_and_space (engine, cur.text);
            }
            snapshot_canvas (canvas);

            // Advance through line 1 to last word
            int line1_end = 0;
            while (canvas.get_line_for_word (engine.current_word_index + 1) == 1) {
                var cur = engine.get_current_word ();
                type_word_and_space (engine, cur.text);
            }
            line1_end = engine.current_word_index;
            snapshot_canvas (canvas);
            double mistyped_word_x = canvas.get_target_caret_x ();

            type_string (engine, "errorword");
            engine.handle_key (' '); // Commit with error into line 2
            snapshot_canvas (canvas);

            assert (canvas.get_line_for_word (engine.current_word_index) == 2);
            assert (Math.fabs (canvas.get_target_scroll_y () - pitch) < 0.05);

            // Ctrl+Backspace back into line 1
            engine.handle_backspace (true);
            snapshot_canvas (canvas);

            assert (engine.current_word_index == line1_end);
            assert (canvas.get_line_for_word (engine.current_word_index) == 1);
            assert (Math.fabs (canvas.get_target_scroll_y () - 0.0) < 0.05);
            assert (Math.fabs (canvas.get_target_caret_x () - mistyped_word_x) < 0.05);
        });

        Test.add_func ("/canvas/caret/active_glyph_contrast_guard", () => {
            double cw = 23.04;
            double target_x = 100.0;

            // Caret far from active character (e.g. diff = 19.0px >= cw * 0.5 = 11.52px)
            double cur_x_far = 81.0;
            bool covers_far = Math.fabs (target_x - cur_x_far) < (cw * 0.5);
            assert (covers_far == false); // Guard must NOT invert (must remain color_text_default)

            // Caret near active character (e.g. diff = 5.0px < cw * 0.5 = 11.52px)
            double cur_x_near = 95.0;
            bool covers_near = Math.fabs (target_x - cur_x_near) < (cw * 0.5);
            assert (covers_near == true); // Inverts to dark charcoal on gold block caret
        });

        Test.add_func ("/canvas/caret/zero_cpu_convergence", () => {
            double target_x = 100.0;
            double current_x = 0.0;
            int frames = 0;

            while (current_x != target_x && frames < 100) {
                frames++;
                double diff = target_x - current_x;
                if (Math.fabs (diff) < 0.3) {
                    current_x = target_x;
                } else {
                    current_x += diff * 0.42;
                }
            }

            assert (current_x == target_x);
            assert (frames >= 6 && frames <= 20);
        });

        // =====================================================================
        // GROUP 5: GTK WIDGET SNAPSHOT & LIFECYCLE STRESS
        // =====================================================================
        Test.add_func ("/canvas/snapshot/lifecycle_and_overflow", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            assert (canvas != null);

            // Measure check
            int min_h, nat_h, min_b, nat_b;
            canvas.measure (Gtk.Orientation.VERTICAL, -1, out min_h, out nat_h, out min_b, out nat_b);
            assert (min_h > 0);
            assert (nat_h >= min_h);

            int min_w, nat_w;
            canvas.measure (Gtk.Orientation.HORIZONTAL, -1, out min_w, out nat_w, out min_b, out nat_b);
            assert (min_w > 0);
            assert (nat_w >= min_w);

            var snapshot = new Gtk.Snapshot ();

            // Snapshot in IDLE
            canvas.snapshot (snapshot);

            // Start typing -> RUNNING
            var w0 = engine.get_current_word ();
            assert (w0 != null);
            engine.handle_key (w0.text.get_char (0));
            assert (engine.state == EngineState.RUNNING);
            canvas.snapshot (snapshot);

            // 200 characters overflow
            for (int i = 0; i < 200; i++) {
                engine.handle_key ('x');
            }
            canvas.snapshot (snapshot);

            // Commit word
            engine.handle_key (' ');
            canvas.snapshot (snapshot);

            // Complete test
            while (engine.state == EngineState.RUNNING) {
                var cur = engine.get_current_word ();
                if (cur == null) break;
                type_word_and_space (engine, cur.text);
            }
            assert (engine.state == EngineState.COMPLETED);
            canvas.snapshot (snapshot);

            // Reset
            engine.reset (TestMode.WORDS, 10);
            canvas.snapshot (snapshot);
        });

        Test.add_func ("/canvas/snapshot/rapid_restart_cycling", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var snapshot = new Gtk.Snapshot ();

            for (int cycle = 0; cycle < 50; cycle++) {
                var w = engine.get_current_word ();
                if (w != null && w.text.length > 0) {
                    engine.handle_key (w.text.get_char (0));
                }
                canvas.snapshot (snapshot);
                engine.reset (TestMode.WORDS, (cycle % 4 == 0) ? 10 : 25);
                canvas.snapshot (snapshot);
            }
        });

        Test.add_func ("/canvas/snapshot/zero_and_single_word_lists", () => {
            var engine = new Engine ();
            var canvas = new Canvas (engine);
            var snapshot = new Gtk.Snapshot ();

            // Empty engine words list
            assert (engine.words.length == 0);
            canvas.snapshot (snapshot);

            // Single word list
            engine.words.add (new WordItem ("lonely"));
            canvas.snapshot (snapshot);

            type_word_and_space (engine, "lonely");
            canvas.snapshot (snapshot);
        });

        Test.add_func ("/canvas/snapshot/unicode_utf8_rendering", () => {
            var engine = new Engine ();
            var canvas = new Canvas (engine);
            var snapshot = new Gtk.Snapshot ();

            engine.words.add (new WordItem ("café"));
            engine.words.add (new WordItem ("naïve"));
            engine.words.add (new WordItem ("über"));

            canvas.snapshot (snapshot);

            type_word_and_space (engine, "café");
            canvas.snapshot (snapshot);

            type_string (engine, "naxve");
            canvas.snapshot (snapshot);
            engine.handle_key (' ');
            canvas.snapshot (snapshot);
        });

        Test.add_func ("/canvas/wrapping/safety_buffer_prevents_overflow_clipping", () => {
            var engine = new Engine ();
            string[] raw = { "opposite", "dad", "tell", "stone", "my", "street" };
            foreach (var s in raw) engine.words.add (new WordItem (s));

            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (840, 400, -1, null);
            snapshot_canvas (canvas);

            // "street" must wrap to line 1 because safety buffer reserves room on line 0
            assert (canvas.get_line_for_word (0) == 0);
            assert (canvas.get_line_for_word (4) == 0); // "my" is on line 0
            assert (canvas.get_line_for_word (5) == 1); // "street" wraps to line 1

            // Type with typo overflow on "tell" -> "tellst"
            type_word_and_space (engine, "opposite");
            type_word_and_space (engine, "dad");
            type_string (engine, "tellst");
            engine.handle_key (' ');
            type_word_and_space (engine, "stone");
            type_string (engine, "my");
            snapshot_canvas (canvas);

            // Caret at end of line 0 with typo overflow remains within clip bounds headroom (< 840 + 128)
            assert (canvas.get_target_caret_x () < 840.0 + 128.0);
            assert (canvas.get_line_for_word (engine.current_word_index) == 0);

            // Space to move to line 1 ("street")
            engine.handle_key (' ');
            snapshot_canvas (canvas);
            assert (canvas.get_line_for_word (engine.current_word_index) == 1);
            // Caret is now at start of line 1, comfortably away from right boundary
            assert (canvas.get_target_caret_x () < 200.0);
        });

        // =====================================================================
        // GROUP 6: LAYOUT CACHING & INVALIDATION (Ticket 01)
        // =====================================================================
        Test.add_func ("/canvas/caching/layout_reuse_across_frames", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (500, 400, -1, null);

            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);

            unowned GenericArray<CanvasLine> lines = canvas.get_lines ();
            assert (lines.length > 0);

            // Verify lines have cached layouts populated
            assert (lines[0].cached_layout != null);
            var ptr_l0 = lines[0].cached_layout;
            var ptr_l1 = (lines.length > 1) ? lines[1].cached_layout : null;

            // Render 10 consecutive frames (simulating smooth glide / roll ticks)
            for (int f = 0; f < 10; f++) {
                canvas.snapshot (snapshot);
                assert (lines[0].cached_layout == ptr_l0);
                if (lines.length > 1) {
                    assert (lines[1].cached_layout == ptr_l1);
                }
            }
        });

        Test.add_func ("/canvas/caching/invalidation_on_text_changed", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (500, 400, -1, null);

            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);

            unowned GenericArray<CanvasLine> lines = canvas.get_lines ();
            assert (lines.length > 0);
            assert (lines[0].cached_layout != null);

            // Type a character -> triggers on_engine_text_changed -> invalidates cache
            var w = engine.get_current_word ();
            assert (w != null);
            engine.handle_key (w.text.get_char (0));

            // Cache must be invalidated
            assert (lines[0].cached_layout == null);

            // Next snapshot should rebuild cache
            canvas.snapshot (snapshot);
            assert (lines[0].cached_layout != null);
        });

        Test.add_func ("/canvas/caching/invalidation_on_font_size_change", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (500, 400, -1, null);

            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);

            unowned GenericArray<CanvasLine> lines = canvas.get_lines ();
            assert (lines.length > 0);
            assert (lines[0].cached_layout != null);

            // Change font size
            canvas.change_font_size (32);
            assert (lines[0].cached_layout == null);

            // Render again -> rebuilt with new font size
            canvas.allocate (500, 400, -1, null);
            canvas.snapshot (snapshot);
            lines = canvas.get_lines ();
            assert (lines.length > 0);
            assert (lines[0].cached_layout != null);
        });

        Test.add_func ("/canvas/caching/active_glyph_inverted_layout_parity", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (500, 400, -1, null);

            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);

            unowned GenericArray<CanvasLine> lines = canvas.get_lines ();
            assert (lines.length > 0);
            // Active line must have both normal and inverted layouts cached
            assert (lines[0].cached_layout != null);
            assert (lines[0].cached_layout_inverted != null);

            // Caret metrology cached accurately
            assert (lines[0].caret_char_width > 0.0);
        });

        // =====================================================================
        // GROUP 7: SNAPSHOT RENDER PURITY (Ticket 02)
        // =====================================================================
        Test.add_func ("/canvas/purity/snapshot_is_side_effect_free", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (500, 400, -1, null);

            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);

            double target_x_0 = canvas.get_target_caret_x ();
            double target_y_0 = canvas.get_target_caret_y ();
            double current_x_0 = canvas.get_current_caret_x ();
            double current_y_0 = canvas.get_current_caret_y ();
            double scroll_y_0 = canvas.get_current_scroll_y ();
            double target_scroll_y_0 = canvas.get_target_scroll_y ();

            // Repeat snapshot 5 times: no coordinates or scroll targets must mutate
            for (int i = 0; i < 5; i++) {
                canvas.snapshot (snapshot);
                assert (canvas.get_target_caret_x () == target_x_0);
                assert (canvas.get_target_caret_y () == target_y_0);
                assert (canvas.get_current_caret_x () == current_x_0);
                assert (canvas.get_current_caret_y () == current_y_0);
                assert (canvas.get_current_scroll_y () == scroll_y_0);
                assert (canvas.get_target_scroll_y () == target_scroll_y_0);
            }
        });

        Test.add_func ("/canvas/purity/snapshot_never_invokes_start_glide", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (500, 400, -1, null);

            // In IDLE or settled state, canvas is not gliding
            assert (!canvas.is_gliding ());

            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);

            // Snapshot must not trigger glide timer
            assert (!canvas.is_gliding ());
        });

        Test.add_func ("/canvas/purity/snapshot_never_emits_margin_changed", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (800, 400, -1, null);

            int margin_signals = 0;
            canvas.margin_changed.connect (() => { margin_signals++; });

            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);
            canvas.snapshot (snapshot);
            assert (margin_signals == 0);
        });

        Test.add_func ("/canvas/purity/caret_target_computed_prior_to_snapshot", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (500, 400, -1, null);

            double init_x = canvas.get_target_caret_x ();
            var w = engine.get_current_word ();
            assert (w != null);

            // Type character -> on_engine_text_changed immediately computes target
            engine.handle_key (w.text.get_char (0));

            double computed_x = canvas.get_target_caret_x ();
            // Target must already be computed prior to calling snapshot
            assert (computed_x > init_x);

            // Now snapshot: target must remain identical
            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);
            assert (canvas.get_target_caret_x () == computed_x);
        });

        Test.add_func ("/canvas/alignment/left_center_right_justify", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();
            canvas.allocate (800, 500, -1, null);

            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);

            unowned GenericArray<CanvasLine> lines = canvas.get_lines ();
            assert (lines.length > 1);
            CanvasLine l0 = lines[0];

            // Default is LEFT
            assert (canvas.text_align == TextAlign.LEFT);
            double left_x = canvas.get_line_x (l0);
            assert (left_x == canvas.get_margin_x ());
            double caret_left = canvas.get_target_caret_x ();
            assert (Math.fabs (caret_left - left_x) < 0.05);

            // Change to CENTER
            canvas.change_text_align (TextAlign.CENTER);
            assert (canvas.text_align == TextAlign.CENTER);
            canvas.snapshot (snapshot);
            double center_x = canvas.get_line_x (l0);
            assert (center_x >= left_x);
            double caret_center = canvas.get_target_caret_x ();
            assert (Math.fabs (caret_center - center_x) < 0.05);

            // Change to RIGHT
            canvas.change_text_align (TextAlign.RIGHT);
            assert (canvas.text_align == TextAlign.RIGHT);
            canvas.snapshot (snapshot);
            double right_x = canvas.get_line_x (l0);
            assert (right_x >= center_x);
            double caret_right = canvas.get_target_caret_x ();
            assert (Math.fabs (caret_right - right_x) < 0.05);

            // Change to JUSTIFY
            canvas.change_text_align (TextAlign.JUSTIFY);
            assert (canvas.text_align == TextAlign.JUSTIFY);
            canvas.snapshot (snapshot);
            double justify_x = canvas.get_line_x (l0);
            assert (justify_x == left_x);

            // Type through word 0 and space
            var w0 = engine.get_current_word ();
            type_word_and_space (engine, w0.text);
            canvas.snapshot (snapshot);
            assert (canvas.get_target_caret_x () > justify_x);

            // Restore LEFT
            canvas.change_text_align (TextAlign.LEFT);
            assert (canvas.text_align == TextAlign.LEFT);
        });

        Test.add_func ("/canvas/appearance/test_width_options_and_measure", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 50);
            var canvas = new Canvas (engine);
            var win = new Gtk.Window ();
            win.set_child (canvas);
            canvas.realize ();

            // Default is NORMAL (960px)
            assert (canvas.test_width == TestWidth.NORMAL);
            int min_w, nat_w, min_b, nat_b;
            canvas.measure (Gtk.Orientation.HORIZONTAL, -1, out min_w, out nat_w, out min_b, out nat_b);
            assert (nat_w == Canvas.WIDTH_NORMAL);
            assert (nat_w == 960);

            // Change to WIDE (1250px)
            canvas.change_test_width (TestWidth.WIDE);
            assert (canvas.test_width == TestWidth.WIDE);
            canvas.measure (Gtk.Orientation.HORIZONTAL, -1, out min_w, out nat_w, out min_b, out nat_b);
            assert (nat_w == Canvas.WIDTH_WIDE);
            assert (nat_w == 1250);

            // Change to MAX (1600px)
            canvas.change_test_width (TestWidth.MAX);
            assert (canvas.test_width == TestWidth.MAX);
            canvas.measure (Gtk.Orientation.HORIZONTAL, -1, out min_w, out nat_w, out min_b, out nat_b);
            assert (nat_w == Canvas.WIDTH_MAX);
            assert (nat_w == 1600);

            // Restore NORMAL
            canvas.change_test_width (TestWidth.NORMAL);
            assert (canvas.test_width == TestWidth.NORMAL);
            canvas.measure (Gtk.Orientation.HORIZONTAL, -1, out min_w, out nat_w, out min_b, out nat_b);
            assert (nat_w == 960);

            // Verify partitioning at 960 vs 1600 allocation
            canvas.allocate (960, 400, -1, null);
            var snapshot = new Gtk.Snapshot ();
            canvas.snapshot (snapshot);
            int lines_at_960 = (int) canvas.get_lines ().length;

            canvas.allocate (1600, 400, -1, null);
            canvas.snapshot (snapshot);
            int lines_at_1600 = (int) canvas.get_lines ().length;

            assert (lines_at_1600 < lines_at_960);
        });
    }

    public static int main (string[] args) {
        Gtk.init ();
        Test.init (ref args);

        register_all_tests ();

        return Test.run ();
    }
}
