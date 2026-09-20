namespace Pace {
    public class ResultChart : Gtk.Box {
        private struct ChartPoint {
            public double x;
            public double y;
        }

        private Gtk.DrawingArea chart_area;
        private GenericArray<TimelineSample>? samples = null;
        public double personal_best_wpm { get; set; default = 0.0; }
        private ulong theme_signal_id = 0;

        // Hover tracking
        private int hovered_index = -1;
        private double hover_x = 0.0;
        private double hover_y = 0.0;

        public ResultChart () {
            Object (
                orientation: Gtk.Orientation.VERTICAL,
                spacing: 6
            );
        }

        construct {
            add_css_class ("result-chart-box");
            hexpand = true;
            vexpand = true;

            // Header row with subtle title and legend
            var header_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            header_row.valign = Gtk.Align.CENTER;

            var title_lbl = new Gtk.Label ("Words per Minute");
            title_lbl.add_css_class ("result-chart-title");
            title_lbl.hexpand = true;
            title_lbl.xalign = 0.0f;
            header_row.append (title_lbl);

            // Legend indicators
            var legend_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            legend_box.halign = Gtk.Align.END;
            legend_box.add_css_class ("result-chart-legend");

            legend_box.append (make_legend_item ("wpm", "legend-net"));
            legend_box.append (make_legend_item ("raw", "legend-raw"));
            legend_box.append (make_legend_item ("errors", "legend-err"));
            header_row.append (legend_box);

            append (header_row);

            // Chart DrawingArea
            chart_area = new Gtk.DrawingArea ();
            chart_area.set_content_height (190);
            chart_area.set_content_width (540);
            chart_area.hexpand = true;
            chart_area.vexpand = true;
            chart_area.set_draw_func (draw_chart);

            // Interactive mouse motion controller
            var motion_ctrl = new Gtk.EventControllerMotion ();
            motion_ctrl.motion.connect (on_mouse_motion);
            motion_ctrl.leave.connect (on_mouse_leave);
            chart_area.add_controller (motion_ctrl);

            append (chart_area);

            // Redraw on theme change
            theme_signal_id = ThemeManager.get_default ().theme_changed.connect (() => {
                chart_area.queue_draw ();
            });

            unrealize.connect (() => {
                if (theme_signal_id != 0) {
                    ThemeManager.get_default ().disconnect (theme_signal_id);
                    theme_signal_id = 0;
                }
            });
        }

        private Gtk.Box make_legend_item (string label_text, string css_type) {
            var item = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            item.valign = Gtk.Align.CENTER;

            var dot = new Gtk.DrawingArea ();
            dot.set_content_width (12);
            dot.set_content_height (10);
            dot.valign = Gtk.Align.CENTER;

            dot.set_draw_func ((area, cr, w, h) => {
                var theme = ThemeManager.get_default ().current_theme;
                if (css_type == "legend-net") {
                    var c = theme.color_caret;
                    cr.set_source_rgba (c.red, c.green, c.blue, 1.0);
                    cr.set_line_width (2.2);
                    cr.set_line_cap (Cairo.LineCap.ROUND);
                    cr.move_to (0, 5);
                    cr.line_to (12, 5);
                    cr.stroke ();
                } else if (css_type == "legend-raw") {
                    var c = theme.color_text_default;
                    cr.set_source_rgba (c.red, c.green, c.blue, 0.45);
                    cr.set_line_width (1.6);
                    cr.set_line_cap (Cairo.LineCap.ROUND);
                    cr.move_to (0, 5);
                    cr.line_to (12, 5);
                    cr.stroke ();
                } else {
                    var c = theme.color_text_error;
                    cr.set_source_rgba (c.red, c.green, c.blue, 1.0);
                    cr.arc (6, 5, 3.0, 0, 2 * Math.PI);
                    cr.fill ();
                }
            });

            var lbl = new Gtk.Label (label_text);
            lbl.add_css_class ("result-chart-legend-lbl");

            item.append (dot);
            item.append (lbl);
            return item;
        }

        public void set_timeline (GenericArray<TimelineSample>? timeline, double pb_wpm = 0.0) {
            samples = timeline;
            personal_best_wpm = pb_wpm;
            hovered_index = -1;
            chart_area.queue_draw ();
        }

        private void on_mouse_motion (double x, double y) {
            hover_x = x;
            hover_y = y;

            if (samples == null || samples.length == 0) {
                if (hovered_index != -1) {
                    hovered_index = -1;
                    chart_area.queue_draw ();
                }
                return;
            }

            int w = chart_area.get_width ();
            double left_m = 32.0;
            double right_m = 32.0;
            double plot_w = w - left_m - right_m;

            if (x < left_m || x > left_m + plot_w || plot_w <= 10) {
                if (hovered_index != -1) {
                    hovered_index = -1;
                    chart_area.queue_draw ();
                }
                return;
            }

            int max_sec = 1;
            for (int i = 0; i < (int) samples.length; i++) {
                if (samples[i].second > max_sec) max_sec = samples[i].second;
            }

            // Find closest sample
            int closest = 0;
            double min_dist = 99999.0;
            for (int i = 0; i < (int) samples.length; i++) {
                double sx = left_m + ((double) samples[i].second / (double) max_sec) * plot_w;
                double d = Math.fabs (x - sx);
                if (d < min_dist) {
                    min_dist = d;
                    closest = i;
                }
            }

            if (hovered_index != closest) {
                hovered_index = closest;
                chart_area.queue_draw ();
            }
        }

        private void on_mouse_leave () {
            if (hovered_index != -1) {
                hovered_index = -1;
                chart_area.queue_draw ();
            }
        }

        private void draw_spline (Cairo.Context cr, ChartPoint[] pts, bool fill, double base_y) {
            int n = pts.length;
            if (n == 0) return;
            if (n == 1) {
                cr.move_to (pts[0].x, pts[0].y);
                cr.line_to (pts[0].x, pts[0].y);
                return;
            }
            if (n == 2) {
                cr.move_to (pts[0].x, pts[0].y);
                cr.line_to (pts[1].x, pts[1].y);
                if (fill) {
                    cr.line_to (pts[1].x, base_y);
                    cr.line_to (pts[0].x, base_y);
                    cr.close_path ();
                }
                return;
            }

            cr.move_to (pts[0].x, pts[0].y);
            double tension = 0.22;

            for (int i = 0; i < n - 1; i++) {
                ChartPoint p0 = (i > 0) ? pts[i - 1] : pts[i];
                ChartPoint p1 = pts[i];
                ChartPoint p2 = pts[i + 1];
                ChartPoint p3 = (i + 2 < n) ? pts[i + 2] : p2;

                double cp1x = p1.x + (p2.x - p0.x) * tension;
                double cp1y = p1.y + (p2.y - p0.y) * tension;
                double cp2x = p2.x - (p3.x - p1.x) * tension;
                double cp2y = p2.y - (p3.y - p1.y) * tension;

                cr.curve_to (cp1x, cp1y, cp2x, cp2y, p2.x, p2.y);
            }

            if (fill) {
                cr.line_to (pts[n - 1].x, base_y);
                cr.line_to (pts[0].x, base_y);
                cr.close_path ();
            }
        }

        private void draw_chart (Gtk.DrawingArea area, Cairo.Context cr, int width, int height) {
            var theme = ThemeManager.get_default ().current_theme;
            var accent = theme.color_caret;
            var muted = theme.color_text_default;
            var err_col = theme.color_text_error;

            double left_m = 32.0;
            double right_m = 28.0;
            double top_m = 18.0;
            double bottom_m = 26.0;

            double plot_w = width - left_m - right_m;
            double plot_h = height - top_m - bottom_m;

            if (plot_w <= 20 || plot_h <= 20) return;

            cr.select_font_face ("Adwaita Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.NORMAL);
            cr.set_font_size (9.5);

            // Compute data ranges
            double max_wpm = 40.0;
            int max_sec = 1;
            int max_errors = 4;

            if (samples != null && samples.length > 0) {
                for (int i = 0; i < (int) samples.length; i++) {
                    var s = samples[i];
                    if (s.second > max_sec) max_sec = s.second;
                    if (s.raw_wpm > max_wpm) max_wpm = s.raw_wpm;
                    if (s.wpm > max_wpm) max_wpm = s.wpm;
                    if (s.errors > max_errors) max_errors = s.errors;
                }
            }

            if (personal_best_wpm > max_wpm) {
                max_wpm = personal_best_wpm;
            }

            // Headroom ceiling (round up to multiple of 20)
            max_wpm = Math.ceil (max_wpm / 20.0) * 20.0;
            if (max_wpm < 40.0) max_wpm = 40.0;

            // Y-axis gridlines & left labels (Words per Minute)
            int num_grid = 4;
            for (int g = 0; g <= num_grid; g++) {
                double val = (max_wpm / num_grid) * g;
                double y = top_m + plot_h - (val / max_wpm) * plot_h;

                // Subtle grid line across chart
                cr.set_source_rgba (muted.red, muted.green, muted.blue, (g == 0) ? 0.18 : 0.06);
                cr.set_line_width (1.0);
                cr.move_to (left_m, y);
                cr.line_to (left_m + plot_w, y);
                cr.stroke ();

                // Left Y-axis numerical label (WPM)
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.45);
                cr.move_to (4.0, y + 3.5);
                cr.show_text ("%d".printf ((int) val));
            }

            // Right Y-axis labels (Errors scale: 0 to max_errors)
            for (int e = 0; e <= max_errors; e += (max_errors > 6 ? 2 : 1)) {
                double y = top_m + plot_h - ((double) e / (double) max_errors) * plot_h;
                cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 0.40);
                cr.move_to (left_m + plot_w + 8.0, y + 3.5);
                cr.show_text ("%d".printf (e));
            }

            // X-axis numerical second ticks
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.45);
            int tick_step = (max_sec <= 12) ? 1 : ((max_sec <= 30) ? 2 : 5);
            for (int s = 1; s <= max_sec; s++) {
                if (s % tick_step == 0 || s == 1 || s == max_sec) {
                    double x = left_m + ((double) s / (double) max_sec) * plot_w;
                    string sec_str = "%d".printf (s);
                    Cairo.TextExtents extents;
                    cr.text_extents (sec_str, out extents);
                    cr.move_to (x - extents.width / 2.0, top_m + plot_h + 16.0);
                    cr.show_text (sec_str);
                }
            }

            // Draw Personal Best (PB) reference dashed line with pill badge
            if (personal_best_wpm > 0.0) {
                double pb_y = top_m + plot_h - (personal_best_wpm / max_wpm) * plot_h;
                cr.save ();
                cr.set_dash ({4.0, 4.0}, 0);
                cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.35);
                cr.set_line_width (1.2);
                cr.move_to (left_m, pb_y);
                cr.line_to (left_m + plot_w, pb_y);
                cr.stroke ();
                cr.restore ();

                // Floating PB badge pill
                double badge_w = 64.0;
                double badge_h = 17.0;
                double badge_x = left_m + plot_w * 0.52 - badge_w / 2.0;
                double badge_y = pb_y - badge_h / 2.0;

                cr.save ();
                cr.set_source_rgba (theme.color_bg.red, theme.color_bg.green, theme.color_bg.blue, 0.90);
                cr.new_sub_path ();
                cr.arc (badge_x + badge_w - badge_h / 2.0, badge_y + badge_h / 2.0, badge_h / 2.0, -Math.PI / 2.0, Math.PI / 2.0);
                cr.arc (badge_x + badge_h / 2.0, badge_y + badge_h / 2.0, badge_h / 2.0, Math.PI / 2.0, 3.0 * Math.PI / 2.0);
                cr.close_path ();
                cr.fill_preserve ();

                cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.45);
                cr.set_line_width (1.0);
                cr.stroke ();

                cr.set_font_size (8.5);
                cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.95);
                string pb_text = "PB: %.1f".printf (personal_best_wpm);
                Cairo.TextExtents pbe;
                cr.text_extents (pb_text, out pbe);
                cr.move_to (badge_x + (badge_w - pbe.width) / 2.0, badge_y + 11.5);
                cr.show_text (pb_text);
                cr.restore ();
            }

            if (samples == null || samples.length == 0) return;

            int n = (int) samples.length;
            var raw_pts = new ChartPoint[n];
            var net_pts = new ChartPoint[n];

            for (int i = 0; i < n; i++) {
                var s = samples[i];
                double x = left_m + ((double) s.second / (double) max_sec) * plot_w;
                double y_raw = top_m + plot_h - (s.raw_wpm / max_wpm) * plot_h;
                double y_net = top_m + plot_h - (s.wpm / max_wpm) * plot_h;
                raw_pts[i] = ChartPoint () { x = x, y = y_raw };
                net_pts[i] = ChartPoint () { x = x, y = y_net };
            }

            // 1. Draw Raw WPM Spline (Muted secondary curve)
            cr.save ();
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.45);
            cr.set_line_width (1.5);
            cr.set_line_cap (Cairo.LineCap.ROUND);
            cr.set_line_join (Cairo.LineJoin.ROUND);
            draw_spline (cr, raw_pts, false, top_m + plot_h);
            cr.stroke ();

            // Small circular dots on raw curve
            for (int i = 0; i < n; i++) {
                cr.arc (raw_pts[i].x, raw_pts[i].y, 1.8, 0, 2 * Math.PI);
                cr.fill ();
            }
            cr.restore ();

            // 2. Draw Net WPM Gradient Area Fill
            cr.save ();
            var gradient = new Cairo.Pattern.linear (0, top_m, 0, top_m + plot_h);
            gradient.add_color_stop_rgba (0.0, accent.red, accent.green, accent.blue, 0.18);
            gradient.add_color_stop_rgba (0.8, accent.red, accent.green, accent.blue, 0.04);
            gradient.add_color_stop_rgba (1.0, accent.red, accent.green, accent.blue, 0.0);

            draw_spline (cr, net_pts, true, top_m + plot_h);
            cr.set_source (gradient);
            cr.fill ();
            cr.restore ();

            // 3. Draw Net WPM Spline (Accent hero curve)
            cr.save ();
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
            cr.set_line_width (2.4);
            cr.set_line_cap (Cairo.LineCap.ROUND);
            cr.set_line_join (Cairo.LineJoin.ROUND);
            draw_spline (cr, net_pts, false, top_m + plot_h);
            cr.stroke ();

            // Small circular dots on net WPM curve
            for (int i = 0; i < n; i++) {
                cr.arc (net_pts[i].x, net_pts[i].y, 2.2, 0, 2 * Math.PI);
                cr.fill ();
            }
            cr.restore ();

            // 4. Draw Discrete Error Markers (plotted on right Y-axis scale)
            for (int i = 0; i < n; i++) {
                var s = samples[i];
                if (s.errors > 0) {
                    double x = left_m + ((double) s.second / (double) max_sec) * plot_w;
                    double err_y = top_m + plot_h - ((double) s.errors / (double) max_errors) * plot_h;

                    // Subtle outer glow halo
                    cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 0.25);
                    cr.arc (x, err_y, 5.5, 0, 2 * Math.PI);
                    cr.fill ();

                    // Solid inner scatter dot
                    cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 0.95);
                    cr.arc (x, err_y, 3.2, 0, 2 * Math.PI);
                    cr.fill ();
                }
            }

            // 5. Draw Interactive Hover Crosshair & Floating Tooltip
            if (hovered_index >= 0 && hovered_index < n) {
                var s = samples[hovered_index];
                double hx = net_pts[hovered_index].x;
                double hy_net = net_pts[hovered_index].y;
                double hy_raw = raw_pts[hovered_index].y;

                // Vertical indicator crosshair
                cr.save ();
                cr.set_dash ({3.0, 3.0}, 0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.30);
                cr.set_line_width (1.0);
                cr.move_to (hx, top_m);
                cr.line_to (hx, top_m + plot_h);
                cr.stroke ();
                cr.restore ();

                // Glowing halo rings around hovered points
                cr.save ();
                cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.30);
                cr.arc (hx, hy_net, 6.0, 0, 2 * Math.PI);
                cr.fill ();
                cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
                cr.arc (hx, hy_net, 3.0, 0, 2 * Math.PI);
                cr.fill ();

                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.30);
                cr.arc (hx, hy_raw, 5.0, 0, 2 * Math.PI);
                cr.fill ();
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.85);
                cr.arc (hx, hy_raw, 2.5, 0, 2 * Math.PI);
                cr.fill ();
                cr.restore ();

                // Floating tooltip pill
                double tip_w = 95.0;
                double tip_h = 44.0;
                double tip_x = hx + 10.0;
                if (tip_x + tip_w > left_m + plot_w) {
                    tip_x = hx - tip_w - 10.0;
                }
                double tip_y = Math.fmin (hy_net, hy_raw) - tip_h - 6.0;
                if (tip_y < top_m) {
                    tip_y = top_m + 6.0;
                }

                cr.save ();
                // Card background
                cr.set_source_rgba (0.12, 0.12, 0.12, 0.92);
                cr.new_sub_path ();
                cr.arc (tip_x + tip_w - 6.0, tip_y + 6.0, 6.0, -Math.PI / 2.0, 0);
                cr.arc (tip_x + tip_w - 6.0, tip_y + tip_h - 6.0, 6.0, 0, Math.PI / 2.0);
                cr.arc (tip_x + 6.0, tip_y + tip_h - 6.0, 6.0, Math.PI / 2.0, Math.PI);
                cr.arc (tip_x + 6.0, tip_y + 6.0, 6.0, Math.PI, 3.0 * Math.PI / 2.0);
                cr.close_path ();
                cr.fill_preserve ();

                cr.set_source_rgba (1.0, 1.0, 1.0, 0.15);
                cr.set_line_width (1.0);
                cr.stroke ();

                // Tooltip text
                cr.set_font_size (9.0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.70);
                cr.move_to (tip_x + 8.0, tip_y + 13.0);
                cr.show_text ("%d second".printf (s.second));

                cr.set_font_size (10.0);
                cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
                cr.move_to (tip_x + 8.0, tip_y + 26.0);
                cr.show_text ("%d wpm".printf ((int) Math.round (s.wpm)));

                cr.set_font_size (9.0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.80);
                cr.move_to (tip_x + 50.0, tip_y + 26.0);
                cr.show_text ("raw %d".printf ((int) Math.round (s.raw_wpm)));

                if (s.errors > 0) {
                    cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 1.0);
                    cr.move_to (tip_x + 8.0, tip_y + 38.0);
                    cr.show_text ("%d error%s".printf (s.errors, s.errors > 1 ? "s" : ""));
                }
                cr.restore ();
            }
        }
    }
}
