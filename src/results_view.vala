namespace Pace {
    public class ResultsView : Gtk.Box {
        // Flat typography results elements
        private Gtk.Label result_wpm_value;
        private Gtk.Label result_acc_value;
        private Gtk.Label result_type_value;
        private Gtk.Label result_raw_value;
        private Gtk.Label result_chars_value;
        private Gtk.Label result_time_value;
        private Gtk.Label result_consistency_value;

        public signal void restart_requested ();
        public signal void repeat_requested ();

        public ResultsView () {
            Object (
                orientation: Gtk.Orientation.VERTICAL,
                spacing: 32
            );
        }

        construct {
            add_css_class ("results-page");
            width_request = 768;
            valign = Gtk.Align.CENTER;
            halign = Gtk.Align.CENTER;
            margin_top = 32;
            margin_bottom = 32;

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

            append (hero_row);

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

            append (stats_row);

            // 3. Minimal Icon Action Buttons (Monkeytype: > ↻ !)
            var action_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            action_box.halign = Gtk.Align.CENTER;
            action_box.margin_top = 16;

            var restart_btn = create_icon_action_button ("pace-arrow-right-symbolic", "Next Test (Escape)");
            restart_btn.clicked.connect (() => {
                restart_requested ();
            });

            var repeat_btn = create_icon_action_button ("pace-rotate-cw-symbolic", "Repeat Test (Enter)");
            repeat_btn.clicked.connect (() => {
                repeat_requested ();
            });

            var practice_btn = create_icon_action_button ("pace-alert-circle-symbolic", "Practice Words (coming soon)");

            action_box.append (restart_btn);
            action_box.append (repeat_btn);
            action_box.append (practice_btn);
            append (action_box);

            // 4. Subtle Keycap Hints
            var restart_hint = build_results_hint ();
            append (restart_hint);
        }

        public void show_results (Engine engine) {
            int net_wpm = (int) Math.round (engine.get_net_wpm ());
            int raw_wpm = (int) Math.round (engine.get_raw_wpm ());
            int acc = (int) Math.round (engine.get_accuracy ());
            double elapsed = engine.get_elapsed_seconds ();

            var chars = engine.get_character_breakdown ();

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
    }
}
