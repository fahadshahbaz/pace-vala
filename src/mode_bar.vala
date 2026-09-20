namespace Pace {
    public class ModeBar : Gtk.Box {
        public const int[] WORD_LIMITS = { 10, 25, 50, 100 };
        public const int[] TIME_LIMITS = { 15, 30, 60, 120 };

        public TestMode current_mode { get; private set; default = TestMode.WORDS; }
        public int current_word_limit { get; private set; default = 25; }
        public int current_time_limit { get; private set; default = 30; }
        public bool current_punctuation { get; private set; default = false; }
        public bool current_numbers { get; private set; default = false; }

        private Gtk.Button btn_mode_words;
        private Gtk.Button btn_mode_time;
        private Gtk.Button btn_mode_zen;
        private Gtk.Button btn_modifier_punctuation;
        private Gtk.Button btn_modifier_numbers;
        private Gtk.Separator sep;
        private Gtk.Stack limits_stack;
        private Gtk.Button[] word_buttons;
        private Gtk.Button[] time_buttons;

        public signal void mode_selected (TestMode mode);
        public signal void word_limit_selected (int limit);
        public signal void time_limit_selected (int limit);
        public signal void punctuation_toggled (bool enabled);
        public signal void numbers_toggled (bool enabled);

        public ModeBar () {
            Object (
                orientation: Gtk.Orientation.HORIZONTAL,
                spacing: 12
            );
        }

        construct {
            add_css_class ("mode-capsule");
            halign = Gtk.Align.CENTER;
            margin_top = 28;

            var cat_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);

            btn_mode_words = create_mode_button ("words", "Word Count Mode", "pace-type-symbolic");
            btn_mode_words.clicked.connect (() => {
                mode_selected (TestMode.WORDS);
            });

            btn_mode_time = create_mode_button ("time", "Time Limit Mode", "pace-clock-symbolic");
            btn_mode_time.clicked.connect (() => {
                mode_selected (TestMode.TIME);
            });

            btn_mode_zen = create_mode_button ("zen", "Zen Freeform Mode", "pace-zen-symbolic");
            btn_mode_zen.clicked.connect (() => {
                mode_selected (TestMode.ZEN);
            });

            cat_box.append (btn_mode_words);
            cat_box.append (btn_mode_time);
            cat_box.append (btn_mode_zen);
            append (cat_box);

            // Separator divider
            sep = new Gtk.Separator (Gtk.Orientation.VERTICAL);
            sep.add_css_class ("mode-separator");
            sep.valign = Gtk.Align.CENTER;
            sep.height_request = 14;
            append (sep);

            // Dynamic Limits Stack
            limits_stack = new Gtk.Stack ();
            limits_stack.transition_type = Gtk.StackTransitionType.NONE;

            // Word limits: 10, 25, 50, 100
            var words_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            int num_words = WORD_LIMITS.length;
            word_buttons = new Gtk.Button[num_words];
            for (int i = 0; i < num_words; i++) {
                int limit = WORD_LIMITS[i];
                var btn = create_mode_button ("%d".printf (limit), "%d words".printf (limit));
                btn.clicked.connect (() => {
                    word_limit_selected (limit);
                });
                word_buttons[i] = btn;
                words_box.append (btn);
            }
            limits_stack.add_named (words_box, "words");

            // Time limits: 15, 30, 60, 120
            var time_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            int num_times = TIME_LIMITS.length;
            time_buttons = new Gtk.Button[num_times];
            for (int i = 0; i < num_times; i++) {
                int limit = TIME_LIMITS[i];
                var btn = create_mode_button ("%d".printf (limit), "%d seconds".printf (limit));
                btn.clicked.connect (() => {
                    time_limit_selected (limit);
                });
                time_buttons[i] = btn;
                time_box.append (btn);
            }
            limits_stack.add_named (time_box, "time");

            append (limits_stack);

            // Modifiers Separator divider
            var mod_sep = new Gtk.Separator (Gtk.Orientation.VERTICAL);
            mod_sep.add_css_class ("mode-separator");
            mod_sep.valign = Gtk.Align.CENTER;
            mod_sep.height_request = 14;
            append (mod_sep);

            // Modifiers box
            var mod_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            btn_modifier_punctuation = create_mode_button ("punctuation", "Toggle Punctuation Mode", "pace-punctuation-symbolic");
            btn_modifier_punctuation.clicked.connect (() => {
                punctuation_toggled (!current_punctuation);
            });
            mod_box.append (btn_modifier_punctuation);

            btn_modifier_numbers = create_mode_button ("numbers", "Toggle Numbers Mode", "pace-numbers-symbolic");
            btn_modifier_numbers.clicked.connect (() => {
                numbers_toggled (!current_numbers);
            });
            mod_box.append (btn_modifier_numbers);
            append (mod_box);

            update_mode_ui (current_mode, current_word_limit, current_time_limit, current_punctuation, current_numbers);
        }

        private Gtk.Button create_mode_button (string label, string tooltip, string? icon_name = null) {
            var btn = new Gtk.Button.with_label (label);
            if (icon_name != null) {
                var content = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 4);
                var icon = new Gtk.Image.from_icon_name (icon_name);
                icon.pixel_size = 14;
                content.append (icon);
                content.append (new Gtk.Label (label));
                btn.set_child (content);
            } else {
                var number = btn.get_child () as Gtk.Label;
                number.width_chars = 4;
                number.xalign = 0.5f;
            }
            // CRITICAL 4-layer focus safeguard: Spacebar during typing must never activate or focus buttons
            btn.can_focus = false;
            btn.focus_on_click = false;
            btn.tooltip_text = tooltip;
            btn.add_css_class ("flat");
            btn.add_css_class ("mode-btn");
            return btn;
        }

        public void update_mode_ui (TestMode mode, int word_limit, int time_limit, bool punctuation = false, bool numbers = false) {
            current_mode = mode;
            current_word_limit = word_limit;
            current_time_limit = time_limit;
            current_punctuation = punctuation;
            current_numbers = numbers;

            // Category Buttons Active State
            btn_mode_words.remove_css_class ("active");
            btn_mode_time.remove_css_class ("active");
            btn_mode_zen.remove_css_class ("active");

            if (current_mode == TestMode.WORDS) {
                btn_mode_words.add_css_class ("active");
                limits_stack.visible = true;
                sep.visible = true;
                limits_stack.visible_child_name = "words";
            } else if (current_mode == TestMode.TIME) {
                btn_mode_time.add_css_class ("active");
                limits_stack.visible = true;
                sep.visible = true;
                limits_stack.visible_child_name = "time";
            } else {
                btn_mode_zen.add_css_class ("active");
                limits_stack.visible = false;
                sep.visible = false;
            }

            // Word Limit Buttons Active State
            int num_words = WORD_LIMITS.length;
            for (int i = 0; i < num_words; i++) {
                if (WORD_LIMITS[i] == current_word_limit) {
                    word_buttons[i].add_css_class ("active");
                } else {
                    word_buttons[i].remove_css_class ("active");
                }
            }

            // Time Limit Buttons Active State
            int num_times = TIME_LIMITS.length;
            for (int i = 0; i < num_times; i++) {
                if (TIME_LIMITS[i] == current_time_limit) {
                    time_buttons[i].add_css_class ("active");
                } else {
                    time_buttons[i].remove_css_class ("active");
                }
            }

            // Modifier Buttons Active State
            if (current_punctuation) {
                btn_modifier_punctuation.add_css_class ("active");
            } else {
                btn_modifier_punctuation.remove_css_class ("active");
            }

            if (current_numbers) {
                btn_modifier_numbers.add_css_class ("active");
            } else {
                btn_modifier_numbers.remove_css_class ("active");
            }
        }

        public void set_idle_state (bool is_idle) {
            opacity = is_idle ? 1.0 : 0.0;
            can_target = is_idle;
        }
    }
}
