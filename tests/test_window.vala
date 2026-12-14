/*
 * Pace Automated Window Integration & Adversarial Test Suite
 * Validates Focus Trap Immunity, Keyboard Shortcuts, and Results Calculation
 */

using Pace;

namespace Pace.WindowTests {

    class TestFixture {
        private static Adw.Application? shared_app = null;
        public Pace.Window window;
        public Pace.Engine engine;
        public Pace.Canvas canvas;
        public Gtk.Stack stack;
        public Gtk.Box mode_capsule;
        public Gtk.Label hud_progress;

        public Gtk.Button btn_words;
        public Gtk.Button btn_time;
        public Gtk.Stack limits_stack;
        public Gtk.Button[] word_buttons;
        public Gtk.Button[] time_buttons;

        public Gtk.Label result_wpm;
        public Gtk.Label result_acc;
        public Gtk.Label result_type;
        public Gtk.Label result_raw;
        public Gtk.Label result_chars;
        public Gtk.Label result_time;
        public Gtk.Button restart_btn;

        public Gtk.EventControllerKey key_controller;

        public TestFixture (ConfigStore? config = null, StatsStore? stats = null) {
            if (config != null) {
                ConfigStore.set_default_instance (config);
            } else {
                FileUtils.unlink ("/tmp/pace_test_isolated.ini");
                ConfigStore.set_default_instance (new ConfigStore ("/tmp/pace_test_isolated.ini"));
            }

            if (stats != null) {
                StatsStore.set_default_instance (stats);
            } else {
                FileUtils.unlink ("/tmp/pace_test_isolated.db");
                StatsStore.set_default_instance (new StatsStore ("/tmp/pace_test_isolated.db"));
            }

            if (shared_app == null) {
                shared_app = new Adw.Application ("com.github.fahadshahbaz.pace.test", ApplicationFlags.NON_UNIQUE);
                try {
                    shared_app.register (null);
                } catch (Error e) {
                    error ("Failed to register test application: %s", e.message);
                }
            }

            window = new Pace.Window (shared_app);
            extract_widgets ();
        }

        public void complete_session () {
            for (int i = 0; i < 10; i++) {
                string w = engine.words[engine.current_word_index].text;
                type_word_and_space (w);
            }
            assert (engine.state == EngineState.COMPLETED);
            assert (stack.visible_child_name == "results");
        }


        private void extract_widgets () {
            var overlay = window.get_content () as Gtk.Overlay;
            var root = (overlay != null) ? (overlay.get_child () as Gtk.Box) : (window.get_content () as Gtk.Box);
            assert (root != null);

            var header = root.get_first_child () as Adw.HeaderBar;
            assert (header != null);

            var capsule = header.get_next_sibling () as Gtk.Box;
            assert (capsule != null && capsule.has_css_class ("mode-capsule"));
            mode_capsule = capsule;

            stack = capsule.get_next_sibling () as Gtk.Stack;
            assert (stack != null);

            var cat_box = capsule.get_first_child () as Gtk.Box;
            assert (cat_box != null);

            btn_words = cat_box.get_first_child () as Gtk.Button;
            assert (btn_words != null);

            btn_time = btn_words.get_next_sibling () as Gtk.Button;
            assert (btn_time != null);

            var sep = cat_box.get_next_sibling () as Gtk.Separator;
            assert (sep != null);

            limits_stack = sep.get_next_sibling () as Gtk.Stack;
            assert (limits_stack != null);

            var words_box = limits_stack.get_child_by_name ("words") as Gtk.Box;
            assert (words_box != null);
            word_buttons = new Gtk.Button[4];
            var wb = words_box.get_first_child () as Gtk.Button;
            for (int i = 0; i < 4; i++) {
                assert (wb != null);
                word_buttons[i] = wb;
                wb = wb.get_next_sibling () as Gtk.Button;
            }

            var time_box = limits_stack.get_child_by_name ("time") as Gtk.Box;
            assert (time_box != null);
            time_buttons = new Gtk.Button[4];
            var tb = time_box.get_first_child () as Gtk.Button;
            for (int i = 0; i < 4; i++) {
                assert (tb != null);
                time_buttons[i] = tb;
                tb = tb.get_next_sibling () as Gtk.Button;
            }

            // Typing page
            var typing_page = stack.get_child_by_name ("typing") as Gtk.Box;
            assert (typing_page != null);

            var hud_box = typing_page.get_first_child () as Gtk.Box;
            assert (hud_box != null);
            hud_progress = hud_box.get_first_child () as Gtk.Label;
            assert (hud_progress != null);

            canvas = hud_box.get_next_sibling () as Pace.Canvas;
            assert (canvas != null);
            engine = canvas.engine;
            assert (engine != null);

            // Results page
            var results_page = stack.get_child_by_name ("results") as ResultsView;
            assert (results_page != null);

            result_wpm = results_page.result_wpm_value;
            assert (result_wpm != null);

            result_acc = results_page.result_acc_value;
            assert (result_acc != null);

            result_type = results_page.result_type_value;
            assert (result_type != null);

            result_raw = results_page.result_raw_value;
            assert (result_raw != null);

            result_chars = results_page.result_chars_value;
            assert (result_chars != null);

            result_time = results_page.result_time_value;
            assert (result_time != null);

            restart_btn = results_page.restart_btn;
            assert (restart_btn != null);

            // Find key controller
            var controllers = ((Gtk.Widget) window).observe_controllers ();
            for (uint i = 0; i < controllers.get_n_items (); i++) {
                var c = controllers.get_item (i) as Gtk.EventControllerKey;
                if (c != null) {
                    key_controller = c;
                    break;
                }
            }
            assert (key_controller != null);
        }

        public bool send_key (uint keyval, Gdk.ModifierType state = 0) {
            bool handled = false;
            Signal.emit_by_name (key_controller, "key-pressed", keyval, (uint) 0, state, out handled);
            return handled;
        }

        public bool type_char (unichar c) {
            uint keyval = Gdk.unicode_to_keyval (c);
            return send_key (keyval, 0);
        }

        public void type_string (string s) {
            for (int i = 0; i < s.char_count (); i++) {
                type_char (s.get_char (s.index_of_nth_char (i)));
            }
        }

        public void type_word_and_space (string s) {
            type_string (s);
            if (engine.state != EngineState.COMPLETED) {
                send_key (Gdk.Key.space, 0);
            }
        }

        public void parse_breakdown (out int cor, out int inc, out int ext, out int mis) {
            string raw = result_chars.get_text ();
            string[] parts = raw.split ("/");
            assert (parts.length == 4);
            cor = int.parse (parts[0]);
            inc = int.parse (parts[1]);
            ext = int.parse (parts[2]);
            mis = int.parse (parts[3]);
        }
    }

    // Exercise GTK's symbolic-icon loader, not a generic SVG renderer: it can
    // change inherited fill/stroke attributes while recoloring the artwork.
    Gdk.Texture render_symbolic_icon (string name) {
        var theme = Gtk.IconTheme.get_for_display (Gdk.Display.get_default ());
        var icon = theme.lookup_icon (name, null, 24, 1, Gtk.TextDirection.LTR,
                                     Gtk.IconLookupFlags.FORCE_SYMBOLIC);
        var snapshot = new Gtk.Snapshot ();
        var white = Theme.parse_color ("#ffffff");
        icon.snapshot_symbolic (snapshot, 24, 24, new Gdk.RGBA[] { white, white, white, white });
        var node = snapshot.free_to_node ();
        var renderer = new Gsk.CairoRenderer ();
        try {
            renderer.realize (null);
        } catch (Error e) {
            error ("Cannot render icon: %s", e.message);
        }
        var viewport = Graphene.Rect ().init (0, 0, 24, 24);
        var texture = renderer.render_texture (node, viewport);
        renderer.unrealize ();
        return texture;
    }

    uint8 alpha_at (Gdk.Texture texture, int x, int y) {
        int stride = texture.get_width () * 4;
        var pixels = new uint8[stride * texture.get_height ()];
        texture.download (pixels, stride);
        return pixels[y * stride + x * 4 + 3];
    }

    void type_chars_engine (Engine engine, string s) {
        for (int i = 0; i < s.char_count (); i++) {
            engine.handle_key (s.get_char (s.index_of_nth_char (i)));
        }
    }

    void register_all_tests () {
        Test.add_func ("/window/visual/symbolic_icon_outlines", () => {
            var f = new TestFixture ();
            var arrow = render_symbolic_icon ("pace-arrow-right-symbolic");
            // A right arrow has a shaft, not just a filled triangle.
            assert (alpha_at (arrow, 6, 12) > 128);
            var repeat = render_symbolic_icon ("pace-rotate-cw-symbolic");
            assert (alpha_at (repeat, 12, 12) < 32);
            assert (alpha_at (repeat, 3, 12) > 128);
            var practice = render_symbolic_icon ("pace-alert-circle-symbolic");
            assert (alpha_at (practice, 8, 12) < 32);
            assert (alpha_at (practice, 12, 9) > 128);
            var type_icon = render_symbolic_icon ("pace-type-symbolic");
            assert (alpha_at (type_icon, 12, 12) > 128);
            assert (alpha_at (type_icon, 7, 12) < 32);
            var clock = render_symbolic_icon ("pace-clock-symbolic");
            assert (alpha_at (clock, 8, 12) < 32);
            assert (alpha_at (clock, 12, 9) > 128);
            var search = render_symbolic_icon ("pace-search-symbolic");
            assert (alpha_at (search, 11, 11) < 32);
            assert (alpha_at (search, 11, 3) > 128);
            assert (alpha_at (search, 19, 19) > 128);
            f.window.destroy ();
        });

        Test.add_func ("/window/visual/compact_titlebar", () => {
            var f = new TestFixture ();
            var overlay = f.window.get_content () as Gtk.Overlay;
            var header = overlay.get_child ().get_first_child () as Adw.HeaderBar;
            int minimum, natural;
            header.measure (Gtk.Orientation.VERTICAL, 1000, out minimum, out natural, null, null);
            Test.message ("Titlebar natural height: %d", natural);
            assert (natural <= 48);
            f.window.destroy ();
        });

        Test.add_func ("/window/visual/mode_selector_has_icons", () => {
            var f = new TestFixture ();
            var words_content = f.btn_words.get_child () as Gtk.Box;
            assert (words_content != null);
            var words_icon = words_content.get_first_child () as Gtk.Image;
            assert (words_icon != null && words_icon.icon_name == "pace-type-symbolic");
            assert (words_icon.pixel_size == 14);
            var time_content = f.btn_time.get_child () as Gtk.Box;
            assert (time_content != null);
            var time_icon = time_content.get_first_child () as Gtk.Image;
            assert (time_icon != null && time_icon.icon_name == "pace-clock-symbolic");
            assert (time_icon.pixel_size == 14);
            var capsule = words_content.get_parent ().get_parent ().get_parent ();
            int minimum, natural;
            capsule.measure (Gtk.Orientation.VERTICAL, -1, out minimum, out natural, null, null);
            // GTK measurement includes intentional content margins;
            // ~28px button height plus the 4px/4px capsule padding and 1px border.
            assert (natural - capsule.margin_top - capsule.margin_bottom <= 38);
            assert (capsule.halign == Gtk.Align.CENTER);
            assert (words_content.spacing == 4);
            var words_label = words_content.get_last_child () as Gtk.Label;
            assert (words_label != null && words_label.label == "words");
            var time_label = time_content.get_last_child () as Gtk.Label;
            assert (time_label != null && time_label.label == "time");
            f.window.destroy ();
        });

        Test.add_func ("/window/visual/limit_labels_fit", () => {
            for (int mode = 0; mode < 2; mode++) {
                var cfg = new ConfigStore ("/tmp/pace_test_isolated.ini");
                cfg.mode = (mode == 0) ? TestMode.WORDS : TestMode.TIME;
                var f = new TestFixture (cfg);
                f.window.present ();
                var buttons = mode == 0 ? f.word_buttons : f.time_buttons;
                foreach (var selected in buttons) {
                    selected.clicked ();
                    // Wait for style changes and a real GTK layout/frame.
                    int64 until = get_monotonic_time () + 200000;
                    while (get_monotonic_time () < until) {
                        while (MainContext.default ().iteration (false)) {}
                        Thread.usleep (1000);
                    }
                    foreach (var button in buttons) {
                        var label = button.get_child () as Gtk.Label;
                        Pango.Rectangle ink, logical;
                        label.get_layout ().get_pixel_extents (out ink, out logical);
                        int x, y;
                        label.get_layout_offsets (out x, out y);
                        Test.message ("%s: allocation %dx%d, ink %d,%d %dx%d offset %d,%d",
                            label.label, label.get_width (), label.get_height (),
                            ink.x, ink.y, ink.width, ink.height, x, y);
                        // Keep glyphs clear of clipping boundaries, including
                        // the heavier selected digits and three-digit limits.
                        assert (x + ink.x >= 2);
                        assert (y + ink.y >= 0);
                        assert (x + ink.x + ink.width <= label.get_width () - 2);
                        assert (y + ink.y + ink.height <= label.get_height ());
                    }
                }
                f.window.destroy ();
            }
        });

        // --- 1. Focus Trap Immunity ---
        Test.add_func ("/window/focus/button_focus_properties", () => {
            var f = new TestFixture ();
            assert (!f.btn_words.can_focus);
            assert (!f.btn_words.focus_on_click);
            assert (!f.btn_time.can_focus);
            assert (!f.btn_time.focus_on_click);

            for (int i = 0; i < 4; i++) {
                assert (!f.word_buttons[i].can_focus);
                assert (!f.word_buttons[i].focus_on_click);
                assert (!f.time_buttons[i].can_focus);
                assert (!f.time_buttons[i].focus_on_click);
            }

            assert (!f.restart_btn.can_focus);
            assert (!f.restart_btn.focus_on_click);
        });

        Test.add_func ("/window/focus/window_focus_remains_null_after_clicks", () => {
            var f = new TestFixture ();
            assert (f.window.get_focus () == null);

            f.btn_time.clicked ();
            assert (f.window.get_focus () == null);

            f.time_buttons[1].clicked ();
            assert (f.window.get_focus () == null);

            f.btn_words.clicked ();
            assert (f.window.get_focus () == null);

            f.word_buttons[0].clicked ();
            assert (f.window.get_focus () == null);
        });

        Test.add_func ("/window/focus/spacebar_never_triggers_clicked_button", () => {
            var f = new TestFixture ();

            int words_clicked = 0;
            int time_clicked = 0;
            int word_btn_clicked = 0;
            int time_btn_clicked = 0;

            f.btn_words.clicked.connect (() => { words_clicked++; });
            f.btn_time.clicked.connect (() => { time_clicked++; });
            f.word_buttons[2].clicked.connect (() => { word_btn_clicked++; });
            f.time_buttons[3].clicked.connect (() => { time_btn_clicked++; });

            // Simulate user clicking time mode
            f.btn_time.clicked ();
            assert (time_clicked == 1);

            // Send spacebar in IDLE
            bool handled = f.send_key (Gdk.Key.space, 0);
            assert (handled);
            assert (time_clicked == 1); // Not incremented!
            assert (words_clicked == 0);

            // Simulate clicking time limit 120
            f.time_buttons[3].clicked ();
            assert (time_btn_clicked == 1);

            // Send spacebar
            handled = f.send_key (Gdk.Key.space, 0);
            assert (handled);
            assert (time_btn_clicked == 1); // Not incremented!

            // Switch to words mode and click limit 50
            f.btn_words.clicked ();
            f.word_buttons[2].clicked ();
            assert (words_clicked == 1);
            assert (word_btn_clicked == 1);

            // Type some letters and press space
            f.type_string ("te");
            handled = f.send_key (Gdk.Key.space, 0);
            assert (handled);
            assert (words_clicked == 1); // NEVER activated by spacebar!
            assert (word_btn_clicked == 1);
        });

        Test.add_func ("/window/focus/spacebar_routes_to_engine_word_commit", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words
            assert (f.engine.mode_limit == 10);
            assert (f.engine.state == EngineState.IDLE);

            string target = f.engine.words[0].text;
            f.type_string (target);
            assert (f.engine.state == EngineState.RUNNING);
            assert (f.engine.current_word_index == 0);

            // Typing space commits word in engine
            bool handled = f.send_key (Gdk.Key.space, 0);
            assert (handled);
            assert (f.engine.current_word_index == 1);
            assert (f.engine.words[0].completed);
            assert (f.engine.words[0].typed == target);
        });

        // --- 2. Keyboard Shortcuts ---
        Test.add_func ("/window/shortcuts/escape_restarts_in_all_states", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            // 1. IDLE state
            assert (f.engine.state == EngineState.IDLE);
            bool handled = f.send_key (Gdk.Key.Escape, 0);
            assert (handled);
            assert (f.engine.state == EngineState.IDLE);
            assert (f.stack.visible_child_name == "typing");

            // 2. RUNNING state
            f.type_char ('a');
            assert (f.engine.state == EngineState.RUNNING);
            assert (f.engine.total_keystrokes == 1);

            handled = f.send_key (Gdk.Key.Escape, 0);
            assert (handled);
            assert (f.engine.state == EngineState.IDLE);
            assert (f.engine.total_keystrokes == 0);
            assert (f.stack.visible_child_name == "typing");

            // 3. COMPLETED state
            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[f.engine.current_word_index].text;
                f.type_word_and_space (w);
            }
            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.stack.visible_child_name == "results");

            handled = f.send_key (Gdk.Key.Escape, 0);
            assert (handled);
            assert (f.engine.state == EngineState.IDLE);
            assert (f.stack.visible_child_name == "typing");
        });

        Test.add_func ("/window/command_palette/tab_preserves_session", () => {
            var f = new TestFixture ();
            var palette = f.window.get_command_palette ();
            f.word_buttons[0].clicked ();
            assert (f.send_key (Gdk.Key.Tab));
            assert (palette.is_open);
            assert (f.engine.state == EngineState.IDLE);
            assert (f.send_key (Gdk.Key.Tab));
            assert (!palette.is_open);
            f.type_char ('b');
            assert (f.send_key (Gdk.Key.Tab));
            assert (palette.is_open);
            assert (f.engine.state == EngineState.RUNNING);
            assert (f.engine.get_current_word ().typed == "b");
            assert (!f.send_key (Gdk.Key.x)); // Entry, not engine, receives text.
            assert (f.engine.get_current_word ().typed == "b");
            assert (f.send_key (Gdk.Key.Escape));
            assert (!palette.is_open);
            assert (f.engine.state == EngineState.RUNNING);
            f.send_key (Gdk.Key.Escape);
            f.complete_session ();
            assert (f.send_key (Gdk.Key.Tab));
            assert (palette.is_open);
            assert (f.stack.visible_child_name == "results");
            assert (f.engine.state == EngineState.COMPLETED);
        });

        Test.add_func ("/window/shortcuts/escape_restart", () => {
            var f = new TestFixture ();
            f.type_char ('c');
            assert (f.engine.state == EngineState.RUNNING);

            bool handled = f.send_key (Gdk.Key.Escape, 0);
            assert (handled);
            assert (f.engine.state == EngineState.IDLE);
            assert (f.stack.visible_child_name == "typing");
        });

        Test.add_func ("/window/shortcuts/shift_tab_switch_theme", () => {
            var f = new TestFixture ();
            var tm = ThemeManager.get_default ();
            string initial_theme_id = tm.current_theme.id;

            bool handled = f.send_key (Gdk.Key.ISO_Left_Tab, Gdk.ModifierType.SHIFT_MASK);
            assert (handled);
            assert (tm.current_theme.id != initial_theme_id);

            // Also test Tab with SHIFT_MASK
            string second_theme_id = tm.current_theme.id;
            handled = f.send_key (Gdk.Key.Tab, Gdk.ModifierType.SHIFT_MASK);
            assert (handled);
            assert (tm.current_theme.id != second_theme_id);
            assert (tm.current_theme.id != initial_theme_id);

            // Verify config store persistence of theme
            var cfg = ConfigStore.get_default ();
            assert (cfg.theme_id == tm.current_theme.id);
        });

        Test.add_func ("/window/results/dribbble_bento_and_chart_display", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked ();
            f.complete_session ();

            var results_page = f.stack.get_child_by_name ("results") as ResultsView;
            assert (results_page != null);
            assert (results_page.result_chart != null);
            assert (results_page.result_wpm_value != null);
            assert (results_page.result_acc_value != null);
            assert (results_page.result_type_value != null);
            assert (results_page.result_raw_value != null);
            assert (results_page.result_chars_value != null);
            assert (results_page.result_time_value != null);
            assert (results_page.result_consistency_value != null);
            assert (results_page.restart_btn != null);
            assert (results_page.repeat_btn != null);
            assert (results_page.practice_btn != null);
            assert (results_page.stats_btn != null);
        });

        Test.add_func ("/window/shortcuts/results_page_enter_and_space_and_button", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked ();

            // Return key
            f.complete_session ();
            bool handled = f.send_key (Gdk.Key.Return, 0);
            assert (handled);
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.IDLE);

            // KP_Enter key
            f.complete_session ();
            handled = f.send_key (Gdk.Key.KP_Enter, 0);
            assert (handled);
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.IDLE);

            // Space key on results does not restart test
            f.complete_session ();
            handled = f.send_key (Gdk.Key.space, 0);
            assert (f.stack.visible_child_name == "results");

            // Escape key on results goes to next test
            handled = f.send_key (Gdk.Key.Escape, 0);
            assert (handled);
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.IDLE);

            // Flat restart button clicked
            f.complete_session ();
            f.restart_btn.clicked ();
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.IDLE);
        });

        Test.add_func ("/window/shortcuts/system_modifiers_pass_through", () => {
            var f = new TestFixture ();
            f.type_char ('x');
            assert (f.engine.state == EngineState.RUNNING);

            // Alt+Tab must NOT restart test (passed to compositor)
            bool handled = f.send_key (Gdk.Key.Tab, Gdk.ModifierType.ALT_MASK);
            assert (!handled);
            assert (f.engine.state == EngineState.RUNNING);

            // Super must pass through
            handled = f.send_key (Gdk.Key.Super_L, Gdk.ModifierType.SUPER_MASK);
            assert (!handled);
            assert (f.engine.state == EngineState.RUNNING);

            // Ctrl+Q passes through
            handled = f.send_key (Gdk.Key.q, Gdk.ModifierType.CONTROL_MASK);
            assert (!handled);
            assert (f.engine.state == EngineState.RUNNING);
        });

        // --- 3. Results View Verification ---
        Test.add_func ("/window/results/perfect_run_all_metrics", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            int target_chars = 0;
            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[i].text;
                target_chars += (int) w.char_count ();
                f.type_word_and_space (w);
            }

            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.stack.visible_child_name == "results");

            // Hero metrics
            int expected_wpm = (int) Math.round (f.engine.get_net_wpm ());
            assert (f.result_wpm.get_text () == "%d".printf (expected_wpm));
            assert (f.result_acc.get_text () == "100%");
            assert (f.result_type.get_text () == "words 10 / english");

            int expected_raw = (int) Math.round (f.engine.get_raw_wpm ());
            assert (f.result_raw.get_text () == "%d".printf (expected_raw));

            // Breakdown: cor / inc / ext / mis
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (cor == target_chars);
            assert (inc == 0);
            assert (ext == 0);
            assert (mis == 0);
        });

        Test.add_func ("/window/results/typos_breakdown", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            int total_target_chars = 0;
            int typo_count = 0;

            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[i].text;
                total_target_chars += (int) w.char_count ();

                if (i == 0 || i == 3) {
                    // Introduce 1 typo in word 0 and word 3
                    var builder = new StringBuilder ();
                    for (int c = 0; c < w.char_count (); c++) {
                        unichar ch = w.get_char (w.index_of_nth_char (c));
                        if (c == 0) {
                            builder.append_unichar (ch == 'z' ? 'a' : 'z');
                            typo_count++;
                        } else {
                            builder.append_unichar (ch);
                        }
                    }
                    f.type_word_and_space (builder.str);
                } else {
                    f.type_word_and_space (w);
                }
            }

            assert (f.engine.state == EngineState.COMPLETED);
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);

            assert (inc == typo_count);
            assert (cor == total_target_chars - typo_count);
            assert (ext == 0);
            assert (mis == 0);

            // Accuracy must be less than 100%
            int acc = int.parse (f.result_acc.get_text ().replace ("%", ""));
            assert (acc < 100 && acc > 80);
        });

        Test.add_func ("/window/results/overflow_breakdown", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            int total_target_chars = 0;
            int total_extra = 0;

            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[i].text;
                total_target_chars += (int) w.char_count ();

                if (i == 1 || i == 5) {
                    // Type word + 3 extra chars
                    f.type_word_and_space (w + "xyz");
                    total_extra += 3;
                } else {
                    f.type_word_and_space (w);
                }
            }

            assert (f.engine.state == EngineState.COMPLETED);
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);

            assert (cor == total_target_chars);
            assert (inc == 0);
            assert (ext == total_extra);
            assert (mis == 0);
        });

        Test.add_func ("/window/results/missed_breakdown_early_space", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            int total_correct = 0;
            int total_missed = 0;

            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[i].text;

                if (i == 2 && w.char_count () > 2) {
                    // Type only first 2 chars then space (early commit)
                    string partial = w.substring (0, (long) w.index_of_nth_char (2));
                    f.type_word_and_space (partial);
                    total_correct += 2;
                    total_missed += (int) (w.char_count () - 2);
                } else {
                    f.type_word_and_space (w);
                    total_correct += (int) w.char_count ();
                }
            }

            assert (f.engine.state == EngineState.COMPLETED);
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);

            assert (cor == total_correct);
            assert (inc == 0);
            assert (ext == 0);
            assert (mis == total_missed);
        });

        Test.add_func ("/window/results/combined_adversarial_oracle", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            int oracle_cor = 0;
            int oracle_inc = 0;
            int oracle_ext = 0;
            int oracle_mis = 0;

            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[i].text;
                long len = w.char_count ();

                if (i == 0) {
                    // Word 0: Perfect
                    f.type_word_and_space (w);
                    oracle_cor += (int) len;
                } else if (i == 1 && len >= 3) {
                    // Word 1: 1 typo, 1 extra
                    var builder = new StringBuilder ();
                    for (int c = 0; c < len; c++) {
                        unichar ch = w.get_char (w.index_of_nth_char (c));
                        builder.append_unichar (c == 0 ? (ch == 'x' ? 'y' : 'x') : ch);
                    }
                    builder.append ("q"); // 1 extra
                    f.type_word_and_space (builder.str);
                    oracle_inc += 1;
                    oracle_cor += (int) (len - 1);
                    oracle_ext += 1;
                } else if (i == 2 && len >= 4) {
                    // Word 2: early space, 2 chars missed
                    string sub = w.substring (0, (long) w.index_of_nth_char (len - 2));
                    f.type_word_and_space (sub);
                    oracle_cor += (int) (len - 2);
                    oracle_mis += 2;
                } else {
                    f.type_word_and_space (w);
                    oracle_cor += (int) len;
                }
            }

            assert (f.engine.state == EngineState.COMPLETED);
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);

            assert (cor == oracle_cor);
            assert (inc == oracle_inc);
            assert (ext == oracle_ext);
            assert (mis == oracle_mis);
        });

        Test.add_func ("/window/results/time_mode_expiry_and_metrics", () => {
            var f = new TestFixture ();
            f.time_buttons[0].clicked (); // 15 seconds
            assert (f.engine.mode == TestMode.TIME);
            assert (f.engine.mode_limit == 15);

            // Type 2 words
            string w0 = f.engine.words[0].text;
            f.type_word_and_space (w0);
            assert (f.engine.state == EngineState.RUNNING);

            string w1 = f.engine.words[1].text;
            // Type 2 characters of w1
            if (w1.char_count () >= 2) {
                f.type_char (w1.get_char (w1.index_of_nth_char (0)));
                f.type_char (w1.get_char (w1.index_of_nth_char (1)));
            }

            // Complete time mode session
            f.engine.finish_test ();
            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.stack.visible_child_name == "results");
            assert (f.result_type.get_text () == "time 15s / english");

            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (cor >= (int) w0.char_count ());
            assert (ext == 0);
            // Incomplete final word does not penalize missed in time mode
            assert (mis == 0);
        });

        // --- 4. HUD & Mode Capsule State ---
        Test.add_func ("/window/hud/words_and_time_hud_updates", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words
            assert (f.hud_progress.get_text () == "0/10");

            f.type_word_and_space (f.engine.words[0].text);
            assert (f.hud_progress.get_text () == "1/10");

            f.type_word_and_space (f.engine.words[1].text);
            assert (f.hud_progress.get_text () == "2/10");

            // Switch to Time 30
            f.time_buttons[1].clicked ();
            assert (f.hud_progress.get_text () == "30");
        });

        Test.add_func ("/window/hud/timer_aligned_with_canvas_text", () => {
            var f = new TestFixture ();
            f.window.present ();
            while (GLib.MainContext.default ().iteration (false)) {}

            int expected_margin = (int) Math.round (f.canvas.get_margin_x ());
            assert (f.hud_progress.margin_start == expected_margin);

            // Start typing and verify alignment is preserved
            f.type_word_and_space (f.engine.words[0].text);
            expected_margin = (int) Math.round (f.canvas.get_margin_x ());
            assert (f.hud_progress.margin_start == expected_margin);

            // Change mode and verify alignment is updated to new effective_margin_x
            f.word_buttons[0].clicked (); // 10 words
            expected_margin = (int) Math.round (f.canvas.get_margin_x ());
            assert (f.hud_progress.margin_start == expected_margin);
        });

        Test.add_func ("/window/hud/min_accuracy_failure_and_recovery", () => {
            var f = new TestFixture ();
            f.window.present ();
            while (GLib.MainContext.default ().iteration (false)) {}

            f.window.set_min_accuracy (90);
            assert (f.engine.min_accuracy == 90);

            // Force a typo on character 1
            unichar target_char = f.engine.words[0].text.get_char (0);
            unichar wrong_char = (target_char == 'z') ? 'x' : 'z';
            f.type_char (wrong_char);

            assert (f.engine.state == EngineState.FAILED);
            assert (f.stack.visible_child_name == "typing"); // Results view is NOT shown!
            assert (f.hud_progress.has_css_class ("hud-error"));
            assert (f.hud_progress.get_text ().has_prefix ("test failed"));

            // Press space or Esc to restart
            f.send_key (Gdk.Key.space, 0);
            assert (f.engine.state == EngineState.IDLE);
            assert (!f.hud_progress.has_css_class ("hud-error"));
        });

        Test.add_func ("/window/hud/min_accuracy_auto_restarts_after_delay", () => {
            var f = new TestFixture ();
            f.window.present ();
            while (GLib.MainContext.default ().iteration (false)) {}

            f.window.set_min_accuracy (90);

            // Force a typo on character 1
            unichar target_char = f.engine.words[0].text.get_char (0);
            unichar wrong_char = (target_char == 'z') ? 'x' : 'z';
            f.type_char (wrong_char);

            assert (f.engine.state == EngineState.FAILED);
            assert (f.hud_progress.has_css_class ("hud-error"));

            // Wait for the 1.5s timeout by iterating the main loop
            int64 start = GLib.get_monotonic_time ();
            while (f.engine.state == EngineState.FAILED && (GLib.get_monotonic_time () - start) < 3500000) {
                GLib.MainContext.default ().iteration (true);
            }

            // Should have automatically transitioned to IDLE
            assert (f.engine.state == EngineState.IDLE);
            assert (!f.hud_progress.has_css_class ("hud-error"));
            assert (f.stack.visible_child_name == "typing");
        });

        Test.add_func ("/window/hud/min_accuracy_fractional_formatting", () => {
            var f = new TestFixture ();
            f.window.present ();
            while (GLib.MainContext.default ().iteration (false)) {}

            f.window.set_min_accuracy (95);
            assert (f.engine.min_accuracy == 95);

            // Type 18 correct characters across words
            int typed = 0;
            for (int w = 0; w < (int) f.engine.words.length && typed < 18; w++) {
                string word = f.engine.words[w].text;
                for (int c = 0; c < (int) word.length && typed < 18; c++) {
                    f.type_char (word.get_char (word.index_of_nth_char (c)));
                    typed++;
                }
                if (typed < 18) {
                    f.type_char (' ');
                    typed++;
                }
            }

            assert (f.engine.state == EngineState.RUNNING);
            assert (f.engine.get_accuracy () == 100.0);

            // 19th keystroke is a deliberate typo -> 18/19 = 94.7368% < 95%
            var cur_word = f.engine.get_current_word ();
            assert (cur_word != null);
            unichar cur_char = cur_word.text.get_char (
                cur_word.text.index_of_nth_char ((int) cur_word.typed.char_count ())
            );
            unichar typo = (cur_char == 'z') ? 'x' : 'z';
            f.type_char (typo);

            assert (f.engine.state == EngineState.FAILED);
            string hud_text = f.hud_progress.get_text ();
            assert (hud_text == "test failed (94.7% < 95%)");
            assert (hud_text != "test failed (95% < 95%)");
        });

        Test.add_func ("/window/mode/category_and_limit_memory", () => {
            var f = new TestFixture ();
            // Default: words 25
            assert (f.engine.mode == TestMode.WORDS);
            assert (f.engine.mode_limit == 25);
            assert (f.btn_words.has_css_class ("active"));
            assert (!f.btn_time.has_css_class ("active"));

            // Change to words 100
            f.word_buttons[3].clicked ();
            assert (f.engine.mode_limit == 100);
            assert (f.word_buttons[3].has_css_class ("active"));

            // Switch to time
            f.btn_time.clicked ();
            assert (f.engine.mode == TestMode.TIME);
            assert (f.engine.mode_limit == 30); // Default time limit
            assert (f.btn_time.has_css_class ("active"));

            // Change time limit to 60
            f.time_buttons[2].clicked ();
            assert (f.engine.mode_limit == 60);

            // Switch back to words - must restore 100!
            f.btn_words.clicked ();
            assert (f.engine.mode == TestMode.WORDS);
            assert (f.engine.mode_limit == 100);

            // Switch back to time - must restore 60!
            f.btn_time.clicked ();
            assert (f.engine.mode == TestMode.TIME);
            assert (f.engine.mode_limit == 60);
        });

        Test.add_func ("/window/input/backspace_and_ctrl_backspace", () => {
            var f = new TestFixture ();
            f.type_string ("helo");
            assert (f.engine.get_current_word ().typed == "helo");

            // Regular backspace
            bool handled = f.send_key (Gdk.Key.BackSpace, 0);
            assert (handled);
            assert (f.engine.get_current_word ().typed == "hel");

            // Ctrl+Backspace clears typed word
            handled = f.send_key (Gdk.Key.BackSpace, Gdk.ModifierType.CONTROL_MASK);
            assert (handled);
            assert (f.engine.get_current_word ().typed == "");
        });

        // --- 5. Hardened Adversarial Stress Tests ---
        Test.add_func ("/window/adversarial/forced_child_focus_still_intercepted", () => {
            var f = new TestFixture ();
            int click_count = 0;
            f.btn_words.clicked.connect (() => { click_count++; });

            // Force focus properties onto button
            f.btn_words.can_focus = true;
            f.btn_words.focus_on_click = true;
            f.window.set_focus (f.btn_words);

            // Send spacebar: capture phase on Window must intercept before button sees it!
            bool handled = f.send_key (Gdk.Key.space, 0);
            assert (handled);
            assert (click_count == 0); // Button was NEVER activated!
        });

        Test.add_func ("/window/adversarial/all_typos_zero_accuracy_results", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            int total_chars = 0;
            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[i].text;
                total_chars += (int) w.char_count ();
                var b = new StringBuilder ();
                for (int c = 0; c < w.char_count (); c++) {
                    unichar ch = w.get_char (w.index_of_nth_char (c));
                    b.append_unichar (ch == 'x' ? 'y' : 'x');
                }
                f.type_word_and_space (b.str);
            }

            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.result_acc.get_text () == "0%");
            assert (f.result_wpm.get_text () == "0");

            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (cor == 0);
            assert (inc == total_chars);
            assert (ext == 0);
            assert (mis == 0);
        });

        Test.add_func ("/window/adversarial/zero_keystroke_time_expiry", () => {
            var f = new TestFixture ();
            f.time_buttons[0].clicked (); // 15 seconds
            assert (f.engine.mode == TestMode.TIME);

            // Finish immediately without typing any keystrokes
            f.engine.finish_test ();
            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.stack.visible_child_name == "results");

            assert (f.result_acc.get_text () == "100%");
            assert (f.result_wpm.get_text () == "0");
            assert (f.result_type.get_text () == "time 15s / english");

            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (cor == 0);
            assert (inc == 0);
            assert (ext == 0);
            assert (mis == 0);
        });

        Test.add_func ("/window/adversarial/massive_overflow_50_chars", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            int target_chars = 0;
            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[i].text;
                target_chars += (int) w.char_count ();
                if (i == 0) {
                    var b = new StringBuilder ();
                    b.append (w);
                    for (int k = 0; k < 50; k++) {
                        b.append_c ('z');
                    }
                    f.type_word_and_space (b.str);
                } else {
                    f.type_word_and_space (w);
                }
            }

            assert (f.engine.state == EngineState.COMPLETED);
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (cor == target_chars);
            assert (inc == 0);
            assert (ext == 50);
            assert (mis == 0);
        });

        Test.add_func ("/window/adversarial/all_words_early_space", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            int total_chars = 0;
            int total_typed = 0;
            for (int i = 0; i < 10; i++) {
                string w = f.engine.words[i].text;
                total_chars += (int) w.char_count ();
                unichar first = w.get_char (w.index_of_nth_char (0));
                f.type_char (first);
                total_typed++;
                f.send_key (Gdk.Key.space, 0);
            }

            assert (f.engine.state == EngineState.COMPLETED);
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (cor == total_typed);
            assert (inc == 0);
            assert (ext == 0);
            assert (mis == total_chars - total_typed);
        });

        Test.add_func ("/window/adversarial/unicode_utf8_breakdown", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked ();

            // Inject known unicode words
            f.engine.words[0] = new WordItem ("café");
            f.engine.words[1] = new WordItem ("naïve");
            f.engine.words[2] = new WordItem ("über");
            f.engine.mode_limit = 3;

            // Word 0: café typed perfectly -> 4 correct
            f.type_word_and_space ("café");

            // Word 1: naïve typed as nañveee -> 4 correct (n, a, v, e), 1 typo (ñ), 2 extra (e, e)
            f.type_word_and_space ("nañveee");

            // Word 2: über typed as üb and space -> 2 correct, 2 missed
            f.type_word_and_space ("üb");

            assert (f.engine.state == EngineState.COMPLETED);
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (cor == 4 + 4 + 2); // 10
            assert (inc == 1);
            assert (ext == 2);
            assert (mis == 2);
        });

        Test.add_func ("/window/adversarial/rapid_mode_switching_during_typing", () => {
            var f = new TestFixture ();
            f.type_string ("typ");
            assert (f.engine.state == EngineState.RUNNING);

            // Switch limits and modes while RUNNING
            f.word_buttons[2].clicked (); // words 50
            assert (f.engine.state == EngineState.IDLE);
            assert (f.engine.mode_limit == 50);
            assert (f.stack.visible_child_name == "typing");

            f.type_string ("mor");
            assert (f.engine.state == EngineState.RUNNING);

            f.btn_time.clicked (); // time 30
            assert (f.engine.state == EngineState.IDLE);
            assert (f.engine.mode == TestMode.TIME);

            f.time_buttons[3].clicked (); // time 120
            assert (f.engine.mode_limit == 120);

            f.btn_words.clicked (); // back to words 50
            assert (f.engine.mode == TestMode.WORDS);
            assert (f.engine.mode_limit == 50);
            assert (f.engine.state == EngineState.IDLE);
        });

        Test.add_func ("/window/adversarial/rapid_restart_100_cycles", () => {
            var f = new TestFixture ();
            for (int cycle = 0; cycle < 100; cycle++) {
                f.type_char ('x');
                assert (f.engine.state == EngineState.RUNNING);
                f.send_key (Gdk.Key.Escape, 0);
                assert (f.engine.state == EngineState.IDLE);
                assert (f.engine.total_keystrokes == 0);
                assert (f.stack.visible_child_name == "typing");
            }
        });

        Test.add_func ("/window/adversarial/non_printable_keys_do_not_corrupt", () => {
            var f = new TestFixture ();
            f.type_string ("word");
            assert (f.engine.get_current_word ().typed == "word");

            uint[] non_printable = {
                Gdk.Key.F1, Gdk.Key.F5, Gdk.Key.F12,
                Gdk.Key.Home, Gdk.Key.End,
                Gdk.Key.Page_Up, Gdk.Key.Page_Down,
                Gdk.Key.Left, Gdk.Key.Right, Gdk.Key.Up, Gdk.Key.Down,
                Gdk.Key.Delete, Gdk.Key.Insert
            };

            foreach (var k in non_printable) {
                bool handled = f.send_key (k, 0);
                assert (!handled);
                assert (f.engine.get_current_word ().typed == "word");
            }
        });

        Test.add_func ("/window/adversarial/backspace_at_beginning_of_test_noop", () => {
            var f = new TestFixture ();
            assert (f.engine.state == EngineState.IDLE);

            // Pressing backspace in IDLE must be safe and not corrupt anything
            for (int i = 0; i < 5; i++) {
                f.send_key (Gdk.Key.BackSpace, 0);
                f.send_key (Gdk.Key.BackSpace, Gdk.ModifierType.CONTROL_MASK);
            }
            assert (f.engine.state == EngineState.IDLE);
            assert (f.engine.total_keystrokes == 0);
            assert (f.engine.error_keystrokes == 0);
        });

        Test.add_func ("/window/adversarial/backspace_and_retype_updates_results_cleanly", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words

            // Type 1st word with typo, backspace it, retype correctly
            string w0 = f.engine.words[0].text;
            f.type_char ('z'); // typo
            f.send_key (Gdk.Key.BackSpace, 0); // delete
            f.type_word_and_space (w0); // type correct word and space

            // Finish remaining 9 words perfectly
            for (int i = 1; i < 10; i++) {
                f.type_word_and_space (f.engine.words[i].text);
            }

            assert (f.engine.state == EngineState.COMPLETED);
            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (inc == 0); // Final word state has 0 typos!
            assert (ext == 0);
            assert (mis == 0);
        });

        Test.add_func ("/window/adversarial/full_100_words_session", () => {
            var f = new TestFixture ();
            f.word_buttons[3].clicked (); // 100 words
            assert (f.engine.mode_limit == 100);

            int total_target = 0;
            for (int i = 0; i < 100; i++) {
                string w = f.engine.words[i].text;
                total_target += (int) w.char_count ();
                f.type_word_and_space (w);
            }

            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.result_type.get_text () == "words 100 / english");

            int cor, inc, ext, mis;
            f.parse_breakdown (out cor, out inc, out ext, out mis);
            assert (cor == total_target);
            assert (inc == 0);
            assert (ext == 0);
            assert (mis == 0);

            // Restart from 100-word results
            f.restart_btn.clicked ();
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.IDLE);
            assert (f.engine.mode_limit == 100);
        });

        Test.add_func ("/window/theme/registry_and_switching", () => {
            var f = new TestFixture ();
            var tm = ThemeManager.get_default ();
            assert (tm.themes.length == 13);

            assert (tm.get_theme_by_id ("tokyo-night") != null);
            assert (tm.get_theme_by_id ("catppuccin-mocha") != null);
            assert (tm.get_theme_by_id ("one-dark-pro") != null);
            assert (tm.get_theme_by_id ("dracula") != null);
            assert (tm.get_theme_by_id ("nord") != null);
            assert (tm.get_theme_by_id ("gruvbox-dark") != null);
            assert (tm.get_theme_by_id ("rose-pine") != null);
            assert (tm.get_theme_by_id ("serika-dark") != null);
            assert (tm.get_theme_by_id ("github") != null);
            assert (tm.get_theme_by_id ("iceberg-dark") != null);
            assert (tm.get_theme_by_id ("lime") != null);
            assert (tm.get_theme_by_id ("superuser") != null);
            assert (tm.get_theme_by_id ("terminal") != null);

            // Switch to Tokyo Night
            bool ok = tm.set_theme_by_id ("tokyo-night");
            assert (ok);
            assert (tm.current_theme.id == "tokyo-night");

            // Verify canvas caret color is updated to tokyo cyan/blue #7aa2f7
            var caret_col = f.canvas.get_caret_color ();
            assert (Math.fabs (caret_col.red - 0.478f) < 0.05f);

            // Switch to GitHub Dark
            ok = tm.set_theme_by_id ("github");
            assert (ok);
            assert (tm.current_theme.id == "github");

            // Switch to Superuser
            ok = tm.set_theme_by_id ("superuser");
            assert (ok);
            assert (tm.current_theme.id == "superuser");

            // Switch to Terminal
            ok = tm.set_theme_by_id ("terminal");
            assert (ok);
            assert (tm.current_theme.id == "terminal");

            // Switch to Lime
            ok = tm.set_theme_by_id ("lime");
            assert (ok);
            assert (tm.current_theme.id == "lime");

            // Switch to Iceberg Dark
            ok = tm.set_theme_by_id ("iceberg-dark");
            assert (ok);
            assert (tm.current_theme.id == "iceberg-dark");

            // Switch to Catppuccin Mocha
            ok = tm.set_theme_by_id ("catppuccin-mocha");
            assert (ok);
            assert (tm.current_theme.id == "catppuccin-mocha");

            // Reset back to Serika Dark
            tm.set_theme_by_id ("serika-dark");
            assert (tm.current_theme.id == "serika-dark");
            f.window.destroy ();
        });

        Test.add_func ("/window/theme/icons_and_breakdown_themed", () => {
            var f = new TestFixture ();
            var tm = ThemeManager.get_default ();

            // Set to 10 words and complete session to show results page
            f.word_buttons[0].clicked ();
            f.complete_session ();

            // Switch to Dracula
            tm.set_theme_by_id ("dracula");
            var dracula = tm.current_theme;
            assert (dracula.id == "dracula");

            // Verify to_css includes themed image/icon selectors with dracula accent
            string css = dracula.to_css ();
            assert (css.contains (".icon-action-btn:hover,"));
            assert (css.contains (".icon-action-btn:hover image"));
            assert (css.contains (".stats-back-btn:hover"));
            assert (css.contains (".stats-card-val"));
            assert (css.contains (".hist-col-wpm"));
            assert (!css.contains ("@theme_error"));
            assert (css.contains ("@define-color text_error"));
            assert (css.contains (dracula.accent_color)); // #bd93f9

            // Reset back to Serika Dark
            tm.set_theme_by_id ("serika-dark");
            f.window.destroy ();
        });

        Test.add_func ("/window/command_palette/open_close_toggle", () => {
            var f = new TestFixture ();
            var palette = f.window.get_command_palette ();
            assert (palette != null);
            assert (!palette.is_open);

            // Open via Ctrl+K
            bool handled = f.send_key (Gdk.Key.k, Gdk.ModifierType.CONTROL_MASK);
            assert (handled);
            assert (palette.is_open);

            // Close via Escape
            handled = f.send_key (Gdk.Key.Escape, 0);
            assert (handled);
            assert (!palette.is_open);

            // Open again via Ctrl+K
            handled = f.send_key (Gdk.Key.K, Gdk.ModifierType.CONTROL_MASK);
            assert (handled);
            assert (palette.is_open);

            // Toggle close via Ctrl+K
            handled = f.send_key (Gdk.Key.k, Gdk.ModifierType.CONTROL_MASK);
            assert (handled);
            assert (!palette.is_open);
        });

        Test.add_func ("/window/command_palette/search_and_actions", () => {
            var f = new TestFixture ();
            var palette = f.window.get_command_palette ();
            var card = palette.get_first_child ();
            var entry = card.get_first_child ().get_first_child ().get_next_sibling () as Gtk.Entry;
            var scroll = card.get_first_child ().get_next_sibling () as Gtk.ScrolledWindow;
            var list = scroll.get_child () as Gtk.Viewport;
            var rows = list.get_child () as Gtk.ListBox;
            palette.open ();
            entry.text = "  \t ";
            assert (!scroll.visible);
            entry.text = "unmatchablecommand";
            assert (scroll.visible);
            assert (rows.get_row_at_index (0) == null);
            palette.activate_selected ();
            assert (palette.is_open);
            entry.text = "CARET sm";
            assert (rows.get_row_at_index (0) != null);
            assert (rows.get_row_at_index (1) != null);
            assert (rows.get_row_at_index (2) == null);
            palette.select_prev ();
            assert (rows.get_selected_row ().get_index () == 1);
            palette.select_next ();
            assert (rows.get_selected_row ().get_index () == 0);
            entry.text = "caret smooth off";
            palette.activate_selected ();
            assert (!palette.is_open);
            assert (!f.canvas.smooth_caret);
            palette.open ();
            entry.text = "caret style underline";
            palette.activate_selected ();
            assert (f.canvas.caret_style == CaretStyle.UNDERLINE);
            palette.open ();
            entry.text = "font 36px";
            palette.activate_selected ();
            assert (f.canvas.font_size == 36);
            palette.open ();
            entry.text = "mode 60 seconds";
            palette.activate_selected ();
            assert (f.engine.mode == TestMode.TIME);
            assert (f.engine.mode_limit == 60);
            string first = f.engine.words[0].text;
            f.type_string ("wrong ");
            assert (f.engine.current_word_index == 1);
            palette.open ();
            entry.text = "repeat";
            palette.activate_selected ();
            assert (f.engine.words[0].text == first);
            assert (f.engine.words[0].typed == "");
            assert (!f.engine.words[0].completed);
            assert (!f.engine.words[0].had_error);
            assert (f.engine.current_word_index == 0);
            assert (f.engine.total_keystrokes == 0);
            assert (f.engine.state == EngineState.IDLE);
            assert (f.window.get_focus () == null);
            palette.open ();
            entry.text = "mode";
            // Active-setting indicator is evaluated when the search results are built.
            bool active_found = false;
            for (int i = 0; rows.get_row_at_index (i) != null; i++) {
                var row = rows.get_row_at_index (i) as CommandRow;
                if (row.item.id == "time-60") {
                    var label = row.get_child ().get_first_child ().get_next_sibling () as Gtk.Label;
                    assert (label.label.contains ("✓"));
                    active_found = true;
                }
            }
            assert (active_found);
            entry.text = "";
            assert (!scroll.visible);
            assert (rows.get_selected_row () == null);
        });

        Test.add_func ("/window/results/consistency_and_repeat_keys", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked ();

            // Badge visible while idle.
            var badge = f.hud_progress.get_next_sibling () as Gtk.Box;
            assert (badge != null && badge.has_css_class ("language-badge"));
            assert (badge.visible);

            // Repeat key: Enter keeps the words but clears progress.
            f.complete_session ();
            assert (f.stack.visible_child_name == "results");
            assert (f.send_key (Gdk.Key.Return));
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.IDLE);
            assert (f.engine.current_word_index == 0);
            assert (f.engine.total_keystrokes == 0);

            // Space from results does not restart test; Escape does.
            f.complete_session ();
            f.send_key (Gdk.Key.space);
            assert (f.stack.visible_child_name == "results");
            assert (f.send_key (Gdk.Key.Escape));
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.IDLE);

            // Other printable keys do nothing on results.
            f.complete_session ();
            assert (!f.send_key (Gdk.Key.x));
            assert (f.stack.visible_child_name == "results");
        });

        Test.add_func ("/window/results/practice_and_escape_restores_configured_test", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words
            assert (f.engine.mode == TestMode.WORDS);
            assert (f.engine.mode_limit == 10);

            // Make error on first word
            unichar target_char = f.engine.words[0].text.get_char (0);
            unichar wrong_char = (target_char == 'z') ? 'x' : 'z';
            f.type_char (wrong_char);
            string first_word = f.engine.words[0].text;
            f.type_string (first_word.substring (1));
            f.send_key (Gdk.Key.space);

            // Complete remaining 9 words cleanly
            for (int i = 1; i < 10; i++) {
                string w = f.engine.words[f.engine.current_word_index].text;
                f.type_word_and_space (w);
            }
            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.stack.visible_child_name == "results");

            // Press 'p' to practice errors
            assert (f.send_key (Gdk.Key.p));
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.is_practice);
            assert (f.engine.words.length == 1);
            assert (f.engine.mode_limit == 1);

            // Complete the practice word
            f.type_word_and_space (f.engine.words[0].text);
            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.stack.visible_child_name == "results");

            // Press Escape on results to start real next test
            assert (f.send_key (Gdk.Key.Escape));
            assert (f.stack.visible_child_name == "typing");
            assert (!f.engine.is_practice);
            assert (f.engine.mode == TestMode.WORDS);
            assert (f.engine.mode_limit == 10);
            assert (f.engine.words.length == 10);

            // Also verify Escape while practicing cancels back to real next test
            unichar target_char2 = f.engine.words[0].text.get_char (0);
            unichar wrong_char2 = (target_char2 == 'z') ? 'x' : 'z';
            f.type_char (wrong_char2);
            string w0 = f.engine.words[0].text;
            f.type_string (w0.substring (1));
            f.send_key (Gdk.Key.space);
            for (int i = 1; i < 10; i++) {
                string w = f.engine.words[f.engine.current_word_index].text;
                f.type_word_and_space (w);
            }
            assert (f.engine.state == EngineState.COMPLETED);
            assert (f.send_key (Gdk.Key.p));
            assert (f.engine.is_practice);
            assert (f.send_key (Gdk.Key.Escape));
            assert (!f.engine.is_practice);
            assert (f.engine.mode == TestMode.WORDS);
            assert (f.engine.mode_limit == 10);
            assert (f.engine.words.length == 10);
        });

        Test.add_func ("/window/engine/consistency_metric_matches_variance", () => {
            var f = new TestFixture ();
            f.type_char ('d');
            assert (f.engine.get_consistency () == 100.0);
            f.type_string ("  ");
            f.type_string ("  ");
            double consistency = f.engine.get_consistency ();
            assert (consistency > 0.0 && consistency <= 100.0);
        });

        Test.add_func ("/window/command_palette/ranking_and_limit", () => {
            var palette = new CommandPalette ();
            for (int i = 0; i < 20; i++) {
                palette.add_command (new CommandItem ("item-%d".printf (i), "Other command", "needle", "Action"));
            }
            palette.add_command (new CommandItem ("best", "Needle > first", "", "Action"));
            palette.open ();
            var card = palette.get_first_child ();
            var entry = card.get_first_child ().get_first_child ().get_next_sibling () as Gtk.Entry;
            var scroll = card.get_first_child ().get_next_sibling () as Gtk.ScrolledWindow;
            var viewport = scroll.get_child () as Gtk.Viewport;
            assert (viewport != null);
            var rows = viewport.get_child () as Gtk.ListBox;
            entry.text = "needle";
            var best = rows.get_row_at_index (0) as CommandRow;
            assert (best != null && best.item.id == "best");
            assert (rows.get_row_at_index (14) != null);
            assert (rows.get_row_at_index (15) == null);
            palette.close ();
        });

        Test.add_func ("/window/command_palette/navigation_and_activation", () => {
            var f = new TestFixture ();
            var palette = f.window.get_command_palette ();

            // Open palette
            f.send_key (Gdk.Key.k, Gdk.ModifierType.CONTROL_MASK);
            assert (palette.is_open);

            // Empty input stays compact and cannot execute a hidden command.
            var card = palette.get_first_child ();
            var search = card.get_first_child ().get_first_child ().get_next_sibling () as Gtk.Entry;
            assert (search != null);
            var scroll = card.get_first_child ().get_next_sibling ();
            assert (!scroll.visible);
            f.send_key (Gdk.Key.Return);
            assert (palette.is_open);
            search.text = "theme";
            assert (scroll.visible);
            // Navigate down
            f.send_key (Gdk.Key.Down, 0);

            // Activate (selects 2nd item which is tokyo-night)
            f.send_key (Gdk.Key.Return, 0);

            // Palette should automatically close
            assert (!palette.is_open);
            assert (ThemeManager.get_default ().current_theme.id == "tokyo-night");

            // Reset theme
            ThemeManager.get_default ().set_theme_by_id ("serika-dark");
        });

        Test.add_func ("/window/stats/store_record_and_overview", () => {
            string test_db = "/tmp/test_pace_store_%ld.db".printf ((long) GLib.get_real_time ());
            var store = new StatsStore (test_db);

            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 2);
            string w0 = engine.words[0].text;
            for (int c = 0; c < w0.char_count (); c++) {
                engine.handle_key (w0.get_char (w0.index_of_nth_char (c)));
            }
            engine.handle_key (' ');

            // Sleep 550ms so get_elapsed_seconds() > 0.5s and net WPM > 0
            Thread.usleep (550000);

            string w1 = engine.words[1].text;
            for (int c = 0; c < w1.char_count (); c++) {
                engine.handle_key (w1.get_char (w1.index_of_nth_char (c)));
            }
            assert (engine.state == EngineState.COMPLETED);

            bool is_pb = false;
            bool ok = store.record_result (engine, out is_pb);
            assert (ok);
            assert (is_pb);

            int total_tests = 0;
            double total_time = 0.0, best_wpm = 0.0, avg_wpm = 0.0, avg_acc = 0.0;
            store.get_overview_stats (out total_tests, out total_time, out best_wpm, out avg_wpm, out avg_acc);
            assert (total_tests == 1);
            assert (best_wpm > 0.0);
            assert (avg_acc == 100.0);

            var recents = store.get_recent_results (10);
            assert (recents.length == 1);
            assert (recents[0].mode == "words");
            assert (recents[0].mode_limit == 2);

            // Test detailed overview
            var detail = store.get_detailed_overview ();
            assert (detail.total_tests == 1);
            assert (detail.best_wpm > 0.0);
            assert (detail.avg_acc == 100.0);
            assert (detail.current_streak_days == 1);
            assert (detail.best_streak_days == 1);

            // Test momentum stats
            var momentum = store.get_momentum_stats ();
            assert (momentum.total_completed == 1);
            assert (momentum.recent_completed == 1);
            assert (momentum.best_wpm > 0.0);
            assert (momentum.recent_wpm == momentum.best_wpm);

            // Test daily activity
            int period_tests = 0;
            var activity = store.get_daily_activity (20, out period_tests);
            assert (activity.length == 140);
            assert (period_tests == 1);

            // Test filtered results
            int words_count = 0;
            var words_results = store.get_filtered_results ("words", 10, 0, out words_count);
            assert (words_count == 1);
            assert (words_results.length == 1);

            int time_count = 0;
            var time_results = store.get_filtered_results ("time", 10, 0, out time_count);
            assert (time_count == 0);
            assert (time_results.length == 0);

            // Test CSV export
            string csv_path = "";
            int csv_count = 0;
            bool exported = store.export_csv (out csv_path, out csv_count);
            assert (exported);
            assert (csv_count == 1);
            assert (FileUtils.test (csv_path, FileTest.EXISTS));
            FileUtils.unlink (csv_path);

            store.clear_history ();
            store.get_overview_stats (out total_tests, out total_time, out best_wpm, out avg_wpm, out avg_acc);
            assert (total_tests == 0);

            FileUtils.unlink (test_db);
        });

        Test.add_func ("/window/stats/heatmap_widget_component", () => {
            var widget = new HeatmapWidget ();
            assert (widget != null);

            var items = new GenericArray<DayActivityItem> ();
            var item1 = new DayActivityItem ();
            item1.date_str = "2026-09-20";
            item1.count = 5;
            item1.day_of_week = 6;
            item1.week_index = 19;
            item1.is_future = false;
            items.add (item1);

            widget.set_items (items, 5);

            // Trigger theme changed signal
            ThemeManager.get_default ().set_theme_by_id ("tokyo-night");

            widget.unrealize ();
            widget.dispose ();
        });

        Test.add_func ("/window/stats/personal_bests_and_streaks_optimization", () => {
            string test_db = "/tmp/test_pace_store_opt_%ld.db".printf ((long) GLib.get_real_time ());
            var store = new StatsStore (test_db);

            Sqlite.Database db;
            Sqlite.Database.open (test_db, out db);

            var now = new GLib.DateTime.now_local ();
            int64 now_sec = now.to_unix ();
            int64 yest_sec = now.add_days (-1).to_unix ();
            int64 two_days_ago_sec = now.add_days (-2).to_unix ();
            int64 four_days_ago_sec = now.add_days (-4).to_unix ();

            string insert_sql = "INSERT INTO test_results (timestamp, mode, mode_limit, language, wpm, raw_wpm, accuracy, consistency, elapsed_seconds, correct_chars, incorrect_chars, extra_chars, missed_chars) VALUES " +
                "(" + now_sec.to_string () + ", 'words', 10, 'english_1k', 80.5, 85.0, 98.0, 90.0, 10.0, 50, 1, 0, 0)," +
                "(" + now_sec.to_string () + ", 'words', 10, 'english_1k', 95.0, 100.0, 99.0, 92.0, 9.0, 50, 0, 0, 0)," +
                "(" + yest_sec.to_string () + ", 'words', 25, 'english_1k', 72.0, 75.0, 95.0, 88.0, 25.0, 125, 2, 0, 0)," +
                "(" + two_days_ago_sec.to_string () + ", 'time', 30, 'english_1k', 88.0, 90.0, 97.0, 89.0, 30.0, 200, 3, 0, 0)," +
                "(" + four_days_ago_sec.to_string () + ", 'time', 30, 'english_1k', 60.0, 65.0, 92.0, 85.0, 30.0, 150, 5, 0, 0);";

            char* errmsg = null;
            assert (db.exec (insert_sql, null, out errmsg) == Sqlite.OK);

            // Test Personal Bests single-query extraction
            var pbs = store.get_personal_bests ();
            assert (pbs.length == 8); // 4 words + 4 time

            // words 10 should be 95.0 with 99.0 acc
            assert (pbs[0].mode == "words" && pbs[0].mode_limit == 10);
            assert (pbs[0].wpm == 95.0);
            assert (pbs[0].accuracy == 99.0);

            // words 25 should be 72.0 with 95.0 acc
            assert (pbs[1].mode == "words" && pbs[1].mode_limit == 25);
            assert (pbs[1].wpm == 72.0);

            // words 50 and 100 should be 0.0
            assert (pbs[2].mode == "words" && pbs[2].mode_limit == 50);
            assert (pbs[2].wpm == 0.0);
            assert (pbs[3].mode == "words" && pbs[3].mode_limit == 100);
            assert (pbs[3].wpm == 0.0);

            // time 30 should be 88.0 with 97.0 acc
            assert (pbs[5].mode == "time" && pbs[5].mode_limit == 30);
            assert (pbs[5].wpm == 88.0);
            assert (pbs[5].accuracy == 97.0);

            // Test linear streak calculation:
            // four_days_ago, two_days_ago, yesterday, today -> consecutive streak ending today is 3 days
            var detail = store.get_detailed_overview ();
            assert (detail.current_streak_days == 3);
            assert (detail.best_streak_days >= 3);

            FileUtils.unlink (test_db);
        });

        Test.add_func ("/window/stats/view_navigation_and_hotkeys", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked (); // 10 words mode

            // Complete a session to land on results
            f.complete_session ();
            assert (f.stack.visible_child_name == "results");
            assert (f.mode_capsule.visible);

            // Press 's' to open stats
            f.send_key (Gdk.Key.s, 0);
            assert (f.stack.visible_child_name == "stats");
            assert (!f.mode_capsule.visible);

            // Press 'Escape' to return to typing
            f.send_key (Gdk.Key.Escape, 0);
            assert (f.stack.visible_child_name == "typing");
            assert (f.mode_capsule.visible);

            // From typing, open command palette and run stats
            var palette = f.window.get_command_palette ();
            f.send_key (Gdk.Key.Tab, 0);
            assert (palette.is_open);

            var card = palette.get_first_child ();
            var search = card.get_first_child ().get_first_child ().get_next_sibling () as Gtk.Entry;
            assert (search != null);
            search.text = "stats";
            f.send_key (Gdk.Key.Return, 0);

            assert (!palette.is_open);
            assert (f.stack.visible_child_name == "stats");
            assert (!f.mode_capsule.visible);

            // Press 'Escape' returns to typing
            f.send_key (Gdk.Key.Escape, 0);
            assert (f.stack.visible_child_name == "typing");
            assert (f.mode_capsule.visible);

            f.window.destroy ();
        });

        Test.add_func ("/window/persistence/config_store_save_load", () => {
            string test_conf = "/tmp/pace_persistence_unit_test.ini";
            FileUtils.unlink (test_conf);
            var cfg = new ConfigStore (test_conf);
            cfg.theme_id = "tokyo-night";
            cfg.mode = TestMode.TIME;
            cfg.time_limit = 60;
            cfg.word_limit = 50;
            cfg.language = "english_1k";
            cfg.smooth_caret = false;
            cfg.caret_style = CaretStyle.BLOCK;
            cfg.font_size = 32;
            cfg.save ();

            // Reload in a fresh instance
            var reloaded = new ConfigStore (test_conf);
            assert (reloaded.theme_id == "tokyo-night");
            assert (reloaded.mode == TestMode.TIME);
            assert (reloaded.time_limit == 60);
            assert (reloaded.word_limit == 50);
            assert (reloaded.language == "english_1k");
            assert (!reloaded.smooth_caret);
            assert (reloaded.caret_style == CaretStyle.BLOCK);
            assert (reloaded.font_size == 32);

            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/persistence/window_restores_saved_config", () => {
            string test_conf = "/tmp/pace_window_restores_test.ini";
            FileUtils.unlink (test_conf);
            var cfg = new ConfigStore (test_conf);
            cfg.theme_id = "catppuccin-mocha";
            cfg.mode = TestMode.TIME;
            cfg.time_limit = 120;
            cfg.language = "english_1k";
            cfg.save ();

            var f = new TestFixture (new ConfigStore (test_conf));
            assert (f.engine.mode == TestMode.TIME);
            assert (f.engine.mode_limit == 120);
            assert (f.engine.language == "english_1k");

            f.window.destroy ();
            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/language/switch_and_command_palette", () => {
            var f = new TestFixture ();
            var palette = f.window.get_command_palette ();
            var items = palette.get_all_commands ();
            bool found_200 = false;
            bool found_1k = false;
            bool found_5k = false;
            bool found_10k = false;

            foreach (var item in items) {
                if (item.id == "lang-english-200") {
                    found_200 = true;
                    item.action ();
                    assert (f.engine.language == "english_200");
                    assert (f.engine.get_dictionary_size () == 200);
                } else if (item.id == "lang-english-5k") {
                    found_5k = true;
                    item.action ();
                    assert (f.engine.language == "english_5k");
                    assert (f.engine.get_dictionary_size () == 5000);
                } else if (item.id == "lang-english-10k") {
                    found_10k = true;
                    item.action ();
                    assert (f.engine.language == "english_10k");
                    assert (f.engine.get_dictionary_size () == 9944);
                } else if (item.id == "lang-english-1k") {
                    found_1k = true;
                    item.action ();
                    assert (f.engine.language == "english_1k");
                    assert (f.engine.get_dictionary_size () == 1000);
                }
            }

            assert (found_200);
            assert (found_1k);
            assert (found_5k);
            assert (found_10k);

            f.window.destroy ();
        });

        Test.add_func ("/window/persistence/config_store_corrupted_fallback", () => {
            string test_conf = "/tmp/pace_corrupted_test_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);

            // Write completely malformed syntax to file
            try {
                FileUtils.set_contents (test_conf, "[[CORRUPTED SYNTAX\nnot=valid\nkey without value\n");
            } catch (GLib.Error e) {
                assert_not_reached ();
            }

            // Should load safely and fall back to default values without crashing
            var cfg = new ConfigStore (test_conf);
            assert (cfg.theme_id == "serika-dark");
            assert (cfg.mode == TestMode.WORDS);
            assert (cfg.word_limit == 25);
            assert (cfg.time_limit == 30);
            assert (cfg.language == "english_200");
            assert (cfg.smooth_caret);
            assert (cfg.caret_style == CaretStyle.LINE);

            // Write partially corrupted file: valid theme, but corrupted word_limit
            try {
                FileUtils.set_contents (test_conf, "[Theme]\nid=nord\n[Mode]\ntype=words\nword_limit=NOT_AN_INT\n");
            } catch (GLib.Error e) {
                assert_not_reached ();
            }

            var cfg2 = new ConfigStore (test_conf);
            assert (cfg2.theme_id == "nord"); // valid key loaded
            assert (cfg2.word_limit == 25); // invalid key fell back to default 25

            // Test atomic save
            cfg2.word_limit = 50;
            cfg2.save ();

            var reloaded = new ConfigStore (test_conf);
            assert (reloaded.theme_id == "nord");
            assert (reloaded.word_limit == 50);

            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/stats/store_di_and_test_isolation", () => {
            string test_db = "/tmp/pace_di_test_%ld.db".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_db);
            var custom_store = new StatsStore (test_db);
            StatsStore.set_default_instance (custom_store);

            assert (StatsStore.get_default () == custom_store);
            assert (StatsStore.get_default ().db_path == test_db);

            // Record a test via window session
            var f = new TestFixture (null, custom_store);
            f.word_buttons[0].clicked (); // 10 words
            f.complete_session ();

            int total_tests = 0;
            double total_time = 0.0, best_wpm = 0.0, avg_wpm = 0.0, avg_acc = 0.0;
            custom_store.get_overview_stats (out total_tests, out total_time, out best_wpm, out avg_wpm, out avg_acc);
            assert (total_tests == 1);
            assert (avg_acc == 100.0);

            // Restore isolated default
            FileUtils.unlink ("/tmp/pace_test_isolated.db");
            StatsStore.set_default_instance (new StatsStore ("/tmp/pace_test_isolated.db"));
            f.window.destroy ();
            FileUtils.unlink (test_db);
        });

        Test.add_func ("/window/sound/sound_manager_initialization_and_properties", () => {
            var sm = SoundManager.get_default ();
            assert (sm != null);

            // Test toggling pack and volume
            sm.sound_pack = "nk_creams";
            assert (sm.enabled);
            assert (sm.sound_pack == "nk_creams");

            sm.sound_pack = "akko_lavenders";
            assert (sm.enabled);
            assert (sm.sound_pack == "akko_lavenders");

            sm.volume = 0.75;
            assert (Math.fabs (sm.volume - 0.75) < 0.001);

            // Volume clamp checks
            sm.volume = 1.5;
            assert (sm.volume == 1.0);
            sm.volume = -0.5;
            assert (sm.volume == 0.0);

            // Turning off
            sm.sound_pack = "off";
            assert (!sm.enabled);
            assert (sm.sound_pack == "off");

            // Safe playback call (even when off or on)
            sm.play_click ();
            sm.sound_pack = "akko_lavenders";
            sm.volume = 0.5;
            sm.play_click ();
            sm.sound_pack = "nk_creams";
            sm.play_click ();
        });

        Test.add_func ("/window/sound/sound_config_persistence", () => {
            string test_conf = "/tmp/pace_sound_test_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);
            var cfg = new ConfigStore (test_conf);
            cfg.sound_click = "akko_lavenders";
            cfg.sound_volume = 0.8;
            cfg.save ();

            var reloaded = new ConfigStore (test_conf);
            assert (reloaded.sound_click == "akko_lavenders");
            assert (Math.fabs (reloaded.sound_volume - 0.8) < 0.001);

            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/sound/command_palette_sound_actions", () => {
            var f = new TestFixture ();
            var palette = f.window.get_command_palette ();
            assert (palette != null);

            var items = palette.get_all_commands ();
            bool found_nk = false;
            bool found_akko = false;
            bool found_off = false;
            bool found_vol = false;

            foreach (var item in items) {
                if (item.id == "sound-nk-creams") {
                    found_nk = true;
                    item.action ();
                    assert (SoundManager.get_default ().sound_pack == "nk_creams");
                    assert (item.active != null && item.active ());
                } else if (item.id == "sound-akko-lavenders") {
                    found_akko = true;
                    item.action ();
                    assert (SoundManager.get_default ().sound_pack == "akko_lavenders");
                    assert (item.active != null && item.active ());
                } else if (item.id == "sound-off") {
                    found_off = true;
                    item.action ();
                    assert (SoundManager.get_default ().sound_pack == "off");
                    assert (item.active != null && item.active ());
                } else if (item.id == "sound-volume-75") {
                    found_vol = true;
                    item.action ();
                    assert (Math.fabs (SoundManager.get_default ().volume - 0.75) < 0.001);
                    assert (item.active != null && item.active ());
                }
            }

            assert (found_nk);
            assert (found_akko);
            assert (found_off);
            assert (found_vol);

            // Restore defaults
            SoundManager.get_default ().sound_pack = "nk_creams";
            SoundManager.get_default ().volume = 0.5;

            f.window.destroy ();
        });

        Test.add_func ("/window/sound/typing_and_backspace_play_sound", () => {
            var f = new TestFixture ();
            SoundManager.get_default ().sound_pack = "nk_creams";
            SoundManager.get_default ().volume = 0.5;

            // Send printable char
            bool handled = f.send_key (Gdk.Key.t, 0);
            assert (handled);

            // Send Space
            handled = f.send_key (Gdk.Key.space, 0);
            assert (handled);

            // Send BackSpace
            handled = f.send_key (Gdk.Key.BackSpace, 0);
            assert (handled);

            // Send Ctrl+BackSpace
            handled = f.send_key (Gdk.Key.BackSpace, Gdk.ModifierType.CONTROL_MASK);
            assert (handled);

            f.window.destroy ();
        });

        Test.add_func ("/window/appearance/font_size_options_and_shortcuts", () => {
            string test_conf = "/tmp/pace_font_test_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);
            var cfg = new ConfigStore (test_conf);
            var f = new TestFixture (cfg);

            // Default font size starts at 0 (effective 30px)
            assert (f.canvas.font_size == 0);
            assert (f.canvas.get_effective_font_size () == 30);

            // Increase via keyboard shortcut Ctrl+= (30 -> 36)
            assert (f.send_key (Gdk.Key.equal, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 36);
            assert (cfg.font_size == 36);

            // Increase via keyboard shortcut Ctrl++ (36 -> 42 -> 52)
            assert (f.send_key (Gdk.Key.plus, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 42);
            assert (cfg.font_size == 42);

            assert (f.send_key (Gdk.Key.plus, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 52);
            assert (cfg.font_size == 52);

            // Clamped at max (52)
            assert (f.send_key (Gdk.Key.plus, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 52);

            // Decrease via keyboard shortcut Ctrl+- (52 -> 42 -> 36 -> 30 -> 26)
            assert (f.send_key (Gdk.Key.minus, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 42);
            assert (cfg.font_size == 42);

            assert (f.send_key (Gdk.Key.minus, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 36);
            assert (cfg.font_size == 36);

            assert (f.send_key (Gdk.Key.minus, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 30);

            assert (f.send_key (Gdk.Key.minus, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 26);
            assert (cfg.font_size == 26);

            // Clamped at min (26)
            assert (f.send_key (Gdk.Key.minus, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 26);

            // Reset via keyboard shortcut Ctrl+0
            assert (f.send_key (Gdk.Key.@0, Gdk.ModifierType.CONTROL_MASK));
            assert (f.canvas.font_size == 0);
            assert (f.canvas.get_effective_font_size () == 30);
            assert (cfg.font_size == 0);

            // Test palette commands
            var palette = f.window.get_command_palette ();
            var card = palette.get_first_child ();
            var entry = card.get_first_child ().get_first_child ().get_next_sibling () as Gtk.Entry;
            assert (entry != null);

            // Ensure +2 and -2 are NOT in the palette
            palette.open ();
            entry.text = "increase text size";
            var scroll = card.get_first_child ().get_next_sibling () as Gtk.ScrolledWindow;
            var list = scroll.get_child () as Gtk.Viewport;
            var rows = list.get_child () as Gtk.ListBox;
            assert (rows.get_row_at_index (0) == null);

            // Set preset sizes via palette
            palette.open ();
            entry.text = "font 1.5";
            palette.activate_selected ();
            assert (f.canvas.font_size == 36);

            palette.open ();
            entry.text = "font 1";
            palette.activate_selected ();
            assert (f.canvas.font_size == 26);

            palette.open ();
            entry.text = "font 2.5";
            palette.activate_selected ();
            assert (f.canvas.font_size == 52);

            palette.open ();
            entry.text = "font 2";
            palette.activate_selected ();
            assert (f.canvas.font_size == 42);

            palette.open ();
            entry.text = "font 1.25";
            palette.activate_selected ();
            assert (f.canvas.font_size == 30);

            f.window.destroy ();
            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/appearance/text_align_options_and_palette", () => {
            string test_conf = "/tmp/pace_align_test_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);
            var cfg = new ConfigStore (test_conf);
            assert (cfg.text_align == TextAlign.LEFT);

            var f = new TestFixture (cfg);
            assert (f.canvas.text_align == TextAlign.LEFT);

            var palette = f.window.get_command_palette ();
            var card = palette.get_first_child ();
            var entry = card.get_first_child ().get_first_child ().get_next_sibling () as Gtk.Entry;
            assert (entry != null);

            // Change to center via palette
            palette.open ();
            entry.text = "align center";
            palette.activate_selected ();
            assert (f.canvas.text_align == TextAlign.CENTER);
            assert (cfg.text_align == TextAlign.CENTER);

            // Change to right via palette
            palette.open ();
            entry.text = "align right";
            palette.activate_selected ();
            assert (f.canvas.text_align == TextAlign.RIGHT);
            assert (cfg.text_align == TextAlign.RIGHT);

            // Change to justify via palette
            palette.open ();
            entry.text = "align justify";
            palette.activate_selected ();
            assert (f.canvas.text_align == TextAlign.JUSTIFY);
            assert (cfg.text_align == TextAlign.JUSTIFY);

            // Change to left via palette
            palette.open ();
            entry.text = "align left";
            palette.activate_selected ();
            assert (f.canvas.text_align == TextAlign.LEFT);
            assert (cfg.text_align == TextAlign.LEFT);

            f.window.destroy ();
            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/persistence/text_align_config_persistence", () => {
            string test_conf = "/tmp/pace_align_persist_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);

            // Save center
            var cfg = new ConfigStore (test_conf);
            cfg.text_align = TextAlign.CENTER;
            cfg.save ();

            // Reload and verify
            var cfg2 = new ConfigStore (test_conf);
            assert (cfg2.text_align == TextAlign.CENTER);

            var f = new TestFixture (cfg2);
            assert (f.canvas.text_align == TextAlign.CENTER);

            // Save justify
            f.window.set_text_align (TextAlign.JUSTIFY);
            assert (f.canvas.text_align == TextAlign.JUSTIFY);

            var cfg3 = new ConfigStore (test_conf);
            assert (cfg3.text_align == TextAlign.JUSTIFY);

            f.window.destroy ();
            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/appearance/test_width_options_and_palette", () => {
            string test_conf = "/tmp/pace_width_test_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);
            var cfg = new ConfigStore (test_conf);
            assert (cfg.test_width == TestWidth.NORMAL);

            var f = new TestFixture (cfg);
            assert (f.canvas.test_width == TestWidth.NORMAL);

            var palette = f.window.get_command_palette ();
            var card = palette.get_first_child ();
            var entry = card.get_first_child ().get_first_child ().get_next_sibling () as Gtk.Entry;
            assert (entry != null);

            // Change to wide via palette
            palette.open ();
            entry.text = "width wide";
            palette.activate_selected ();
            assert (f.canvas.test_width == TestWidth.WIDE);
            assert (cfg.test_width == TestWidth.WIDE);

            // Change to max via palette
            palette.open ();
            entry.text = "width max";
            palette.activate_selected ();
            assert (f.canvas.test_width == TestWidth.MAX);
            assert (cfg.test_width == TestWidth.MAX);

            // Change to normal via palette
            palette.open ();
            entry.text = "width normal";
            palette.activate_selected ();
            assert (f.canvas.test_width == TestWidth.NORMAL);
            assert (cfg.test_width == TestWidth.NORMAL);

            f.window.destroy ();
            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/persistence/test_width_config_persistence", () => {
            string test_conf = "/tmp/pace_width_persist_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);

            // Save wide
            var cfg = new ConfigStore (test_conf);
            cfg.test_width = TestWidth.WIDE;
            cfg.save ();

            // Reload and verify
            var cfg2 = new ConfigStore (test_conf);
            assert (cfg2.test_width == TestWidth.WIDE);

            var f = new TestFixture (cfg2);
            assert (f.canvas.test_width == TestWidth.WIDE);

            // Save max
            f.window.set_test_width (TestWidth.MAX);
            assert (f.canvas.test_width == TestWidth.MAX);

            var cfg3 = new ConfigStore (test_conf);
            assert (cfg3.test_width == TestWidth.MAX);

            f.window.destroy ();
            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/modifiers/punctuation_toggle_and_config", () => {
            string test_conf = "/tmp/pace_punctuation_test_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);
            var cfg = new ConfigStore (test_conf);
            assert (!cfg.punctuation);

            var f = new TestFixture (cfg);
            assert (!f.engine.punctuation_enabled);

            // Toggle punctuation via window API
            f.window.toggle_punctuation ();
            assert (f.engine.punctuation_enabled);
            assert (cfg.punctuation);

            // Verify reloaded config
            var reloaded = new ConfigStore (test_conf);
            assert (reloaded.punctuation);

            // Toggle back
            f.window.toggle_punctuation ();
            assert (!f.engine.punctuation_enabled);
            assert (!cfg.punctuation);

            f.window.destroy ();
            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/modifiers/command_palette_punctuation_action", () => {
            var f = new TestFixture ();
            var palette = f.window.get_command_palette ();
            var items = palette.get_all_commands ();

            bool found = false;
            foreach (var item in items) {
                if (item.id == "mod-punctuation-toggle") {
                    found = true;
                    // Initial state is off
                    assert (item.active != null && !item.active ());

                    // Execute action
                    item.action ();
                    assert (f.engine.punctuation_enabled);
                    assert (item.active ());

                    // Toggle off again
                    item.action ();
                    assert (!f.engine.punctuation_enabled);
                    assert (!item.active ());
                    break;
                }
            }
            assert (found);

            f.window.destroy ();
        });

        Test.add_func ("/window/modifiers/numbers_toggle_and_config", () => {
            string test_conf = "/tmp/pace_numbers_test_%ld.ini".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_conf);
            var cfg = new ConfigStore (test_conf);

            assert (!cfg.numbers);

            var f = new TestFixture (cfg);
            assert (!f.engine.numbers_enabled);

            // Toggle numbers via window API
            f.window.toggle_numbers ();
            assert (f.engine.numbers_enabled);
            assert (cfg.numbers);

            // Verify written to disk and persists
            var reloaded = new Pace.ConfigStore (test_conf);
            assert (reloaded.numbers);

            // Toggle off
            f.window.toggle_numbers ();
            assert (!f.engine.numbers_enabled);
            assert (!cfg.numbers);

            f.window.destroy ();
            FileUtils.unlink (test_conf);
        });

        Test.add_func ("/window/modifiers/command_palette_numbers_action", () => {
            var f = new TestFixture ();
            var palette = f.window.get_command_palette ();
            var items = palette.get_all_commands ();

            bool found = false;
            foreach (var item in items) {
                if (item.id == "mod-numbers-toggle") {
                    found = true;
                    // Initial state is off
                    assert (item.active != null && !item.active ());

                    // Execute action
                    item.action ();
                    assert (f.engine.numbers_enabled);
                    assert (item.active ());

                    // Toggle off again
                    item.action ();
                    assert (!f.engine.numbers_enabled);
                    assert (!item.active ());
                    break;
                }
            }
            assert (found);

            f.window.destroy ();
        });

        Test.add_func ("/window/results/theme_change_does_not_duplicate_stats", () => {
            string test_db = "/tmp/pace_theme_dup_%ld.db".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_db);
            var store = new StatsStore (test_db);
            var f = new TestFixture (null, store);
            f.word_buttons[0].clicked (); // 10 words
            f.complete_session ();

            int count_before = 0;
            store.get_filtered_results ("all", 50, 0, out count_before);
            assert (count_before == 1);

            var tm = ThemeManager.get_default ();
            tm.set_theme_by_id ("tokyo-night");
            tm.set_theme_by_id ("dracula");
            tm.set_theme_by_id ("serika-dark");

            int count_after = 0;
            store.get_filtered_results ("all", 50, 0, out count_after);
            assert (count_after == 1);

            f.window.destroy ();
            FileUtils.unlink (test_db);
        });

        Test.add_func ("/window/results/language_and_modifiers_in_type_label", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked ();
            f.window.set_language ("english_1k");
            f.window.set_punctuation (true);
            f.window.set_numbers (true);
            f.complete_session ();

            string label = f.result_type.get_text ();
            assert (label.contains ("words 10 / english 1k"));
            assert (label.contains ("punctuation"));
            assert (label.contains ("numbers"));

            f.window.destroy ();
        });

        Test.add_func ("/window/stats/palette_toggle_from_results_and_mid_test_pause", () => {
            var f = new TestFixture ();
            f.word_buttons[0].clicked ();
            f.complete_session ();
            assert (f.stack.visible_child_name == "results");

            // Open stats from results via 's'
            f.send_key (Gdk.Key.s, 0);
            assert (f.stack.visible_child_name == "stats");

            // Close stats via Command Palette 'view-stats' -> must start fresh test, not return to completed results
            var palette = f.window.get_command_palette ();
            foreach (var item in palette.get_all_commands ()) {
                if (item.id == "view-stats") {
                    item.action ();
                    break;
                }
            }
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.IDLE);

            // Start typing, open stats mid-test, wait briefly, then return and verify elapsed time paused
            f.type_char (f.engine.words[0].text.get_char (0));
            assert (f.engine.state == EngineState.RUNNING);
            f.send_key (Gdk.Key.Tab, 0);
            var card = palette.get_first_child ();
            var search = card.get_first_child ().get_first_child ().get_next_sibling () as Gtk.Entry;
            search.text = "stats";
            f.send_key (Gdk.Key.Return, 0);
            assert (f.stack.visible_child_name == "stats");

            double elapsed_paused = f.engine.get_elapsed_seconds ();
            Thread.usleep (250000);
            assert (Math.fabs (f.engine.get_elapsed_seconds () - elapsed_paused) < 0.05);

            f.send_key (Gdk.Key.Escape, 0);
            assert (f.stack.visible_child_name == "typing");
            assert (f.engine.state == EngineState.RUNNING);
            assert (Math.fabs (f.engine.get_elapsed_seconds () - elapsed_paused) < 0.10);

            f.window.destroy ();
        });

        Test.add_func ("/window/stats/pb_isolation_by_language_and_modifiers", () => {
            string test_db = "/tmp/pace_pb_iso_%ld.db".printf ((long) GLib.get_real_time ());
            FileUtils.unlink (test_db);
            var store = new StatsStore (test_db);

            var e1 = new Engine ("english_200");
            e1.reset (TestMode.WORDS, 2);
            type_chars_engine (e1, e1.words[0].text);
            e1.handle_key (' ');
            Thread.usleep (550000);
            type_chars_engine (e1, e1.words[1].text);
            bool pb1 = false;
            assert (store.record_result (e1, out pb1));
            assert (pb1);

            var e2 = new Engine ("english_5k");
            e2.set_punctuation (true);
            e2.reset (TestMode.WORDS, 2);
            type_chars_engine (e2, e2.words[0].text);
            e2.handle_key (' ');
            Thread.usleep (550000);
            type_chars_engine (e2, e2.words[1].text);
            bool pb2 = false;
            assert (store.record_result (e2, out pb2));
            assert (pb2); // First PB for english_5k + punctuation even if slower than english_200

            var recents = store.get_recent_results (5);
            assert (recents.length == 2);
            assert (recents[0].punctuation == true);
            assert (recents[1].punctuation == false);

            FileUtils.unlink (test_db);
        });
    }

    public static int main (string[] args) {
        Adw.init ();
        Test.init (ref args);

        // Pre-initialize isolated test storage before test registrations
        FileUtils.unlink ("/tmp/pace_test_isolated.ini");
        FileUtils.unlink ("/tmp/pace_test_isolated.db");
        ConfigStore.set_default_instance (new ConfigStore ("/tmp/pace_test_isolated.ini"));
        StatsStore.set_default_instance (new StatsStore ("/tmp/pace_test_isolated.db"));

        register_all_tests ();

        int rc = Test.run ();

        // Teardown temporary test files
        FileUtils.unlink ("/tmp/pace_test_isolated.ini");
        FileUtils.unlink ("/tmp/pace_test_isolated.db");

        return rc;
    }
}
