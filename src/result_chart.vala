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

            // Chart DrawingArea
            chart_area = new Gtk.DrawingArea ();
            chart_area.set_content_height (280);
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

        public override void dispose () {
            if (theme_signal_id != 0) {
                ThemeManager.get_default ().disconnect (theme_signal_id);
                theme_signal_id = 0;
            }
            base.dispose ();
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
            double left_m = 48.0;
            double right_m = 44.0;
            double side_pad = 14.0;
            double plot_w = w - left_m - right_m;
            double plot_inner_w = plot_w - 2.0 * side_pad;

            if (x < left_m - 8.0 || x > left_m + plot_w + 8.0 || plot_w <= 10 || plot_inner_w <= 10) {
                if (hovered_index != -1) {
                    hovered_index = -1;
                    chart_area.queue_draw ();
                }
                return;
            }

            int n = (int) samples.length;
            int min_sec = samples[0].second;
            int max_sec = samples[n - 1].second;
            for (int i = 0; i < n; i++) {
                if (samples[i].second < min_sec) min_sec = samples[i].second;
                if (samples[i].second > max_sec) max_sec = samples[i].second;
            }

            // Find closest sample
            int closest = 0;
            double min_dist = 99999.0;
            for (int i = 0; i < n; i++) {
                double progress = (max_sec > min_sec)
                    ? ((double) (samples[i].second - min_sec) / (double) (max_sec - min_sec))
                    : 0.5;
                double sx = left_m + side_pad + progress * plot_inner_w;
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

            double left_m = 48.0;
            double right_m = 44.0;
            double top_m = 16.0;
            double bottom_m = 24.0;
            double side_pad = 14.0;

            double plot_w = width - left_m - right_m;
            double plot_h = height - top_m - bottom_m;
            double plot_inner_w = plot_w - 2.0 * side_pad;

            if (plot_w <= 20 || plot_h <= 20 || plot_inner_w <= 10) return;

            cr.select_font_face ("Adwaita Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.NORMAL);
            cr.set_font_size (10.5);

            // Compute data ranges
            double max_wpm = 40.0;
            int min_sec = 1;
            int max_sec = 1;
            int max_errors = 4;

            if (samples != null && samples.length > 0) {
                min_sec = samples[0].second;
                max_sec = samples[0].second;
                for (int i = 0; i < (int) samples.length; i++) {
                    var s = samples[i];
                    if (s.second < min_sec) min_sec = s.second;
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

            // Rotated left Y-axis title ("Words per Minute")
            cr.save ();
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.55);
            cr.set_font_size (10.5);
            string left_title = "Words per Minute";
            Cairo.TextExtents lte;
            cr.text_extents (left_title, out lte);
            cr.translate (13.0, top_m + plot_h / 2.0);
            cr.rotate (-Math.PI / 2.0);
            cr.move_to (-lte.width / 2.0, lte.height / 2.0);
            cr.show_text (left_title);
            cr.restore ();

            // Rotated right Y-axis title ("Errors")
            cr.save ();
            cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 0.55);
            cr.set_font_size (10.5);
            string right_title = "Errors";
            Cairo.TextExtents rte;
            cr.text_extents (right_title, out rte);
            cr.translate (left_m + plot_w + 31.0, top_m + plot_h / 2.0);
            cr.rotate (Math.PI / 2.0);
            cr.move_to (-rte.width / 2.0, rte.height / 2.0);
            cr.show_text (right_title);
            cr.restore ();

            // Clean outer boundary box for the chart
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.12);
            cr.set_line_width (1.0);
            cr.rectangle (left_m, top_m, plot_w, plot_h);
            cr.stroke ();

            // Y-axis gridlines & left labels (Words per Minute)
            int num_grid = 4;
            for (int g = 0; g <= num_grid; g++) {
                double val = (max_wpm / num_grid) * g;
                double y = top_m + plot_h - (val / max_wpm) * plot_h;

                // Subtle inner grid line across chart
                if (g > 0 && g < num_grid) {
                    cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.06);
                    cr.set_line_width (1.0);
                    cr.move_to (left_m, y);
                    cr.line_to (left_m + plot_w, y);
                    cr.stroke ();
                }

                // Left Y-axis numerical label (WPM)
                // For g == 0 (0 baseline), keep text baseline slightly above chart bottom so it doesn't bleed into X-axis margin
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.45);
                string num_str = "%d".printf ((int) val);
                Cairo.TextExtents ne;
                cr.text_extents (num_str, out ne);
                double label_y = (g == 0) ? (y - 3.0) : (y + ne.height / 2.0);
                cr.move_to (left_m - 8.0 - ne.width, label_y);
                cr.show_text (num_str);
            }

            // Right Y-axis labels (Errors scale: 0 to max_errors)
            for (int e = 0; e <= max_errors; e += (max_errors > 6 ? 2 : 1)) {
                double y = top_m + plot_h - ((double) e / (double) max_errors) * plot_h;
                cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 0.40);
                string err_str = "%d".printf (e);
                Cairo.TextExtents ee;
                cr.text_extents (err_str, out ee);
                double label_y = (e == 0) ? (y - 3.0) : (y + ee.height / 2.0);
                cr.move_to (left_m + plot_w + 8.0, label_y);
                cr.show_text (err_str);
            }

            // X-axis numerical second ticks & vertical gridlines
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.45);
            int total_secs = max_sec - min_sec;
            int tick_step = (total_secs <= 12) ? 1 : ((total_secs <= 30) ? 2 : 5);
            if (tick_step < 1) tick_step = 1;

            for (int s = min_sec; s <= max_sec; s++) {
                double progress = (max_sec > min_sec)
                    ? ((double) (s - min_sec) / (double) (max_sec - min_sec))
                    : 0.5;
                double x = left_m + side_pad + progress * plot_inner_w;

                // Subtle vertical inner grid line
                if (s > min_sec && s < max_sec) {
                    cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.04);
                    cr.set_line_width (1.0);
                    cr.move_to (x, top_m);
                    cr.line_to (x, top_m + plot_h);
                    cr.stroke ();
                }

                if ((s - min_sec) % tick_step == 0 || s == min_sec || s == max_sec) {
                    cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.45);
                    string sec_str = "%d".printf (s);
                    Cairo.TextExtents extents;
                    cr.text_extents (sec_str, out extents);
                    cr.move_to (x - extents.width / 2.0, top_m + plot_h + 16.0);
                    cr.show_text (sec_str);
                }
            }

            // Draw Personal Best (PB) reference dashed line (behind curves)
            double pb_y = 0.0;
            bool has_pb_line = (personal_best_wpm > 0.0);
            if (has_pb_line) {
                pb_y = top_m + plot_h - (personal_best_wpm / max_wpm) * plot_h;
                cr.save ();
                cr.set_dash ({5.0, 4.0}, 0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.45);
                cr.set_line_width (1.2);
                cr.move_to (left_m, pb_y);
                cr.line_to (left_m + plot_w, pb_y);
                cr.stroke ();
                cr.restore ();
            }

            if (samples != null && samples.length > 0) {

            int n = (int) samples.length;
            var raw_pts = new ChartPoint[n];
            var net_pts = new ChartPoint[n];

            for (int i = 0; i < n; i++) {
                var s = samples[i];
                double progress = (max_sec > min_sec)
                    ? ((double) (s.second - min_sec) / (double) (max_sec - min_sec))
                    : 0.5;
                double x = left_m + side_pad + progress * plot_inner_w;
                double y_raw = top_m + plot_h - (s.raw_wpm / max_wpm) * plot_h;
                double y_net = top_m + plot_h - (s.wpm / max_wpm) * plot_h;
                raw_pts[i] = ChartPoint () { x = x, y = y_raw };
                net_pts[i] = ChartPoint () { x = x, y = y_net };
            }

            // 1. Draw Raw WPM Spline (Muted secondary curve)
            cr.save ();
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.65);
            cr.set_line_width (1.8);
            cr.set_line_cap (Cairo.LineCap.ROUND);
            cr.set_line_join (Cairo.LineJoin.ROUND);
            draw_spline (cr, raw_pts, false, top_m + plot_h);
            cr.stroke ();

            // Small circular dots on raw curve
            for (int i = 0; i < n; i++) {
                cr.arc (raw_pts[i].x, raw_pts[i].y, 2.0, 0, 2 * Math.PI);
                cr.fill ();
            }
            cr.restore ();

            // 2. Draw Net WPM Spline (Accent hero curve - pure line, no area fill)
            cr.save ();
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
            cr.set_line_width (2.6);
            cr.set_line_cap (Cairo.LineCap.ROUND);
            cr.set_line_join (Cairo.LineJoin.ROUND);
            draw_spline (cr, net_pts, false, top_m + plot_h);
            cr.stroke ();

            // Small circular dots on net WPM curve
            for (int i = 0; i < n; i++) {
                cr.arc (net_pts[i].x, net_pts[i].y, 2.5, 0, 2 * Math.PI);
                cr.fill ();
            }
            cr.restore ();

            // 4. Draw Discrete Error Markers (plotted on right Y-axis scale)
            for (int i = 0; i < n; i++) {
                var s = samples[i];
                if (s.errors > 0) {
                    double progress = (max_sec > min_sec)
                        ? ((double) (s.second - min_sec) / (double) (max_sec - min_sec))
                        : 0.5;
                    double x = left_m + side_pad + progress * plot_inner_w;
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
            } // end if (samples != null && samples.length > 0)

            // Draw compact PB tag ON TOP of curves & error markers
            if (has_pb_line) {
                draw_pb_badge (cr, theme, left_m, top_m, plot_w, plot_h, pb_y);
            }

            // 5. Draw Interactive Hover Crosshair & Floating Tooltip
            if (samples != null && samples.length > 0 && hovered_index >= 0 && hovered_index < (int) samples.length) {
                var s = samples[hovered_index];
                double progress = (max_sec > min_sec)
                    ? ((double) (s.second - min_sec) / (double) (max_sec - min_sec))
                    : 0.5;
                double hx = left_m + side_pad + progress * plot_inner_w;
                double hy_net = top_m + plot_h - (s.wpm / max_wpm) * plot_h;
                double hy_raw = top_m + plot_h - (s.raw_wpm / max_wpm) * plot_h;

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
                string sec_label = "%d second".printf (s.second);
                string wpm_label = "%d wpm".printf ((int) Math.round (s.wpm));
                string raw_label = "raw %d".printf ((int) Math.round (s.raw_wpm));

                cr.save ();
                cr.set_font_size (12.5);
                Cairo.TextExtents wpm_ext;
                cr.text_extents (wpm_label, out wpm_ext);
                cr.set_font_size (11.0);
                Cairo.TextExtents raw_ext;
                cr.text_extents (raw_label, out raw_ext);

                double tip_pad = 10.0;
                double wpm_gap = 8.0;
                double tip_w = Math.fmax (120.0, tip_pad * 2.0 + wpm_ext.x_advance + wpm_gap + raw_ext.width + 2.0);
                double tip_h = (s.errors > 0) ? 60.0 : 44.0;
                double tip_x = hx + 10.0;
                if (tip_x + tip_w > left_m + plot_w) {
                    tip_x = hx - tip_w - 10.0;
                }
                double tip_y = Math.fmin (hy_net, hy_raw) - tip_h - 6.0;
                if (tip_y < top_m) {
                    tip_y = top_m + 6.0;
                }

                // Card background
                var surf = theme.color_surface;
                var brd = theme.color_border;
                cr.set_source_rgba (surf.red, surf.green, surf.blue, 0.94);
                cr.new_sub_path ();
                cr.arc (tip_x + tip_w - 6.0, tip_y + 6.0, 6.0, -Math.PI / 2.0, 0);
                cr.arc (tip_x + tip_w - 6.0, tip_y + tip_h - 6.0, 6.0, 0, Math.PI / 2.0);
                cr.arc (tip_x + 6.0, tip_y + tip_h - 6.0, 6.0, Math.PI / 2.0, Math.PI);
                cr.arc (tip_x + 6.0, tip_y + 6.0, 6.0, Math.PI, 3.0 * Math.PI / 2.0);
                cr.close_path ();
                cr.fill_preserve ();

                cr.set_source_rgba (brd.red, brd.green, brd.blue, Math.fmax (brd.alpha, 0.30));
                cr.set_line_width (1.0);
                cr.stroke ();

                // Tooltip text
                cr.set_font_size (11.0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.75);
                cr.move_to (tip_x + tip_pad, tip_y + 16.0);
                cr.show_text (sec_label);

                cr.set_font_size (12.5);
                cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
                cr.move_to (tip_x + tip_pad, tip_y + 34.0);
                cr.show_text (wpm_label);

                cr.set_font_size (11.0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.85);
                cr.move_to (tip_x + tip_pad + wpm_ext.x_advance + wpm_gap, tip_y + 34.0);
                cr.show_text (raw_label);

                if (s.errors > 0) {
                    cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 1.0);
                    cr.move_to (tip_x + tip_pad, tip_y + 51.0);
                    cr.show_text ("%d error%s".printf (s.errors, s.errors > 1 ? "s" : ""));
                }
                cr.restore ();
            }
        }

        private void draw_pb_badge (Cairo.Context cr, Theme theme, double left_m, double top_m,
                                    double plot_w, double plot_h, double pb_y) {
            var muted = theme.color_text_default;
            var bg = theme.color_bg;

            cr.save ();
            cr.select_font_face ("Adwaita Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.BOLD);
            cr.set_font_size (10.5);
            string pb_text = "PB: %.1f".printf (personal_best_wpm);
            Cairo.TextExtents pbe;
            cr.text_extents (pb_text, out pbe);

            double pad_h = 8.0;
            double pad_v = 4.0;
            double badge_w = pbe.width + pad_h * 2.0;
            double badge_h = pbe.height + pad_v * 2.0;

            double badge_x = left_m + plot_w * 0.5 - badge_w / 2.0;
            double badge_y = pb_y - badge_h / 2.0;

            if (badge_y < top_m + 2.0) badge_y = top_m + 2.0;
            if (badge_y + badge_h > top_m + plot_h - 2.0) badge_y = top_m + plot_h - badge_h - 2.0;

            double r = 4.0;
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.92);
            cr.new_sub_path ();
            cr.arc (badge_x + badge_w - r, badge_y + r, r, -Math.PI / 2.0, 0);
            cr.arc (badge_x + badge_w - r, badge_y + badge_h - r, r, 0, Math.PI / 2.0);
            cr.arc (badge_x + r, badge_y + badge_h - r, r, Math.PI / 2.0, Math.PI);
            cr.arc (badge_x + r, badge_y + r, r, Math.PI, 3.0 * Math.PI / 2.0);
            cr.close_path ();
            cr.fill ();

            cr.set_source_rgba (bg.red, bg.green, bg.blue, 1.0);
            double text_x = badge_x + (badge_w - pbe.width) / 2.0 - pbe.x_bearing;
            double text_y = badge_y + (badge_h - pbe.height) / 2.0 - pbe.y_bearing;
            cr.move_to (text_x, text_y);
            cr.show_text (pb_text);
            cr.restore ();
        }
    }
}
