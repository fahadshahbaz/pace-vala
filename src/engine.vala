namespace Pace {
    public enum TestMode {
        WORDS,
        TIME
    }

    public enum EngineState {
        IDLE,
        RUNNING,
        COMPLETED,
        FAILED
    }

    public class WordItem : Object {
        public string text { get; construct set; }
        public string typed { get; set; default = ""; }
        public bool completed { get; set; default = false; }
        public bool had_error { get; set; default = false; }

        public WordItem (string text) {
            Object (text: text);
        }

        public bool is_perfect () {
            return typed == text;
        }

        public void append_char (unichar c) {
            typed += c.to_string ();
        }

        public void backspace () {
            long len = typed.char_count ();
            if (len > 0) {
                int byte_idx = typed.index_of_nth_char (len - 1);
                typed = typed.substring (0, byte_idx);
            }
        }

        public void clear_typed () {
            typed = "";
        }

        public bool has_overflow () {
            return typed.char_count () > text.char_count ();
        }

        public string get_overflow_string () {
            long text_len = text.char_count ();
            long typed_len = typed.char_count ();
            if (typed_len > text_len) {
                int byte_offset = typed.index_of_nth_char (text_len);
                return typed.substring (byte_offset);
            }
            return "";
        }
    }

    public struct CharacterBreakdown {
        public int correct;
        public int incorrect;
        public int extra;
        public int missed;
    }

    public class TimelineSample : Object {
        public int second { get; construct set; }
        public double wpm { get; construct set; }
        public double raw_wpm { get; construct set; }
        public int errors { get; construct set; }

        public TimelineSample (int second, double wpm, double raw_wpm, int errors) {
            Object (
                second: second,
                wpm: wpm,
                raw_wpm: raw_wpm,
                errors: errors
            );
        }
    }

    public class Engine : Object {
        public TestMode mode { get; set; default = TestMode.WORDS; }
        public int mode_limit { get; set; default = 25; }
        public int min_accuracy { get; set; default = 0; }
        public EngineState state { get; private set; default = EngineState.IDLE; }
        public bool is_practice { get; private set; default = false; }

        public GenericArray<WordItem> words { get; private set; }
        public int current_word_index { get; private set; default = 0; }

        public int64 start_time_us { get; private set; default = 0; }
        public int64 end_time_us { get; private set; default = 0; }
        private int64 paused_at_us = 0;

        public int total_keystrokes { get; private set; default = 0; }
        public int correct_keystrokes { get; private set; default = 0; }
        public int error_keystrokes { get; private set; default = 0; }

        // Monkeytype accuracy tracking (character insertion events)
        public int acc_correct_keystrokes { get; private set; default = 0; }
        public int acc_incorrect_keystrokes { get; private set; default = 0; }

        private static string[] fallback_dict = { "the", "quick", "brown", "fox", "jumps", "over", "lazy", "dog" };
        private unowned string[] dictionary;

        public signal void state_changed (EngineState new_state);
        public signal void word_advanced (int old_index, int new_index);
        public signal void text_changed ();
        public signal void completed ();

        public string language { get; private set; default = "english_1k"; }
        public bool punctuation_enabled { get; private set; default = false; }
        public bool numbers_enabled { get; private set; default = false; }

        private double last_keystroke_us = 0;
        private double[] keystroke_intervals = new double[256];
        private int keystroke_intervals_count = 0;

        private GenericArray<TimelineSample> timeline;
        private GenericArray<double?> raw_per_second;
        private int chars_in_current_second = 0;
        private int last_sampled_second = 0;
        private int errors_in_current_second = 0;

        // Punctuation & number generation tracking state
        private bool next_word_capitalize = true;
        private int sentence_word_count = 0;
        private bool open_quote = false;
        private int words_since_last_number = 0;

        private class DictCache {
            public string[] words;
            public DictCache (owned string[] words) {
                this.words = (owned) words;
            }
        }

        private const string[] SUPPORTED_LANGUAGES = {
            "english_200", "english_1k", "english_5k", "english_10k"
        };
        private static DictCache?[] cached_dicts = new DictCache?[4];

        public Engine (string initial_language = "english_1k") {
            if (find_language_index (initial_language) >= 0) {
                language = initial_language;
            }
            words = new GenericArray<WordItem> ();
            timeline = new GenericArray<TimelineSample> ();
            raw_per_second = new GenericArray<double?> ();
            load_dictionary ();
        }

        private static int find_language_index (string lang) {
            for (int i = 0; i < (int) SUPPORTED_LANGUAGES.length; i++) {
                if (SUPPORTED_LANGUAGES[i] == lang) return i;
            }
            return -1;
        }

        public void set_punctuation (bool enabled, bool should_reset = true) {
            if (punctuation_enabled == enabled) return;
            punctuation_enabled = enabled;
            if (should_reset) reset (mode, mode_limit);
        }

        public void set_numbers (bool enabled, bool should_reset = true) {
            if (numbers_enabled == enabled) return;
            numbers_enabled = enabled;
            if (should_reset) reset (mode, mode_limit);
        }

        public void change_language (string lang, bool should_reset = true) {
            if (find_language_index (lang) < 0) return;
            if (language == lang && dictionary != null && dictionary.length > 0) return;
            language = lang;
            load_dictionary ();
            if (should_reset) reset (mode, mode_limit);
        }

        public int get_dictionary_size () {
            return dictionary.length;
        }

        private void load_dictionary () {
            int lang_idx = find_language_index (language);
            if (lang_idx < 0) lang_idx = 1; // english_1k

            if (cached_dicts[lang_idx] != null) {
                dictionary = cached_dicts[lang_idx].words;
                return;
            }

            try {
                string res_path = "/com/github/fahadshahbaz/pace/words/%s.txt".printf (SUPPORTED_LANGUAGES[lang_idx]);
                var bytes = resources_lookup_data (res_path, ResourceLookupFlags.NONE);
                size_t size = bytes.get_size ();
                unowned uint8[] data = bytes.get_data ();
                string text = ((string) data)[0:(long) size];
                string[] lines = text.split ("\n");
                GenericArray<string> clean = new GenericArray<string> ();
                foreach (var w in lines) {
                    string trimmed = w.strip ();
                    if (trimmed.length > 0) {
                        clean.add (trimmed);
                    }
                }
                var loaded = new string[clean.length];
                for (int i = 0; i < clean.length; i++) {
                    loaded[i] = clean[i];
                }
                cached_dicts[lang_idx] = new DictCache ((owned) loaded);
                dictionary = cached_dicts[lang_idx].words;
            } catch (Error e) {
                warning ("Failed to load embedded dictionary: %s", e.message);
                dictionary = fallback_dict;
            }
        }

        private string generate_number_token () {
            if (punctuation_enabled) {
                int style = Random.int_range (0, 10);
                if (style == 0) {
                    // Currency (e.g. $25)
                    int amount = Random.int_range (1, 100);
                    return "$%d".printf (amount);
                } else if (style == 1) {
                    // Percentage (e.g. 50%)
                    int pct = Random.int_range (1, 100);
                    return "%d%%".printf (pct);
                } else if (style == 2) {
                    // Thousands with comma (e.g. 10,000)
                    int thousands = Random.int_range (1, 99);
                    int hundreds = Random.int_range (0, 1000);
                    return "%d,%03d".printf (thousands, hundreds);
                } else if (style == 3) {
                    // Decimal (e.g. 3.14)
                    int whole = Random.int_range (1, 50);
                    int dec = Random.int_range (1, 99);
                    return "%d.%02d".printf (whole, dec);
                }
            }

            int r = Random.int_range (0, 10);
            if (r < 4) {
                // 1-2 digits (1 to 99)
                return "%d".printf (Random.int_range (1, 100));
            } else if (r < 7) {
                // 3 digits (100 to 999)
                return "%d".printf (Random.int_range (100, 1000));
            } else if (r < 9) {
                // 4-digit numbers / years (1950 to 2030)
                return "%d".printf (Random.int_range (1950, 2030));
            } else {
                // Round numbers
                int[] rounds = { 10, 20, 50, 100, 200, 500, 1000 };
                return "%d".printf (rounds[Random.int_range (0, rounds.length)]);
            }
        }

        private static string random_sentence_terminator () {
            int term_p = Random.int_range (0, 10);
            if (term_p < 7) return ".";
            if (term_p < 9) return "?";
            return "!";
        }

        private string format_word_punctuated (string base_word, bool is_last_word) {
            string w = base_word;
            sentence_word_count++;

            // 1. Capitalization: if beginning of test or sentence, capitalize
            if (next_word_capitalize) {
                if (w.length > 0) {
                    unichar first_char = w.get_char (0);
                    if (first_char.isalpha ()) {
                        int first_char_bytes = w.index_of_nth_char (1);
                        string rest = (first_char_bytes < w.length) ? w.substring (first_char_bytes) : "";
                        w = first_char.to_string ().up () + rest;
                        next_word_capitalize = false;
                    }
                }
            }

            // 2. Open quote check (~4% chance if not already open and sentence has room)
            if (!open_quote && sentence_word_count >= 2 && !is_last_word && Random.int_range (0, 25) == 0) {
                open_quote = true;
                w = "\"" + w;
            }

            // 3. Sentence terminator or mid-sentence punctuation
            if (is_last_word) {
                // Last word must terminate sentence
                if (open_quote) {
                    w += "\"";
                    open_quote = false;
                }
                if (!w.has_suffix (".") && !w.has_suffix ("?") && !w.has_suffix ("!")) {
                    w += ".";
                }
                next_word_capitalize = true;
                sentence_word_count = 0;
            } else if (open_quote && sentence_word_count >= 3 && Random.int_range (0, 3) == 0) {
                // Close quote and terminate sentence
                w += "\"" + random_sentence_terminator ();
                open_quote = false;
                next_word_capitalize = true;
                sentence_word_count = 0;
            } else if (sentence_word_count >= 4) {
                // Potential sentence terminator (~22% chance) or mid-sentence pause (~18% chance)
                int r = Random.int_range (0, 100);
                if (r < 22) {
                    // End sentence
                    if (!w.has_suffix (".") && !w.has_suffix ("?") && !w.has_suffix ("!")) {
                        w += random_sentence_terminator ();
                        next_word_capitalize = true;
                        sentence_word_count = 0;
                    }
                } else if (r < 40) {
                    // Mid-sentence punctuation: comma, semicolon, hyphen
                    if (!w.has_suffix (",") && !w.has_suffix (";") && !w.has_suffix ("-") &&
                        !w.has_suffix (".") && !w.has_suffix ("?") && !w.has_suffix ("!") && !w.has_suffix ("%")) {
                        int mid_type = Random.int_range (0, 10);
                        if (mid_type < 7) {
                            w += ",";
                        } else if (mid_type < 9) {
                            w += ";";
                        } else {
                            w += "-";
                        }
                    }
                }
            }

            return w;
        }

        private void reset_session_state () {
            state = EngineState.IDLE;
            current_word_index = 0;
            start_time_us = 0;
            end_time_us = 0;
            paused_at_us = 0;
            total_keystrokes = 0;
            correct_keystrokes = 0;
            error_keystrokes = 0;
            acc_correct_keystrokes = 0;
            acc_incorrect_keystrokes = 0;

            last_keystroke_us = 0;
            keystroke_intervals_count = 0;
            timeline = new GenericArray<TimelineSample> ();
            raw_per_second = new GenericArray<double?> ();
            chars_in_current_second = 0;
            last_sampled_second = 0;
            errors_in_current_second = 0;
        }

        private void append_generated_words (int count, bool allow_number_on_first, bool terminate_last) {
            if (dictionary.length == 0) return;

            string last_word = words.length > 0 ? words[words.length - 1].text : "";
            for (int i = 0; i < count; i++) {
                string pick = "";
                bool is_number = false;
                if (numbers_enabled) {
                    words_since_last_number++;
                    if ((allow_number_on_first || i > 0) && words_since_last_number >= 5 &&
                        (Random.int_range (0, 4) == 0 || words_since_last_number >= 9)) {
                        is_number = true;
                        words_since_last_number = 0;
                    }
                }

                if (is_number) {
                    pick = generate_number_token ();
                } else {
                    do {
                        int idx = Random.int_range (0, dictionary.length);
                        pick = dictionary[idx];
                        if (!punctuation_enabled && pick == "I") {
                            continue;
                        }
                    } while (pick == last_word && dictionary.length > 1);
                }

                last_word = pick;
                bool is_last = terminate_last && (i == count - 1);
                string final_text = punctuation_enabled ? format_word_punctuated (pick, is_last) : pick.down ();
                words.add (new WordItem (final_text));
            }
        }

        public void reset (TestMode mode = TestMode.WORDS, int limit = 25) {
            this.mode = mode;
            this.mode_limit = limit;
            this.is_practice = false;
            reset_session_state ();

            next_word_capitalize = true;
            sentence_word_count = 0;
            open_quote = false;
            words_since_last_number = 0;

            words = new GenericArray<WordItem> ();
            int count = (mode == TestMode.WORDS) ? limit : 80;
            append_generated_words (count, false, true);

            state_changed (state);
            text_changed ();
        }

        public void repeat () {
            reset_session_state ();
            for (int i = 0; i < words.length; i++) {
                words[i].typed = "";
                words[i].completed = false;
                words[i].had_error = false;
            }
            state_changed (state);
            text_changed ();
        }

        public WordItem? get_current_word () {
            if (current_word_index >= 0 && current_word_index < words.length) {
                return words[current_word_index];
            }
            return null;
        }

        private bool check_min_accuracy_failed () {
            int total_acc = acc_correct_keystrokes + acc_incorrect_keystrokes;
            if (min_accuracy > 0 && total_acc > 0 && get_accuracy () < (double) min_accuracy) {
                fail_test ();
                return true;
            }
            return false;
        }

        public void handle_key (unichar c) {
            if (state == EngineState.COMPLETED || state == EngineState.FAILED) return;

            if (mode == TestMode.TIME && state == EngineState.RUNNING) {
                int64 now = GLib.get_monotonic_time ();
                if ((now - start_time_us) >= ((int64) mode_limit * 1000000)) {
                    finish_test ();
                    return;
                }
            }

            if (state == EngineState.IDLE) {
                if (c == ' ') return;
                state = EngineState.RUNNING;
                start_time_us = GLib.get_monotonic_time ();
                state_changed (state);
            }

            var current = get_current_word ();
            if (current == null) return;

            if (c == ' ') {
                if (current.typed.length > 0) {
                    chars_in_current_second++;
                    total_keystrokes++;
                    if (current.typed == current.text) {
                        correct_keystrokes++;
                        acc_correct_keystrokes++;
                    } else {
                        acc_incorrect_keystrokes++;
                    }
                    if (check_min_accuracy_failed ()) return;
                    commit_word_and_advance ();
                }
                return;
            }

            chars_in_current_second++;
            long current_char_pos = current.typed.char_count ();

            total_keystrokes++;
            if (current_char_pos < current.text.char_count ()) {
                unichar target_char = current.text.get_char (current.text.index_of_nth_char (current_char_pos));
                if (c == target_char) {
                    correct_keystrokes++;
                    acc_correct_keystrokes++;
                } else {
                    error_keystrokes++;
                    errors_in_current_second++;
                    acc_incorrect_keystrokes++;
                    current.had_error = true;
                }
            } else {
                error_keystrokes++;
                errors_in_current_second++;
                acc_incorrect_keystrokes++;
                current.had_error = true;
            }

            current.append_char (c);
            int64 now = GLib.get_monotonic_time ();
            if (last_keystroke_us != 0) {
                if (keystroke_intervals_count >= keystroke_intervals.length) {
                    keystroke_intervals.resize (keystroke_intervals.length * 2);
                }
                keystroke_intervals[keystroke_intervals_count++] = (now - last_keystroke_us) / 1000000.0;
            }
            last_keystroke_us = now;
            text_changed ();

            if (check_min_accuracy_failed ()) return;

            if (mode == TestMode.WORDS && current_word_index == mode_limit - 1) {
                if (current.typed == current.text) {
                    commit_word_and_advance ();
                }
            }
        }

        private void deduct_correct_keystrokes (WordItem item) {
            int typed_idx = 0;
            int text_idx = 0;
            unichar tc = 0;
            unichar target_c = 0;

            while (item.typed.get_next_char (ref typed_idx, out tc) &&
                   item.text.get_next_char (ref text_idx, out target_c)) {
                if (tc == target_c && correct_keystrokes > 0) {
                    correct_keystrokes--;
                }
            }
        }

        public void handle_backspace (bool ctrl = false) {
            if (state != EngineState.RUNNING) return;

            if (mode == TestMode.TIME) {
                int64 now = GLib.get_monotonic_time ();
                if ((now - start_time_us) >= ((int64) mode_limit * 1000000)) {
                    finish_test ();
                    return;
                }
            }

            var current = get_current_word ();
            if (current == null) return;

            if (current.typed.length > 0) {
                if (ctrl) {
                    deduct_correct_keystrokes (current);
                    current.clear_typed ();
                } else {
                    long len = current.typed.char_count ();
                    long text_len = current.text.char_count ();
                    long char_idx = len - 1;

                    if (char_idx < text_len) {
                        unichar typed_c = current.typed.get_char (current.typed.index_of_nth_char (char_idx));
                        unichar target_c = current.text.get_char (current.text.index_of_nth_char (char_idx));
                        if (typed_c == target_c && correct_keystrokes > 0) {
                            correct_keystrokes--;
                        }
                    }
                    current.backspace ();
                }
                text_changed ();
            } else if (current_word_index > 0) {
                var prev = words[current_word_index - 1];
                if (!prev.is_perfect ()) {
                    int old_index = current_word_index;
                    current_word_index--;
                    prev.completed = false;

                    if (ctrl) {
                        deduct_correct_keystrokes (prev);
                        prev.clear_typed ();
                    }

                    word_advanced (old_index, current_word_index);
                    text_changed ();
                }
            }
        }

        private void commit_word_and_advance () {
            var current = get_current_word ();
            if (current != null) {
                current.completed = true;
            }

            int old_index = current_word_index;
            current_word_index++;
            word_advanced (old_index, current_word_index);

            if (mode == TestMode.WORDS && current_word_index >= mode_limit) {
                finish_test ();
            } else if (mode == TestMode.TIME && current_word_index >= words.length - 10) {
                extend_words (40);
            }

            text_changed ();
        }

        private void extend_words (int additional) {
            append_generated_words (additional, true, false);
        }

        private void record_timeline_sample (int second, double interval) {
            double burst_raw = Math.round (calculate_wpm ((double) chars_in_current_second, interval));
            raw_per_second.add (burst_raw);
            timeline.add (new TimelineSample (
                second,
                get_net_wpm (),
                get_raw_wpm (),
                errors_in_current_second
            ));
            chars_in_current_second = 0;
            errors_in_current_second = 0;
        }

        public void tick () {
            if (state != EngineState.RUNNING) return;

            double elapsed = get_elapsed_seconds ();
            int current_sec = (int) Math.floor (elapsed);
            while (last_sampled_second < current_sec) {
                last_sampled_second++;
                record_timeline_sample (last_sampled_second, 1.0);
            }

            if (mode == TestMode.TIME) {
                int64 now = GLib.get_monotonic_time ();
                if ((now - start_time_us) >= ((int64) mode_limit * 1000000)) {
                    finish_test ();
                }
            }
        }

        public void fail_test () {
            if (state != EngineState.RUNNING) return;
            state = EngineState.FAILED;
            end_time_us = GLib.get_monotonic_time ();
            state_changed (state);
            text_changed ();
        }

        public void finish_test () {
            if (state == EngineState.COMPLETED || state == EngineState.FAILED) return;
            if (mode == TestMode.TIME) {
                end_time_us = start_time_us + ((int64) mode_limit * 1000000);
            } else {
                end_time_us = GLib.get_monotonic_time ();
            }
            state = EngineState.COMPLETED;

            double elapsed = get_elapsed_seconds ();
            int final_sec = (mode == TestMode.TIME) ? mode_limit : int.max (1, (int) Math.ceil (elapsed));
            bool has_unrecorded = (chars_in_current_second > 0 || errors_in_current_second > 0 || (elapsed - (double) last_sampled_second) >= 0.05);
            if (timeline.length == 0 || (timeline[timeline.length - 1].second < final_sec && has_unrecorded)) {
                double interval = elapsed - (double) last_sampled_second;
                if (interval < 0.1) interval = 1.0;
                record_timeline_sample (final_sec, interval);
            }

            state_changed (state);
            completed ();
        }

        public void pause () {
            if (state == EngineState.RUNNING && paused_at_us == 0) {
                paused_at_us = GLib.get_monotonic_time ();
            }
        }

        public void resume () {
            if (state == EngineState.RUNNING && paused_at_us != 0) {
                int64 now = GLib.get_monotonic_time ();
                int64 paused_delta = now - paused_at_us;
                if (paused_delta > 0) {
                    start_time_us += paused_delta;
                    if (last_keystroke_us != 0) {
                        last_keystroke_us += (double) paused_delta;
                    }
                }
                paused_at_us = 0;
            }
        }

        public double get_elapsed_seconds () {
            if (state == EngineState.IDLE) return 0.0;
            if (mode == TestMode.TIME && state == EngineState.COMPLETED) {
                return (double) mode_limit;
            }
            int64 target = (state == EngineState.COMPLETED) ? end_time_us
                : ((paused_at_us != 0) ? paused_at_us : GLib.get_monotonic_time ());
            double elapsed = (target - start_time_us) / 1000000.0;
            if (mode == TestMode.TIME && elapsed >= (double) mode_limit) {
                return (double) mode_limit;
            }
            return elapsed;
        }

        public double get_remaining_seconds () {
            if (mode != TestMode.TIME) return 0.0;
            if (state == EngineState.COMPLETED) return 0.0;
            double remaining = (double) mode_limit - get_elapsed_seconds ();
            return remaining > 0.0 ? remaining : 0.0;
        }

        public static double calculate_wpm (double char_count, double duration_seconds) {
            if (duration_seconds <= 0.0) return 0.0;
            return (char_count / 5.0) / (duration_seconds / 60.0);
        }

        public static double kogasa (double cov) {
            if (cov < 0.0) return 100.0;
            double x = cov + Math.pow (cov, 3) / 3.0 + Math.pow (cov, 5) / 5.0;
            double res = 100.0 * (1.0 - Math.tanh (x));
            if (res > 100.0) return 100.0;
            if (res < 0.0 || Math.isnan (res) != 0) return 0.0;
            return res;
        }

        private static double compute_consistency_from_values (double[] values, int count, double zero_mean_default) {
            if (count < 2) return zero_mean_default;
            double sum = 0.0;
            for (int i = 0; i < count; i++) {
                sum += values[i];
            }
            double mean = sum / count;
            if (mean <= 0.0001) return zero_mean_default;

            double variance = 0.0;
            for (int i = 0; i < count; i++) {
                double diff = values[i] - mean;
                variance += diff * diff;
            }
            variance /= count;
            double stddev = Math.sqrt (variance);
            double cov = stddev / mean;
            return Math.round (kogasa (cov) * 100.0) / 100.0;
        }

        public double get_consistency () {
            if (raw_per_second.length >= 2) {
                var vals = new double[raw_per_second.length];
                for (int i = 0; i < (int) raw_per_second.length; i++) {
                    vals[i] = raw_per_second[i];
                }
                return compute_consistency_from_values (vals, (int) raw_per_second.length, 0.0);
            }

            return compute_consistency_from_values (keystroke_intervals, keystroke_intervals_count, 100.0);
        }

        public int get_keystroke_intervals_count () {
            return keystroke_intervals_count;
        }

        public int get_correct_word_chars () {
            int chars = 0;

            for (int w = 0; w < (int) words.length; w++) {
                var item = words[w];
                bool is_current = (w == current_word_index);

                if (!item.completed && !is_current) continue;
                if (is_current && !item.completed && item.typed.length == 0) continue;

                bool is_last_word = (w == (int) words.length - 1) || (mode == TestMode.WORDS && w == mode_limit - 1);

                if (item.completed) {
                    if (item.typed == item.text) {
                        int space_char = (is_last_word && mode == TestMode.WORDS) ? 0 : 1;
                        chars += (int) item.text.char_count () + space_char;
                    }
                } else if (is_current) {
                    if (item.text.has_prefix (item.typed)) {
                        chars += (int) item.typed.char_count ();
                    }
                }
            }
            return chars;
        }

        public int get_raw_word_chars () {
            int chars = 0;
            for (int w = 0; w < (int) words.length; w++) {
                var item = words[w];
                bool is_current = (w == current_word_index);

                if (!item.completed && !is_current) continue;
                if (is_current && !item.completed && item.typed.length == 0) continue;

                bool is_last_word = (w == (int) words.length - 1) || (mode == TestMode.WORDS && w == mode_limit - 1);

                if (item.completed) {
                    int space_char = (is_last_word && mode == TestMode.WORDS) ? 0 : 1;
                    chars += (int) item.typed.char_count () + space_char;
                } else if (is_current) {
                    chars += (int) item.typed.char_count ();
                }
            }
            return chars;
        }

        public double get_raw_wpm () {
            double secs = get_elapsed_seconds ();
            if (secs < 0.5) return 0.0;
            int raw_chars = get_raw_word_chars ();
            return calculate_wpm ((double) raw_chars, secs);
        }

        public double get_net_wpm () {
            double secs = get_elapsed_seconds ();
            if (secs < 0.5) return 0.0;
            int correct_chars = get_correct_word_chars ();
            double wpm = calculate_wpm ((double) correct_chars, secs);
            return wpm > 0.0 ? wpm : 0.0;
        }

        public double get_accuracy () {
            int total = acc_correct_keystrokes + acc_incorrect_keystrokes;
            if (total == 0) return 100.0;
            double acc = ((double) acc_correct_keystrokes / (double) total) * 100.0;
            return (acc > 100.0) ? 100.0 : (acc < 0.0 ? 0.0 : acc);
        }

        public CharacterBreakdown get_character_breakdown () {
            var breakdown = CharacterBreakdown ();
            breakdown.correct = 0;
            breakdown.incorrect = 0;
            breakdown.extra = 0;
            breakdown.missed = 0;

            for (int w = 0; w < (int) words.length; w++) {
                var item = words[w];
                if (!item.completed && item.typed.length == 0) {
                    continue;
                }

                long text_len = item.text.char_count ();
                long typed_len = item.typed.char_count ();
                int typed_idx = 0;
                int text_idx = 0;
                unichar tc = 0;
                unichar target_c = 0;

                while (item.typed.get_next_char (ref typed_idx, out tc) &&
                       item.text.get_next_char (ref text_idx, out target_c)) {
                    if (tc == target_c) {
                        breakdown.correct++;
                    } else {
                        breakdown.incorrect++;
                    }
                }

                if (typed_len > text_len) {
                    breakdown.extra += (int) (typed_len - text_len);
                } else if (item.completed && typed_len < text_len) {
                    breakdown.missed += (int) (text_len - typed_len);
                }
            }

            return breakdown;
        }

        public unowned GenericArray<TimelineSample> get_timeline () {
            return timeline;
        }

        public GenericArray<string> get_error_words () {
            var error_words = new GenericArray<string> ();
            for (int i = 0; i < (int) words.length; i++) {
                var item = words[i];
                if (item.had_error || (item.completed && !item.is_perfect ())) {
                    error_words.add (item.text);
                }
            }
            return error_words;
        }

        public void start_practice_words (GenericArray<string> practice_words) {
            if (practice_words.length == 0) return;
            this.mode = TestMode.WORDS;
            this.mode_limit = (int) practice_words.length;
            this.is_practice = true;
            reset_session_state ();

            words = new GenericArray<WordItem> ();
            for (int i = 0; i < (int) practice_words.length; i++) {
                words.add (new WordItem (practice_words[i]));
            }

            state_changed (state);
            text_changed ();
        }
    }
}
