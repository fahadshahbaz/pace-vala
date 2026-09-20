namespace Pace {
    public class StatsView : Gtk.Box {
        // Hero Vitals Labels
        private Gtk.Label lbl_total_tests;
        private Gtk.Label lbl_total_time;
        private Gtk.Label lbl_total_words;
        private Gtk.Label lbl_best_wpm;
        private Gtk.Label lbl_streak_val;
        private Gtk.Label lbl_streak_sub;

        // Activity Heatmap
        private HeatmapWidget heatmap_widget;

        // Momentum Comparison Matrix
        private Gtk.Label lbl_mom_wpm_best;
        private Gtk.Label lbl_mom_wpm_avg;
        private Gtk.Label lbl_mom_wpm_rec;
        private Gtk.Label lbl_mom_wpm_trend;

        private Gtk.Label lbl_mom_raw_best;
        private Gtk.Label lbl_mom_raw_avg;
        private Gtk.Label lbl_mom_raw_rec;
        private Gtk.Label lbl_mom_raw_trend;

        private Gtk.Label lbl_mom_acc_best;
        private Gtk.Label lbl_mom_acc_avg;
        private Gtk.Label lbl_mom_acc_rec;
        private Gtk.Label lbl_mom_acc_trend;

        private Gtk.Label lbl_mom_con_best;
        private Gtk.Label lbl_mom_con_avg;
        private Gtk.Label lbl_mom_con_rec;
        private Gtk.Label lbl_mom_con_trend;

        private MomentumTrendChart momentum_trend_chart;

        // Personal Bests Grid
        private Gtk.Grid pb_grid;

        // History Table & Controls
        private string history_filter = "all";
        private int history_limit = 25;
        private int total_history_count = 0;
        private Gtk.Button btn_filter_all;
        private Gtk.Button btn_filter_words;
        private Gtk.Button btn_filter_time;
        private Gtk.Box history_list_box;
        private Gtk.Label history_empty_label;
        private Gtk.Button load_more_btn;

        // Actions & Feedback
        private Gtk.Button clear_btn;
        private bool clear_confirming = false;
        private uint clear_timeout_id = 0;
        private Gtk.Label toast_label;
        private uint toast_timeout_id = 0;

        public signal void back_requested ();

        public StatsView () {
            Object (
                orientation: Gtk.Orientation.VERTICAL,
                spacing: 0
            );
        }

        construct {
            add_css_class ("stats-page");
            hexpand = true;
            vexpand = true;

            // 1. Navigation Header
            var nav_bar = new Gtk.CenterBox ();
            nav_bar.add_css_class ("stats-nav-bar");
            nav_bar.hexpand = true;

            var back_btn = new Gtk.Button.with_label ("← Back (esc)");
            back_btn.add_css_class ("flat");
            back_btn.add_css_class ("stats-back-btn");
            back_btn.can_focus = false;
            back_btn.focus_on_click = false;
            back_btn.clicked.connect (() => back_requested ());
            nav_bar.set_start_widget (back_btn);

            var title_lbl = new Gtk.Label ("Statistics");
            title_lbl.add_css_class ("stats-title");
            nav_bar.set_center_widget (title_lbl);

            var action_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 10);
            action_box.valign = Gtk.Align.CENTER;

            var export_btn = new Gtk.Button.with_label ("Export CSV");
            export_btn.add_css_class ("stats-action-btn");
            export_btn.can_focus = false;
            export_btn.focus_on_click = false;
            export_btn.clicked.connect (on_export_clicked);
            action_box.append (export_btn);

            clear_btn = new Gtk.Button.with_label ("Clear History");
            clear_btn.add_css_class ("stats-clear-btn");
            clear_btn.can_focus = false;
            clear_btn.focus_on_click = false;
            clear_btn.clicked.connect (on_clear_clicked);
            action_box.append (clear_btn);

            nav_bar.set_end_widget (action_box);

            var nav_clamp = new Adw.Clamp ();
            nav_clamp.maximum_size = 1040;
            nav_clamp.tightening_threshold = 840;
            nav_clamp.halign = Gtk.Align.FILL;
            nav_clamp.hexpand = true;
            nav_clamp.margin_start = 32;
            nav_clamp.margin_end = 32;
            nav_clamp.margin_top = 16;
            nav_clamp.margin_bottom = 8;
            nav_clamp.set_child (nav_bar);
            append (nav_clamp);

            // Toast banner (subtle status feedback)
            toast_label = new Gtk.Label ("");
            toast_label.add_css_class ("stats-toast");
            toast_label.halign = Gtk.Align.CENTER;
            toast_label.visible = false;
            append (toast_label);

            // 2. Scrollable Body
            var scroll = new Gtk.ScrolledWindow ();
            scroll.hexpand = true;
            scroll.vexpand = true;
            scroll.hscrollbar_policy = Gtk.PolicyType.NEVER;
            scroll.vscrollbar_policy = Gtk.PolicyType.AUTOMATIC;

            var body = new Gtk.Box (Gtk.Orientation.VERTICAL, 28);
            body.halign = Gtk.Align.FILL;
            body.hexpand = true;

            // SECTION 1: HERO VITALS (Flat, high-impact numbers)
            var vitals_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            vitals_box.add_css_class ("stats-overview-row");
            vitals_box.halign = Gtk.Align.FILL;
            vitals_box.hexpand = true;

            vitals_box.append (make_vital_card ("tests", out lbl_total_tests));
            vitals_box.append (make_vital_card ("time typing", out lbl_total_time));
            vitals_box.append (make_vital_card ("words typed", out lbl_total_words));
            vitals_box.append (make_vital_card ("best wpm", out lbl_best_wpm));
            vitals_box.append (make_streak_card (out lbl_streak_val, out lbl_streak_sub));
            body.append (vitals_box);

            // SECTION 2: HABIT ACTIVITY HEATMAP
            heatmap_widget = new HeatmapWidget ();
            body.append (heatmap_widget);

            // SECTION 3: PERFORMANCE MOMENTUM (Peak vs Lifetime Avg vs Recent Form)
            var momentum_box = build_momentum_section ();
            body.append (momentum_box);

            // SECTION 4: PERSONAL BESTS MATRIX
            var pb_section = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
            var pb_header = new Gtk.Label ("personal bests");
            pb_header.add_css_class ("stats-section-title");
            pb_header.xalign = 0;
            pb_section.append (pb_header);

            pb_grid = new Gtk.Grid ();
            pb_grid.add_css_class ("stats-pb-grid");
            pb_grid.column_spacing = 14;
            pb_grid.row_spacing = 10;
            pb_grid.column_homogeneous = true;
            pb_section.append (pb_grid);

            body.append (pb_section);

            // SECTION 5: RECENT TESTS HISTORY
            var history_section = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);

            // History header row with filter switcher
            var hist_title_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            hist_title_row.valign = Gtk.Align.CENTER;

            var hist_header = new Gtk.Label ("test history");
            hist_header.add_css_class ("stats-section-title");
            hist_header.xalign = 0;
            hist_header.hexpand = true;
            hist_title_row.append (hist_header);

            var filter_capsule = build_filter_capsule ();
            hist_title_row.append (filter_capsule);
            history_section.append (hist_title_row);

            // Table Header
            var row_header = make_history_header ();
            history_section.append (row_header);

            history_empty_label = new Gtk.Label ("no tests recorded yet. Complete tests to build your statistics!");
            history_empty_label.add_css_class ("stats-empty-label");
            history_empty_label.margin_top = 24;
            history_empty_label.margin_bottom = 24;
            history_section.append (history_empty_label);

            history_list_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 4);
            history_section.append (history_list_box);

            load_more_btn = new Gtk.Button.with_label ("Load More");
            load_more_btn.add_css_class ("stats-load-more");
            load_more_btn.halign = Gtk.Align.CENTER;
            load_more_btn.can_focus = false;
            load_more_btn.focus_on_click = false;
            load_more_btn.visible = false;
            load_more_btn.clicked.connect (on_load_more_clicked);
            history_section.append (load_more_btn);

            body.append (history_section);

            var body_clamp = new Adw.Clamp ();
            body_clamp.maximum_size = 1040;
            body_clamp.tightening_threshold = 840;
            body_clamp.halign = Gtk.Align.FILL;
            body_clamp.hexpand = true;
            body_clamp.margin_start = 32;
            body_clamp.margin_end = 32;
            body_clamp.margin_top = 12;
            body_clamp.margin_bottom = 48;
            body_clamp.set_child (body);

            scroll.set_child (body_clamp);
            append (scroll);
        }

        private Gtk.Box make_vital_card (string title, out Gtk.Label val_label) {
            var card = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            card.add_css_class ("stats-vital-card");
            card.hexpand = true;

            val_label = new Gtk.Label ("--");
            val_label.add_css_class ("stats-vital-val");
            val_label.xalign = 0;

            var t_lbl = new Gtk.Label (title);
            t_lbl.add_css_class ("stats-vital-lbl");
            t_lbl.xalign = 0;

            card.append (val_label);
            card.append (t_lbl);
            return card;
        }

        private Gtk.Box make_streak_card (out Gtk.Label val_label, out Gtk.Label sub_label) {
            var card = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            card.add_css_class ("stats-vital-card");
            card.hexpand = true;

            val_label = new Gtk.Label ("0 days");
            val_label.add_css_class ("stats-vital-val");
            val_label.xalign = 0;

            var t_lbl = new Gtk.Label ("current streak");
            t_lbl.add_css_class ("stats-vital-lbl");
            t_lbl.xalign = 0;

            sub_label = new Gtk.Label ("best: 0 days");
            sub_label.add_css_class ("stats-vital-sub");
            sub_label.xalign = 0;

            card.append (val_label);
            card.append (t_lbl);
            card.append (sub_label);
            return card;
        }


        private Gtk.Box build_momentum_section () {
            var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 10);
            box.add_css_class ("stats-momentum-box");

            var title_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            var title = new Gtk.Label ("performance momentum");
            title.add_css_class ("stats-section-title");
            title.xalign = 0;

            var hint = new Gtk.Label ("Comparing your all-time peak and lifetime baseline against your last 10 tests");
            hint.add_css_class ("stats-momentum-sub");
            hint.xalign = 0;

            title_box.append (title);
            title_box.append (hint);
            box.append (title_box);

            var split_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 24);
            split_row.hexpand = true;

            // Left Column: Comparison Matrix Table
            var table_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            table_box.width_request = 440;

            // Table Header
            var header = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            header.add_css_class ("momentum-header");

            var c_metric = new Gtk.Label ("metric");
            c_metric.width_request = 115;
            c_metric.xalign = 0;

            var c_best = new Gtk.Label ("peak");
            c_best.width_request = 75;
            c_best.xalign = 0;

            var c_avg = new Gtk.Label ("avg");
            c_avg.width_request = 75;
            c_avg.xalign = 0;

            var c_rec = new Gtk.Label ("recent");
            c_rec.width_request = 75;
            c_rec.xalign = 0;

            var c_trend = new Gtk.Label ("trend");
            c_trend.hexpand = true;
            c_trend.xalign = 0;

            header.append (c_metric);
            header.append (c_best);
            header.append (c_avg);
            header.append (c_rec);
            header.append (c_trend);
            table_box.append (header);

            // Row 1: Net Speed (WPM)
            table_box.append (make_momentum_row ("speed (wpm)", out lbl_mom_wpm_best, out lbl_mom_wpm_avg, out lbl_mom_wpm_rec, out lbl_mom_wpm_trend));
            // Row 2: Raw Speed
            table_box.append (make_momentum_row ("raw speed", out lbl_mom_raw_best, out lbl_mom_raw_avg, out lbl_mom_raw_rec, out lbl_mom_raw_trend));
            // Row 3: Accuracy
            table_box.append (make_momentum_row ("accuracy", out lbl_mom_acc_best, out lbl_mom_acc_avg, out lbl_mom_acc_rec, out lbl_mom_acc_trend));
            // Row 4: Consistency
            table_box.append (make_momentum_row ("consistency", out lbl_mom_con_best, out lbl_mom_con_avg, out lbl_mom_con_rec, out lbl_mom_con_trend));

            split_row.append (table_box);

            // Right Column: Recent Form Trend Chart
            var chart_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 6);
            chart_box.hexpand = true;

            var chart_title_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
            var chart_title = new Gtk.Label ("recent form trend");
            chart_title.add_css_class ("momentum-chart-title");
            chart_title.xalign = 0;
            chart_title.hexpand = true;

            var chart_sub = new Gtk.Label ("last 15 tests vs lifetime avg");
            chart_sub.add_css_class ("momentum-chart-sub");
            chart_sub.xalign = 1.0f;

            chart_title_row.append (chart_title);
            chart_title_row.append (chart_sub);
            chart_box.append (chart_title_row);

            momentum_trend_chart = new MomentumTrendChart ();
            momentum_trend_chart.hexpand = true;
            chart_box.append (momentum_trend_chart);

            split_row.append (chart_box);
            box.append (split_row);

            return box;
        }

        private Gtk.Widget make_momentum_row (string metric_name, out Gtk.Label best_lbl, out Gtk.Label avg_lbl, out Gtk.Label rec_lbl, out Gtk.Label trend_lbl) {
            var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            row.add_css_class ("momentum-row");

            var lbl_name = new Gtk.Label (metric_name);
            lbl_name.add_css_class ("momentum-lbl");
            lbl_name.width_request = 115;
            lbl_name.xalign = 0;

            best_lbl = new Gtk.Label ("--");
            best_lbl.add_css_class ("momentum-best");
            best_lbl.width_request = 75;
            best_lbl.xalign = 0;

            avg_lbl = new Gtk.Label ("--");
            avg_lbl.add_css_class ("momentum-avg");
            avg_lbl.width_request = 75;
            avg_lbl.xalign = 0;

            rec_lbl = new Gtk.Label ("--");
            rec_lbl.add_css_class ("momentum-recent");
            rec_lbl.width_request = 75;
            rec_lbl.xalign = 0;

            trend_lbl = new Gtk.Label ("--");
            trend_lbl.add_css_class ("momentum-trend");
            trend_lbl.hexpand = true;
            trend_lbl.xalign = 0;

            row.append (lbl_name);
            row.append (best_lbl);
            row.append (avg_lbl);
            row.append (rec_lbl);
            row.append (trend_lbl);
            return row;
        }

        private Gtk.Widget build_filter_capsule () {
            var capsule = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 4);
            capsule.add_css_class ("stats-filter-capsule");

            btn_filter_all = new Gtk.Button.with_label ("all");
            btn_filter_all.add_css_class ("stats-filter-pill");
            btn_filter_all.add_css_class ("active");
            btn_filter_all.can_focus = false;
            btn_filter_all.focus_on_click = false;
            btn_filter_all.clicked.connect (() => set_history_filter ("all"));

            btn_filter_words = new Gtk.Button.with_label ("words");
            btn_filter_words.add_css_class ("stats-filter-pill");
            btn_filter_words.can_focus = false;
            btn_filter_words.focus_on_click = false;
            btn_filter_words.clicked.connect (() => set_history_filter ("words"));

            btn_filter_time = new Gtk.Button.with_label ("time");
            btn_filter_time.add_css_class ("stats-filter-pill");
            btn_filter_time.can_focus = false;
            btn_filter_time.focus_on_click = false;
            btn_filter_time.clicked.connect (() => set_history_filter ("time"));

            capsule.append (btn_filter_all);
            capsule.append (btn_filter_words);
            capsule.append (btn_filter_time);
            return capsule;
        }

        private void set_history_filter (string mode) {
            history_filter = mode;
            btn_filter_all.remove_css_class ("active");
            btn_filter_words.remove_css_class ("active");
            btn_filter_time.remove_css_class ("active");

            if (mode == "words") {
                btn_filter_words.add_css_class ("active");
            } else if (mode == "time") {
                btn_filter_time.add_css_class ("active");
            } else {
                btn_filter_all.add_css_class ("active");
            }

            history_limit = 25;
            reload_history ();
        }

        private Gtk.Widget make_history_header () {
            var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            row.add_css_class ("stats-history-header");

            var c_date = new Gtk.Label ("date");
            c_date.width_request = 140;
            c_date.xalign = 0;

            var c_mode = new Gtk.Label ("mode");
            c_mode.width_request = 110;
            c_mode.xalign = 0;

            var c_wpm = new Gtk.Label ("wpm");
            c_wpm.width_request = 80;
            c_wpm.xalign = 0;

            var c_raw = new Gtk.Label ("raw");
            c_raw.width_request = 70;
            c_raw.xalign = 0;

            var c_acc = new Gtk.Label ("acc");
            c_acc.width_request = 80;
            c_acc.xalign = 0;

            var c_con = new Gtk.Label ("consistency");
            c_con.width_request = 90;
            c_con.xalign = 0;

            var c_chars = new Gtk.Label ("chars (ok/err/ext/miss)");
            c_chars.hexpand = true;
            c_chars.xalign = 0;

            row.append (c_date);
            row.append (c_mode);
            row.append (c_wpm);
            row.append (c_raw);
            row.append (c_acc);
            row.append (c_con);
            row.append (c_chars);
            return row;
        }

        private void on_export_clicked () {
            string export_path = "";
            int count = 0;
            bool ok = StatsStore.get_default ().export_csv (out export_path, out count);
            if (ok) {
                show_toast ("✓ Exported %d tests to %s".printf (count, export_path));
            } else {
                show_toast ("Failed to export CSV");
            }
        }

        private void on_clear_clicked () {
            if (!clear_confirming) {
                clear_confirming = true;
                clear_btn.set_label ("Confirm Clear?");
                clear_btn.add_css_class ("destructive-action");

                if (clear_timeout_id != 0) GLib.Source.remove (clear_timeout_id);
                clear_timeout_id = GLib.Timeout.add (3000, () => {
                    reset_clear_btn ();
                    return GLib.Source.REMOVE;
                });
            } else {
                if (clear_timeout_id != 0) {
                    GLib.Source.remove (clear_timeout_id);
                    clear_timeout_id = 0;
                }
                reset_clear_btn ();
                StatsStore.get_default ().clear_history ();
                show_toast ("History cleared");
                refresh ();
            }
        }

        private void reset_clear_btn () {
            clear_confirming = false;
            clear_btn.set_label ("Clear History");
            clear_btn.remove_css_class ("destructive-action");
            clear_timeout_id = 0;
        }

        private void show_toast (string msg) {
            toast_label.set_text (msg);
            toast_label.visible = true;

            if (toast_timeout_id != 0) GLib.Source.remove (toast_timeout_id);
            toast_timeout_id = GLib.Timeout.add (4000, () => {
                toast_label.visible = false;
                toast_timeout_id = 0;
                return GLib.Source.REMOVE;
            });
        }

        private void on_load_more_clicked () {
            history_limit += 25;
            reload_history ();
        }

        public void refresh () {
            var store = StatsStore.get_default ();

            // 1. Detailed Overview Vitals
            var overview = store.get_detailed_overview ();

            lbl_total_tests.set_text ("%d".printf (overview.total_tests));

            int total_secs = (int) overview.total_time_secs;
            int hours = total_secs / 3600;
            int mins = (total_secs % 3600) / 60;
            int secs = total_secs % 60;
            if (hours > 0) {
                lbl_total_time.set_text ("%dh %dm".printf (hours, mins));
            } else if (mins > 0) {
                lbl_total_time.set_text ("%dm %ds".printf (mins, secs));
            } else {
                lbl_total_time.set_text ("%ds".printf (secs));
            }

            if (overview.total_words_typed >= 1000) {
                lbl_total_words.set_text ("%.1fk".printf (overview.total_words_typed / 1000.0));
            } else {
                lbl_total_words.set_text (overview.total_words_typed.to_string ());
            }

            lbl_best_wpm.set_text ("%d".printf ((int) Math.round (overview.best_wpm)));

            lbl_streak_val.set_text ("%d %s".printf (overview.current_streak_days, overview.current_streak_days == 1 ? "day" : "days"));
            lbl_streak_sub.set_text ("best: %d %s".printf (overview.best_streak_days, overview.best_streak_days == 1 ? "day" : "days"));

            // 2. Activity Heatmap
            int period_tests = 0;
            var heatmap_items = store.get_daily_activity (52, out period_tests);
            heatmap_widget.set_items (heatmap_items, period_tests);

            // 3. Momentum Comparison Matrix
            var theme = ThemeManager.get_default ().current_theme;
            var accent_hex = theme.accent_color;
            var muted_hex = theme.text_muted_color;

            var mom = store.get_momentum_stats ();
            if (mom.total_completed > 0) {
                lbl_mom_wpm_best.set_text ("%d".printf ((int) Math.round (mom.best_wpm)));
                lbl_mom_wpm_avg.set_text ("%.1f".printf (mom.avg_wpm));
                lbl_mom_wpm_rec.set_text ("%.1f".printf (mom.recent_wpm));

                double delta_wpm = mom.recent_wpm - mom.avg_wpm;
                string sign_wpm = (delta_wpm > 0.0) ? "+" : "";
                string col_wpm = (delta_wpm >= 0.0) ? accent_hex : muted_hex;
                lbl_mom_wpm_trend.set_markup ("<span color='%s'>%s%.1f</span>".printf (col_wpm, sign_wpm, delta_wpm));

                lbl_mom_raw_best.set_text ("%d".printf ((int) Math.round (mom.best_raw)));
                lbl_mom_raw_avg.set_text ("%.1f".printf (mom.avg_raw));
                lbl_mom_raw_rec.set_text ("%.1f".printf (mom.recent_raw));

                double delta_raw = mom.recent_raw - mom.avg_raw;
                string sign_raw = (delta_raw > 0.0) ? "+" : "";
                string col_raw = (delta_raw >= 0.0) ? accent_hex : muted_hex;
                lbl_mom_raw_trend.set_markup ("<span color='%s'>%s%.1f</span>".printf (col_raw, sign_raw, delta_raw));

                lbl_mom_acc_best.set_text ("%.1f%%".printf (mom.best_acc));
                lbl_mom_acc_avg.set_text ("%.1f%%".printf (mom.avg_acc));
                lbl_mom_acc_rec.set_text ("%.1f%%".printf (mom.recent_acc));

                double delta_acc = mom.recent_acc - mom.avg_acc;
                string sign_acc = (delta_acc > 0.0) ? "+" : "";
                string col_acc = (delta_acc >= 0.0) ? accent_hex : muted_hex;
                lbl_mom_acc_trend.set_markup ("<span color='%s'>%s%.1f%%</span>".printf (col_acc, sign_acc, delta_acc));

                lbl_mom_con_best.set_text ("%.0f%%".printf (mom.best_con));
                lbl_mom_con_avg.set_text ("%.0f%%".printf (mom.avg_con));
                lbl_mom_con_rec.set_text ("%.0f%%".printf (mom.recent_con));

                double delta_con = mom.recent_con - mom.avg_con;
                string sign_con = (delta_con > 0.0) ? "+" : "";
                string col_con = (delta_con >= 0.0) ? accent_hex : muted_hex;
                lbl_mom_con_trend.set_markup ("<span color='%s'>%s%.0f%%</span>".printf (col_con, sign_con, delta_con));
            } else {
                lbl_mom_wpm_best.set_text ("--");
                lbl_mom_wpm_avg.set_text ("--");
                lbl_mom_wpm_rec.set_text ("--");
                lbl_mom_wpm_trend.set_text ("--");

                lbl_mom_raw_best.set_text ("--");
                lbl_mom_raw_avg.set_text ("--");
                lbl_mom_raw_rec.set_text ("--");
                lbl_mom_raw_trend.set_text ("--");

                lbl_mom_acc_best.set_text ("--");
                lbl_mom_acc_avg.set_text ("--");
                lbl_mom_acc_rec.set_text ("--");
                lbl_mom_acc_trend.set_text ("--");

                lbl_mom_con_best.set_text ("--");
                lbl_mom_con_avg.set_text ("--");
                lbl_mom_con_rec.set_text ("--");
                lbl_mom_con_trend.set_text ("--");
            }

            // Populate recent tests into MomentumTrendChart in chronological order
            var recent_tests_desc = store.get_recent_results (15);
            var chronological_tests = new GenericArray<TestResultItem> ();
            for (int i = (int) recent_tests_desc.length - 1; i >= 0; i--) {
                chronological_tests.add (recent_tests_desc[i]);
            }
            momentum_trend_chart.set_trend_data (chronological_tests, mom.avg_wpm);

            // 4. Personal Bests Grid
            var child = pb_grid.get_first_child ();
            while (child != null) {
                var next = child.get_next_sibling ();
                pb_grid.remove (child);
                child = next;
            }

            var pbs = store.get_personal_bests ();
            int col = 0;
            int row = 0;
            for (int i = 0; i < (int) pbs.length; i++) {
                var pb = pbs[i];
                var pb_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
                pb_box.add_css_class ("pb-cell");

                string mode_title = (pb.mode == "words")
                    ? "words %d".printf (pb.mode_limit)
                    : "time %ds".printf (pb.mode_limit);

                var title = new Gtk.Label (mode_title);
                title.add_css_class ("pb-cell-title");
                title.xalign = 0;

                string val_str = (pb.wpm > 0.0)
                    ? "%d wpm <span alpha='60%%'>/ %.0f%%%%</span>".printf ((int) Math.round (pb.wpm), pb.accuracy)
                    : "<span alpha='40%'>--</span>";
                var val = new Gtk.Label ("");
                val.set_markup (val_str);
                val.add_css_class ("pb-cell-val");
                val.xalign = 0;

                pb_box.append (title);
                pb_box.append (val);

                pb_grid.attach (pb_box, col, row, 1, 1);
                col++;
                if (col >= 4) {
                    col = 0;
                    row++;
                }
            }

            // 5. Recent History
            reload_history ();
        }

        private void reload_history () {
            var store = StatsStore.get_default ();

            // Clear existing history rows
            var h_child = history_list_box.get_first_child ();
            while (h_child != null) {
                var next = h_child.get_next_sibling ();
                history_list_box.remove (h_child);
                h_child = next;
            }

            total_history_count = 0;
            var recents = store.get_filtered_results (history_filter, history_limit, 0, out total_history_count);

            if (recents.length == 0) {
                history_empty_label.visible = true;
                history_list_box.visible = false;
                load_more_btn.visible = false;
            } else {
                history_empty_label.visible = false;
                history_list_box.visible = true;

                for (int i = 0; i < (int) recents.length; i++) {
                    var r = recents[i];
                    var item_row = make_history_row (r);
                    history_list_box.append (item_row);
                }

                if (total_history_count > history_limit) {
                    load_more_btn.set_label ("Load More (showing %d of %d)".printf (recents.length, total_history_count));
                    load_more_btn.visible = true;
                } else {
                    load_more_btn.visible = false;
                }
            }
        }

        private Gtk.Widget make_history_row (TestResultItem r) {
            var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            row.add_css_class ("stats-history-row");

            var dt = new GLib.DateTime.from_unix_local (r.timestamp);
            string date_str = dt.format ("%b %d, %H:%M");
            var c_date = new Gtk.Label (date_str);
            c_date.width_request = 140;
            c_date.xalign = 0;
            c_date.add_css_class ("hist-col-date");

            string mode_str = (r.mode == "words")
                ? "words %d".printf (r.mode_limit)
                : "time %ds".printf (r.mode_limit);
            var c_mode = new Gtk.Label (mode_str);
            c_mode.width_request = 110;
            c_mode.xalign = 0;
            c_mode.add_css_class ("hist-col-mode");

            var c_wpm = new Gtk.Label ("%d".printf ((int) Math.round (r.wpm)));
            c_wpm.width_request = 80;
            c_wpm.xalign = 0;
            c_wpm.add_css_class ("hist-col-wpm");

            var c_raw = new Gtk.Label ("%d".printf ((int) Math.round (r.raw_wpm)));
            c_raw.width_request = 70;
            c_raw.xalign = 0;
            c_raw.add_css_class ("hist-col-raw");

            var c_acc = new Gtk.Label ("%.0f%%".printf (r.accuracy));
            c_acc.width_request = 80;
            c_acc.xalign = 0;
            c_acc.add_css_class ("hist-col-acc");

            var c_con = new Gtk.Label ("%.0f%%".printf (r.consistency));
            c_con.width_request = 90;
            c_con.xalign = 0;
            c_con.add_css_class ("hist-col-con");

            string chars_str = "%d/%d/%d/%d".printf (r.correct_chars, r.incorrect_chars, r.extra_chars, r.missed_chars);
            var c_chars = new Gtk.Label (chars_str);
            c_chars.hexpand = true;
            c_chars.xalign = 0;
            c_chars.add_css_class ("hist-col-chars");

            row.append (c_date);
            row.append (c_mode);
            row.append (c_wpm);
            row.append (c_raw);
            row.append (c_acc);
            row.append (c_con);
            row.append (c_chars);
            return row;
        }
    }
}
