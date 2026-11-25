namespace Pace {
    public class Window : Adw.ApplicationWindow {
        private Engine engine;
        private Canvas canvas;
        private ModeBar mode_bar;
        private ResultsView results_view;
        private StatsView? stats_view = null;
        private bool palette_populated = false;

        private Gtk.Stack stack;
        private Gtk.Label hud_progress;
        private Gtk.Box language_badge;
        private Gtk.Label language_badge_label;
        private Gtk.Overlay overlay;
        private CommandPalette command_palette;
        private Gtk.CssProvider theme_provider;

        private TestMode current_mode = TestMode.WORDS;
        private int current_word_limit = 25;
        private int current_time_limit = 30;

        private uint timer_source_id = 0;
        private uint failed_restart_source_id = 0;
        private uint idle_source_id = 0;
        private ulong theme_signal_id = 0;
        private static Gtk.CssProvider? base_css_provider = null;
        private static bool icons_registered = false;

        public Window (Adw.Application app) {
            var config = ConfigStore.get_default ();
            SoundManager.get_default ();

            Object (
                application: app,
                title: "pace",
                icon_name: "dev.fahadshahbaz.pace",
                default_width: config.window_width > 400 ? config.window_width : 1000,
                default_height: config.window_height > 300 ? config.window_height : 600
            );

            current_mode = config.mode;
            current_word_limit = config.word_limit;
            current_time_limit = config.time_limit;

            // 1. Force Modern Libadwaita Dark Theme
            Adw.StyleManager.get_default ().color_scheme = Adw.ColorScheme.FORCE_DARK;
            add_css_class ("pace-window");

            if (config.window_maximized) {
                maximize ();
            }

            engine = new Engine (config.language);
            if (config.punctuation) {
                engine.set_punctuation (true, false);
            }
            if (config.numbers) {
                engine.set_numbers (true, false);
            }
            engine.min_accuracy = config.min_accuracy;
            canvas = new Canvas (engine);
            canvas.change_smooth_caret (config.smooth_caret);
            canvas.change_caret_style (config.caret_style);
            int fs = config.font_size;
            if (fs != 0 && (fs < Canvas.MIN_FONT_SIZE || fs > Canvas.MAX_FONT_SIZE)) {
                fs = 0;
            }
            canvas.change_font_size (fs);
            canvas.change_text_align (config.text_align);
            canvas.change_test_width (config.test_width);
            canvas.margin_changed.connect (on_canvas_margin_changed);

            if (!icons_registered) {
                icons_registered = true;
                Gtk.IconTheme.get_for_display (get_display ()).add_resource_path (
                    "/com/github/fahadshahbaz/pace/icons");
            }
            setup_css ();
            setup_ui ();
            setup_input ();

            engine.state_changed.connect (on_engine_state_changed);
            engine.text_changed.connect (update_hud);

            // Start in configured mode & limit
            int start_limit = (current_mode == TestMode.WORDS) ? current_word_limit : current_time_limit;
            engine.reset (current_mode, start_limit);
            mode_bar.update_mode_ui (current_mode, current_word_limit, current_time_limit, engine.punctuation_enabled, engine.numbers_enabled);
            update_hud ();

            this.close_request.connect (() => {
                stop_failed_restart_timer ();
                stop_timer_tick ();
                var cfg = ConfigStore.get_default ();
                cfg.window_maximized = this.is_maximized ();
                if (!cfg.window_maximized) {
                    cfg.window_width = this.get_width ();
                    cfg.window_height = this.get_height ();
                }
                cfg.save ();
                return false;
            });
        }

        private void setup_css () {
            if (base_css_provider == null) {
                base_css_provider = new Gtk.CssProvider ();
                base_css_provider.load_from_resource ("/com/github/fahadshahbaz/pace/style.css");
                Gtk.StyleContext.add_provider_for_display (
                    Gdk.Display.get_default (),
                    base_css_provider,
                    Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
                );
            }

            theme_provider = new Gtk.CssProvider ();
            Gtk.StyleContext.add_provider_for_display (
                Gdk.Display.get_default (),
                theme_provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 10
            );

            var tm = ThemeManager.get_default ();
            theme_signal_id = tm.theme_changed.connect (on_theme_changed);
            apply_theme (tm.current_theme);
        }

        private void on_theme_changed (Theme theme) {
            apply_theme (theme);
            if (engine.state == EngineState.COMPLETED) {
                refresh_results_view ();
            }
        }

        private void apply_theme (Theme theme) {
            theme_provider.load_from_string (theme.to_css ());
            canvas.set_theme (theme);
        }

        private void set_mode (TestMode mode) {
            current_mode = mode;
            var cfg = ConfigStore.get_default ();
            cfg.mode = mode;
            cfg.save ();
            int limit = (mode == TestMode.WORDS) ? current_word_limit : current_time_limit;
            stop_timer_tick ();
            engine.reset (current_mode, limit);
            switch_to_typing ();
            mode_bar.update_mode_ui (current_mode, current_word_limit, current_time_limit, engine.punctuation_enabled, engine.numbers_enabled);
            update_hud ();
            this.set_focus (null);
        }

        private void set_word_limit (int limit) {
            current_word_limit = limit;
            current_mode = TestMode.WORDS;
            var cfg = ConfigStore.get_default ();
            cfg.mode = TestMode.WORDS;
            cfg.word_limit = limit;
            cfg.save ();
            stop_timer_tick ();
            engine.reset (TestMode.WORDS, limit);
            switch_to_typing ();
            mode_bar.update_mode_ui (current_mode, current_word_limit, current_time_limit, engine.punctuation_enabled, engine.numbers_enabled);
            update_hud ();
            this.set_focus (null);
        }

        private void set_time_limit (int limit) {
            current_time_limit = limit;
            current_mode = TestMode.TIME;
            var cfg = ConfigStore.get_default ();
            cfg.mode = TestMode.TIME;
            cfg.time_limit = limit;
            cfg.save ();
            stop_timer_tick ();
            engine.reset (TestMode.TIME, limit);
            switch_to_typing ();
            mode_bar.update_mode_ui (current_mode, current_word_limit, current_time_limit, engine.punctuation_enabled, engine.numbers_enabled);
            update_hud ();
            this.set_focus (null);
        }

        public void toggle_punctuation () {
            set_punctuation (!engine.punctuation_enabled);
        }

        public void set_punctuation (bool enabled) {
            engine.set_punctuation (enabled);
            var cfg = ConfigStore.get_default ();
            cfg.punctuation = enabled;
            cfg.save ();
            mode_bar.update_mode_ui (current_mode, current_word_limit, current_time_limit, engine.punctuation_enabled, engine.numbers_enabled);
            restart_test ();
        }

        public void toggle_numbers () {
            set_numbers (!engine.numbers_enabled);
        }

        public void set_numbers (bool enabled) {
            engine.set_numbers (enabled);
            var cfg = ConfigStore.get_default ();
            cfg.numbers = enabled;
            cfg.save ();
            mode_bar.update_mode_ui (current_mode, current_word_limit, current_time_limit, engine.punctuation_enabled, engine.numbers_enabled);
            restart_test ();
        }

        public void set_language (string lang) {
            engine.change_language (lang);
            var cfg = ConfigStore.get_default ();
            cfg.language = lang;
            cfg.save ();
            if (language_badge_label != null) {
                string display_lang = "english 200";
                if (lang == "english_1k") display_lang = "english 1k";
                else if (lang == "english_5k") display_lang = "english 5k";
                language_badge_label.set_text (display_lang);
            }
            restart_test ();
        }

        public void set_min_accuracy (int acc) {
            engine.min_accuracy = acc;
            var cfg = ConfigStore.get_default ();
            cfg.min_accuracy = acc;
            cfg.save ();
            restart_test ();
        }

        public void set_font_size (int size) {
            canvas.change_font_size (size);
            var cfg = ConfigStore.get_default ();
            cfg.font_size = size;
            cfg.save ();
        }

        public void increase_font_size () {
            int current = canvas.get_effective_font_size ();
            for (int i = 0; i < (int) Canvas.PRESET_FONT_SIZES.length; i++) {
                if (Canvas.PRESET_FONT_SIZES[i] > current) {
                    set_font_size (Canvas.PRESET_FONT_SIZES[i]);
                    return;
                }
            }
        }

        public void decrease_font_size () {
            int current = canvas.get_effective_font_size ();
            for (int i = Canvas.PRESET_FONT_SIZES.length - 1; i >= 0; i--) {
                if (Canvas.PRESET_FONT_SIZES[i] < current) {
                    set_font_size (Canvas.PRESET_FONT_SIZES[i]);
                    return;
                }
            }
        }

        public void reset_font_size () {
            set_font_size (0);
        }

        public void set_text_align (TextAlign align) {
            canvas.change_text_align (align);
            var cfg = ConfigStore.get_default ();
            cfg.text_align = align;
            cfg.save ();
        }

        public void set_test_width (TestWidth width) {
            canvas.change_test_width (width);
            var cfg = ConfigStore.get_default ();
            cfg.test_width = width;
            cfg.save ();
        }

        public void next_theme () {
            ThemeManager.get_default ().next_theme ();
        }

        private void setup_ui () {
            var root = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);

            // Native window controls stay in a compact draggable titlebar.
            var header = new Adw.HeaderBar ();
            header.set_title_widget (new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0));
            root.append (header);

            mode_bar = new ModeBar ();
            mode_bar.mode_selected.connect (set_mode);
            mode_bar.word_limit_selected.connect (set_word_limit);
            mode_bar.time_limit_selected.connect (set_time_limit);
            mode_bar.punctuation_toggled.connect (set_punctuation);
            mode_bar.numbers_toggled.connect (set_numbers);
            root.append (mode_bar);

            // Stack for switching between Typing Canvas, Flat Results, and Stats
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
            hud_progress.xalign = 0.0f;
            hud_progress.margin_start = (int) Math.round (canvas.get_effective_margin_x ());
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
            string initial_lang_text = "english 200";
            if (engine.language == "english_1k") initial_lang_text = "english 1k";
            else if (engine.language == "english_5k") initial_lang_text = "english 5k";
            language_badge_label = new Gtk.Label (initial_lang_text);
            language_badge.append (language_badge_label);

            var badge_click = new Gtk.GestureClick ();
            badge_click.released.connect (() => {
                string next_lang = "english_200";
                if (engine.language == "english_200") {
                    next_lang = "english_1k";
                } else if (engine.language == "english_1k") {
                    next_lang = "english_5k";
                } else {
                    next_lang = "english_200";
                }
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
            results_view = new ResultsView ();
            results_view.restart_requested.connect (restart_test);
            results_view.repeat_requested.connect (repeat_test);
            results_view.practice_requested.connect (on_practice_requested);
            results_view.stats_requested.connect (show_stats);
            stack.add_named (results_view, "results");

            root.append (stack);

            overlay = new Gtk.Overlay ();
            overlay.set_child (root);

            command_palette = new CommandPalette ();
            command_palette.closed.connect (() => {
                this.set_focus (null);
            });
            overlay.add_overlay (command_palette);

            // Defer non-critical setup to idle loop so the typing arena displays immediately
            idle_source_id = GLib.Idle.add (() => {
                idle_source_id = 0;
                ensure_command_palette_populated ();
                return Source.REMOVE;
            });

            set_content (overlay);
        }

        public override void dispose () {
            stop_failed_restart_timer ();
            stop_timer_tick ();
            if (idle_source_id != 0) {
                GLib.Source.remove (idle_source_id);
                idle_source_id = 0;
            }
            if (theme_signal_id != 0) {
                ThemeManager.get_default ().disconnect (theme_signal_id);
                theme_signal_id = 0;
            }
            if (theme_provider != null) {
                Gtk.StyleContext.remove_provider_for_display (
                    Gdk.Display.get_default (),
                    theme_provider
                );
                theme_provider = null;
            }
            base.dispose ();
        }

        public void ensure_command_palette_populated () {
            if (palette_populated) return;
            palette_populated = true;
            if (idle_source_id != 0) {
                GLib.Source.remove (idle_source_id);
                idle_source_id = 0;
            }
            populate_command_palette ();
        }

        private string stats_origin = "typing";
        private bool last_result_is_pb = false;
        private double last_result_pb_ref = 0.0;

        private void ensure_stats_view () {
            if (stats_view == null) {
                stats_view = new StatsView ();
                stats_view.back_requested.connect (close_stats);
                stack.add_named (stats_view, "stats");
            }
        }

        private void close_stats () {
            if (stats_origin == "results") {
                restart_test ();
            } else {
                switch_to_typing ();
                if (engine.state == EngineState.RUNNING) {
                    engine.resume ();
                    start_timer_tick ();
                    update_hud ();
                }
            }
            stats_origin = "typing";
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
            for (int i = 0; i < (int) ModeBar.WORD_LIMITS.length; i++) {
                int limit = ModeBar.WORD_LIMITS[i];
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
            for (int i = 0; i < (int) ModeBar.TIME_LIMITS.length; i++) {
                int limit = ModeBar.TIME_LIMITS[i];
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
                "lang-english-200",
                "Language > english 200",
                "200 common English words (Monkeytype)",
                "Language",
                "200",
                () => {
                    set_language ("english_200");
                },
                () => engine.language == "english_200"
            ));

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
                "lang-english-5k",
                "Language > english 5k",
                "5000 common English words (Monkeytype)",
                "Language",
                "5k",
                () => {
                    set_language ("english_5k");
                },
                () => engine.language == "english_5k"
            ));

            // Modifiers
            command_palette.add_command (new CommandItem (
                "mod-punctuation-toggle",
                "Typing > Punctuation",
                "Toggle capitalization, periods, commas, and quotes",
                "Typing",
                "punc",
                () => {
                    toggle_punctuation ();
                },
                () => engine.punctuation_enabled
            ));

            command_palette.add_command (new CommandItem (
                "mod-numbers-toggle",
                "Typing > Numbers",
                "Toggle digits and numbers intermixed with words",
                "Typing",
                "num",
                () => {
                    toggle_numbers ();
                },
                () => engine.numbers_enabled
            ));

            // Minimum Accuracy
            int[] acc_thresholds = { 0, 90, 95, 98, 100 };
            foreach (int threshold in acc_thresholds) {
                int acc = threshold;
                string title = (acc == 0) ? "Min accuracy > off" :
                               (acc == 100 ? "Min accuracy > 100% (master)" : "Min accuracy > %d%%".printf (acc));
                string desc = (acc == 0) ? "Do not fail test on low accuracy" :
                              "Fail test immediately if accuracy falls below %d%%".printf (acc);
                command_palette.add_command (new CommandItem (
                    "min-accuracy-%d".printf (acc),
                    title,
                    desc,
                    "Typing",
                    "acc",
                    () => {
                        set_min_accuracy (acc);
                    },
                    () => engine.min_accuracy == acc
                ));
            }

            foreach (bool smooth in new bool[] { true, false }) {
                bool enabled = smooth;
                command_palette.add_command (new CommandItem (
                    enabled ? "caret-smooth-on" : "caret-smooth-off",
                    "Smooth caret > " + (enabled ? "on" : "off"),
                    "Glide or snap between characters", "Caret", "",
                    () => {
                        canvas.change_smooth_caret (enabled);
                        var cfg = ConfigStore.get_default ();
                        cfg.smooth_caret = enabled;
                        cfg.save ();
                    },
                    () => canvas.smooth_caret == enabled));
            }
            foreach (CaretStyle style in new CaretStyle[] { CaretStyle.BLOCK, CaretStyle.LINE, CaretStyle.UNDERLINE }) {
                CaretStyle option = style;
                string name = option == CaretStyle.BLOCK ? "block" : (option == CaretStyle.LINE ? "line" : "underline");
                command_palette.add_command (new CommandItem (
                    "caret-style-" + name, "Caret style > " + name, "Cursor shape", "Caret", "",
                    () => {
                        canvas.change_caret_style (option);
                        var cfg = ConfigStore.get_default ();
                        cfg.caret_style = option;
                        cfg.save ();
                    },
                    () => canvas.caret_style == option));
            }
            // Font Size Settings (Monkeytype scale: 1, 1.25, 1.5, 2, 2.5)
            string[] font_scales = { "1", "1.25", "1.5", "2", "2.5" };
            int[] font_pixels = { 26, 30, 36, 42, 52 };
            string[] font_titles = {
                "Font size > 1 (26px)",
                "Font size > 1.25 (30px - default)",
                "Font size > 1.5 (36px)",
                "Font size > 2 (42px)",
                "Font size > 2.5 (52px)"
            };
            string[] font_descs = {
                "Compact typing text size",
                "Default typing text size",
                "Large typing text size",
                "Extra large typing text size",
                "Huge typing text size"
            };

            for (int i = 0; i < font_scales.length; i++) {
                int option = font_pixels[i];
                string scale_str = font_scales[i];
                string title = font_titles[i];
                string desc = font_descs[i];
                command_palette.add_command (new CommandItem (
                    "font-" + scale_str,
                    title,
                    desc,
                    "Appearance",
                    "",
                    () => set_font_size (option),
                    () => (option == Canvas.DEFAULT_FONT_SIZE && canvas.font_size == 0) || canvas.font_size == option
                ));
            }

            // Text Alignment Settings
            TextAlign[] align_options = {
                TextAlign.LEFT,
                TextAlign.CENTER,
                TextAlign.RIGHT,
                TextAlign.JUSTIFY
            };
            string[] align_ids = { "left", "center", "right", "justify" };
            string[] align_titles = {
                "Text align > Left (default)",
                "Text align > Center",
                "Text align > Right",
                "Text align > Justify"
            };
            string[] align_descs = {
                "Align typing test text to the left",
                "Center typing test text horizontally",
                "Align typing test text to the right",
                "Justify typing test text evenly across lines"
            };

            for (int i = 0; i < align_options.length; i++) {
                TextAlign opt = align_options[i];
                string aid = align_ids[i];
                string title = align_titles[i];
                string desc = align_descs[i];
                command_palette.add_command (new CommandItem (
                    "text-align-" + aid,
                    title,
                    desc,
                    "Appearance",
                    "",
                    () => set_text_align (opt),
                    () => canvas.text_align == opt
                ));
            }

            // Test Width Settings
            TestWidth[] width_options = {
                TestWidth.NORMAL,
                TestWidth.WIDE,
                TestWidth.MAX
            };
            string[] width_ids = { "normal", "wide", "max" };
            string[] width_titles = {
                "Test width > Normal (960px - default)",
                "Test width > Wide (1250px)",
                "Test width > Max (1600px)"
            };
            string[] width_descs = {
                "Standard compact typing text width",
                "Wider typing text area for larger displays",
                "Maximum typing text width for ultrawide screens"
            };

            for (int i = 0; i < width_options.length; i++) {
                TestWidth opt = width_options[i];
                string wid = width_ids[i];
                string title = width_titles[i];
                string desc = width_descs[i];
                command_palette.add_command (new CommandItem (
                    "test-width-" + wid,
                    title,
                    desc,
                    "Appearance",
                    "",
                    () => set_test_width (opt),
                    () => canvas.test_width == opt
                ));
            }

            // Sound Settings
            command_palette.add_command (new CommandItem (
                "sound-nk-creams",
                "Sound > NK Creams (mechanical)",
                "Play NovelKeys Cream mechanical switch sound on key press",
                "Sound",
                "",
                () => {
                    SoundManager.get_default ().sound_pack = "nk_creams";
                    SoundManager.get_default ().play_click ();
                },
                () => SoundManager.get_default ().sound_pack == "nk_creams"
            ));

            command_palette.add_command (new CommandItem (
                "sound-akko-lavenders",
                "Sound > Akko Lavenders (mechanical)",
                "Play Akko Lavender Purple mechanical switch sound on key press",
                "Sound",
                "",
                () => {
                    SoundManager.get_default ().sound_pack = "akko_lavenders";
                    SoundManager.get_default ().play_click ();
                },
                () => SoundManager.get_default ().sound_pack == "akko_lavenders"
            ));

            command_palette.add_command (new CommandItem (
                "sound-off",
                "Sound > Off",
                "Disable key click sounds",
                "Sound",
                "",
                () => {
                    SoundManager.get_default ().sound_pack = "off";
                },
                () => SoundManager.get_default ().sound_pack == "off"
            ));

            foreach (int vol in new int[] { 25, 50, 75, 100 }) {
                int option = vol;
                command_palette.add_command (new CommandItem (
                    "sound-volume-%d".printf (option),
                    "Sound Volume > %d%%".printf (option),
                    "Adjust sound effects volume",
                    "Sound",
                    "",
                    () => {
                        SoundManager.get_default ().volume = (double) option / 100.0;
                        SoundManager.get_default ().play_click ();
                    },
                    () => (int) Math.round (SoundManager.get_default ().volume * 100.0) == option
                ));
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

            command_palette.add_command (new CommandItem (
                "view-stats",
                "Stats > View statistics & history",
                "View all-time metrics, personal bests, and test history",
                "Stats",
                "s",
                () => {
                    toggle_stats ();
                }
            ));
        }

        public CommandPalette get_command_palette () {
            ensure_command_palette_populated ();
            return command_palette;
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

            // Shift+Tab switches to next theme
            if (keyval == Gdk.Key.ISO_Left_Tab ||
                (keyval == Gdk.Key.Tab && (state & Gdk.ModifierType.SHIFT_MASK) != 0)) {
                if (!command_palette.is_open) {
                    next_theme ();
                    return true;
                }
            }

            // Tab opens the command line; retain Ctrl+K as an alias.
            if ((keyval == Gdk.Key.Tab && (state & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.SHIFT_MASK)) == 0) ||
                ((state & Gdk.ModifierType.CONTROL_MASK) != 0 && (keyval == Gdk.Key.k || keyval == Gdk.Key.K))) {
                ensure_command_palette_populated ();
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
                if (keyval == Gdk.Key.ISO_Left_Tab || keyval == Gdk.Key.Tab) return true;
                return false;
            }

            // Global Font Size Shortcuts: Ctrl+= / Ctrl++ (increase), Ctrl+- (decrease), Ctrl+0 (reset)
            if ((state & Gdk.ModifierType.CONTROL_MASK) != 0) {
                if (keyval == Gdk.Key.plus || keyval == Gdk.Key.equal || keyval == Gdk.Key.KP_Add) {
                    increase_font_size ();
                    return true;
                }
                if (keyval == Gdk.Key.minus || keyval == Gdk.Key.underscore || keyval == Gdk.Key.KP_Subtract) {
                    decrease_font_size ();
                    return true;
                }
                if (keyval == Gdk.Key.@0 || keyval == Gdk.Key.KP_0) {
                    reset_font_size ();
                    return true;
                }
            }

            // On stats page: Escape returns based on where stats was opened
            if (stack.visible_child_name == "stats") {
                if (keyval == Gdk.Key.Escape) {
                    close_stats ();
                    return true;
                }
                return false;
            }

            // On results: Enter repeats; Esc starts next test; s opens stats; p practices errors
            if (stack.visible_child_name == "results") {
                if (keyval == Gdk.Key.Return || keyval == Gdk.Key.KP_Enter) {
                    repeat_test ();
                    return true;
                }
                if (keyval == Gdk.Key.Escape) {
                    restart_test ();
                    return true;
                }
                if (keyval == Gdk.Key.s || keyval == Gdk.Key.S) {
                    show_stats ();
                    return true;
                }
                if (keyval == Gdk.Key.p || keyval == Gdk.Key.P) {
                    on_practice_requested ();
                    return true;
                }
                return false;
            }

            // When test is failed: Enter repeats; Space/Esc restarts
            if (engine.state == EngineState.FAILED) {
                if (keyval == Gdk.Key.Return || keyval == Gdk.Key.KP_Enter) {
                    repeat_test ();
                    return true;
                }
                if (keyval == Gdk.Key.space || keyval == Gdk.Key.Escape) {
                    restart_test ();
                    return true;
                }
                return true;
            }

            // Escape restarts test
            if (keyval == Gdk.Key.Escape) {
                restart_test ();
                return true;
            }

            // Backspace handling
            if (keyval == Gdk.Key.BackSpace) {
                bool is_ctrl = (state & Gdk.ModifierType.CONTROL_MASK) != 0;
                engine.handle_backspace (is_ctrl);
                SoundManager.get_default ().play_click ();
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
                SoundManager.get_default ().play_click ();
                return true;
            }

            return false;
        }

        private void on_engine_state_changed (EngineState state) {
            if (mode_bar != null) {
                mode_bar.set_idle_state (state == EngineState.IDLE);
            }
            if (state == EngineState.RUNNING) {
                stop_failed_restart_timer ();
                start_timer_tick ();
            } else if (state == EngineState.COMPLETED) {
                stop_failed_restart_timer ();
                stop_timer_tick ();
                show_results ();
            } else if (state == EngineState.FAILED) {
                stop_timer_tick ();
                update_hud ();
                start_failed_restart_timer ();
            } else if (state == EngineState.IDLE) {
                stop_failed_restart_timer ();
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

        private void start_failed_restart_timer () {
            stop_failed_restart_timer ();
            failed_restart_source_id = GLib.Timeout.add (1500, () => {
                failed_restart_source_id = 0;
                if (engine.state == EngineState.FAILED) {
                    restart_test ();
                }
                return Source.REMOVE;
            });
        }

        private void stop_failed_restart_timer () {
            if (failed_restart_source_id != 0) {
                uint id = failed_restart_source_id;
                failed_restart_source_id = 0;
                GLib.Source.remove (id);
            }
        }

        private void on_canvas_margin_changed (double mx) {
            int target = (int) Math.round (mx);
            if (hud_progress.margin_start != target) {
                hud_progress.margin_start = target;
            }
        }

        private void update_hud () {
            int target_margin = (int) Math.round (canvas.get_effective_margin_x ());
            if (hud_progress.margin_start != target_margin) {
                hud_progress.margin_start = target_margin;
            }
            bool idle = engine.state == EngineState.IDLE;
            language_badge.visible = idle;
            hud_progress.visible = !idle;

            if (engine.state == EngineState.FAILED) {
                hud_progress.add_css_class ("hud-error");
                double acc = engine.get_accuracy ();
                string acc_str;
                if (acc == Math.floor (acc)) {
                    acc_str = "%d%%".printf ((int) acc);
                } else {
                    double rounded_1dp = Math.round (acc * 10.0) / 10.0;
                    if (rounded_1dp >= (double) engine.min_accuracy) {
                        rounded_1dp = (double) engine.min_accuracy - 0.1;
                    }
                    acc_str = "%.1f%%".printf (rounded_1dp);
                }
                hud_progress.set_text ("test failed (%s < %d%%)".printf (acc_str, engine.min_accuracy));
                return;
            }
            hud_progress.remove_css_class ("hud-error");
            if (engine.mode == TestMode.WORDS) {
                hud_progress.set_text ("%d/%d".printf (engine.current_word_index, engine.mode_limit));
            } else if (engine.mode == TestMode.TIME) {
                int remaining = (int) Math.ceil (engine.get_remaining_seconds ());
                if (remaining < 0) {
                    remaining = 0;
                }
                hud_progress.set_text ("%d".printf (remaining));
            } else {
                hud_progress.set_text ("%d".printf (engine.current_word_index));
            }
        }

        private void show_results () {
            mode_bar.visible = true;
            last_result_is_pb = false;
            last_result_pb_ref = 0.0;
            if (!engine.is_practice) {
                var store = StatsStore.get_default ();
                string query_mode = (engine.mode == TestMode.WORDS) ? "words" : "time";
                last_result_pb_ref = store.get_best_wpm_for (
                    query_mode, engine.mode_limit, engine.language, engine.punctuation_enabled, engine.numbers_enabled
                );
                bool is_pb = false;
                store.record_result (engine, out is_pb);
                last_result_is_pb = is_pb;
            }
            refresh_results_view ();
            stack.visible_child_name = "results";
        }

        private void refresh_results_view () {
            results_view.show_results (engine, last_result_is_pb, last_result_pb_ref);
        }

        private void show_stats () {
            stats_origin = stack.visible_child_name;
            if (stats_origin != "results") {
                stats_origin = "typing";
            }
            stop_timer_tick ();
            if (engine.state == EngineState.RUNNING) {
                engine.pause ();
            }
            mode_bar.visible = false;
            ensure_stats_view ();
            stats_view.refresh ();
            stack.visible_child_name = "stats";
            this.set_focus (null);
        }

        private void toggle_stats () {
            if (stack.visible_child_name == "stats") {
                close_stats ();
            } else {
                show_stats ();
            }
        }

        private void on_practice_requested () {
            var error_words = engine.get_error_words ();
            if (error_words.length > 0) {
                stop_timer_tick ();
                engine.start_practice_words (error_words);
                switch_to_typing ();
                update_hud ();
                this.set_focus (null);
            }
        }

        private void repeat_test () {
            stop_failed_restart_timer ();
            stop_timer_tick ();
            engine.repeat ();
            switch_to_typing ();
            update_hud ();
            this.set_focus (null);
        }

        private void restart_test () {
            stop_failed_restart_timer ();
            stop_timer_tick ();
            int limit = (current_mode == TestMode.WORDS) ? current_word_limit : current_time_limit;
            engine.reset (current_mode, limit);
            mode_bar.update_mode_ui (current_mode, current_word_limit, current_time_limit, engine.punctuation_enabled, engine.numbers_enabled);
            switch_to_typing ();
            update_hud ();
            this.set_focus (null);
        }

        private void switch_to_typing () {
            mode_bar.visible = true;
            stack.visible_child_name = "typing";
        }
    }
}
