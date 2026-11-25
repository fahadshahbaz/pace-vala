namespace Pace {
    public class ResultsView : Gtk.Box {
        // Typographic hero metrics & data displays (strictly flat, zero card clutter)
        public Gtk.Label result_wpm_value { get; private set; }
        public Gtk.Label result_acc_value { get; private set; }
        public Gtk.Label result_type_value { get; private set; }
        public Gtk.Label result_raw_value { get; private set; }
        public Gtk.Label result_chars_value { get; private set; }
        public Gtk.Label result_time_value { get; private set; }
        public Gtk.Label result_consistency_value { get; private set; }
        public Gtk.Label pb_badge { get; private set; }

        public Gtk.Button restart_btn { get; private set; }
        public Gtk.Button repeat_btn { get; private set; }
        public Gtk.Button practice_btn { get; private set; }
        public Gtk.Button stats_btn { get; private set; }

        public ResultChart result_chart { get; private set; }

        public signal void restart_requested ();
        public signal void repeat_requested ();
        public signal void practice_requested ();
        public signal void stats_requested ();

        public ResultsView () {
            Object (
                orientation: Gtk.Orientation.VERTICAL,
                spacing: 0
            );
        }

        construct {
            add_css_class ("results-page");
            valign = Gtk.Align.FILL;
            halign = Gtk.Align.FILL;
            vexpand = true;
            hexpand = true;

            // Clamp container to keep ~75% window width and generous negative space
            var clamp = new Adw.Clamp ();
            clamp.maximum_size = 1040;
            clamp.tightening_threshold = 840;
            clamp.valign = Gtk.Align.CENTER;
            clamp.halign = Gtk.Align.FILL;
            clamp.vexpand = true;
            clamp.hexpand = true;
            clamp.margin_start = 32;
            clamp.margin_end = 32;

            var center_container = new Gtk.Box (Gtk.Orientation.VERTICAL, 24);
            center_container.valign = Gtk.Align.CENTER;
            center_container.halign = Gtk.Align.FILL;
            center_container.hexpand = true;
            center_container.add_css_class ("results-content");

            // 2-Column Grid matching Monkeytype
            // Column 0: Left meta stats (wpm, acc, test type)
            // Column 1: Spline chart and secondary stats (raw, characters, consistency, time)
            var grid = new Gtk.Grid ();
            grid.column_spacing = 32;
            grid.row_spacing = 20;
            grid.hexpand = true;
            grid.halign = Gtk.Align.FILL;

            // --- Row 0, Col 0: Hero WPM & ACC ---
            var meta_col = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
            meta_col.valign = Gtk.Align.START;
            meta_col.set_size_request (130, -1);
            meta_col.add_css_class ("results-meta-col");

            // Net WPM
            var wpm_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            var wpm_lbl = new Gtk.Label ("wpm");
            wpm_lbl.add_css_class ("hero-lbl");
            wpm_lbl.add_css_class ("wpm-hero-label");
            wpm_lbl.xalign = 0.0f;
            wpm_box.append (wpm_lbl);

            result_wpm_value = new Gtk.Label ("0");
            result_wpm_value.add_css_class ("wpm-hero");
            result_wpm_value.add_css_class ("wpm-hero-val");
            result_wpm_value.xalign = 0.0f;
            wpm_box.append (result_wpm_value);
            meta_col.append (wpm_box);

            // Accuracy
            var acc_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            var acc_lbl = new Gtk.Label ("acc");
            acc_lbl.add_css_class ("hero-lbl");
            acc_lbl.add_css_class ("wpm-hero-label");
            acc_lbl.xalign = 0.0f;
            acc_box.append (acc_lbl);

            result_acc_value = new Gtk.Label ("100%");
            result_acc_value.add_css_class ("acc-hero-val");
            result_acc_value.add_css_class ("wpm-hero");
            result_acc_value.xalign = 0.0f;
            acc_box.append (result_acc_value);
            meta_col.append (acc_box);

            grid.attach (meta_col, 0, 0, 1, 1);

            // --- Row 0, Col 1: Right Spline Chart ---
            result_chart = new ResultChart ();
            result_chart.hexpand = true;
            result_chart.valign = Gtk.Align.FILL;
            grid.attach (result_chart, 1, 0, 1, 1);

            // --- Row 1, Col 0: Test Type & PB Badge ---
            var type_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 3);
            type_box.valign = Gtk.Align.START;
            type_box.set_size_request (130, -1);

            var type_lbl = new Gtk.Label ("test type");
            type_lbl.add_css_class ("stat-lbl");
            type_lbl.xalign = 0.0f;
            type_box.append (type_lbl);

            result_type_value = new Gtk.Label ("words 25\nenglish");
            result_type_value.add_css_class ("result-type");
            result_type_value.xalign = 0.0f;
            type_box.append (result_type_value);

            pb_badge = new Gtk.Label ("★ personal best");
            pb_badge.add_css_class ("pb-badge");
            pb_badge.halign = Gtk.Align.START;
            pb_badge.visible = false;
            type_box.append (pb_badge);

            grid.attach (type_box, 0, 1, 1, 1);

            // --- Row 1, Col 1: Secondary Metrics Row (spanning directly under chart) ---
            var stats_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            stats_row.halign = Gtk.Align.FILL;
            stats_row.hexpand = true;
            stats_row.homogeneous = true;
            stats_row.margin_start = 48;
            stats_row.margin_end = 44;
            stats_row.add_css_class ("results-stats-row");

            Gtk.Label raw_lbl, chars_lbl, con_lbl, time_lbl;
            stats_row.append (make_stat_column ("raw", out raw_lbl));
            stats_row.append (make_stat_column ("characters", out chars_lbl));
            stats_row.append (make_stat_column ("consistency", out con_lbl));
            stats_row.append (make_stat_column ("time", out time_lbl));

            result_raw_value = raw_lbl;
            result_chars_value = chars_lbl;
            result_consistency_value = con_lbl;
            result_time_value = time_lbl;

            result_chars_value.add_css_class ("result-characters");

            grid.attach (stats_row, 1, 1, 1, 1);

            center_container.append (grid);

            // 3. Clean Action Buttons Row (Monkeytype minimalist icon actions)
            var action_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            action_box.halign = Gtk.Align.CENTER;
            action_box.margin_top = 8;
            action_box.add_css_class ("results-actions-row");

            restart_btn = create_action_button ("pace-arrow-right-symbolic", "Next Test (Esc)");
            restart_btn.clicked.connect (() => {
                restart_requested ();
            });

            repeat_btn = create_action_button ("pace-rotate-cw-symbolic", "Repeat Test (Enter)");
            repeat_btn.clicked.connect (() => {
                repeat_requested ();
            });

            practice_btn = create_action_button ("pace-alert-circle-symbolic", "Practice Missed Words (p)");
            practice_btn.clicked.connect (() => {
                practice_requested ();
            });

            stats_btn = create_action_button ("pace-chart-symbolic", "View Statistics & History (s)");
            stats_btn.clicked.connect (() => {
                stats_requested ();
            });

            action_box.append (restart_btn);
            action_box.append (repeat_btn);
            action_box.append (practice_btn);
            action_box.append (stats_btn);
            center_container.append (action_box);

            clamp.set_child (center_container);
            append (clamp);

            // 4. Dedicated Window Footer for Keyboard Shortcuts
            var footer = build_footer_hints ();
            append (footer);
        }

        public void show_results (Engine engine, bool is_personal_best = false, double pb_wpm_override = -1.0) {
            int net_wpm = (int) Math.round (engine.get_net_wpm ());
            int raw_wpm = (int) Math.round (engine.get_raw_wpm ());
            int acc = (int) Math.round (engine.get_accuracy ());
            double elapsed = engine.get_elapsed_seconds ();

            var chars = engine.get_character_breakdown ();
            var cur_theme = ThemeManager.get_default ().current_theme;

            result_wpm_value.set_text ("%d".printf (net_wpm));
            result_acc_value.set_text ("%d%%".printf (acc));

            pb_badge.visible = is_personal_best;

            string lang_label = "english";
            if (engine.language == "english_1k") {
                lang_label = "english 1k";
            } else if (engine.language == "english_5k") {
                lang_label = "english 5k";
            }

            string mod_suffix = "";
            if (engine.punctuation_enabled) {
                mod_suffix += "\npunctuation";
            }
            if (engine.numbers_enabled) {
                mod_suffix += "\nnumbers";
            }

            string type_str = engine.is_practice
                ? "practice / %s%s".printf (lang_label, mod_suffix)
                : ((engine.mode == TestMode.WORDS)
                    ? "words %d / %s%s".printf (engine.mode_limit, lang_label, mod_suffix)
                    : "time %ds / %s%s".printf (engine.mode_limit, lang_label, mod_suffix));
            result_type_value.set_text (type_str);

            result_raw_value.set_text ("%d".printf (raw_wpm));
            result_consistency_value.set_text ("%.0f%%".printf (engine.get_consistency ()));

            // Color-coded character breakdown: cor / inc / ext / mis (themed)
            result_chars_value.set_markup (
                ("<span color=\"%s\">%d</span>" +
                 "<span color=\"%s\">/</span>" +
                 "<span color=\"%s\">%d</span>" +
                 "<span color=\"%s\">/</span>" +
                 "<span color=\"%s\">%d</span>" +
                 "<span color=\"%s\">/</span>" +
                 "<span color=\"%s\">%d</span>").printf (
                    cur_theme.text_color, chars.correct,
                    cur_theme.text_muted_color,
                    cur_theme.error_color, chars.incorrect,
                    cur_theme.text_muted_color,
                    cur_theme.overflow_color, chars.extra,
                    cur_theme.text_muted_color,
                    cur_theme.text_subtle_color, chars.missed
                )
            );

            result_time_value.set_text ("%.0fs".printf (elapsed));

            double pb_wpm = 0.0;
            if (!engine.is_practice) {
                if (pb_wpm_override >= 0.0) {
                    pb_wpm = pb_wpm_override;
                } else {
                    string query_mode = (engine.mode == TestMode.WORDS) ? "words" : "time";
                    pb_wpm = StatsStore.get_default ().get_best_wpm_for (
                        query_mode, engine.mode_limit, engine.language, engine.punctuation_enabled, engine.numbers_enabled
                    );
                }
            }

            // Populate Cairo timeline curve with PB reference
            result_chart.set_timeline (engine.get_timeline (), pb_wpm);

            // Practice Button Sensitivity
            var error_words = engine.get_error_words ();
            practice_btn.sensitive = (error_words.length > 0);
            if (error_words.length > 0) {
                practice_btn.tooltip_text = "Practice %d Missed Words (p)".printf ((int) error_words.length);
            } else {
                practice_btn.tooltip_text = "No missed words to practice";
            }
        }

        private Gtk.Button create_action_button (string icon_name, string tooltip_label) {
            var btn = new Gtk.Button ();
            btn.can_focus = false;
            btn.focus_on_click = false;
            btn.set_cursor_from_name ("pointer");
            btn.add_css_class ("action-btn");
            btn.add_css_class ("icon-action-btn");
            btn.tooltip_text = tooltip_label;

            var icon = new Gtk.Image.from_icon_name (icon_name);
            icon.pixel_size = 16;
            btn.set_child (icon);
            return btn;
        }

        private Gtk.Widget build_footer_hints () {
            var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 20);
            box.halign = Gtk.Align.CENTER;
            box.valign = Gtk.Align.END;
            box.margin_bottom = 28;
            box.add_css_class ("results-footer-hints");

            box.append (make_key_hint ("esc", "next test"));
            box.append (make_key_hint ("enter", "repeat"));
            box.append (make_key_hint ("p", "practice"));
            box.append (make_key_hint ("s", "stats"));
            box.append (make_key_hint ("tab", "command palette"));

            return box;
        }

        private Gtk.Box make_key_hint (string key, string desc) {
            var item = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            item.valign = Gtk.Align.CENTER;

            var k = new Gtk.Label (key);
            k.add_css_class ("keycap");

            var d = new Gtk.Label (desc);
            d.add_css_class ("hint-text");

            item.append (k);
            item.append (d);
            return item;
        }

        private Gtk.Box make_stat_column (string label_text, out Gtk.Label value_label) {
            var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            box.halign = Gtk.Align.CENTER;
            box.hexpand = true;
            box.add_css_class ("stat-block");

            var lbl = new Gtk.Label (label_text);
            lbl.add_css_class ("stat-lbl");
            lbl.xalign = 0.5f;

            var val = new Gtk.Label ("-");
            val.add_css_class ("stat-val");
            val.xalign = 0.5f;

            value_label = val;

            box.append (lbl);
            box.append (val);

            return box;
        }
    }
}
