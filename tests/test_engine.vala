/*
 * Pace Typing Engine - Comprehensive 4-Tier Automated Test Suite
 *
 * Tier 1: Feature Coverage (Keystroke matching, space commit, backspace, overflow, mode limits, WPM/accuracy math)
 * Tier 2: Boundary & Corner Cases (Empty space in IDLE, rapid space, backspacing to 0 chars, words > 20 chars, 0 errors, 100% errors, 0 elapsed time, timeout clamp)
 * Tier 3: Cross-Feature Combinations (Typo-backspace-commit cycles, TIME mode auto-extension, word limit overflow finish, mode switching)
 * Tier 4: Real-World Workload Testing (10w perfect session, 10w 95% accuracy session, 25w standard session, 15s time session, flawed session, restart cycling)
 */

using Pace;

namespace Pace.Tests {

    // Helper functions for test harness
    void type_chars (Engine engine, string s) {
        for (int i = 0; i < s.char_count (); i++) {
            engine.handle_key (s.get_char (s.index_of_nth_char (i)));
        }
    }

    void type_current_word (Engine engine) {
        var w = engine.get_current_word ();
        assert (w != null);
        type_chars (engine, w.text);
    }

    void type_typo (Engine engine) {
        var w = engine.get_current_word ();
        assert (w != null);
        long pos = w.typed.char_count ();
        unichar target = ' ';
        if (pos < w.text.char_count ()) {
            target = w.text.get_char (w.text.index_of_nth_char (pos));
        }
        unichar wrong = (target == 'z') ? 'x' : 'z';
        engine.handle_key (wrong);
    }

    bool doubles_nearly_equal (double a, double b, double epsilon = 0.05) {
        return Math.fabs (a - b) <= epsilon;
    }

    /* =========================================================================
     * TIER 1: FEATURE COVERAGE
     * ========================================================================= */

    void register_tier1_tests () {
        // --- 0. Dictionary Loading & Language Switching ---
        Test.add_func ("/tier1/dictionary/english_1k_loads_1000_words", () => {
            var engine = new Engine ();
            assert (engine.language == "english_1k");
            assert (engine.get_dictionary_size () == 1000);
        });

        Test.add_func ("/tier1/dictionary/switch_to_english_200", () => {
            var engine = new Engine ();
            engine.change_language ("english_200");
            assert (engine.language == "english_200");
            assert (engine.get_dictionary_size () == 200);
            engine.change_language ("english_1k");
            assert (engine.language == "english_1k");
            assert (engine.get_dictionary_size () == 1000);
        });

        Test.add_func ("/tier1/dictionary/switch_to_english_5k", () => {
            var engine = new Engine ();
            engine.change_language ("english_5k");
            assert (engine.language == "english_5k");
            assert (engine.get_dictionary_size () == 5000);
        });

        Test.add_func ("/tier1/dictionary/switch_to_english_10k", () => {
            var engine = new Engine ();
            engine.change_language ("english_10k");
            assert (engine.language == "english_10k");
            assert (engine.get_dictionary_size () == 9944);
        });

        // --- 1. Keystroke Matching ---
        Test.add_func ("/tier1/keystroke_matching/01_single_correct_char", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);
            unichar first_char = w.text.get_char (0);

            engine.handle_key (first_char);

            assert (engine.state == EngineState.RUNNING);
            assert (engine.total_keystrokes == 1);
            assert (engine.correct_keystrokes == 1);
            assert (engine.error_keystrokes == 0);
            assert (w.typed == first_char.to_string ());
        });

        Test.add_func ("/tier1/keystroke_matching/02_single_typo_char", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            type_typo (engine);

            assert (engine.state == EngineState.RUNNING);
            assert (engine.total_keystrokes == 1);
            assert (engine.correct_keystrokes == 0);
            assert (engine.error_keystrokes == 1);
            assert (w.typed.char_count () == 1);
        });

        Test.add_func ("/tier1/keystroke_matching/03_full_word_correct", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);
            long expected_len = w.text.char_count ();

            type_current_word (engine);

            assert (w.typed == w.text);
            assert (engine.correct_keystrokes == (int) expected_len);
            assert (engine.error_keystrokes == 0);
            assert (engine.total_keystrokes == (int) expected_len);
        });

        Test.add_func ("/tier1/keystroke_matching/04_mixed_correct_and_typos", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            // Type 1 correct, 1 typo, then next correct char
            unichar c0 = w.text.get_char (0);
            engine.handle_key (c0);
            type_typo (engine);

            assert (engine.total_keystrokes == 2);
            assert (engine.correct_keystrokes == 1);
            assert (engine.error_keystrokes == 1);
        });

        Test.add_func ("/tier1/keystroke_matching/05_text_changed_signal_emitted", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            int signals_fired = 0;
            engine.text_changed.connect (() => {
                signals_fired++;
            });

            engine.handle_key ('a');
            engine.handle_key ('b');
            engine.handle_key ('c');

            assert (signals_fired == 3);
        });

        // --- 2. Space Commit ---
        Test.add_func ("/tier1/space_commit/01_correct_word_advance", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);

            engine.handle_key (' ');

            assert (engine.current_word_index == 1);
            assert (engine.get_current_word () == engine.words[1]);
        });

        Test.add_func ("/tier1/space_commit/02_completed_flag_set", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w0 = engine.words[0];
            type_current_word (engine);

            engine.handle_key (' ');

            assert (w0.completed == true);
            assert (engine.words[1].completed == false);
        });

        Test.add_func ("/tier1/space_commit/03_word_advanced_signal_emitted", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            int captured_old = -1;
            int captured_new = -1;
            engine.word_advanced.connect ((old_idx, new_idx) => {
                captured_old = old_idx;
                captured_new = new_idx;
            });

            type_current_word (engine);
            engine.handle_key (' ');

            assert (captured_old == 0);
            assert (captured_new == 1);
        });

        Test.add_func ("/tier1/space_commit/04_partial_word_commit", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w0 = engine.words[0];
            // Type only 1 letter and commit with space
            engine.handle_key (w0.text.get_char (0));
            engine.handle_key (' ');

            assert (engine.current_word_index == 1);
            assert (w0.completed == true);
            assert (w0.typed.char_count () == 1);
        });

        Test.add_func ("/tier1/space_commit/05_last_word_completion", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 2);
            type_current_word (engine);
            engine.handle_key (' '); // commits word 0

            type_current_word (engine); // typing last word triggers completion

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.current_word_index == 2);
        });

        Test.add_func ("/tier1/space_commit/06_clean_spacebar_commit_no_false_error", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_typo (engine);
            int errors_before_space = engine.error_keystrokes;
            assert (errors_before_space == 1);

            engine.handle_key (' ');

            // Feature 2: Space commits word without charging false error (error_keystrokes++)
            assert (engine.error_keystrokes == errors_before_space);
        });

        // --- 3. Backspace ---
        Test.add_func ("/tier1/backspace/01_single_char_unwind", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            engine.handle_key (w.text.get_char (0));
            if (w.text.char_count () > 1) {
                engine.handle_key (w.text.get_char (w.text.index_of_nth_char (1)));
            } else {
                engine.handle_key ('x');
            }
            assert (w.typed.char_count () == 2);

            engine.handle_backspace (false);
            assert (w.typed.char_count () == 1);
        });

        Test.add_func ("/tier1/backspace/02_multi_char_unwind_lifo", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            engine.handle_key ('a');
            engine.handle_key ('b');
            engine.handle_key ('c');
            assert (w.typed == "abc");

            engine.handle_backspace (false);
            assert (w.typed == "ab");
            engine.handle_backspace (false);
            assert (w.typed == "a");
            engine.handle_backspace (false);
            assert (w.typed == "");
        });

        Test.add_func ("/tier1/backspace/03_typo_correction_cycle", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            // Correct first char
            engine.handle_key (w.text.get_char (0));
            // Typo second char
            type_typo (engine);
            // Backspace typo
            engine.handle_backspace (false);
            // Type correct second char if exists
            if (w.text.char_count () > 1) {
                engine.handle_key (w.text.get_char (w.text.index_of_nth_char (1)));
                assert (w.typed == w.text.substring (0, w.text.index_of_nth_char (2)));
            }
        });

        Test.add_func ("/tier1/backspace/04_ctrl_backspace_clears_word", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            type_chars (engine, "hello");
            assert (w.typed.char_count () == 5);

            engine.handle_backspace (true); // ctrl = true
            assert (w.typed == "");
        });

        Test.add_func ("/tier1/backspace/05_text_changed_signal_emitted", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            engine.handle_key ('x');

            int signals_fired = 0;
            engine.text_changed.connect (() => {
                signals_fired++;
            });

            engine.handle_backspace (false);
            assert (signals_fired == 1);
        });

        // --- 4. Overflow ---
        Test.add_func ("/tier1/overflow/01_single_overflow_char_retained", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);
            long orig_len = w.text.char_count ();

            type_current_word (engine);
            engine.handle_key ('x'); // 1 overflow character

            assert (w.typed.char_count () == orig_len + 1);
            assert (w.typed == w.text + "x");
        });

        Test.add_func ("/tier1/overflow/02_overflow_increments_error_keystroke", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            int errors_before = engine.error_keystrokes;

            engine.handle_key ('q'); // overflow char

            assert (engine.error_keystrokes == errors_before + 1);
        });

        Test.add_func ("/tier1/overflow/03_multi_char_overflow_retained", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            type_current_word (engine);
            type_chars (engine, "over");

            assert (w.typed == w.text + "over");
            assert (engine.error_keystrokes >= 4);
        });

        Test.add_func ("/tier1/overflow/04_backspace_unwinds_overflow", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            type_current_word (engine);
            engine.handle_key ('z');
            assert (w.typed == w.text + "z");

            engine.handle_backspace (false);
            assert (w.typed == w.text);
        });

        Test.add_func ("/tier1/overflow/05_ctrl_backspace_clears_overflow", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            type_current_word (engine);
            type_chars (engine, "extra");
            assert (w.typed.char_count () > w.text.char_count ());

            engine.handle_backspace (true);
            assert (w.typed == "");
        });

        // --- 5. Mode Limits ---
        Test.add_func ("/tier1/mode_limits/01_words_mode_10", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            assert (engine.mode == TestMode.WORDS);
            assert (engine.mode_limit == 10);
            assert (engine.words.length == 10);
        });

        Test.add_func ("/tier1/mode_limits/02_words_mode_25", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            assert (engine.mode == TestMode.WORDS);
            assert (engine.mode_limit == 25);
            assert (engine.words.length == 25);
        });

        Test.add_func ("/tier1/mode_limits/03_words_mode_50", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 50);
            assert (engine.mode == TestMode.WORDS);
            assert (engine.mode_limit == 50);
            assert (engine.words.length == 50);
        });

        Test.add_func ("/tier1/mode_limits/04_words_mode_100", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 100);
            assert (engine.mode == TestMode.WORDS);
            assert (engine.mode_limit == 100);
            assert (engine.words.length == 100);
        });

        Test.add_func ("/tier1/mode_limits/05_time_mode_buffer_and_limit", () => {
            var engine = new Engine ();
            engine.reset (TestMode.TIME, 15);
            assert (engine.mode == TestMode.TIME);
            assert (engine.mode_limit == 15);
            assert (engine.words.length == 80);

            engine.reset (TestMode.TIME, 30);
            assert (engine.mode_limit == 30);
            engine.reset (TestMode.TIME, 60);
            assert (engine.mode_limit == 60);
            engine.reset (TestMode.TIME, 120);
            assert (engine.mode_limit == 120);
        });

        // --- 6. Accuracy & WPM Math ---
        Test.add_func ("/tier1/accuracy_wpm_math/01_accuracy_100_percent", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            assert (engine.error_keystrokes == 0);
            assert (engine.get_accuracy () == 100.0);
        });

        Test.add_func ("/tier1/accuracy_wpm_math/02_accuracy_partial_ratio", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            // 1 correct, 1 error -> exactly 50%
            engine.handle_key (w.text.get_char (0));
            type_typo (engine);

            assert (engine.total_keystrokes == 2);
            assert (engine.correct_keystrokes == 1);
            assert (doubles_nearly_equal (engine.get_accuracy (), 50.0));
        });

        Test.add_func ("/tier1/accuracy_wpm_math/03_raw_wpm_calculation", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            Thread.usleep (550000); // 550ms

            double elapsed = engine.get_elapsed_seconds ();
            assert (elapsed >= 0.5);

            double expected_raw = (engine.total_keystrokes / 5.0) / (elapsed / 60.0);
            assert (doubles_nearly_equal (engine.get_raw_wpm (), expected_raw, 0.5));
        });

        Test.add_func ("/tier1/accuracy_wpm_math/04_net_wpm_calculation", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w0 = engine.words[0];
            type_current_word (engine);
            engine.handle_key (' '); // Commit word 0 correctly
            type_typo (engine); // Word 1 has typo -> 0 credit in Monkeytype
            Thread.usleep (550000); // 550ms

            double elapsed = engine.get_elapsed_seconds ();
            assert (elapsed >= 0.5);

            // Exact Monkeytype formula: only completed correct words (chars + space) count
            int correct_word_chars = (int) w0.text.char_count () + 1;
            double expected_net = (correct_word_chars / 5.0) / (elapsed / 60.0);
            assert (doubles_nearly_equal (engine.get_net_wpm (), expected_net, 0.5));
        });

        Test.add_func ("/tier1/accuracy_wpm_math/05_elapsed_time_monotonic", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            engine.handle_key ('a');
            Thread.usleep (520000); // 520ms
            engine.finish_test ();

            double elapsed = engine.get_elapsed_seconds ();
            assert (elapsed >= 0.50);
            assert (elapsed <= 1.50);
        });

        Test.add_func ("/tier1/accuracy_wpm_math/06_monkeytype_misspelled_word_zero_net_wpm", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            type_typo (engine); // Word 0 has typo -> 0 correct word chars
            Thread.usleep (550000); // 550ms

            double elapsed = engine.get_elapsed_seconds ();
            assert (elapsed >= 0.5);

            // In Monkeytype, a word with an uncorrected typo earns 0 Net WPM
            assert (engine.get_net_wpm () == 0.0);
            // But its characters count towards Raw WPM
            assert (engine.get_raw_wpm () > 0.0);
        });

        Test.add_func ("/tier1/accuracy_wpm_math/07_monkeytype_backspace_preserves_accuracy", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            engine.words[0] = new WordItem ("practice");
            var w0 = engine.words[0];
            // Type 4 correct characters
            for (int i = 0; i < 4; i++) {
                engine.handle_key (w0.text.get_char (w0.text.index_of_nth_char (i)));
            }
            assert (engine.get_accuracy () == 100.0);

            // Backspace 2 characters: accuracy must NOT drop in Monkeytype
            engine.handle_backspace (false);
            engine.handle_backspace (false);
            assert (engine.get_accuracy () == 100.0);

            // Retype the 2 characters correctly: still 100%
            engine.handle_key (w0.text.get_char (w0.text.index_of_nth_char (2)));
            engine.handle_key (w0.text.get_char (w0.text.index_of_nth_char (3)));
            assert (engine.get_accuracy () == 100.0);
        });

        Test.add_func ("/tier1/accuracy_wpm_math/08_monkeytype_kogasa_consistency", () => {
            // Verify kogasa mathematical mapping: cov=0 -> 100%, cov>0 smooth decline
            assert (doubles_nearly_equal (Engine.kogasa (0.0), 100.0, 0.01));
            double c1 = Engine.kogasa (0.2);
            double c2 = Engine.kogasa (0.5);
            double c3 = Engine.kogasa (1.0);
            assert (c1 > c2 && c2 > c3);
            assert (c3 >= 0.0 && c1 <= 100.0);
        });
    }

    /* =========================================================================
     * TIER 2: BOUNDARY & CORNER CASES
     * ========================================================================= */

    void register_tier2_tests () {
        // --- 1. Empty Space in IDLE ---
        Test.add_func ("/tier2/idle_space/01_empty_space_preserves_idle_state", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            assert (engine.state == EngineState.IDLE);

            engine.handle_key (' ');

            // Feature 3: Space in IDLE should NOT transition state to RUNNING
            assert (engine.state == EngineState.IDLE);
        });

        Test.add_func ("/tier2/idle_space/02_empty_space_does_not_start_timer", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            engine.handle_key (' ');

            assert (engine.start_time_us == 0);
        });

        Test.add_func ("/tier2/idle_space/03_empty_space_zero_keystroke_counts", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            engine.handle_key (' ');

            assert (engine.total_keystrokes == 0);
            assert (engine.correct_keystrokes == 0);
            assert (engine.error_keystrokes == 0);
        });

        Test.add_func ("/tier2/idle_space/04_empty_space_zero_word_index", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            engine.handle_key (' ');

            assert (engine.current_word_index == 0);
            assert (engine.words[0].completed == false);
        });

        Test.add_func ("/tier2/idle_space/05_multiple_empty_spaces_in_idle", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            for (int i = 0; i < 5; i++) {
                engine.handle_key (' ');
            }

            assert (engine.total_keystrokes == 0);
            assert (engine.current_word_index == 0);
            assert (engine.words[0].typed == "");
        });

        // --- 2. Rapid Space / Empty Space Between Words ---
        Test.add_func ("/tier2/rapid_space/01_double_space_after_word_advances_once", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);

            // Double space
            engine.handle_key (' ');
            engine.handle_key (' ');

            assert (engine.current_word_index == 1);
            assert (engine.words[1].typed == "");
        });

        Test.add_func ("/tier2/rapid_space/02_triple_space_ignored_on_empty_word", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);

            engine.handle_key (' ');
            engine.handle_key (' ');
            engine.handle_key (' ');

            assert (engine.current_word_index == 1);
            assert (engine.words[1].typed == "");
        });

        Test.add_func ("/tier2/rapid_space/03_no_keystroke_bloat_on_empty_word_space", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            engine.handle_key (' ');
            int total_after_first_space = engine.total_keystrokes;

            // Extra spaces
            engine.handle_key (' ');
            engine.handle_key (' ');

            assert (engine.total_keystrokes == total_after_first_space);
        });

        Test.add_func ("/tier2/rapid_space/04_no_error_bloat_on_empty_word_space", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            engine.handle_key (' ');
            int errors_after_first_space = engine.error_keystrokes;

            engine.handle_key (' ');
            engine.handle_key (' ');

            assert (engine.error_keystrokes == errors_after_first_space);
        });

        Test.add_func ("/tier2/rapid_space/05_space_burst_then_valid_typing", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);

            // Space burst
            engine.handle_key (' ');
            engine.handle_key (' ');
            engine.handle_key (' ');

            // Type next word
            var w1 = engine.words[1];
            type_chars (engine, w1.text);
            assert (w1.typed == w1.text);
        });

        // --- 3. Backspacing to 0 chars ---
        Test.add_func ("/tier2/backspace_zero/01_backspace_on_empty_typed", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            // Start engine with 1 key, then delete it to reach 0
            engine.handle_key ('a');
            engine.handle_backspace (false);
            assert (engine.words[0].typed == "");

            // Backspace again on empty typed string
            engine.handle_backspace (false);
            assert (engine.words[0].typed == "");
        });

        Test.add_func ("/tier2/backspace_zero/02_repeated_backspaces_on_empty", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            engine.handle_key ('a');
            engine.handle_backspace (false);

            for (int i = 0; i < 10; i++) {
                engine.handle_backspace (false);
            }
            assert (engine.words[0].typed == "");
            assert (engine.current_word_index == 0);
        });

        Test.add_func ("/tier2/backspace_zero/03_type_one_backspace_multiple", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            engine.handle_key (w.text.get_char (0));
            assert (w.typed.char_count () == 1);

            engine.handle_backspace (false);
            engine.handle_backspace (false);
            engine.handle_backspace (false);

            assert (w.typed == "");
        });

        Test.add_func ("/tier2/backspace_zero/04_ctrl_backspace_on_empty", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            engine.handle_key ('x');
            engine.handle_backspace (false);
            assert (engine.words[0].typed == "");

            engine.handle_backspace (true); // ctrl on empty
            assert (engine.words[0].typed == "");
        });

        Test.add_func ("/tier2/backspace_zero/05_retype_after_backspacing_to_zero", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            // Type 2 wrong chars, delete both, type whole word correctly
            type_typo (engine);
            type_typo (engine);
            engine.handle_backspace (false);
            engine.handle_backspace (false);
            assert (w.typed == "");

            type_current_word (engine);
            assert (w.typed == w.text);
        });

        // --- 4. Words longer than 20 chars ---
        Test.add_func ("/tier2/words_over_20_chars/01_worditem_25_chars", () => {
            string long_word = "pneumonoultramicroscopics";
            assert (long_word.char_count () == 25);
            var item = new WordItem (long_word);
            assert (item.text == long_word);
            assert (item.typed == "");
        });

        Test.add_func ("/tier2/words_over_20_chars/02_worditem_append_up_to_30_chars", () => {
            string base_word = "internationalizations";
            var item = new WordItem (base_word);
            for (int i = 0; i < 30; i++) {
                item.append_char ('x');
            }
            assert (item.typed.char_count () == 30);
        });

        Test.add_func ("/tier2/words_over_20_chars/03_worditem_backspace_from_30_to_20", () => {
            var item = new WordItem ("longwordtest");
            for (int i = 0; i < 30; i++) {
                item.append_char ('a');
            }
            assert (item.typed.char_count () == 30);

            for (int i = 0; i < 10; i++) {
                item.backspace ();
            }
            assert (item.typed.char_count () == 20);
        });

        Test.add_func ("/tier2/words_over_20_chars/04_worditem_clear_30_chars", () => {
            var item = new WordItem ("supercalifragilisticexpialidocious");
            for (int i = 0; i < 34; i++) {
                item.append_char ('q');
            }
            assert (item.typed.char_count () == 34);

            item.clear_typed ();
            assert (item.typed == "");
        });

        Test.add_func ("/tier2/words_over_20_chars/05_simulate_long_word_in_engine", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            // Replace word 0 with a 25-character word
            string long_text = "pneumonoultramicroscopics";
            engine.words[0] = new WordItem (long_text);

            type_chars (engine, long_text);
            assert (engine.words[0].typed == long_text);
            assert (engine.correct_keystrokes == 25);

            engine.handle_key (' ');
            assert (engine.current_word_index == 1);
            assert (engine.words[0].completed == true);
        });

        // --- 5. 0 Errors (100% Accuracy) ---
        Test.add_func ("/tier2/zero_errors/01_initial_state_100_percent", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            assert (engine.total_keystrokes == 0);
            assert (engine.error_keystrokes == 0);
            assert (engine.get_accuracy () == 100.0);
        });

        Test.add_func ("/tier2/zero_errors/02_after_single_correct_char", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            engine.handle_key (w.text.get_char (0));
            assert (engine.error_keystrokes == 0);
            assert (engine.get_accuracy () == 100.0);
        });

        Test.add_func ("/tier2/zero_errors/03_after_full_correct_word", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            assert (engine.error_keystrokes == 0);
            assert (engine.get_accuracy () == 100.0);
        });

        Test.add_func ("/tier2/zero_errors/04_raw_equals_net_wpm_at_zero_errors", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            Thread.usleep (550000); // 550ms

            assert (engine.error_keystrokes == 0);
            double raw = engine.get_raw_wpm ();
            double net = engine.get_net_wpm ();
            assert (raw > 0.0);
            assert (doubles_nearly_equal (raw, net));
        });

        Test.add_func ("/tier2/zero_errors/05_multiple_flawless_words", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            for (int i = 0; i < 3; i++) {
                type_current_word (engine);
                engine.handle_key (' ');
            }

            assert (engine.current_word_index == 3);
            assert (engine.error_keystrokes == 0);
            assert (engine.get_accuracy () == 100.0);
        });

        // --- 6. 100% Errors (0% Accuracy) ---
        Test.add_func ("/tier2/all_errors/01_single_typo_zero_accuracy", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            type_typo (engine);

            assert (engine.total_keystrokes == 1);
            assert (engine.correct_keystrokes == 0);
            assert (engine.error_keystrokes == 1);
            assert (engine.get_accuracy () == 0.0);
        });

        Test.add_func ("/tier2/all_errors/02_all_typos_full_word", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            for (int i = 0; i < w.text.char_count (); i++) {
                type_typo (engine);
            }

            assert (engine.correct_keystrokes == 0);
            assert (engine.error_keystrokes == (int) w.text.char_count ());
            assert (engine.get_accuracy () == 0.0);
        });

        Test.add_func ("/tier2/all_errors/03_net_wpm_zero_at_all_errors", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_typo (engine);
            Thread.usleep (550000);

            assert (engine.correct_keystrokes == 0);
            assert (engine.get_net_wpm () == 0.0);
        });

        Test.add_func ("/tier2/all_errors/04_raw_wpm_nonzero_while_net_zero", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_typo (engine);
            type_typo (engine);
            Thread.usleep (550000);

            assert (engine.get_raw_wpm () > 0.0);
            assert (engine.get_net_wpm () == 0.0);
        });

        Test.add_func ("/tier2/all_errors/05_overflow_typos_zero_accuracy", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w = engine.get_current_word ();
            assert (w != null);

            // Type word length + 5 all typos
            for (int i = 0; i < w.text.char_count () + 5; i++) {
                type_typo (engine);
            }

            assert (engine.correct_keystrokes == 0);
            assert (engine.get_accuracy () == 0.0);
        });

        // --- 7. 0 Elapsed Time (< 0.5s clamping) ---
        Test.add_func ("/tier2/zero_elapsed/01_idle_elapsed_zero", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            assert (engine.get_elapsed_seconds () == 0.0);
        });

        Test.add_func ("/tier2/zero_elapsed/02_idle_raw_wpm_zero", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            assert (engine.get_raw_wpm () == 0.0);
        });

        Test.add_func ("/tier2/zero_elapsed/03_idle_net_wpm_zero", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            assert (engine.get_net_wpm () == 0.0);
        });

        Test.add_func ("/tier2/zero_elapsed/04_sub_half_second_raw_wpm_clamped", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine); // executed in < 1ms

            // Elapsed time < 0.5s must yield 0.0 raw WPM
            assert (engine.get_elapsed_seconds () < 0.5);
            assert (engine.get_raw_wpm () == 0.0);
        });

        Test.add_func ("/tier2/zero_elapsed/05_sub_half_second_net_wpm_clamped", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);

            assert (engine.get_elapsed_seconds () < 0.5);
            assert (engine.get_net_wpm () == 0.0);
        });

        // --- 8. Timeout Clamp ---
        Test.add_func ("/tier2/timeout_clamp/01_time_mode_initial_remaining", () => {
            var engine = new Engine ();
            engine.reset (TestMode.TIME, 15);
            assert (engine.get_remaining_seconds () == 15.0);

            engine.reset (TestMode.TIME, 60);
            assert (engine.get_remaining_seconds () == 60.0);
        });

        Test.add_func ("/tier2/timeout_clamp/02_remaining_seconds_non_negative", () => {
            var engine = new Engine ();
            engine.reset (TestMode.TIME, 15);
            assert (engine.get_remaining_seconds () >= 0.0);
        });

        Test.add_func ("/tier2/timeout_clamp/03_words_mode_remaining_always_zero", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);
            assert (engine.get_remaining_seconds () == 0.0);
        });

        Test.add_func ("/tier2/timeout_clamp/04_tick_triggers_completion_at_limit", () => {
            var engine = new Engine ();
            engine.reset (TestMode.TIME, 1); // 1 second limit
            engine.handle_key ('a'); // start session
            assert (engine.state == EngineState.RUNNING);

            // Wait until elapsed >= 1.0s
            Thread.usleep (1100000); // 1.1s
            engine.tick ();

            assert (engine.state == EngineState.COMPLETED);
        });

        Test.add_func ("/tier2/timeout_clamp/05_tick_after_completion_noop", () => {
            var engine = new Engine ();
            engine.reset (TestMode.TIME, 1);
            engine.handle_key ('a');
            Thread.usleep (1100000);
            engine.tick ();
            assert (engine.state == EngineState.COMPLETED);

            // Ticking again after completion should be a clean no-op
            engine.tick ();
            assert (engine.state == EngineState.COMPLETED);
        });
    }

    /* =========================================================================
     * TIER 3: CROSS-FEATURE COMBINATIONS
     * ========================================================================= */

    void register_tier3_tests () {
        Test.add_func ("/tier3/combinations/01_typo_backspace_correction_and_commit", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var w0 = engine.words[0];
            w0.text = "practice";
            assert (w0.text.char_count () >= 2);

            // 1. Type correct first char
            engine.handle_key (w0.text.get_char (0));
            // 2. Introduce typo on second char
            type_typo (engine);
            // 3. Backspace the typo
            engine.handle_backspace (false);
            // 4. Type remaining word correctly
            for (int i = 1; i < w0.text.char_count (); i++) {
                engine.handle_key (w0.text.get_char (w0.text.index_of_nth_char (i)));
            }
            assert (w0.typed == w0.text);

            // 5. Commit with space
            engine.handle_key (' ');
            assert (engine.current_word_index == 1);
            assert (w0.completed == true);
        });

        Test.add_func ("/tier3/combinations/02_time_mode_rapid_typing_auto_extend", () => {
            var engine = new Engine ();
            engine.reset (TestMode.TIME, 30);
            assert (engine.words.length == 80);

            // Advance through 71 words (crossing threshold words.length - 10)
            for (int i = 0; i <= 70; i++) {
                type_current_word (engine);
                engine.handle_key (' ');
            }

            // Word buffer should have extended by 40 to 120
            assert (engine.words.length >= 120);
        });

        Test.add_func ("/tier3/combinations/03_word_limit_with_overflow_and_completion", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 2);

            // Word 0: type and commit
            type_current_word (engine);
            engine.handle_key (' ');
            assert (engine.current_word_index == 1);

            // Word 1: type word + 2 overflow chars
            type_current_word (engine);
            engine.handle_key ('x');
            engine.handle_key ('y');

            // Commit with space on last word
            engine.handle_key (' ');
            assert (engine.state == EngineState.COMPLETED);
        });

        Test.add_func ("/tier3/combinations/04_ctrl_backspace_full_retype_and_commit", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 5);
            var w0 = engine.words[0];

            // Type total gibberish
            type_chars (engine, "qwertyuiop");
            assert (w0.typed == "qwertyuiop");

            // Clear word via Ctrl+Backspace
            engine.handle_backspace (true);
            assert (w0.typed == "");

            // Retype correctly and commit
            type_chars (engine, w0.text);
            assert (w0.typed == w0.text);
            engine.handle_key (' ');

            assert (engine.current_word_index == 1);
            assert (w0.completed == true);
        });

        Test.add_func ("/tier3/combinations/05_mode_switching_WORDS_to_TIME_and_back", () => {
            var engine = new Engine ();
            // 1. Start in WORDS 10
            engine.reset (TestMode.WORDS, 10);
            type_current_word (engine);
            engine.handle_key (' ');
            assert (engine.current_word_index == 1);

            // 2. Switch to TIME 30
            engine.reset (TestMode.TIME, 30);
            assert (engine.mode == TestMode.TIME);
            assert (engine.mode_limit == 30);
            assert (engine.words.length == 80);
            assert (engine.current_word_index == 0);
            assert (engine.state == EngineState.IDLE);
            assert (engine.total_keystrokes == 0);

            // 3. Switch back to WORDS 25
            engine.reset (TestMode.WORDS, 25);
            assert (engine.mode == TestMode.WORDS);
            assert (engine.mode_limit == 25);
            assert (engine.words.length == 25);
            assert (engine.current_word_index == 0);
            assert (engine.state == EngineState.IDLE);
        });

        Test.add_func ("/tier3/combinations/06_rapid_interleaved_spaces_and_letters", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            // Rapidly interleave letters and spaces
            engine.handle_key ('a');
            engine.handle_key (' '); // commits 'a'
            engine.handle_key (' '); // ignored on empty word
            engine.handle_key ('b');
            engine.handle_key (' '); // commits 'b'
            engine.handle_key (' '); // ignored

            assert (engine.current_word_index == 2);
            assert (engine.words[0].completed == true);
            assert (engine.words[1].completed == true);
        });
    }

    /* =========================================================================
     * TIER 4: REAL-WORLD WORKLOAD TESTING
     * ========================================================================= */

    void register_tier4_tests () {
        Test.add_func ("/tier4/workload/01_full_10_words_perfect_session", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            for (int i = 0; i < 9; i++) {
                type_current_word (engine);
                engine.handle_key (' ');
            }
            // 10th word typed correctly triggers auto-completion
            type_current_word (engine);

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.error_keystrokes == 0);
            assert (engine.get_accuracy () == 100.0);
            for (int i = 0; i < 10; i++) {
                assert (engine.words[i].completed == true);
            }
        });

        Test.add_func ("/tier4/workload/02_full_10_words_95_accuracy_with_corrections", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            // Type 8 perfect words
            for (int i = 0; i < 8; i++) {
                type_current_word (engine);
                engine.handle_key (' ');
            }

            // Word 8: 1 typo, backspaced and corrected
            var w8 = engine.words[8];
            engine.handle_key (w8.text.get_char (0));
            type_typo (engine); // 1 error
            engine.handle_backspace (false); // corrected
            for (int i = 1; i < w8.text.char_count (); i++) {
                engine.handle_key (w8.text.get_char (w8.text.index_of_nth_char (i)));
            }
            engine.handle_key (' ');

            // Word 9 (last word): completed
            type_current_word (engine);

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.error_keystrokes >= 1);
            double acc = engine.get_accuracy ();
            assert (acc >= 90.0 && acc <= 99.0);
        });

        Test.add_func ("/tier4/workload/03_full_25_words_standard_human_session", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 25);

            for (int i = 0; i < 24; i++) {
                type_current_word (engine);
                engine.handle_key (' ');
            }
            type_current_word (engine);

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.words.length == 25);
            for (int i = 0; i < 25; i++) {
                assert (engine.words[i].completed == true);
            }
        });

        Test.add_func ("/tier4/workload/04_full_15s_time_session_with_tick", () => {
            var engine = new Engine ();
            engine.reset (TestMode.TIME, 1); // use 1s for fast automated execution

            // Start typing
            type_current_word (engine);
            engine.handle_key (' ');
            assert (engine.state == EngineState.RUNNING);

            // Wait for time to elapse and tick
            Thread.usleep (1100000); // 1.1s
            engine.tick ();

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.get_remaining_seconds () == 0.0);
        });

        Test.add_func ("/tier4/workload/05_flawed_session_unfixed_typos_commit", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 5);

            for (int i = 0; i < 4; i++) {
                // Type 1 char then 2 typos and commit
                engine.handle_key (engine.words[i].text.get_char (0));
                type_typo (engine);
                engine.handle_key (' ');
            }
            // Last word: type 1 char and commit with space
            engine.handle_key (engine.words[4].text.get_char (0));
            engine.handle_key (' ');

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.error_keystrokes >= 4);
            assert (engine.get_accuracy () < 90.0);
        });

        Test.add_func ("/tier4/workload/06_repeated_restart_and_full_run_session", () => {
            var engine = new Engine ();

            // Simulate 5 restarts mid-session
            for (int i = 0; i < 5; i++) {
                engine.reset (TestMode.WORDS, 10);
                engine.handle_key ('x');
                engine.handle_key ('y');
                assert (engine.state == EngineState.RUNNING);
            }

            // Final clean restart and full completion
            engine.reset (TestMode.WORDS, 10);
            assert (engine.state == EngineState.IDLE);
            assert (engine.total_keystrokes == 0);

            for (int i = 0; i < 9; i++) {
                type_current_word (engine);
                engine.handle_key (' ');
            }
            type_current_word (engine);

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.error_keystrokes == 0);
            assert (engine.get_accuracy () == 100.0);
        });
    }

    /* =========================================================================
     * CHARACTER BREAKDOWN SUITE (Ticket 03)
     * ========================================================================= */

    void register_character_breakdown_tests () {
        Test.add_func ("/engine/breakdown/idle_all_zero", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            var cb = engine.get_character_breakdown ();
            assert (cb.correct == 0);
            assert (cb.incorrect == 0);
            assert (cb.extra == 0);
            assert (cb.missed == 0);
        });

        Test.add_func ("/engine/breakdown/flawless_completion", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 5);

            int total_chars = 0;
            for (int i = 0; i < 5; i++) {
                total_chars += (int) engine.words[i].text.char_count ();
                type_current_word (engine);
                if (i < 4) {
                    engine.handle_key (' ');
                }
            }

            var cb = engine.get_character_breakdown ();
            assert (cb.correct == total_chars);
            assert (cb.incorrect == 0);
            assert (cb.extra == 0);
            assert (cb.missed == 0);
        });

        Test.add_func ("/engine/breakdown/mixed_typos", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 5);
            engine.words[0] = new WordItem ("practice");

            // Word 0: type 1 correct, 1 typo, then rest correct
            var w0 = engine.get_current_word ();
            assert (w0 != null && w0.text.char_count () >= 2);
            engine.handle_key (w0.text.get_char (0));
            type_typo (engine);
            for (int i = 2; i < w0.text.char_count (); i++) {
                engine.handle_key (w0.text.get_char (w0.text.index_of_nth_char (i)));
            }
            engine.handle_key (' ');

            var cb = engine.get_character_breakdown ();
            assert (cb.correct == (int) w0.text.char_count () - 1);
            assert (cb.incorrect == 1);
            assert (cb.extra == 0);
            assert (cb.missed == 0);
        });

        Test.add_func ("/engine/breakdown/overflow_characters", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 5);

            var w0 = engine.get_current_word ();
            assert (w0 != null);
            type_current_word (engine);
            // Type 3 extra characters
            engine.handle_key ('x');
            engine.handle_key ('y');
            engine.handle_key ('z');
            engine.handle_key (' ');

            var cb = engine.get_character_breakdown ();
            assert (cb.correct == (int) w0.text.char_count ());
            assert (cb.incorrect == 0);
            assert (cb.extra == 3);
            assert (cb.missed == 0);
        });

        Test.add_func ("/engine/breakdown/uncompleted_and_missed_words", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 5);
            engine.words[0] = new WordItem ("practice");
            engine.words[1] = new WordItem ("typing");

            // Word 0: type only 1 char then space (completed with missing chars)
            var w0 = engine.words[0];
            assert (w0.text.char_count () > 1);
            engine.handle_key (w0.text.get_char (0));
            engine.handle_key (' '); // commits word 0 prematurely
            int expected_missed_w0 = (int) w0.text.char_count () - 1;

            // Word 1: type 1 char but do NOT commit (uncompleted in-progress word)
            var w1 = engine.words[1];
            engine.handle_key (w1.text.get_char (0));

            // Words 2, 3, 4: untouched

            var cb = engine.get_character_breakdown ();
            assert (cb.correct == 2); // 1 from w0 + 1 from w1
            assert (cb.incorrect == 0);
            assert (cb.extra == 0);
            assert (cb.missed == expected_missed_w0); // only completed words have missed
        });
    }

    /* =========================================================================
     * OPTIMIZATION & BUFFER SUITE (Ticket 05)
     * ========================================================================= */

    void register_optimization_and_buffer_tests () {
        Test.add_func ("/engine/optimization/consistency_initial_and_zero_intervals", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);
            assert (engine.get_consistency () == 100.0);
            assert (engine.get_keystroke_intervals_count () == 0);

            // First keystroke: no interval recorded yet (last_keystroke_us becomes non-zero)
            engine.handle_key ('a');
            assert (engine.get_keystroke_intervals_count () == 0);
            assert (engine.get_consistency () == 100.0);
        });

        Test.add_func ("/engine/optimization/buffer_capacity_expansion", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 100);

            // Type 300 characters to trigger dynamic expansion beyond initial 256 capacity
            for (int i = 0; i < 300; i++) {
                engine.handle_key ('a');
            }

            // Exactly 299 intervals recorded for 300 keystrokes
            assert (engine.get_keystroke_intervals_count () == 299);
            double consistency = engine.get_consistency ();
            assert (consistency >= 0.0 && consistency <= 100.0);
        });

        Test.add_func ("/engine/optimization/buffer_reset_and_repeat", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 10);

            for (int i = 0; i < 5; i++) {
                engine.handle_key ('x');
            }
            assert (engine.get_keystroke_intervals_count () == 4);

            engine.repeat ();
            assert (engine.get_keystroke_intervals_count () == 0);
            assert (engine.get_consistency () == 100.0);

            for (int i = 0; i < 3; i++) {
                engine.handle_key ('y');
            }
            assert (engine.get_keystroke_intervals_count () == 2);

            engine.reset (TestMode.WORDS, 10);
            assert (engine.get_keystroke_intervals_count () == 0);
            assert (engine.get_consistency () == 100.0);
        });

        Test.add_func ("/engine/optimization/deduct_correct_keystrokes_single_pass", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 5);
            engine.words[0] = new WordItem ("practice");

            // Type 4 correct characters
            engine.handle_key ('p');
            engine.handle_key ('r');
            engine.handle_key ('a');
            engine.handle_key ('c');
            assert (engine.correct_keystrokes == 4);

            // Ctrl+Backspace deletes entire typed word and deducts correct keystrokes
            engine.handle_backspace (true);
            assert (engine.correct_keystrokes == 0);
            assert (engine.words[0].typed == "");

            // Type mixed: 4 correct + 3 wrong
            engine.handle_key ('p');
            engine.handle_key ('r');
            engine.handle_key ('a');
            engine.handle_key ('c');
            engine.handle_key ('z');
            engine.handle_key ('z');
            engine.handle_key ('z');
            assert (engine.correct_keystrokes == 4);

            engine.handle_backspace (true);
            assert (engine.correct_keystrokes == 0);
            assert (engine.words[0].typed == "");
        });

        Test.add_func ("/engine/optimization/breakdown_multibyte_and_linear_parity", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 5);
            engine.words[0] = new WordItem ("résumé");

            // Type "ré" correctly
            engine.handle_key ('r');
            engine.handle_key ('é');
            // Type 's' with typo 'z'
            engine.handle_key ('z');

            var cb = engine.get_character_breakdown ();
            assert (cb.correct == 2);
            assert (cb.incorrect == 1);
            assert (cb.extra == 0);
            assert (cb.missed == 0);
        });
    }

    void register_telemetry_and_practice_tests () {
        Test.add_func ("/engine/telemetry/timeline_samples_captured", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 2);
            var w0 = engine.words[0].text;
            type_chars (engine, w0);
            engine.handle_key (' ');
            var w1 = engine.words[1].text;
            type_chars (engine, w1);

            assert (engine.state == EngineState.COMPLETED);
            var tl = engine.get_timeline ();
            assert (tl.length >= 1);
            assert (tl[tl.length - 1].second >= 1);
            assert (tl[tl.length - 1].wpm >= 0.0);
        });

        Test.add_func ("/engine/telemetry/timeline_captures_partial_final_second", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 2);
            type_chars (engine, engine.words[0].text);
            engine.handle_key (' ');
            Thread.usleep (1050000);
            engine.tick ();
            Thread.usleep (150000); // ~1.20s total: rounds to 1, must still capture final sample at sec 2
            type_chars (engine, engine.words[1].text);

            assert (engine.state == EngineState.COMPLETED);
            var tl = engine.get_timeline ();
            assert (tl.length == 2);
            assert (tl[0].second == 1);
            assert (tl[1].second == 2);
        });

        Test.add_func ("/engine/practice/error_words_collected_and_started", () => {
            var engine = new Engine ();
            engine.reset (TestMode.WORDS, 3);
            var w0 = engine.words[0].text;

            // Introduce error in first word
            engine.handle_key ('z');
            type_chars (engine, w0.substring (1));
            engine.handle_key (' ');

            // Type second word perfectly
            var w1 = engine.words[1].text;
            type_chars (engine, w1);
            engine.handle_key (' ');

            var errs = engine.get_error_words ();
            assert (errs.length == 1);
            assert (errs[0] == w0);

            // Start practice words
            engine.start_practice_words (errs);
            assert (engine.mode == TestMode.WORDS);
            assert (engine.mode_limit == 1);
            assert (engine.words.length == 1);
            assert (engine.words[0].text == w0);
            assert (engine.state == EngineState.IDLE);
        });

        Test.add_func ("/engine/punctuation/word_generation_and_toggling", () => {
            var engine = new Engine ();
            assert (!engine.punctuation_enabled);
            engine.reset (TestMode.WORDS, 25);
            // Normal words: lowercase, no trailing punctuation (periods, question marks, exclamation marks)
            bool found_punc = false;
            for (int i = 0; i < engine.words.length; i++) {
                string text = engine.words[i].text;
                if (text.has_suffix (".") || text.has_suffix (",") || text.has_suffix ("?") || text.has_suffix ("!")) {
                    found_punc = true;
                    break;
                }
            }
            assert (!found_punc);

            // Enable punctuation
            engine.set_punctuation (true);
            assert (engine.punctuation_enabled);
            assert (engine.words.length == 25);

            // First word should be capitalized
            string first_word = engine.words[0].text;
            unichar c0 = first_word.get_char (0);
            assert (c0.isupper ());

            // Last word should end with period or closing quote
            string last_word = engine.words[engine.words.length - 1].text;
            assert (last_word.has_suffix (".") || last_word.has_suffix ("\"") || last_word.has_suffix ("!"));

            // Should have punctuation in generated stream
            bool has_punc = false;
            for (int i = 0; i < engine.words.length; i++) {
                string t = engine.words[i].text;
                if (t.has_suffix (".") || t.has_suffix (",") || t.has_suffix ("?") || t.has_suffix ("!") || t.has_suffix (";") || t.has_prefix ("\"")) {
                    has_punc = true;
                    break;
                }
            }
            assert (has_punc);
        });

        Test.add_func ("/engine/punctuation/english_5k_lowercase_when_punctuation_disabled", () => {
            var engine = new Engine ();
            engine.change_language ("english_5k");
            engine.set_punctuation (false);
            engine.reset (TestMode.WORDS, 100);
            for (int i = 0; i < engine.words.length; i++) {
                string word = engine.words[i].text;
                for (int c = 0; c < word.char_count (); c++) {
                    unichar ch = word.get_char (word.index_of_nth_char (c));
                    assert (!ch.isupper ());
                }
            }
        });

        Test.add_func ("/engine/punctuation/keystroke_matching_with_punctuation", () => {
            var engine = new Engine ();
            engine.set_punctuation (true);
            engine.reset (TestMode.WORDS, 10);

            // Type each word perfectly, respecting punctuation and casing
            for (int i = 0; i < 10; i++) {
                string w = engine.words[i].text;
                type_chars (engine, w);
                if (i < 9) {
                    engine.handle_key (' ');
                }
            }

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.get_accuracy () == 100.0);
            var breakdown = engine.get_character_breakdown ();
            assert (breakdown.incorrect == 0);
            assert (breakdown.missed == 0);
            assert (breakdown.extra == 0);
            assert (breakdown.correct > 0);
        });

        Test.add_func ("/engine/numbers/word_generation_and_toggling", () => {
            var engine = new Engine ();
            assert (!engine.numbers_enabled);
            engine.reset (TestMode.WORDS, 50);

            // Normal words: no digits
            bool found_digit = false;
            for (int i = 0; i < engine.words.length; i++) {
                string text = engine.words[i].text;
                for (int c = 0; c < text.length; c++) {
                    if (text.get (c).isdigit ()) {
                        found_digit = true;
                        break;
                    }
                }
            }
            assert (!found_digit);

            // Enable numbers
            engine.set_numbers (true);
            assert (engine.numbers_enabled);
            assert (engine.words.length == 50);

            // Generated stream should contain numeric tokens
            int digit_words_count = 0;
            for (int i = 0; i < engine.words.length; i++) {
                string text = engine.words[i].text;
                bool word_has_digit = false;
                for (int c = 0; c < text.length; c++) {
                    if (text.get (c).isdigit ()) {
                        word_has_digit = true;
                        break;
                    }
                }
                if (word_has_digit) {
                    digit_words_count++;
                }
            }
            // In 50 words, with an interval of ~5-10 words, should have between 3 and 12 numbers
            assert (digit_words_count >= 2);
            assert (digit_words_count < 25);

            // Disable numbers
            engine.set_numbers (false);
            assert (!engine.numbers_enabled);
            found_digit = false;
            for (int i = 0; i < engine.words.length; i++) {
                string text = engine.words[i].text;
                for (int c = 0; c < text.length; c++) {
                    if (text.get (c).isdigit ()) {
                        found_digit = true;
                        break;
                    }
                }
            }
            assert (!found_digit);
        });

        Test.add_func ("/engine/numbers/combined_with_punctuation", () => {
            var engine = new Engine ();
            engine.set_numbers (true);
            engine.set_punctuation (true);
            assert (engine.numbers_enabled);
            assert (engine.punctuation_enabled);
            engine.reset (TestMode.WORDS, 50);

            // Should have both digits and punctuation
            bool has_digits = false;
            bool has_punc = false;
            for (int i = 0; i < engine.words.length; i++) {
                string t = engine.words[i].text;
                for (int c = 0; c < t.length; c++) {
                    if (t.get (c).isdigit ()) has_digits = true;
                    if (t.get (c) == '.' || t.get (c) == ',' || t.get (c) == '?' || t.get (c) == '!' || t.get (c) == '$' || t.get (c) == '%') has_punc = true;
                }
            }
            assert (has_digits);
            assert (has_punc);

            // Last word must terminate cleanly
            string last_word = engine.words[engine.words.length - 1].text;
            assert (last_word.has_suffix (".") || last_word.has_suffix ("\"") || last_word.has_suffix ("!"));
        });

        Test.add_func ("/engine/numbers/keystroke_matching_with_numbers", () => {
            var engine = new Engine ();
            engine.set_numbers (true);
            engine.reset (TestMode.WORDS, 25);

            for (int i = 0; i < 25; i++) {
                string w = engine.words[i].text;
                type_chars (engine, w);
                if (i < 24) {
                    engine.handle_key (' ');
                }
            }

            assert (engine.state == EngineState.COMPLETED);
            assert (engine.get_accuracy () == 100.0);
            var breakdown = engine.get_character_breakdown ();
            assert (breakdown.incorrect == 0);
            assert (breakdown.missed == 0);
            assert (breakdown.extra == 0);
            assert (breakdown.correct > 0);
        });
    }

    void register_min_accuracy_tests () {
        Test.add_func ("/engine/min_accuracy/fail_when_below_threshold", () => {
            var engine = new Engine ();
            engine.min_accuracy = 90;
            engine.reset (TestMode.WORDS, 10);

            // First word: type intentional mistake
            unichar target_char = engine.words[0].text.get_char (0);
            unichar wrong_char = (target_char == 'z') ? 'x' : 'z';
            engine.handle_key (wrong_char);

            assert (engine.state == EngineState.FAILED);
            assert (engine.get_accuracy () < 90.0);

            // Additional keystrokes should be ignored when FAILED
            int old_total = engine.total_keystrokes;
            engine.handle_key ('a');
            assert (engine.total_keystrokes == old_total);

            // Repeat resets state to IDLE
            engine.repeat ();
            assert (engine.state == EngineState.IDLE);
            assert (engine.total_keystrokes == 0);
        });

        Test.add_func ("/engine/min_accuracy/passes_when_above_threshold", () => {
            var engine = new Engine ();
            engine.min_accuracy = 90;
            engine.reset (TestMode.WORDS, 1);

            // Type the word correctly
            string w0 = engine.words[0].text;
            type_chars (engine, w0);
            assert (engine.state == EngineState.COMPLETED);
            assert (engine.get_accuracy () == 100.0);
        });
    }
}

int main (string[] args) {
    GLib.Test.init (ref args);

    Pace.Tests.register_tier1_tests ();
    Pace.Tests.register_tier2_tests ();
    Pace.Tests.register_tier3_tests ();
    Pace.Tests.register_tier4_tests ();
    Pace.Tests.register_character_breakdown_tests ();
    Pace.Tests.register_optimization_and_buffer_tests ();
    Pace.Tests.register_telemetry_and_practice_tests ();
    Pace.Tests.register_min_accuracy_tests ();

    return GLib.Test.run ();
}
