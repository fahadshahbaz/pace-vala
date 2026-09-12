namespace Pace {
    public enum TestMode {
        WORDS,
        TIME
    }

    public enum EngineState {
        IDLE,
        RUNNING,
        COMPLETED
    }

    public class WordItem : Object {
        public string text { get; construct set; }
        public string typed { get; set; default = ""; }
        public bool completed { get; set; default = false; }

        public WordItem (string text) {
            Object (text: text);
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
    }

    public class Engine : Object {
        public TestMode mode { get; set; default = TestMode.WORDS; }
        public int mode_limit { get; set; default = 25; }
        public EngineState state { get; private set; default = EngineState.IDLE; }

        public GenericArray<WordItem> words { get; private set; }
        public int current_word_index { get; private set; default = 0; }

        public int64 start_time_us { get; private set; default = 0; }
        public int64 end_time_us { get; private set; default = 0; }

        public int total_keystrokes { get; private set; default = 0; }
        public int correct_keystrokes { get; private set; default = 0; }
        public int error_keystrokes { get; private set; default = 0; }

        private string[] dictionary;

        public signal void state_changed (EngineState new_state);
        public signal void word_advanced (int old_index, int new_index);
        public signal void text_changed ();
        public signal void completed ();

        public Engine () {
            words = new GenericArray<WordItem> ();
            load_dictionary ();
        }

        private void load_dictionary () {
            try {
                var bytes = resources_lookup_data (
                    "/com/github/fahadshahbaz/pace/words/english_200.txt",
                    ResourceLookupFlags.NONE
                );
                string text = (string) bytes.get_data ();
                string[] lines = text.split ("\n");
                GenericArray<string> clean = new GenericArray<string> ();
                foreach (var w in lines) {
                    string trimmed = w.strip ();
                    if (trimmed.length > 0) {
                        clean.add (trimmed);
                    }
                }
                dictionary = new string[clean.length];
                for (int i = 0; i < clean.length; i++) {
                    dictionary[i] = clean[i];
                }
            } catch (Error e) {
                warning ("Failed to load embedded dictionary: %s", e.message);
                dictionary = { "the", "quick", "brown", "fox", "jumps", "over", "lazy", "dog" };
            }
        }

        public void reset (TestMode mode = TestMode.WORDS, int limit = 25) {
            this.mode = mode;
            this.mode_limit = limit;
            state = EngineState.IDLE;
            current_word_index = 0;
            start_time_us = 0;
            end_time_us = 0;
            total_keystrokes = 0;
            correct_keystrokes = 0;
            error_keystrokes = 0;

            words = new GenericArray<WordItem> ();

            int count = (mode == TestMode.WORDS) ? limit : 80;
            if (dictionary.length == 0) return;

            string last_word = "";
            for (int i = 0; i < count; i++) {
                string pick = "";
                do {
                    int idx = Random.int_range (0, dictionary.length);
                    pick = dictionary[idx];
                } while (pick == last_word && dictionary.length > 1);

                last_word = pick;
                words.add (new WordItem (pick));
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

        public void handle_key (unichar c) {
            if (state == EngineState.COMPLETED) return;

            if (state == EngineState.IDLE) {
                state = EngineState.RUNNING;
                start_time_us = GLib.get_monotonic_time ();
                state_changed (state);
            }

            var current = get_current_word ();
            if (current == null) return;

            if (c == ' ') {
                if (current.typed.length > 0) {
                    total_keystrokes++;
                    if (current.typed == current.text) {
                        correct_keystrokes++;
                    } else {
                        error_keystrokes++;
                    }
                    commit_word_and_advance ();
                }
                return;
            }

            total_keystrokes++;
            long current_char_pos = current.typed.char_count ();
            if (current_char_pos < current.text.char_count ()) {
                unichar target_char = current.text.get_char (current.text.index_of_nth_char (current_char_pos));
                if (c == target_char) {
                    correct_keystrokes++;
                } else {
                    error_keystrokes++;
                }
            } else {
                error_keystrokes++;
            }

            current.append_char (c);
            text_changed ();

            if (mode == TestMode.WORDS && current_word_index == mode_limit - 1) {
                if (current.typed == current.text) {
                    commit_word_and_advance ();
                }
            }
        }

        public void handle_backspace (bool ctrl) {
            if (state != EngineState.RUNNING) return;

            var current = get_current_word ();
            if (current == null) return;

            if (ctrl) {
                current.clear_typed ();
            } else {
                current.backspace ();
            }
            text_changed ();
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
            string last_word = words.length > 0 ? words[words.length - 1].text : "";
            for (int i = 0; i < additional; i++) {
                string pick = "";
                do {
                    int idx = Random.int_range (0, dictionary.length);
                    pick = dictionary[idx];
                } while (pick == last_word && dictionary.length > 1);

                last_word = pick;
                words.add (new WordItem (pick));
            }
        }

        public void tick () {
            if (state != EngineState.RUNNING) return;

            if (mode == TestMode.TIME) {
                int64 now = GLib.get_monotonic_time ();
                double elapsed = (now - start_time_us) / 1000000.0;
                if (elapsed >= (double) mode_limit) {
                    finish_test ();
                }
            }
        }

        public void finish_test () {
            if (state == EngineState.COMPLETED) return;
            end_time_us = GLib.get_monotonic_time ();
            state = EngineState.COMPLETED;
            state_changed (state);
            completed ();
        }

        public double get_elapsed_seconds () {
            if (state == EngineState.IDLE) return 0.0;
            int64 target = (state == EngineState.COMPLETED) ? end_time_us : GLib.get_monotonic_time ();
            return (target - start_time_us) / 1000000.0;
        }

        public double get_remaining_seconds () {
            if (mode != TestMode.TIME) return 0.0;
            double remaining = (double) mode_limit - get_elapsed_seconds ();
            return remaining > 0 ? remaining : 0.0;
        }

        public double get_raw_wpm () {
            double secs = get_elapsed_seconds ();
            if (secs < 0.5) return 0.0;
            return (total_keystrokes / 5.0) / (secs / 60.0);
        }

        public double get_net_wpm () {
            double secs = get_elapsed_seconds ();
            if (secs < 0.5) return 0.0;
            double wpm = (correct_keystrokes / 5.0) / (secs / 60.0);
            return wpm >= 0 ? wpm : 0.0;
        }

        public double get_accuracy () {
            if (total_keystrokes == 0) return 100.0;
            double acc = ((double) correct_keystrokes / (double) total_keystrokes) * 100.0;
            return (acc > 100.0) ? 100.0 : (acc < 0.0 ? 0.0 : acc);
        }
    }
}
