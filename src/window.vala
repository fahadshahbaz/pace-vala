[CCode (cname = "gtk_style_context_add_provider_for_display", cheader_filename = "gtk/gtk.h")]
extern void style_context_add_provider_for_display (Gdk.Display display, Gtk.StyleProvider provider, uint priority);

namespace Pace {
    public class Window : Adw.ApplicationWindow {
        private Engine engine;
        private Canvas canvas;

        private Gtk.Stack stack;
        private Gtk.Label hud_progress;
        private Gtk.Box language_badge;
        private Gtk.Label language_badge_label;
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
        private Gtk.Label result_consistency_value;

        private Gtk.Widget mode_capsule;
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

            Gtk.IconTheme.get_for_display (get_display ()).add_resource_path (
                "/com/github/fahadshahbaz/pace/icons");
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
            // Embedded stylesheet applies wherever the binary runs.
            provider.load_from_resource ("/com/github/fahadshahbaz/pace/style.css");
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
            if (engine.state == EngineState.COMPLETED) show_results ();
        }

        private void apply_theme (Theme theme) {
            theme_provider.load_from_string (theme.to_css ());
            canvas.set_theme (theme);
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
                // Reserve a stable, centred slot with room around three-digit
                // limits, including their wider selected (bold) glyphs.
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

        private Gtk.Widget build_header_controls () {
            var capsule = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            capsule.add_css_class ("mode-capsule");
            capsule.halign = Gtk.Align.CENTER;
            capsule.margin_top = 28;

            // Match the GPUI selector's icon labels and spacing.
            var cat_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);

            btn_mode_words = create_mode_button ("words", "Word Count Mode", "pace-type-symbolic");
            btn_mode_words.clicked.connect (() => {
                set_mode (TestMode.WORDS);
            });

            btn_mode_time = create_mode_button ("time", "Time Limit Mode", "pace-clock-symbolic");
            btn_mode_time.clicked.connect (() => {
                set_mode (TestMode.TIME);
            });

            cat_box.append (btn_mode_words);
            cat_box.append (btn_mode_time);
            capsule.append (cat_box);

            // Separator divider
            var sep = new Gtk.Separator (Gtk.Orientation.VERTICAL);
            sep.add_css_class ("mode-separator");
            sep.valign = Gtk.Align.CENTER;
            sep.height_request = 14;
            capsule.append (sep);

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
                    set_word_limit (limit);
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

        public void set_language (string lang) {
            engine.change_language (lang);
            if (language_badge_label != null) {
                language_badge_label.set_text (lang == "english_1k" ? "english 1k" : "english 200");
            }
            restart_test ();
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

            // Native window controls stay in a compact draggable titlebar.
            var header = new Adw.HeaderBar ();
            header.set_title_widget (new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0));
            root.append (header);
            mode_capsule = build_header_controls ();
            root.append (mode_capsule);

            // Stack for switching between Typing Canvas and Flat Results
            stack = new Gtk.Stack ();
            stack.transition_type = Gtk.StackTransitionType.CROSSFADE;
            stack.transition_duration = 250;
            stack.vexpand = true;
            stack.hexpand = true;

            // Page 1: Typing View (Monkeytype Arena)
            var typing_page = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            typing_page.valign = Gtk.Align.START;
            typing_page.halign = Gtk.Align.CENTER;
            typing_page.hexpand = true;
            typing_page.margin_top = 40;
            typing_page.margin_bottom = 24;
            typing_page.margin_start = 80;
            typing_page.margin_end = 80;

            // Subtle HUD with Floating Accent Progress Indicator
            var hud_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            hud_progress = new Gtk.Label ("0/25");
            hud_progress.add_css_class ("live-hud");
            hud_progress.add_css_class ("hud-accent");
            hud_progress.add_css_class ("ghost-hud");
            hud_progress.halign = Gtk.Align.START;
            hud_progress.margin_start = 4;
            hud_progress.margin_bottom = 0;
            hud_box.height_request = 36;
            hud_box.margin_bottom = 60;
            hud_box.append (hud_progress);
            language_badge = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
            language_badge.add_css_class ("language-badge");
            language_badge.halign = Gtk.Align.CENTER;
            language_badge.valign = Gtk.Align.CENTER;
            language_badge.hexpand = true;
            language_badge.set_cursor_from_name ("pointer");
            var globe = new Gtk.Image.from_icon_name ("pace-globe-symbolic");
            globe.pixel_size = 16;
            language_badge.append (globe);
            language_badge_label = new Gtk.Label (engine.language == "english_1k" ? "english 1k" : "english 200");
            language_badge.append (language_badge_label);

            var badge_click = new Gtk.GestureClick ();
            badge_click.released.connect (() => {
                string next_lang = (engine.language == "english_1k") ? "english_200" : "english_1k";
                set_language (next_lang);
            });
            language_badge.add_controller (badge_click);

            hud_box.append (language_badge);

            typing_page.append (hud_box);

            // 3-Line Rolling Canvas (Distraction-free: zero footer button clutter)
            canvas.hexpand = true;
            canvas.halign = Gtk.Align.FILL;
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

            // 4. Languages
            command_palette.add_command (new CommandItem (
                "lang-english-1k",
                "Language > english 1k",
                "1000 common English words (Monkeytype)",
                "Language",
                "1k",
                () => {
                    set_language ("english_1k");
                },
                () => engine.language == "english_1k"
            ));

            command_palette.add_command (new CommandItem (
                "lang-english-200",
                "Language > english 200",
                "200 common English words (simple)",
                "Language",
                "200",
                () => {
                    set_language ("english_200");
                },
                () => engine.language == "english_200"
            ));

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
            foreach (int size in new int[] { 0, 26, 28, 30, 32, 36 }) {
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
                    repeat_test ();
                }
            ));
        }

        public CommandPalette get_command_palette () {
            return command_palette;
        }

        private Gtk.Widget build_results_view () {
            var results_page = new Gtk.Box (Gtk.Orientation.VERTICAL, 32);
            results_page.add_css_class ("results-page");
            results_page.width_request = 768;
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
            var stats_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 24);
            stats_row.halign = Gtk.Align.FILL;
            stats_row.add_css_class ("results-stats-row");

            stats_row.append (make_stat_block ("test type", out result_type_value));
            stats_row.append (make_stat_block ("raw", out result_raw_value));
            stats_row.append (make_stat_block ("characters", out result_chars_value));
            stats_row.append (make_stat_block ("consistency", out result_consistency_value));
            stats_row.append (make_stat_block ("time", out result_time_value));
            result_type_value.add_css_class ("result-type");
            result_chars_value.add_css_class ("result-characters");

            results_page.append (stats_row);

            // 3. Minimal Icon Action Buttons (Monkeytype: > ↻ !)
            var action_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            action_box.halign = Gtk.Align.CENTER;
            action_box.margin_top = 16;

            var restart_btn = create_icon_action_button ("pace-arrow-right-symbolic", "Next Test (Escape)");
            restart_btn.clicked.connect (() => {
                restart_test ();
            });

            var repeat_btn = create_icon_action_button ("pace-rotate-cw-symbolic", "Repeat Test (Enter)");
            repeat_btn.clicked.connect (() => {
                repeat_test ();
            });

            var practice_btn = create_icon_action_button ("pace-alert-circle-symbolic", "Practice Words (coming soon)");

            action_box.append (restart_btn);
            action_box.append (repeat_btn);
            action_box.append (practice_btn);
            results_page.append (action_box);

            // 4. Subtle Keycap Hints
            var restart_hint = build_results_hint ();
            results_page.append (restart_hint);

            return results_page;
        }

        private Gtk.Button create_icon_action_button (string icon_name, string tooltip) {
            var btn = new Gtk.Button ();
            var icon = new Gtk.Image.from_icon_name (icon_name);
            icon.pixel_size = 22;
            btn.set_child (icon);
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

            var item_esc = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            var key_esc = new Gtk.Label ("esc");
            key_esc.add_css_class ("keycap");
            var desc_esc = new Gtk.Label ("next test");
            desc_esc.add_css_class ("hint-text");
            item_esc.append (key_esc);
            item_esc.append (desc_esc);

            var item_enter = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            var key_enter = new Gtk.Label ("enter");
            key_enter.add_css_class ("keycap");
            var desc_enter = new Gtk.Label ("repeat test");
            desc_enter.add_css_class ("hint-text");
            item_enter.append (key_enter);
            item_enter.append (desc_enter);

            box.append (item_esc);
            box.append (item_enter);
            box.append (item_tab);
            return box;
        }

        private Gtk.Box make_stat_block (string label_text, out Gtk.Label value_label, string? sublabel_text = null) {
            var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            box.halign = Gtk.Align.FILL;
            box.hexpand = true;
            box.add_css_class ("stat-block");

            var lbl = new Gtk.Label (label_text);
            lbl.add_css_class ("stat-lbl");
            lbl.xalign = 0;

            value_label = new Gtk.Label ("--");
            value_label.add_css_class ("stat-val");
            value_label.xalign = 0;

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

            // On results: Enter repeats the same words; Space starts a new test.
            if (stack.visible_child_name == "results") {
                if (keyval == Gdk.Key.Return || keyval == Gdk.Key.KP_Enter) {
                    repeat_test ();
                    return true;
                }
                if (keyval == Gdk.Key.space) {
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
            if (mode_capsule != null) {
                bool idle = (state == EngineState.IDLE);
                mode_capsule.opacity = idle ? 1.0 : 0.0;
                mode_capsule.can_target = idle;
            }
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
            bool idle = engine.state == EngineState.IDLE;
            language_badge.visible = idle;
            hud_progress.visible = !idle;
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
                ? "words %d / english".printf (engine.mode_limit)
                : "time %ds / english".printf (engine.mode_limit);
            result_type_value.set_text (type_str);

            result_raw_value.set_text ("%d".printf (raw_wpm));
            result_consistency_value.set_text ("%.0f%%".printf (engine.get_consistency ()));

            // Color-coded character breakdown: cor / inc / ext / mis (themed)
            var cur_theme = ThemeManager.get_default ().current_theme;
            result_chars_value.set_markup (
                ("<span color='%s'>%d</span>" +
                 "<span color='%s'>/</span>" +
                 "<span color='%s'>%d</span>" +
                 "<span color='%s'>/</span>" +
                 "<span color='%s'>%d</span>" +
                 "<span color='%s'>/</span>" +
                 "<span color='%s'>%d</span>").printf (
                    cur_theme.text_color, correct_chars,
                    cur_theme.text_muted_color,
                    cur_theme.error_color, incorrect_chars,
                    cur_theme.text_muted_color,
                    cur_theme.overflow_color, extra_chars,
                    cur_theme.text_muted_color,
                    cur_theme.text_subtle_color, missed_chars
                )
            );

            result_time_value.set_text ("%.0fs".printf (elapsed));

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

        private void repeat_test () {
            stop_timer_tick ();
            engine.repeat ();
            switch_to_typing ();
            update_hud ();
            this.set_focus (null);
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
