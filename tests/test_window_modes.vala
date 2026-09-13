/*
 * Pace Automated Header Mode Controls, Limit Memory & Engine Transition Test Suite
 * Adversarially tests Pace.Window mode toggles, limit retention, HUD updates,
 * focus safeguards, engine resets, and results navigation.
 */

using Pace;
using Gtk;
using Adw;
using GLib;

namespace Pace.WindowTests {

    /* =========================================================================
     * WINDOW INSPECTOR HARNESS
     * Traverses the GTK 4 widget hierarchy of Pace.Window and exposes controls
     * ========================================================================= */
    public class WindowInspector {
        public Window window;
        public Gtk.Button btn_words;
        public Gtk.Button btn_time;
        public Gtk.Stack limits_stack;
        public Gtk.Button btn_w10;
        public Gtk.Button btn_w25;
        public Gtk.Button btn_w50;
        public Gtk.Button btn_w100;
        public Gtk.Button btn_t15;
        public Gtk.Button btn_t30;
        public Gtk.Button btn_t60;
        public Gtk.Button btn_t120;
        public Gtk.Label hud_progress;
        public Canvas canvas;
        public Engine engine;
        public Gtk.Stack main_stack;
        public Gtk.Button restart_btn;

        public WindowInspector (Window win) {
            this.window = win;
            inspect ();
        }

        private void inspect () {
            // Find root box
            var root = (Gtk.Box) window.get_content ();
            assert (root != null);

            // Find HeaderBar
            Adw.HeaderBar? header = null;
            for (Gtk.Widget? c = root.get_first_child (); c != null; c = c.get_next_sibling ()) {
                if (c is Adw.HeaderBar) {
                    header = (Adw.HeaderBar) c;
                    break;
                }
            }
            assert (header != null);

            // Find capsule in title widget
            var capsule = (Gtk.Box) header.get_title_widget ();
            assert (capsule != null);
            assert (capsule.has_css_class ("mode-capsule"));

            // Category selector box (words, time)
            var cat_box = (Gtk.Box) capsule.get_first_child ();
            assert (cat_box != null);
            btn_words = (Gtk.Button) cat_box.get_first_child ();
            assert (btn_words != null && btn_words.get_label () == "words");
            btn_time = (Gtk.Button) btn_words.get_next_sibling ();
            assert (btn_time != null && btn_time.get_label () == "time");

            // Separator and limits stack
            var sep = cat_box.get_next_sibling ();
            assert (sep != null && sep is Gtk.Separator);
            limits_stack = (Gtk.Stack) sep.get_next_sibling ();
            assert (limits_stack != null);

            // Word limit buttons
            var words_box = (Gtk.Box) limits_stack.get_child_by_name ("words");
            assert (words_box != null);
            btn_w10 = (Gtk.Button) words_box.get_first_child ();
            assert (btn_w10 != null && btn_w10.get_label () == "10");
            btn_w25 = (Gtk.Button) btn_w10.get_next_sibling ();
            assert (btn_w25 != null && btn_w25.get_label () == "25");
            btn_w50 = (Gtk.Button) btn_w25.get_next_sibling ();
            assert (btn_w50 != null && btn_w50.get_label () == "50");
            btn_w100 = (Gtk.Button) btn_w50.get_next_sibling ();
            assert (btn_w100 != null && btn_w100.get_label () == "100");

            // Time limit buttons
            var time_box = (Gtk.Box) limits_stack.get_child_by_name ("time");
            assert (time_box != null);
            btn_t15 = (Gtk.Button) time_box.get_first_child ();
            assert (btn_t15 != null && btn_t15.get_label () == "15");
            btn_t30 = (Gtk.Button) btn_t15.get_next_sibling ();
            assert (btn_t30 != null && btn_t30.get_label () == "30");
            btn_t60 = (Gtk.Button) btn_t30.get_next_sibling ();
            assert (btn_t60 != null && btn_t60.get_label () == "60");
            btn_t120 = (Gtk.Button) btn_t60.get_next_sibling ();
            assert (btn_t120 != null && btn_t120.get_label () == "120");

            // Main stack (typing vs results)
            main_stack = (Gtk.Stack) header.get_next_sibling ();
            assert (main_stack != null);

            // Typing page
            var typing_page = (Gtk.Box) main_stack.get_child_by_name ("typing");
            assert (typing_page != null);

            // HUD box and label
            var hud_box = (Gtk.Box) typing_page.get_first_child ();
            assert (hud_box != null);
            hud_progress = (Gtk.Label) hud_box.get_first_child ();
            assert (hud_progress != null);
            assert (hud_progress.has_css_class ("live-hud"));

            // Canvas & Engine
            canvas = (Canvas) hud_box.get_next_sibling ();
            assert (canvas != null);
            engine = canvas.engine;
            assert (engine != null);

            // Results page & Restart Button
            var results_page = (Gtk.Box) main_stack.get_child_by_name ("results");
            assert (results_page != null);
            restart_btn = (Gtk.Button) find_widget_by_css_class (results_page, "flat-restart-button");
            assert (restart_btn != null);
        }

        public static Gtk.Widget? find_widget_by_css_class (Gtk.Widget parent, string css_class) {
            if (parent.has_css_class (css_class)) return parent;
            for (Gtk.Widget? child = parent.get_first_child (); child != null; child = child.get_next_sibling ()) {
                var found = find_widget_by_css_class (child, css_class);
                if (found != null) return found;
            }
            return null;
        }
    }

    Gtk.Widget? find_widget_by_css_class (Gtk.Widget parent, string css_class) {
        return WindowInspector.find_widget_by_css_class (parent, css_class);
    }

    /* Helper: advance word by typing text and Space */
    void advance_one_word (Engine engine) {
        var cur = engine.get_current_word ();
        assert (cur != null);
        for (int i = 0; i < cur.text.char_count (); i++) {
            engine.handle_key (cur.text.get_char (cur.text.index_of_nth_char (i)));
        }
        engine.handle_key (' ');
    }

    Adw.Application? test_app = null;

    /* Helper: create an isolated Window instance for testing */
    Window create_test_window () {
        if (test_app == null) {
            test_app = new Adw.Application ("com.github.fahadshahbaz.pace.test.modes", ApplicationFlags.NON_UNIQUE);
            try {
                test_app.register (null);
            } catch (Error e) {
                error ("Failed to register test application: %s", e.message);
            }
        }
        return new Window (test_app);
    }

    /* =========================================================================
     * TEST REGISTRATION
     * ========================================================================= */
    void register_all_tests () {

        /* Test 1: Window Widget Hierarchy & Default Mode State */
        Test.add_func ("/window/controls/initial_defaults", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            // Default category: Words
            assert (insp.btn_words.has_css_class ("active"));
            assert (!insp.btn_time.has_css_class ("active"));
            assert (insp.limits_stack.visible_child_name == "words");

            // Default word limit: 25
            assert (insp.btn_w25.has_css_class ("active"));
            assert (!insp.btn_w10.has_css_class ("active"));
            assert (!insp.btn_w50.has_css_class ("active"));
            assert (!insp.btn_w100.has_css_class ("active"));

            // Time limits should have 30 active as the stored time limit
            assert (insp.btn_t30.has_css_class ("active"));
            assert (!insp.btn_t15.has_css_class ("active"));
            assert (!insp.btn_t60.has_css_class ("active"));
            assert (!insp.btn_t120.has_css_class ("active"));

            // Default HUD label
            assert (insp.hud_progress.get_text () == "0/25");

            // Engine state
            assert (insp.engine.mode == TestMode.WORDS);
            assert (insp.engine.mode_limit == 25);
            assert (insp.engine.words.length == 25);
            assert (insp.engine.state == EngineState.IDLE);
            assert (insp.engine.current_word_index == 0);
        });

        /* Test 2: 4-Layer Focus Safeguards Audit on All Interactive Controls */
        Test.add_func ("/window/safeguards/focus_safety_audit", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            Gtk.Button[] buttons = {
                insp.btn_words, insp.btn_time,
                insp.btn_w10, insp.btn_w25, insp.btn_w50, insp.btn_w100,
                insp.btn_t15, insp.btn_t30, insp.btn_t60, insp.btn_t120,
                insp.restart_btn
            };

            for (int i = 0; i < buttons.length; i++) {
                var b = buttons[i];
                // Layer 1: can_focus must be false so keyboard Tab/arrows ignore it
                assert (b.can_focus == false);
                // Layer 2: focus_on_click must be false so mouse clicks do not steal focus
                assert (b.focus_on_click == false);
            }
        });

        /* Test 3: Select All Word Limits (10, 25, 50, 100) */
        Test.add_func ("/window/modes/select_all_word_limits", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            // Limit 10
            insp.btn_w10.clicked ();
            assert (insp.btn_w10.has_css_class ("active"));
            assert (!insp.btn_w25.has_css_class ("active"));
            assert (!insp.btn_w50.has_css_class ("active"));
            assert (!insp.btn_w100.has_css_class ("active"));
            assert (insp.limits_stack.visible_child_name == "words");
            assert (insp.engine.mode == TestMode.WORDS);
            assert (insp.engine.mode_limit == 10);
            assert (insp.engine.words.length == 10);
            assert (insp.hud_progress.get_text () == "0/10");
            assert (insp.engine.state == EngineState.IDLE);

            // Limit 25
            insp.btn_w25.clicked ();
            assert (insp.btn_w25.has_css_class ("active"));
            assert (!insp.btn_w10.has_css_class ("active"));
            assert (insp.engine.mode_limit == 25);
            assert (insp.engine.words.length == 25);
            assert (insp.hud_progress.get_text () == "0/25");

            // Limit 50
            insp.btn_w50.clicked ();
            assert (insp.btn_w50.has_css_class ("active"));
            assert (!insp.btn_w25.has_css_class ("active"));
            assert (insp.engine.mode_limit == 50);
            assert (insp.engine.words.length == 50);
            assert (insp.hud_progress.get_text () == "0/50");

            // Limit 100
            insp.btn_w100.clicked ();
            assert (insp.btn_w100.has_css_class ("active"));
            assert (!insp.btn_w50.has_css_class ("active"));
            assert (insp.engine.mode_limit == 100);
            assert (insp.engine.words.length == 100);
            assert (insp.hud_progress.get_text () == "0/100");
        });

        /* Test 4: Select All Time Limits (15, 30, 60, 120) */
        Test.add_func ("/window/modes/select_all_time_limits", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            // Switch to Time category
            insp.btn_time.clicked ();
            assert (insp.btn_time.has_css_class ("active"));
            assert (!insp.btn_words.has_css_class ("active"));
            assert (insp.limits_stack.visible_child_name == "time");
            assert (insp.engine.mode == TestMode.TIME);

            // Limit 15s
            insp.btn_t15.clicked ();
            assert (insp.btn_t15.has_css_class ("active"));
            assert (!insp.btn_t30.has_css_class ("active"));
            assert (!insp.btn_t60.has_css_class ("active"));
            assert (!insp.btn_t120.has_css_class ("active"));
            assert (insp.engine.mode_limit == 15);
            assert (insp.engine.words.length >= 80);
            assert (insp.hud_progress.get_text () == "15");

            // Limit 30s
            insp.btn_t30.clicked ();
            assert (insp.btn_t30.has_css_class ("active"));
            assert (!insp.btn_t15.has_css_class ("active"));
            assert (insp.engine.mode_limit == 30);
            assert (insp.hud_progress.get_text () == "30");

            // Limit 60s
            insp.btn_t60.clicked ();
            assert (insp.btn_t60.has_css_class ("active"));
            assert (!insp.btn_t30.has_css_class ("active"));
            assert (insp.engine.mode_limit == 60);
            assert (insp.hud_progress.get_text () == "60");

            // Limit 120s
            insp.btn_t120.clicked ();
            assert (insp.btn_t120.has_css_class ("active"));
            assert (!insp.btn_t60.has_css_class ("active"));
            assert (insp.engine.mode_limit == 120);
            assert (insp.hud_progress.get_text () == "120");
        });

        /* Test 5: Independent Limit Memory (Words 100 <-> Time 60) */
        Test.add_func ("/window/memory/independent_limit_memory_primary", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            // 1. Set Words to 100
            insp.btn_w100.clicked ();
            assert (insp.engine.mode == TestMode.WORDS);
            assert (insp.engine.mode_limit == 100);
            assert (insp.hud_progress.get_text () == "0/100");

            // 2. Switch to Time -> Should recall default Time limit 30
            insp.btn_time.clicked ();
            assert (insp.engine.mode == TestMode.TIME);
            assert (insp.engine.mode_limit == 30);
            assert (insp.hud_progress.get_text () == "30");
            assert (insp.btn_t30.has_css_class ("active"));

            // 3. Change Time limit to 60
            insp.btn_t60.clicked ();
            assert (insp.engine.mode_limit == 60);
            assert (insp.hud_progress.get_text () == "60");
            assert (insp.btn_t60.has_css_class ("active"));

            // 4. Switch back to Words -> MUST restore 100 (not default 25)!
            insp.btn_words.clicked ();
            assert (insp.engine.mode == TestMode.WORDS);
            assert (insp.engine.mode_limit == 100);
            assert (insp.hud_progress.get_text () == "0/100");
            assert (insp.btn_w100.has_css_class ("active"));
            assert (!insp.btn_w25.has_css_class ("active"));

            // 5. Switch back to Time -> MUST restore 60 (not default 30)!
            insp.btn_time.clicked ();
            assert (insp.engine.mode == TestMode.TIME);
            assert (insp.engine.mode_limit == 60);
            assert (insp.hud_progress.get_text () == "60");
            assert (insp.btn_t60.has_css_class ("active"));
            assert (!insp.btn_t30.has_css_class ("active"));
        });

        /* Test 6: Independent Limit Memory (All Combinations & Alternations) */
        Test.add_func ("/window/memory/independent_limit_memory_permutations", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            // Set Words 10, Time 120
            insp.btn_w10.clicked ();
            insp.btn_time.clicked ();
            insp.btn_t120.clicked ();

            insp.btn_words.clicked ();
            assert (insp.engine.mode_limit == 10);
            assert (insp.hud_progress.get_text () == "0/10");
            assert (insp.btn_w10.has_css_class ("active"));

            insp.btn_time.clicked ();
            assert (insp.engine.mode_limit == 120);
            assert (insp.hud_progress.get_text () == "120");
            assert (insp.btn_t120.has_css_class ("active"));

            // Set Words 50, Time 15
            insp.btn_words.clicked ();
            insp.btn_w50.clicked ();
            insp.btn_time.clicked ();
            insp.btn_t15.clicked ();

            insp.btn_words.clicked ();
            assert (insp.engine.mode_limit == 50);
            assert (insp.hud_progress.get_text () == "0/50");
            assert (insp.btn_w50.has_css_class ("active"));

            insp.btn_time.clicked ();
            assert (insp.engine.mode_limit == 15);
            assert (insp.hud_progress.get_text () == "15");
            assert (insp.btn_t15.has_css_class ("active"));
        });

        /* Test 7: Direct Limit Click Automatically Activates Target Category */
        Test.add_func ("/window/modes/direct_limit_activates_category", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            // In Words mode, click a time button directly
            assert (insp.engine.mode == TestMode.WORDS);
            insp.btn_t60.clicked ();
            assert (insp.engine.mode == TestMode.TIME);
            assert (insp.engine.mode_limit == 60);
            assert (insp.btn_time.has_css_class ("active"));
            assert (!insp.btn_words.has_css_class ("active"));
            assert (insp.limits_stack.visible_child_name == "time");
            assert (insp.hud_progress.get_text () == "60");

            // In Time mode, click a word button directly
            insp.btn_w50.clicked ();
            assert (insp.engine.mode == TestMode.WORDS);
            assert (insp.engine.mode_limit == 50);
            assert (insp.btn_words.has_css_class ("active"));
            assert (!insp.btn_time.has_css_class ("active"));
            assert (insp.limits_stack.visible_child_name == "words");
            assert (insp.hud_progress.get_text () == "0/50");
        });

        /* Test 8: Engine Reset & Reshuffling Upon Limit Change */
        Test.add_func ("/window/engine/reset_on_limit_change", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            // Advance 2 words
            advance_one_word (insp.engine);
            advance_one_word (insp.engine);
            assert (insp.engine.state == EngineState.RUNNING);
            assert (insp.engine.current_word_index == 2);
            assert (insp.engine.total_keystrokes > 0);
            assert (insp.hud_progress.get_text () == "2/25");

            // Change limit to 50 -> must reset engine completely
            insp.btn_w50.clicked ();
            assert (insp.engine.state == EngineState.IDLE);
            assert (insp.engine.current_word_index == 0);
            assert (insp.engine.total_keystrokes == 0);
            assert (insp.engine.correct_keystrokes == 0);
            assert (insp.engine.error_keystrokes == 0);
            assert (insp.engine.words.length == 50);
            assert (insp.hud_progress.get_text () == "0/50");
        });

        /* Test 9: Engine Reset & Reshuffling Upon Mode Change */
        Test.add_func ("/window/engine/reset_on_mode_change", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            advance_one_word (insp.engine);
            assert (insp.engine.state == EngineState.RUNNING);

            // Switch to Time mode -> must reset engine completely
            insp.btn_time.clicked ();
            assert (insp.engine.state == EngineState.IDLE);
            assert (insp.engine.current_word_index == 0);
            assert (insp.engine.total_keystrokes == 0);
            assert (insp.engine.mode == TestMode.TIME);
            assert (insp.hud_progress.get_text () == "30");
        });

        /* Test 10: Wordlist Reshuffling on Same-Limit Re-Selection */
        Test.add_func ("/window/engine/wordlist_reshuffle_on_reselect", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            // Capture initial words
            string[] words1 = new string[insp.engine.words.length];
            for (int i = 0; i < insp.engine.words.length; i++) {
                words1[i] = insp.engine.words[i].text;
            }

            // Re-click same limit button (25)
            insp.btn_w25.clicked ();
            assert (insp.engine.words.length == 25);

            string[] words2 = new string[insp.engine.words.length];
            int identical_count = 0;
            for (int i = 0; i < insp.engine.words.length; i++) {
                words2[i] = insp.engine.words[i].text;
                if (words1[i] == words2[i]) {
                    identical_count++;
                }
            }

            // In a dictionary of 200 words, having all 25 identical in order is virtually impossible
            assert (identical_count < 25);
        });

        /* Test 11: Live HUD Updates When Words Advance */
        Test.add_func ("/window/hud/live_word_advance_updates", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            insp.btn_w10.clicked ();
            assert (insp.hud_progress.get_text () == "0/10");

            advance_one_word (insp.engine);
            assert (insp.hud_progress.get_text () == "1/10");

            advance_one_word (insp.engine);
            assert (insp.hud_progress.get_text () == "2/10");

            advance_one_word (insp.engine);
            assert (insp.hud_progress.get_text () == "3/10");

            advance_one_word (insp.engine);
            assert (insp.hud_progress.get_text () == "4/10");
        });

        /* Test 12: Live HUD Updates When Backspacing Over Word Boundary */
        Test.add_func ("/window/hud/live_word_backspace_boundary_updates", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            insp.btn_w10.clicked ();
            assert (insp.hud_progress.get_text () == "0/10");

            // Advance word 0
            advance_one_word (insp.engine);
            assert (insp.hud_progress.get_text () == "1/10");

            // Type mistyped word 1 and space
            insp.engine.handle_key ('x');
            insp.engine.handle_key ('y');
            insp.engine.handle_key ('z');
            insp.engine.handle_key (' '); // commits word 1 with typo!

            assert (insp.engine.current_word_index == 2);
            assert (insp.hud_progress.get_text () == "2/10");

            // Backspace on empty word 2: should jump back into word 1!
            insp.engine.handle_backspace (false);
            assert (insp.engine.current_word_index == 1);
            assert (insp.hud_progress.get_text () == "1/10");
        });

        /* Test 13: Live HUD Updates in Time Mode */
        Test.add_func ("/window/hud/time_mode_hud_updates", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            insp.btn_time.clicked ();
            insp.btn_t30.clicked ();
            assert (insp.hud_progress.get_text () == "30");

            // Typing a char starts the test and monotonic timer
            insp.engine.handle_key ('a');
            assert (insp.engine.state == EngineState.RUNNING);

            // Tick engine and verify HUD reflects remaining seconds
            insp.engine.tick ();
            int rem = (int) Math.ceil (insp.engine.get_remaining_seconds ());
            assert (rem <= 30 && rem >= 0);
            assert (insp.hud_progress.get_text () == "%d".printf (rem));
        });

        /* Test 14: Results View Navigation and Mode Change Recovery */
        Test.add_func ("/window/results/mode_switch_from_results_view", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            insp.btn_w10.clicked ();
            assert (insp.main_stack.visible_child_name == "typing");

            // Complete all 10 words to trigger results view
            for (int i = 0; i < 10; i++) {
                advance_one_word (insp.engine);
            }

            assert (insp.engine.state == EngineState.COMPLETED);
            assert (insp.main_stack.visible_child_name == "results");

            // While on results page, user clicks a mode button (Words 25)
            insp.btn_w25.clicked ();

            // Must immediately switch back to typing page!
            assert (insp.main_stack.visible_child_name == "typing");
            assert (insp.engine.state == EngineState.IDLE);
            assert (insp.engine.mode_limit == 25);
            assert (insp.hud_progress.get_text () == "0/25");

            // Complete again
            for (int i = 0; i < 25; i++) {
                advance_one_word (insp.engine);
            }
            assert (insp.engine.state == EngineState.COMPLETED);
            assert (insp.main_stack.visible_child_name == "results");

            // While on results page, user clicks Time mode
            insp.btn_time.clicked ();
            assert (insp.main_stack.visible_child_name == "typing");
            assert (insp.engine.state == EngineState.IDLE);
            assert (insp.engine.mode == TestMode.TIME);
            assert (insp.hud_progress.get_text () == "30");
        });

        /* Test 15: Restart Button from Results View */
        Test.add_func ("/window/results/restart_button_recovery", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            insp.btn_w10.clicked ();
            for (int i = 0; i < 10; i++) {
                advance_one_word (insp.engine);
            }

            assert (insp.main_stack.visible_child_name == "results");

            // Click restart button
            insp.restart_btn.clicked ();

            assert (insp.main_stack.visible_child_name == "typing");
            assert (insp.engine.state == EngineState.IDLE);
            assert (insp.engine.current_word_index == 0);
            assert (insp.hud_progress.get_text () == "0/10");
        });

        /* Test 16: 100-Iteration Random Limit & Mode Thrashing Invariant Stress Test */
        Test.add_func ("/window/stress/rapid_mode_limit_thrashing_100x", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            int[] word_opts = { 10, 25, 50, 100 };
            int[] time_opts = { 15, 30, 60, 120 };
            Gtk.Button[] w_btns = { insp.btn_w10, insp.btn_w25, insp.btn_w50, insp.btn_w100 };
            Gtk.Button[] t_btns = { insp.btn_t15, insp.btn_t30, insp.btn_t60, insp.btn_t120 };

            int expected_w_limit = 25;
            int expected_t_limit = 30;
            TestMode expected_mode = TestMode.WORDS;

            for (int iter = 0; iter < 100; iter++) {
                int action = Random.int_range (0, 4);

                switch (action) {
                    case 0: // Select random word limit
                        int w_idx = Random.int_range (0, 4);
                        expected_w_limit = word_opts[w_idx];
                        expected_mode = TestMode.WORDS;
                        w_btns[w_idx].clicked ();
                        break;

                    case 1: // Select random time limit
                        int t_idx = Random.int_range (0, 4);
                        expected_t_limit = time_opts[t_idx];
                        expected_mode = TestMode.TIME;
                        t_btns[t_idx].clicked ();
                        break;

                    case 2: // Switch to words category
                        expected_mode = TestMode.WORDS;
                        insp.btn_words.clicked ();
                        break;

                    case 3: // Switch to time category
                        expected_mode = TestMode.TIME;
                        insp.btn_time.clicked ();
                        break;
                }

                // Invariants must hold strictly at every single step!
                assert (insp.engine.mode == expected_mode);
                if (expected_mode == TestMode.WORDS) {
                    assert (insp.engine.mode_limit == expected_w_limit);
                    assert (insp.engine.words.length == expected_w_limit);
                    assert (insp.limits_stack.visible_child_name == "words");
                    assert (insp.hud_progress.get_text () == "0/%d".printf (expected_w_limit));
                } else {
                    assert (insp.engine.mode_limit == expected_t_limit);
                    assert (insp.engine.words.length >= 80);
                    assert (insp.limits_stack.visible_child_name == "time");
                    assert (insp.hud_progress.get_text () == "%d".printf (expected_t_limit));
                }
                assert (insp.engine.state == EngineState.IDLE);
                assert (insp.engine.current_word_index == 0);
            }
        });

        /* Test 17: Focus Clearing Invariant on Button Clicks */
        Test.add_func ("/window/safeguards/focus_cleared_on_actions", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            Gtk.Button[] test_buttons = {
                insp.btn_words, insp.btn_time,
                insp.btn_w10, insp.btn_w25, insp.btn_w50, insp.btn_w100,
                insp.btn_t15, insp.btn_t30, insp.btn_t60, insp.btn_t120,
                insp.restart_btn
            };

            for (int i = 0; i < test_buttons.length; i++) {
                test_buttons[i].clicked ();
                // Crucial focus invariant: win.get_focus() must be null
                assert (win.get_focus () == null);
            }
        });

        /* Test 18: Results Page Character Breakdown Accuracy (Words Mode) */
        Test.add_func ("/window/results/breakdown_accuracy_words_mode", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            insp.btn_w10.clicked ();

            // Type 8 perfect words
            for (int i = 0; i < 8; i++) {
                advance_one_word (insp.engine);
            }

            // Word 8: 1 typo, then space
            var w8 = insp.engine.get_current_word ();
            assert (w8 != null);
            insp.engine.handle_key ('z'); // typo
            for (int i = 1; i < w8.text.char_count (); i++) {
                insp.engine.handle_key (w8.text.get_char (w8.text.index_of_nth_char (i)));
            }
            insp.engine.handle_key (' '); // commit with 1 typo

            // Word 9: perfect word to finish 10-word test
            advance_one_word (insp.engine);

            assert (insp.engine.state == EngineState.COMPLETED);
            assert (insp.main_stack.visible_child_name == "results");

            // Inspect results view labels
            var results_page = (Gtk.Box) insp.main_stack.get_child_by_name ("results");
            assert (results_page != null);

            var wpm_lbl = (Gtk.Label) find_widget_by_css_class (results_page, "wpm-hero");
            assert (wpm_lbl != null);
            int wpm_val = int.parse (wpm_lbl.get_text ());
            assert (wpm_val >= 0);

            var acc_lbl = (Gtk.Label) find_widget_by_css_class (results_page, "acc-hero-val");
            assert (acc_lbl != null);
            string acc_text = acc_lbl.get_text ();
            assert (acc_text.has_suffix ("%"));
        });

        /* Test 19: Time Mode Test Completion and Results Display */
        Test.add_func ("/window/results/time_mode_completion_metrics", () => {
            var win = create_test_window ();
            var insp = new WindowInspector (win);

            insp.btn_time.clicked ();
            insp.btn_t15.clicked ();
            assert (insp.engine.mode_limit == 15);

            // Type a character to start test
            insp.engine.handle_key ('a');
            assert (insp.engine.state == EngineState.RUNNING);

            // Force finish test
            insp.engine.finish_test ();
            assert (insp.engine.state == EngineState.COMPLETED);
            assert (insp.main_stack.visible_child_name == "results");

            // Check that elapsed time matches 15s limit
            assert (insp.engine.get_elapsed_seconds () == 15.0);
        });
    }

    public static int main (string[] args) {
        Adw.init ();
        Test.init (ref args);

        register_all_tests ();

        return Test.run ();
    }
}
