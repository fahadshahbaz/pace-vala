[CCode (cname = "gtk_style_context_add_provider_for_display", cheader_filename = "gtk/gtk.h")]
extern void style_context_add_provider_for_display (Gdk.Display display, Gtk.StyleProvider provider, uint priority);

namespace Pace {
    public class Window : Adw.ApplicationWindow {
        private Engine engine;
        private Canvas canvas;

        private Gtk.Stack stack;
        private Gtk.Label hud_progress;
        private Gtk.Overlay overlay;
        private CommandPalette command_palette;
        private Gtk.CssProvider theme_provider;

        // Header Mode Control State
        private TestMode current_mode = TestMode.WORDS;
        private int current_word_limit = 25;
        private int current_time_limit = 30;

        // Header Mode Control Widgets
        private Gtk.Button btn_mode_words;
        private Gtk.Button btn_mode_time;
        private Gtk.Stack limits_stack;
        private Gtk.Button[] word_buttons;
        private Gtk.Button[] time_buttons;

        private const int[] WORD_LIMITS = { 10, 25, 50, 100 };
        private const int[] TIME_LIMITS = { 15, 30, 60, 120 };

        // Flat typography results elements
        private Gtk.Label result_wpm_value;
        private Gtk.Label result_acc_value;
        private Gtk.Label result_type_value;
        private Gtk.Label result_raw_value;
        private Gtk.Label result_chars_value;
        private Gtk.Label result_time_value;

        private uint timer_source_id = 0;

        public Window (Adw.Application app) {
            Object (
                application: app,
                title: "pace",
                default_width: 1000,
                default_height: 600
            );

            // 1. Force Modern Libadwaita Dark Theme
            Adw.StyleManager.get_default ().color_scheme = Adw.ColorScheme.FORCE_DARK;
            add_css_class ("pace-window");

            engine = new Engine ();
            canvas = new Canvas (engine);

            setup_css ();
            setup_ui ();
            setup_input ();

            engine.state_changed.connect (on_engine_state_changed);
            engine.text_updated.connect (update_hud);

            // Start in default 25-word mode
            engine.reset (TestMode.WORDS, 25);
            update_mode_ui ();
            update_hud ();
        }

        private void setup_css () {
            var provider = new Gtk.CssProvider ();

            // Try loading from data/style.css file if available
            var file = File.new_for_path ("data/style.css");
            if (file.query_exists ()) {
                provider.load_from_file (file);
            } else {
                provider.load_from_string ("""
                    @define-color canvas_bg #1e1e1e;
                    @define-color caret_gold #e2b714;
                    @define-color caret_lime #98c379;
                    @define-color text_correct #e6e6e6;
                    @define-color text_error #e06c75;
                    @define-color text_overflow #ca4754;
                    @define-color text_muted #646669;
                    @define-color text_subtle #7f849c;

                    window.pace-window,
                    .pace-window {
                        background-color: #1e1e1e;
                        color: #e6e6e6;
                    }

                    .pace-window headerbar {
                        background-color: transparent;
                        border: none;
                        box-shadow: none;
                        min-height: 48px;
                    }

                    .pace-window headerbar:backdrop {
                        background-color: transparent;
                    }

                    .mode-capsule {
                        background-color: #2c2e31;
                        border-radius: 8px;
                        padding: 3px 6px;
                        margin-top: 24px;
                        margin-bottom: 8px;
                    }

                    .mode-separator {
                        background-color: #44474a;
                        margin: 4px 6px;
                        min-width: 1px;
                    }

                    .mode-btn,
                    .mode-pill {
                        color: #646669;
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 13px;
                        font-weight: 600;
                        padding: 4px 10px;
                        min-height: 28px;
                        border-radius: 6px;
                        background: transparent;
                        border: none;
                        box-shadow: none;
                        transition: color 150ms ease, background-color 150ms ease;
                    }

                    .mode-btn:hover,
                    .mode-pill:hover {
                        color: #d1d0c5;
                        background-color: rgba(255, 255, 255, 0.05);
                    }

                    .mode-btn.active,
                    .mode-pill.active {
                        color: #e2b714;
                        font-weight: 700;
                        background-color: rgba(226, 183, 20, 0.12);
                    }

                    .mode-btn:focus,
                    .mode-btn:focus-visible,
                    .mode-pill:focus,
                    .mode-pill:focus-visible {
                        outline: none;
                        box-shadow: none;
                    }

                    .live-hud,
                    .hud-accent,
                    .ghost-hud {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 32px;
                        font-weight: 800;
                        color: #e2b714;
                        letter-spacing: 0.5px;
                    }

                    /* Keycap Badges & Footer Keyboard Hints */
                    .keycap {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 11px;
                        font-weight: 700;
                        color: #9399b2;
                        background-color: #2c2e31;
                        border: 1px solid rgba(255, 255, 255, 0.08);
                        border-radius: 4px;
                        padding: 2px 7px;
                    }

                    .footer-hints {
                        opacity: 0.75;
                    }

                    .hint-text {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 12px;
                        font-weight: 500;
                        color: #646669;
                        letter-spacing: 0.5px;
                    }

                    .hero-lbl,
                    .wpm-hero-label {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 16px;
                        font-weight: 500;
                        color: #646669;
                        text-transform: lowercase;
                        letter-spacing: 0.5px;
                        margin-bottom: 2px;
                    }

                    .wpm-hero,
                    .wpm-hero-val,
                    .acc-hero-val {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 64px;
                        font-weight: 800;
                        color: #e2b714;
                        letter-spacing: -1px;
                    }

                    .results-stats-row {
                        margin-top: 16px;
                        margin-bottom: 20px;
                    }

                    .stat-block {
                        background: transparent;
                        border: none;
                        box-shadow: none;
                        padding: 0;
                    }

                    .stat-lbl {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 15px;
                        font-weight: 500;
                        color: #646669;
                        text-transform: lowercase;
                        letter-spacing: 0.5px;
                        margin-bottom: 2px;
                    }

                    .stat-val {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 32px;
                        font-weight: 700;
                        color: #e2b714;
                        letter-spacing: -0.5px;
                    }

                    .stat-sublbl {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 12px;
                        font-weight: 500;
                        color: #646669;
                        letter-spacing: 0.5px;
                        margin-top: 2px;
                    }

                    .icon-action-btn {
                        background: transparent;
                        border: none;
                        box-shadow: none;
                        color: #646669;
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 24px;
                        font-weight: 700;
                        padding: 6px 14px;
                        border-radius: 6px;
                        transition: color 150ms ease, transform 120ms ease;
                    }

                    .icon-action-btn:hover {
                        color: #e2b714;
                        background: transparent;
                        transform: scale(1.2);
                    }

                    .icon-action-btn:active {
                        color: #ffd700;
                        transform: scale(0.92);
                    }

                    .icon-action-btn:focus,
                    .icon-action-btn:focus-visible {
                        outline: none;
                        box-shadow: none;
                    }

                    .results-hint {
                        font-family: 'Adwaita Mono', monospace;
                        font-size: 12px;
                        color: #646669;
                        opacity: 0.7;
                    }
                """);
            }

            style_context_add_provider_for_display (
                Gdk.Display.get_default (),
                provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            );

            theme_provider = new Gtk.CssProvider ();
            style_context_add_provider_for_display (
                Gdk.Display.get_default (),
                theme_provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 10
            );

            var tm = ThemeManager.get_default ();
            tm.theme_changed.connect (on_theme_changed);
            apply_theme (tm.current_theme);
        }

        private void on_theme_changed (Theme theme) {
            apply_theme (theme);
        }

        private void apply_theme (Theme theme) {
            theme_provider.load_from_string (theme.to_css ());
            canvas.set_theme (theme);
        }

        private Gtk.Button create_mode_button (string label, string tooltip) {
            var btn = new Gtk.Button.with_label (label);
            // CRITICAL 4-layer focus safeguard: Spacebar during typing must never activate or focus buttons
            btn.can_focus = false;
            btn.focus_on_click = false;
            btn.tooltip_text = tooltip;
            btn.add_css_class ("flat");
            btn.add_css_class ("mode-btn");
            return btn;
        }

        private Gtk.Widget build_header_controls () {
            var capsule = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 4);
            capsule.add_css_class ("mode-capsule");
            capsule.margin_top = 24;
            capsule.margin_bottom = 8;

            // Category selector (words, time)
            var cat_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 2);
            cat_box.add_css_class ("linked");

            btn_mode_words = create_mode_button ("words", "Word Count Mode");
            btn_mode_words.clicked.connect (() => {
                set_mode (TestMode.WORDS);
            });

            btn_mode_time = create_mode_button ("time", "Time Limit Mode");
            btn_mode_time.clicked.connect (() => {
                set_mode (TestMode.TIME);
            });

            cat_box.append (btn_mode_words);
            cat_box.append (btn_mode_time);
            capsule.append (cat_box);

            // Separator divider
            var sep = new Gtk.Separator (Gtk.Orientation.VERTICAL);
            sep.add_css_class ("mode-separator");
            capsule.append (sep);

            // Dynamic Limits Stack
            limits_stack = new Gtk.Stack ();
            limits_stack.transition_type = Gtk.StackTransitionType.NONE;

            // Word limits: 10, 25, 50, 100
            var words_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 2);
            words_box.add_css_class ("linked");
            int num_words = WORD_LIMITS.length;
            word_buttons = new Gtk.Button[num_words];
            for (int i = 0; i < num_words; i++) {
                int limit = WORD_LIMITS[i];
                var btn = create_mode_button ("%d".printf (limit), "%d words".printf (limit));
                btn.clicked.connect (() => {
                    set_word_limit (limit);
                });
                word_buttons[i] = btn;
                words_box.append (btn);
            }
            limits_stack.add_named (words_box, "words");

            // Time limits: 15, 30, 60, 120
            var time_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 2);
            time_box.add_css_class ("linked");
            int num_times = TIME_LIMITS.length;
            time_buttons = new Gtk.Button[num_times];
            for (int i = 0; i < num_times; i++) {
                int limit = TIME_LIMITS[i];
                var btn = create_mode_button ("%d".printf (limit), "%d seconds".printf (limit));
                btn.clicked.connect (() => {
                    set_time_limit (limit);
                });
                time_buttons[i] = btn;
                time_box.append (btn);
            }
            limits_stack.add_named (time_box, "time");

            capsule.append (limits_stack);

            update_mode_ui ();
            return capsule;
        }

        private void set_mode (TestMode mode) {
            current_mode = mode;
            int limit = (mode == TestMode.WORDS) ? current_word_limit : current_time_limit;
            stop_timer_tick ();
            engine.reset (current_mode, limit);
            switch_to_typing ();
            update_mode_ui ();
            update_hud ();
            this.set_focus (null);
        }

        private void set_word_limit (int limit) {
            current_word_limit = limit;
            current_mode = TestMode.WORDS;
            stop_timer_tick ();
            engine.reset (TestMode.WORDS, limit);
            switch_to_typing ();
            update_mode_ui ();
            update_hud ();
            this.set_focus (null);
        }

        private void set_time_limit (int limit) {
            current_time_limit = limit;
            current_mode = TestMode.TIME;
            stop_timer_tick ();
            engine.reset (TestMode.TIME, limit);
            switch_to_typing ();
            update_mode_ui ();
            update_hud ();
            this.set_focus (null);
        }

        private void update_mode_ui () {
            // Category Buttons Active State
            if (current_mode == TestMode.WORDS) {
                btn_mode_words.add_css_class ("active");
                btn_mode_time.remove_css_class ("active");
                limits_stack.visible_child_name = "words";
            } else {
                btn_mode_words.remove_css_class ("active");
                btn_mode_time.add_css_class ("active");
                limits_stack.visible_child_name = "time";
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
        }

        private void setup_ui () {
            var root = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);

            // Headerbar with Monkeytype Mode Controls Capsule
            var header = new Adw.HeaderBar ();
            header.set_title_widget (build_header_controls ());
            root.append (header);

            // Stack for switching between Typing Canvas and Flat Results
            stack = new Gtk.Stack ();
            stack.transition_type = Gtk.StackTransitionType.CROSSFADE;
            stack.transition_duration = 250;
            stack.vexpand = true;
            stack.hexpand = true;

            // Page 1: Typing View (Centered Monkeytype Arena)
            var typing_page = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            typing_page.valign = Gtk.Align.CENTER;
            typing_page.halign = Gtk.Align.CENTER;
            typing_page.margin_top = 24;
            typing_page.margin_bottom = 24;
            typing_page.margin_start = 32;
            typing_page.margin_end = 32;

            // Subtle HUD with Floating Accent Progress Indicator
            var hud_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            hud_progress = new Gtk.Label ("0/25");
            hud_progress.add_css_class ("live-hud");
            hud_progress.add_css_class ("hud-accent");
            hud_progress.add_css_class ("ghost-hud");
            hud_progress.halign = Gtk.Align.START;
            hud_progress.margin_start = 8;
            hud_progress.margin_bottom = 12;
            hud_box.append (hud_progress);

            typing_page.append (hud_box);

            // 3-Line Rolling Canvas (Distraction-free: zero footer button clutter)
            typing_page.append (canvas);

            stack.add_named (typing_page, "typing");

            // Page 2: Flat Typographic Results View (NO cards!)
            var results_page = build_results_view ();
            stack.add_named (results_page, "results");

            root.append (stack);

            overlay = new Gtk.Overlay ();
            overlay.set_child (root);

            command_palette = new CommandPalette ();
            populate_command_palette ();
            command_palette.closed.connect (() => {
                this.set_focus (null);
            });
            overlay.add_overlay (command_palette);

            set_content (overlay);
        }

        private void populate_command_palette () {
            // 1. Themes
            var tm = ThemeManager.get_default ();
            for (int i = 0; i < (int) tm.themes.length; i++) {
                var t = tm.themes[i];
                string tid = t.id;
                command_palette.add_command (new CommandItem (
                    "theme-" + tid,
                    "Theme > " + t.name,
                    t.description,
                    "Theme",
                    "Theme",
                    () => {
                        ThemeManager.get_default ().set_theme_by_id (tid);
                    },
                    () => ThemeManager.get_default ().current_theme.id == tid,
                    t.accent_color
                ));
            }

            // 2. Word count modes
            for (int i = 0; i < (int) WORD_LIMITS.length; i++) {
                int limit = WORD_LIMITS[i];
                command_palette.add_command (new CommandItem (
                    "words-%d".printf (limit),
                    "Mode > %d words".printf (limit),
                    "Switch to %d words typing test".printf (limit),
                    "Mode",
                    "words",
                    () => {
                        set_word_limit (limit);
                    },
                    () => engine.mode == TestMode.WORDS && engine.mode_limit == limit
                ));
            }

            // 3. Time limit modes
            for (int i = 0; i < (int) TIME_LIMITS.length; i++) {
                int limit = TIME_LIMITS[i];
                command_palette.add_command (new CommandItem (
                    "time-%d".printf (limit),
                    "Mode > %d seconds".printf (limit),
                    "Switch to %d seconds timed test".printf (limit),
                    "Mode",
                    "time",
                    () => {
                        set_time_limit (limit);
                    },
                    () => engine.mode == TestMode.TIME && engine.mode_limit == limit
                ));
            }

            foreach (bool smooth in new bool[] { true, false }) {
                bool enabled = smooth;
                command_palette.add_command (new CommandItem (
                    enabled ? "caret-smooth-on" : "caret-smooth-off",
                    "Smooth caret > " + (enabled ? "on" : "off"),
                    "Glide or snap between characters", "Caret", "",
                    () => canvas.change_smooth_caret (enabled),
                    () => canvas.smooth_caret == enabled));
            }
            foreach (CaretStyle style in new CaretStyle[] { CaretStyle.BLOCK, CaretStyle.LINE, CaretStyle.UNDERLINE }) {
                CaretStyle option = style;
                string name = option == CaretStyle.BLOCK ? "block" : (option == CaretStyle.LINE ? "line" : "underline");
                command_palette.add_command (new CommandItem (
                    "caret-style-" + name, "Caret style > " + name, "Cursor shape", "Caret", "",
                    () => canvas.change_caret_style (option), () => canvas.caret_style == option));
            }
            // Keep the original 34pt default (~45.3px), with the port's pixel-size choices.
            foreach (int size in new int[] { 0, 32, 36, 42, 48 }) {
                int option = size;
                command_palette.add_command (new CommandItem (
                    "font-%d".printf (option),
                    option == 0 ? "Font size > original (default)" : "Font size > %dpx".printf (option),
                    "Typing text size", "Appearance", "",
                    () => canvas.change_font_size (option), () => canvas.font_size == option));
            }

            // Test Actions
            command_palette.add_command (new CommandItem (
                "action-next",
                "Action > Next test",
                "Start a new test with shuffled words",
                "Action",
                "esc",
                () => {
                    restart_test ();
                }
            ));

            command_palette.add_command (new CommandItem (
                "action-repeat",
                "Action > Repeat test",
                "Repeat the same word test",
                "Action",
                "",
                () => {
                    stop_timer_tick ();
                    engine.repeat ();
                    switch_to_typing ();
                    update_hud ();
                    this.set_focus (null);
                }
            ));
        }

        public CommandPalette get_command_palette () {
            return command_palette;
        }

        private Gtk.Widget build_results_view () {
            var results_page = new Gtk.Box (Gtk.Orientation.VERTICAL, 36);
            results_page.valign = Gtk.Align.CENTER;
            results_page.halign = Gtk.Align.CENTER;
            results_page.margin_top = 32;
            results_page.margin_bottom = 32;

            // 1. Hero Row (WPM and Accuracy) - minimal, large, authentic Monkeytype
            var hero_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 96);
            hero_row.halign = Gtk.Align.CENTER;

            // Hero Column 1: WPM
            var wpm_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            wpm_box.halign = Gtk.Align.CENTER;
            var wpm_lbl = new Gtk.Label ("wpm");
            wpm_lbl.add_css_class ("hero-lbl");
            wpm_lbl.add_css_class ("wpm-hero-label");
            result_wpm_value = new Gtk.Label ("0");
            result_wpm_value.add_css_class ("wpm-hero");
            result_wpm_value.add_css_class ("wpm-hero-val");
            wpm_box.append (wpm_lbl);
            wpm_box.append (result_wpm_value);
            hero_row.append (wpm_box);

            // Hero Column 2: Accuracy
            var acc_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            acc_box.halign = Gtk.Align.CENTER;
            var acc_lbl = new Gtk.Label ("acc");
            acc_lbl.add_css_class ("hero-lbl");
            acc_lbl.add_css_class ("wpm-hero-label");
            result_acc_value = new Gtk.Label ("100%");
            result_acc_value.add_css_class ("acc-hero-val");
            result_acc_value.add_css_class ("wpm-hero");
            acc_box.append (acc_lbl);
            acc_box.append (result_acc_value);
            hero_row.append (acc_box);

            results_page.append (hero_row);

            // 2. Secondary Metrics Row (Flat Minimal Numbers, Zero Cards)
            var stats_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 56);
            stats_row.halign = Gtk.Align.CENTER;
            stats_row.add_css_class ("results-stats-row");

            stats_row.append (make_stat_block ("test type", out result_type_value, "english"));
            stats_row.append (make_stat_block ("raw", out result_raw_value));
            stats_row.append (make_stat_block ("characters", out result_chars_value, "cor / inc / ext / mis"));
            stats_row.append (make_stat_block ("time", out result_time_value));

            results_page.append (stats_row);

            // 3. Minimal Icon Action Buttons (Monkeytype: > ↻ !)
            var action_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 24);
            action_box.halign = Gtk.Align.CENTER;
            action_box.margin_top = 16;

            var restart_btn = create_icon_action_button (">", "Next Test (Escape)");
            restart_btn.clicked.connect (() => {
                restart_test ();
            });

            var repeat_btn = create_icon_action_button ("↻", "Repeat Test (Enter)");
            repeat_btn.clicked.connect (() => {
                restart_test ();
            });

            var practice_btn = create_icon_action_button ("!", "Practice Words");
            practice_btn.clicked.connect (() => {
                restart_test ();
            });

            action_box.append (restart_btn);
            action_box.append (repeat_btn);
            action_box.append (practice_btn);
            results_page.append (action_box);

            // 4. Subtle Keycap Hints
            var restart_hint = build_results_hint ();
            results_page.append (restart_hint);

            return results_page;
        }

        private Gtk.Button create_icon_action_button (string label, string tooltip) {
            var btn = new Gtk.Button.with_label (label);
            btn.can_focus = false;
            btn.focus_on_click = false;
            btn.tooltip_text = tooltip;
            btn.add_css_class ("flat");
            btn.add_css_class ("icon-action-btn");
            return btn;
        }

        private Gtk.Widget build_results_hint () {
            var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 20);
            box.halign = Gtk.Align.CENTER;
            box.margin_top = 4;
            box.add_css_class ("results-hint");

            var item_tab = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            var key_tab = new Gtk.Label ("tab");
            key_tab.add_css_class ("keycap");
            var desc_tab = new Gtk.Label ("command line");
            desc_tab.add_css_class ("hint-text");
            item_tab.append (key_tab);
            item_tab.append (desc_tab);

            var item_enter = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            var key_enter = new Gtk.Label ("esc");
            key_enter.add_css_class ("keycap");
            var desc_enter = new Gtk.Label ("restart test");
            desc_enter.add_css_class ("hint-text");
            item_enter.append (key_enter);
            item_enter.append (desc_enter);

            box.append (item_tab);
            box.append (item_enter);
            return box;
        }

        private Gtk.Box make_stat_block (string label_text, out Gtk.Label value_label, string? sublabel_text = null) {
            var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            box.halign = Gtk.Align.CENTER;
            box.add_css_class ("stat-block");

            var lbl = new Gtk.Label (label_text);
            lbl.add_css_class ("stat-lbl");

            value_label = new Gtk.Label ("--");
            value_label.add_css_class ("stat-val");

            box.append (lbl);
            box.append (value_label);

            if (sublabel_text != null) {
                var sublbl = new Gtk.Label (sublabel_text);
                sublbl.add_css_class ("stat-sublbl");
                box.append (sublbl);
            }

            return box;
        }

        private void setup_input () {
            var controller = new Gtk.EventControllerKey ();
            // CRITICAL 4-layer focus safeguard: Intercept keys in CAPTURE phase before any child widget
            controller.propagation_phase = Gtk.PropagationPhase.CAPTURE;
            controller.key_pressed.connect (on_key_pressed);
            ((Gtk.Widget) this).add_controller (controller);
        }

        private bool on_key_pressed (Gtk.EventControllerKey ctrl, uint keyval, uint keycode, Gdk.ModifierType state) {
            // Guard system modifiers (Alt+Tab, Super, etc.) so compositor window switcher functions normally
            if ((state & (Gdk.ModifierType.ALT_MASK | Gdk.ModifierType.SUPER_MASK)) != 0) {
                return false;
            }

            // Tab opens the command line; retain Ctrl+K as an alias.
            if ((keyval == Gdk.Key.Tab && (state & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.SHIFT_MASK)) == 0) ||
                ((state & Gdk.ModifierType.CONTROL_MASK) != 0 && (keyval == Gdk.Key.k || keyval == Gdk.Key.K))) {
                command_palette.toggle ();
                return true;
            }

            // When Command Palette is open, handle palette navigation and let typing pass through to search entry
            if (command_palette.is_open) {
                if (keyval == Gdk.Key.Escape) {
                    command_palette.close ();
                    return true;
                }
                if (keyval == Gdk.Key.Up) {
                    command_palette.select_prev ();
                    return true;
                }
                if (keyval == Gdk.Key.Down) {
                    command_palette.select_next ();
                    return true;
                }
                if (keyval == Gdk.Key.Return || keyval == Gdk.Key.KP_Enter) {
                    command_palette.activate_selected ();
                    return true;
                }
                // Keep keyboard focus inside the search entry.
                if (keyval == Gdk.Key.ISO_Left_Tab || keyval == Gdk.Key.Tab) return true;
                // Allow search_entry to receive all characters and editing keystrokes
                return false;
            }

            // Escape restarts; Shift+Tab remains a quick-restart alias.
            if (keyval == Gdk.Key.ISO_Left_Tab || keyval == Gdk.Key.Escape ||
                (keyval == Gdk.Key.Tab && (state & Gdk.ModifierType.SHIFT_MASK) != 0)) {
                restart_test ();
                return true; // Consumes Tab to halt GTK focus navigation!
            }

            // If on results page, Enter or Space restarts test
            if (stack.visible_child_name == "results") {
                if (keyval == Gdk.Key.Return || keyval == Gdk.Key.KP_Enter || keyval == Gdk.Key.space) {
                    restart_test ();
                    return true;
                }
                return false;
            }

            // Backspace handling
            if (keyval == Gdk.Key.BackSpace) {
                bool is_ctrl = (state & Gdk.ModifierType.CONTROL_MASK) != 0;
                engine.handle_backspace (is_ctrl);
                return true;
            }

            // Pass-through for other Control shortcuts (e.g. Ctrl+Q)
            if ((state & Gdk.ModifierType.CONTROL_MASK) != 0) {
                return false;
            }

            // Printable character handling (including Space)
            unichar c = Gdk.keyval_to_unicode (keyval);
            if (c >= 32 && c != 127) {
                engine.handle_key (c);
                return true;
            }

            return false;
        }

        private void on_engine_state_changed (EngineState state) {
            if (state == EngineState.RUNNING) {
                start_timer_tick ();
            } else if (state == EngineState.COMPLETED) {
                stop_timer_tick ();
                show_results ();
            } else if (state == EngineState.IDLE) {
                stop_timer_tick ();
                update_hud ();
            }
        }

        private void start_timer_tick () {
            if (timer_source_id == 0) {
                timer_source_id = GLib.Timeout.add (100, () => {
                    if (engine.state != EngineState.RUNNING) {
                        timer_source_id = 0;
                        return Source.REMOVE;
                    }
                    engine.tick ();
                    update_hud ();
                    if (engine.state != EngineState.RUNNING) {
                        timer_source_id = 0;
                        return Source.REMOVE;
                    }
                    return Source.CONTINUE;
                });
            }
        }

        private void stop_timer_tick () {
            if (timer_source_id != 0) {
                uint id = timer_source_id;
                timer_source_id = 0;
                GLib.Source.remove (id);
            }
        }

        private void update_hud () {
            if (engine.mode == TestMode.WORDS) {
                hud_progress.set_text ("%d/%d".printf (engine.current_word_index, engine.mode_limit));
            } else {
                int remaining = (int) Math.ceil (engine.get_remaining_seconds ());
                if (remaining < 0) {
                    remaining = 0;
                }
                hud_progress.set_text ("%d".printf (remaining));
            }
        }

        private void show_results () {
            int net_wpm = (int) Math.round (engine.get_net_wpm ());
            int raw_wpm = (int) Math.round (engine.get_raw_wpm ());
            int acc = (int) Math.round (engine.get_accuracy ());
            double elapsed = engine.get_elapsed_seconds ();

            int correct_chars, incorrect_chars, extra_chars, missed_chars;
            calculate_character_breakdown (out correct_chars, out incorrect_chars, out extra_chars, out missed_chars);

            result_wpm_value.set_text ("%d".printf (net_wpm));
            result_acc_value.set_text ("%d%%".printf (acc));

            string type_str = (engine.mode == TestMode.WORDS)
                ? "words %d".printf (engine.mode_limit)
                : "time %ds".printf (engine.mode_limit);
            result_type_value.set_text (type_str);

            result_raw_value.set_text ("%d wpm".printf (raw_wpm));

            // Color-coded character breakdown: cor / inc / ext / mis
            result_chars_value.set_markup (
                "<span color='#e6e6e6'>%d</span><span color='#646669'>/</span><span color='#e06c75'>%d</span><span color='#646669'>/</span><span color='#ca4754'>%d</span><span color='#646669'>/</span><span color='#7f849c'>%d</span>".printf (
                    correct_chars, incorrect_chars, extra_chars, missed_chars
                )
            );

            result_time_value.set_text ("%.1fs".printf (elapsed));

            stack.visible_child_name = "results";
        }

        private void calculate_character_breakdown (out int correct, out int incorrect, out int extra, out int missed) {
            correct = 0;
            incorrect = 0;
            extra = 0;
            missed = 0;

            for (int w = 0; w < engine.words.length; w++) {
                var item = engine.words[w];
                if (!item.completed && item.typed.length == 0) {
                    continue;
                }

                long text_len = item.text.char_count ();
                long typed_len = item.typed.char_count ();
                long min_len = (typed_len < text_len) ? typed_len : text_len;

                for (long i = 0; i < min_len; i++) {
                    unichar tc = item.typed.get_char (item.typed.index_of_nth_char (i));
                    unichar target_c = item.text.get_char (item.text.index_of_nth_char (i));
                    if (tc == target_c) {
                        correct++;
                    } else {
                        incorrect++;
                    }
                }

                if (typed_len > text_len) {
                    extra += (int) (typed_len - text_len);
                } else if (item.completed && typed_len < text_len) {
                    missed += (int) (text_len - typed_len);
                }
            }
        }

        private void restart_test () {
            stop_timer_tick ();
            engine.reset (engine.mode, engine.mode_limit);
            switch_to_typing ();
            update_hud ();
            this.set_focus (null);
        }

        private void switch_to_typing () {
            stack.visible_child_name = "typing";
        }
    }
}
