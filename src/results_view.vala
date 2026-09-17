namespace Pace {
    public class ResultsView : Gtk.Box {
        // Flat typography results elements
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

        public signal void restart_requested ();
        public signal void repeat_requested ();
        public signal void practice_requested ();
        public signal void stats_requested ();

        public ResultsView () {
            Object (
                orientation: Gtk.Orientation.VERTICAL,
                spacing: 20
            );
        }

        construct {
            add_css_class ("results-page");
            width_request = 800;
            valign = Gtk.Align.FILL;
            halign = Gtk.Align.CENTER;
            vexpand = true;
            margin_top = 8;
            margin_bottom = 28;

            // Top spacer: gives optical centering to hero metrics & chart
            var top_spacer = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            top_spacer.vexpand = true;
            append (top_spacer);

            // 1. Hero Row (WPM, Accuracy, and PB Badge)
            var hero_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 96);
            hero_row.halign = Gtk.Align.CENTER;
            hero_row.valign = Gtk.Align.CENTER;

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

            // Personal Best Celebratory Badge
            pb_badge = new Gtk.Label ("★ personal best");
            pb_badge.add_css_class ("pb-badge");
            pb_badge.valign = Gtk.Align.CENTER;
            pb_badge.visible = false;
            hero_row.append (pb_badge);

            append (hero_row);

            // 3. Secondary Metrics Row (Flat Minimal Numbers, Zero Cards)
            var stats_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 48);
            stats_row.halign = Gtk.Align.CENTER;
            stats_row.add_css_class ("results-stats-row");

            Gtk.Label type_lbl, raw_lbl, chars_lbl, con_lbl, time_lbl;
            stats_row.append (make_stat_block ("test type", out type_lbl));
            stats_row.append (make_stat_block ("raw", out raw_lbl));
            stats_row.append (make_stat_block ("characters", out chars_lbl));
            stats_row.append (make_stat_block ("consistency", out con_lbl));
            stats_row.append (make_stat_block ("time", out time_lbl));

            result_type_value = type_lbl;
            result_raw_value = raw_lbl;
            result_chars_value = chars_lbl;
            result_consistency_value = con_lbl;
            result_time_value = time_lbl;

            result_type_value.add_css_class ("result-type");
            result_chars_value.add_css_class ("result-characters");

            append (stats_row);

            // Bottom spacer: pushes action buttons and shortcut hints to the bottom of the window
            var bottom_spacer = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            bottom_spacer.vexpand = true;
            append (bottom_spacer);

            // 4. Footer: Minimal Icon Action Buttons + Subtle Keycap Hints
            var footer_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 8);
            footer_box.halign = Gtk.Align.CENTER;
            footer_box.valign = Gtk.Align.END;

            var action_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            action_box.halign = Gtk.Align.CENTER;

            restart_btn = create_icon_action_button ("pace-arrow-right-symbolic", "Next Test (Esc / Space)");
            restart_btn.clicked.connect (() => {
                restart_requested ();
            });

            repeat_btn = create_icon_action_button ("pace-rotate-cw-symbolic", "Repeat Test (Enter)");
            repeat_btn.clicked.connect (() => {
                repeat_requested ();
            });

            practice_btn = create_icon_action_button ("pace-alert-circle-symbolic", "Practice Missed Words (p)");
            practice_btn.clicked.connect (() => {
                practice_requested ();
            });

            stats_btn = create_icon_action_button ("pace-chart-symbolic", "View Statistics & History (s)");
            stats_btn.clicked.connect (() => {
                stats_requested ();
            });

            action_box.append (restart_btn);
            action_box.append (repeat_btn);
            action_box.append (practice_btn);
            action_box.append (stats_btn);
            footer_box.append (action_box);

            // 5. Subtle Keycap Hints
            var restart_hint = build_results_hint ();
            footer_box.append (restart_hint);

            append (footer_box);
        }

        public void show_results (Engine engine, bool is_personal_best = false) {
            int net_wpm = (int) Math.round (engine.get_net_wpm ());
            int raw_wpm = (int) Math.round (engine.get_raw_wpm ());
            int acc = (int) Math.round (engine.get_accuracy ());
            double elapsed = engine.get_elapsed_seconds ();

            var chars = engine.get_character_breakdown ();

            result_wpm_value.set_text ("%d".printf (net_wpm));
            result_acc_value.set_text ("%d%%".printf (acc));

            pb_badge.visible = is_personal_best;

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

            // Practice Button Sensitivity
            var error_words = engine.get_error_words ();
            practice_btn.sensitive = (error_words.length > 0);
            if (error_words.length > 0) {
                practice_btn.tooltip_text = "Practice %d Missed Words (p)".printf ((int) error_words.length);
            } else {
                practice_btn.tooltip_text = "No missed words to practice";
            }
        }

        private Gtk.Button create_icon_action_button (string icon_name, string tooltip) {
            var btn = new Gtk.Button ();
            var icon = new Gtk.Image.from_icon_name (icon_name);
            icon.pixel_size = 22;
            btn.set_child (icon);
            btn.can_focus = false;
            btn.focus_on_click = false;
            btn.set_cursor_from_name ("pointer");
            btn.tooltip_text = tooltip;
            btn.add_css_class ("flat");
            btn.add_css_class ("icon-action-btn");
            return btn;
        }

        private Gtk.Widget build_results_hint () {
            var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 18);
            box.halign = Gtk.Align.CENTER;
            box.margin_top = 4;
            box.add_css_class ("results-hint");

            box.append (make_key_hint ("esc", "next test"));
            box.append (make_key_hint ("enter", "repeat"));
            box.append (make_key_hint ("p", "practice"));
            box.append (make_key_hint ("s", "stats"));
            box.append (make_key_hint ("tab", "command line"));

            return box;
        }

        private Gtk.Box make_key_hint (string key, string desc) {
            var item = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            var k = new Gtk.Label (key);
            k.add_css_class ("keycap");
            var d = new Gtk.Label (desc);
            d.add_css_class ("hint-text");
            item.append (k);
            item.append (d);
            return item;
        }

        private Gtk.Box make_stat_block (string label_text, out Gtk.Label value_label, string? sublabel_text = null) {
            var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            box.halign = Gtk.Align.CENTER;
            box.add_css_class ("stat-block");

            var lbl = new Gtk.Label (label_text);
            lbl.add_css_class ("stat-lbl");
            lbl.xalign = 0.5f;

            value_label = new Gtk.Label ("--");
            value_label.add_css_class ("stat-val");
            value_label.xalign = 0.5f;

            box.append (lbl);
            box.append (value_label);

            if (sublabel_text != null) {
                var sublbl = new Gtk.Label (sublabel_text);
                sublbl.add_css_class ("stat-sublbl");
                box.append (sublbl);
            }

            return box;
        }
    }
}
