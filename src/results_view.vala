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

            // Main center container with ample negative space (open canvas layout)
            var center_container = new Gtk.Box (Gtk.Orientation.VERTICAL, 24);
            center_container.valign = Gtk.Align.CENTER;
            center_container.halign = Gtk.Align.CENTER;
            center_container.vexpand = true;
            center_container.add_css_class ("results-content");

            // 1. Top Mode Meta Row (Subtle, clean, unboxed)
            var meta_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            meta_row.halign = Gtk.Align.FILL;
            meta_row.valign = Gtk.Align.CENTER;

            var mode_icon = new Gtk.Image.from_icon_name ("pace-timer-symbolic");
            mode_icon.pixel_size = 14;
            mode_icon.add_css_class ("result-meta-icon");
            meta_row.append (mode_icon);

            result_type_value = new Gtk.Label ("words 25 / english");
            result_type_value.add_css_class ("result-type");
            result_type_value.xalign = 0.0f;
            meta_row.append (result_type_value);

            var meta_spacer = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            meta_spacer.hexpand = true;
            meta_row.append (meta_spacer);

            // Personal Best Badge (clean typographic pill, no neon glow)
            pb_badge = new Gtk.Label ("★ personal best");
            pb_badge.add_css_class ("pb-badge");
            pb_badge.valign = Gtk.Align.CENTER;
            pb_badge.visible = false;
            meta_row.append (pb_badge);

            center_container.append (meta_row);

            // 2. Hero Metrics Row: WPM & Accuracy (Bold, unboxed typography, center aligned)
            var hero_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 56);
            hero_row.halign = Gtk.Align.CENTER;
            hero_row.valign = Gtk.Align.CENTER;

            // Net WPM
            var wpm_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            wpm_box.halign = Gtk.Align.CENTER;
            var wpm_lbl = new Gtk.Label ("wpm");
            wpm_lbl.add_css_class ("hero-lbl");
            wpm_lbl.add_css_class ("wpm-hero-label");
            wpm_lbl.xalign = 0.5f;
            wpm_box.append (wpm_lbl);

            result_wpm_value = new Gtk.Label ("0");
            result_wpm_value.add_css_class ("wpm-hero");
            result_wpm_value.add_css_class ("wpm-hero-val");
            result_wpm_value.xalign = 0.5f;
            wpm_box.append (result_wpm_value);

            hero_row.append (wpm_box);

            // Accuracy
            var acc_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            acc_box.halign = Gtk.Align.CENTER;
            var acc_lbl = new Gtk.Label ("acc");
            acc_lbl.add_css_class ("hero-lbl");
            acc_lbl.add_css_class ("wpm-hero-label");
            acc_lbl.xalign = 0.5f;
            acc_box.append (acc_lbl);

            result_acc_value = new Gtk.Label ("100%");
            result_acc_value.add_css_class ("acc-hero-val");
            result_acc_value.add_css_class ("wpm-hero");
            result_acc_value.xalign = 0.5f;
            acc_box.append (result_acc_value);

            hero_row.append (acc_box);

            center_container.append (hero_row);

            // 3. Performance Graph (Cairo curve, borderless, seamless integration)
            result_chart = new ResultChart ();
            center_container.append (result_chart);

            // 4. Secondary Metrics (Pure Typographic Columns - Zero Cards)
            var stats_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 32);
            stats_row.halign = Gtk.Align.FILL;
            stats_row.hexpand = true;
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

            center_container.append (stats_row);

            // 5. Clean Action Buttons Row (No glow, no dual keycap clutter)
            var action_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            action_box.halign = Gtk.Align.CENTER;
            action_box.margin_top = 8;
            action_box.add_css_class ("results-actions-row");

            restart_btn = create_action_button ("pace-arrow-right-symbolic", "Next Test");
            restart_btn.tooltip_text = "Next Test (Esc / Space)";
            restart_btn.clicked.connect (() => {
                restart_requested ();
            });

            repeat_btn = create_action_button ("pace-rotate-cw-symbolic", "Repeat");
            repeat_btn.tooltip_text = "Repeat Test (Enter)";
            repeat_btn.clicked.connect (() => {
                repeat_requested ();
            });

            practice_btn = create_action_button ("pace-alert-circle-symbolic", "Practice");
            practice_btn.tooltip_text = "Practice Missed Words (p)";
            practice_btn.clicked.connect (() => {
                practice_requested ();
            });

            stats_btn = create_action_button ("pace-chart-symbolic", "Stats");
            stats_btn.tooltip_text = "View Statistics & History (s)";
            stats_btn.clicked.connect (() => {
                stats_requested ();
            });

            action_box.append (restart_btn);
            action_box.append (repeat_btn);
            action_box.append (practice_btn);
            action_box.append (stats_btn);
            center_container.append (action_box);

            append (center_container);

            // 6. Dedicated Window Footer for Keyboard Shortcuts
            var footer = build_footer_hints ();
            append (footer);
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
                : ((engine.mode == TestMode.TIME)
                    ? "time %ds / english".printf (engine.mode_limit)
                    : "zen / english");
            result_type_value.set_text (type_str);

            result_raw_value.set_text ("%d".printf (raw_wpm));
            result_consistency_value.set_text ("%.0f%%".printf (engine.get_consistency ()));

            // Color-coded character breakdown: cor / inc / ext / mis (themed)
            var cur_theme = ThemeManager.get_default ().current_theme;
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

            // Populate Cairo timeline curve
            result_chart.set_timeline (engine.get_timeline ());

            // Practice Button Sensitivity
            var error_words = engine.get_error_words ();
            practice_btn.sensitive = (error_words.length > 0);
            if (error_words.length > 0) {
                practice_btn.tooltip_text = "Practice %d Missed Words (p)".printf ((int) error_words.length);
            } else {
                practice_btn.tooltip_text = "No missed words to practice";
            }
        }

        private Gtk.Button create_action_button (string icon_name, string text) {
            var btn = new Gtk.Button ();
            btn.can_focus = false;
            btn.focus_on_click = false;
            btn.set_cursor_from_name ("pointer");
            btn.add_css_class ("action-btn");

            var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
            box.valign = Gtk.Align.CENTER;

            var icon = new Gtk.Image.from_icon_name (icon_name);
            icon.pixel_size = 15;
            box.append (icon);

            var lbl = new Gtk.Label (text);
            box.append (lbl);

            btn.set_child (box);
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
            box.halign = Gtk.Align.START;
            box.hexpand = true;
            box.add_css_class ("stat-block");

            var lbl = new Gtk.Label (label_text);
            lbl.add_css_class ("stat-lbl");
            lbl.xalign = 0.0f;

            var val = new Gtk.Label ("-");
            val.add_css_class ("stat-val");
            val.xalign = 0.0f;

            value_label = val;

            box.append (lbl);
            box.append (val);

            return box;
        }
    }
}
