namespace Pace {
    public class StatsView : Gtk.Box {
        private Gtk.Label lbl_total_tests;
        private Gtk.Label lbl_total_time;
        private Gtk.Label lbl_best_wpm;
        private Gtk.Label lbl_avg_wpm;
        private Gtk.Label lbl_avg_acc;

        private Gtk.Grid pb_grid;
        private Gtk.Box history_list_box;
        private Gtk.Label history_empty_label;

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
            var nav_bar = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            nav_bar.add_css_class ("stats-nav-bar");
            nav_bar.margin_top = 16;
            nav_bar.margin_bottom = 16;
            nav_bar.margin_start = 32;
            nav_bar.margin_end = 32;

            var back_btn = new Gtk.Button.with_label ("← back to typing (esc)");
            back_btn.add_css_class ("flat");
            back_btn.add_css_class ("stats-back-btn");
            back_btn.can_focus = false;
            back_btn.focus_on_click = false;
            back_btn.clicked.connect (() => back_requested ());
            nav_bar.append (back_btn);

            var title_lbl = new Gtk.Label ("statistics & history");
            title_lbl.add_css_class ("stats-title");
            title_lbl.hexpand = true;
            title_lbl.halign = Gtk.Align.CENTER;
            nav_bar.append (title_lbl);

            var clear_btn = new Gtk.Button.with_label ("clear history");
            clear_btn.add_css_class ("flat");
            clear_btn.add_css_class ("stats-clear-btn");
            clear_btn.can_focus = false;
            clear_btn.focus_on_click = false;
            clear_btn.clicked.connect (on_clear_clicked);
            nav_bar.append (clear_btn);

            append (nav_bar);

            // 2. Scrollable Body
            var scroll = new Gtk.ScrolledWindow ();
            scroll.hexpand = true;
            scroll.vexpand = true;
            scroll.hscrollbar_policy = Gtk.PolicyType.NEVER;
            scroll.vscrollbar_policy = Gtk.PolicyType.AUTOMATIC;

            var body = new Gtk.Box (Gtk.Orientation.VERTICAL, 28);
            body.width_request = 860;
            body.halign = Gtk.Align.CENTER;
            body.margin_start = 32;
            body.margin_end = 32;
            body.margin_top = 8;
            body.margin_bottom = 40;

            // Section A: All-Time Overview Cards
            var overview_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            overview_box.add_css_class ("stats-overview-row");
            overview_box.halign = Gtk.Align.FILL;
            overview_box.hexpand = true;

            overview_box.append (make_card ("tests", out lbl_total_tests));
            overview_box.append (make_card ("time typing", out lbl_total_time));
            overview_box.append (make_card ("best wpm", out lbl_best_wpm));
            overview_box.append (make_card ("average wpm", out lbl_avg_wpm));
            overview_box.append (make_card ("average acc", out lbl_avg_acc));
            body.append (overview_box);

            // Section B: Personal Bests
            var pb_section = new Gtk.Box (Gtk.Orientation.VERTICAL, 10);
            var pb_header = new Gtk.Label ("personal bests");
            pb_header.add_css_class ("stats-section-title");
            pb_header.xalign = 0;
            pb_section.append (pb_header);

            pb_grid = new Gtk.Grid ();
            pb_grid.add_css_class ("stats-pb-grid");
            pb_grid.column_spacing = 16;
            pb_grid.row_spacing = 10;
            pb_grid.column_homogeneous = true;
            pb_section.append (pb_grid);

            body.append (pb_section);

            // Section C: Recent Tests History
            var history_section = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
            var hist_header = new Gtk.Label ("recent tests");
            hist_header.add_css_class ("stats-section-title");
            hist_header.xalign = 0;
            history_section.append (hist_header);

            // Table Header
            var row_header = make_history_header ();
            history_section.append (row_header);

            history_empty_label = new Gtk.Label ("no tests completed yet. Start typing to build your history!");
            history_empty_label.add_css_class ("stats-empty-label");
            history_empty_label.margin_top = 24;
            history_empty_label.margin_bottom = 24;
            history_section.append (history_empty_label);

            history_list_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 6);
            history_section.append (history_list_box);

            body.append (history_section);
            scroll.set_child (body);
            append (scroll);
        }

        private Gtk.Box make_card (string title, out Gtk.Label val_label) {
            var card = new Gtk.Box (Gtk.Orientation.VERTICAL, 4);
            card.add_css_class ("stats-card");
            card.hexpand = true;

            var t_lbl = new Gtk.Label (title);
            t_lbl.add_css_class ("stats-card-title");
            t_lbl.xalign = 0;

            val_label = new Gtk.Label ("--");
            val_label.add_css_class ("stats-card-val");
            val_label.xalign = 0;

            card.append (t_lbl);
            card.append (val_label);
            return card;
        }

        private Gtk.Widget make_history_header () {
            var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            row.add_css_class ("stats-history-header");

            var c_date = new Gtk.Label ("date");
            c_date.width_request = 170;
            c_date.xalign = 0;

            var c_mode = new Gtk.Label ("mode");
            c_mode.width_request = 130;
            c_mode.xalign = 0;

            var c_wpm = new Gtk.Label ("wpm");
            c_wpm.width_request = 100;
            c_wpm.xalign = 0;

            var c_raw = new Gtk.Label ("raw");
            c_raw.width_request = 100;
            c_raw.xalign = 0;

            var c_acc = new Gtk.Label ("acc");
            c_acc.width_request = 100;
            c_acc.xalign = 0;

            var c_con = new Gtk.Label ("consistency");
            c_con.hexpand = true;
            c_con.xalign = 0;

            row.append (c_date);
            row.append (c_mode);
            row.append (c_wpm);
            row.append (c_raw);
            row.append (c_acc);
            row.append (c_con);
            return row;
        }

        private void on_clear_clicked () {
            StatsStore.get_default ().clear_history ();
            refresh ();
        }

        public void refresh () {
            var store = StatsStore.get_default ();

            // 1. Overview
            int total_tests = 0;
            double total_time_secs = 0.0;
            double best_wpm = 0.0;
            double avg_wpm = 0.0;
            double avg_acc = 0.0;

            store.get_overview_stats (out total_tests, out total_time_secs, out best_wpm, out avg_wpm, out avg_acc);

            lbl_total_tests.set_text ("%d".printf (total_tests));

            // Format total time
            int total_secs = (int) total_time_secs;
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

            lbl_best_wpm.set_text ("%d".printf ((int) Math.round (best_wpm)));
            lbl_avg_wpm.set_text ("%.1f".printf (avg_wpm));
            lbl_avg_acc.set_text ("%.1f%%".printf (avg_acc));

            // 2. Personal Bests Grid
            // Clear existing children from pb_grid
            var child = pb_grid.get_first_child ();
            while (child != null) {
                var next = child.get_next_sibling ();
                pb_grid.remove (child);
                child = next;
            }

            var pbs = store.get_personal_bests ();
            // 4 words modes, 4 time modes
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
                    ? "%d wpm <span color='#7f849c'>/ %.0f%%</span>".printf ((int) Math.round (pb.wpm), pb.accuracy)
                    : "<span color='#646669'>--</span>";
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

            // 3. Recent History List
            // Clear existing history rows
            var h_child = history_list_box.get_first_child ();
            while (h_child != null) {
                var next = h_child.get_next_sibling ();
                history_list_box.remove (h_child);
                h_child = next;
            }

            var recents = store.get_recent_results (50);
            if (recents.length == 0) {
                history_empty_label.visible = true;
                history_list_box.visible = false;
            } else {
                history_empty_label.visible = false;
                history_list_box.visible = true;

                for (int i = 0; i < (int) recents.length; i++) {
                    var r = recents[i];
                    var item_row = make_history_row (r);
                    history_list_box.append (item_row);
                }
            }
        }

        private Gtk.Widget make_history_row (TestResultItem r) {
            var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            row.add_css_class ("stats-history-row");

            var dt = new GLib.DateTime.from_unix_local (r.timestamp);
            string date_str = dt.format ("%b %d, %H:%M");
            var c_date = new Gtk.Label (date_str);
            c_date.width_request = 170;
            c_date.xalign = 0;
            c_date.add_css_class ("hist-col-date");

            string mode_str = (r.mode == "words")
                ? "words %d".printf (r.mode_limit)
                : "time %ds".printf (r.mode_limit);
            var c_mode = new Gtk.Label (mode_str);
            c_mode.width_request = 130;
            c_mode.xalign = 0;
            c_mode.add_css_class ("hist-col-mode");

            var c_wpm = new Gtk.Label ("%d".printf ((int) Math.round (r.wpm)));
            c_wpm.width_request = 100;
            c_wpm.xalign = 0;
            c_wpm.add_css_class ("hist-col-wpm");

            var c_raw = new Gtk.Label ("%d".printf ((int) Math.round (r.raw_wpm)));
            c_raw.width_request = 100;
            c_raw.xalign = 0;
            c_raw.add_css_class ("hist-col-raw");

            var c_acc = new Gtk.Label ("%.0f%%".printf (r.accuracy));
            c_acc.width_request = 100;
            c_acc.xalign = 0;
            c_acc.add_css_class ("hist-col-acc");

            var c_con = new Gtk.Label ("%.0f%%".printf (r.consistency));
            c_con.hexpand = true;
            c_con.xalign = 0;
            c_con.add_css_class ("hist-col-con");

            row.append (c_date);
            row.append (c_mode);
            row.append (c_wpm);
            row.append (c_raw);
            row.append (c_acc);
            row.append (c_con);
            return row;
        }
    }
}
