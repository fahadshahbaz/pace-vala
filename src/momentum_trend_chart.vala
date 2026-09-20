using Gtk;
using Cairo;

namespace Pace {
    public class MomentumTrendChart : Gtk.DrawingArea {
        private struct ChartPoint {
            public double x;
            public double y;
        }

        private GenericArray<TestResultItem>? tests = null;
        private double lifetime_avg = 0.0;
        private ulong theme_signal_id = 0;

        public MomentumTrendChart () {
            Object ();
            set_content_height (145);
            set_content_width (380);
            hexpand = true;
            vexpand = false;
            set_draw_func (draw_chart);

            has_tooltip = true;
            query_tooltip.connect (on_query_tooltip);

            theme_signal_id = ThemeManager.get_default ().theme_changed.connect (() => {
                queue_draw ();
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

        ~MomentumTrendChart () {
            if (theme_signal_id != 0) {
                ThemeManager.get_default ().disconnect (theme_signal_id);
                theme_signal_id = 0;
            }
        }

        public void set_trend_data (GenericArray<TestResultItem>? recent_tests, double avg_wpm) {
            tests = recent_tests;
            lifetime_avg = avg_wpm;
            queue_draw ();
        }

        private void draw_chart (Gtk.DrawingArea area, Cairo.Context cr, int width, int height) {
            var theme = ThemeManager.get_default ().current_theme;
            var accent = theme.color_caret;
            var muted = theme.color_text_default;

            cr.select_font_face ("Adwaita Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.NORMAL);

            double left_m = 32.0;
            double right_m = 56.0;
            double top_m = 16.0;
            double bottom_m = 20.0;
            double plot_w = width - left_m - right_m;
            double plot_h = height - top_m - bottom_m;

            if (plot_w <= 10.0 || plot_h <= 10.0) return;

            // Empty State: when fewer than 2 tests recorded
            if (tests == null || tests.length < 2) {
                double mid_y = top_m + plot_h / 2.0;
                cr.save ();
                cr.set_dash ({4.0, 4.0}, 0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.18);
                cr.set_line_width (1.0);
                cr.move_to (left_m, mid_y);
                cr.line_to (left_m + plot_w, mid_y);
                cr.stroke ();
                cr.restore ();

                string empty_msg = "complete tests to visualize momentum trend";
                cr.set_font_size (11.0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.45);
                Cairo.TextExtents te;
                cr.text_extents (empty_msg, out te);
                cr.move_to (left_m + (plot_w - te.width) / 2.0, mid_y - 8.0);
                cr.show_text (empty_msg);
                return;
            }

            int n = (int) tests.length;

            // Calculate min and max WPM
            double min_wpm = (lifetime_avg > 0.0) ? lifetime_avg : tests[0].wpm;
            double max_wpm = (lifetime_avg > 0.0) ? lifetime_avg : tests[0].wpm;

            for (int i = 0; i < n; i++) {
                double w = tests[i].wpm;
                if (w < min_wpm) min_wpm = w;
                if (w > max_wpm) max_wpm = w;
            }

            double range = max_wpm - min_wpm;
            if (range < 12.0) range = 12.0;
            min_wpm -= range * 0.18;
            max_wpm += range * 0.18;
            if (min_wpm < 0.0) min_wpm = 0.0;

            // 1. Lifetime Average Reference Line
            if (lifetime_avg > 0.0) {
                double y_avg = top_m + plot_h - ((lifetime_avg - min_wpm) / (max_wpm - min_wpm)) * plot_h;

                cr.save ();
                cr.set_dash ({4.0, 4.0}, 0);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.30);
                cr.set_line_width (1.0);
                cr.move_to (left_m, y_avg);
                cr.line_to (left_m + plot_w, y_avg);
                cr.stroke ();
                cr.restore ();

                // Label on right side of dashed line
                cr.set_font_size (9.5);
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.55);
                cr.move_to (left_m + plot_w + 6.0, y_avg + 3.5);
                cr.show_text ("avg %d".printf ((int) Math.round (lifetime_avg)));
            }

            // 2. Map data points
            var pts = new ChartPoint[n];
            for (int i = 0; i < n; i++) {
                double x = left_m + ((double) i / (double) (n - 1)) * plot_w;
                double y = top_m + plot_h - ((tests[i].wpm - min_wpm) / (max_wpm - min_wpm)) * plot_h;
                pts[i] = ChartPoint () { x = x, y = y };
            }

            // 3. Draw Catmull-Rom spline (pure line, zero area fill)
            cr.save ();
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
            cr.set_line_width (2.2);
            cr.set_line_cap (Cairo.LineCap.ROUND);
            cr.set_line_join (Cairo.LineJoin.ROUND);
            draw_spline (cr, pts);
            cr.stroke ();
            cr.restore ();

            // 4. Data points
            for (int i = 0; i < n - 1; i++) {
                cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.75);
                cr.arc (pts[i].x, pts[i].y, 2.4, 0, 2 * Math.PI);
                cr.fill ();
            }

            // Latest point (n - 1): prominent dot with halo
            int last_idx = n - 1;
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.25);
            cr.arc (pts[last_idx].x, pts[last_idx].y, 6.0, 0, 2 * Math.PI);
            cr.fill ();

            cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
            cr.arc (pts[last_idx].x, pts[last_idx].y, 3.5, 0, 2 * Math.PI);
            cr.fill ();

            // Current WPM label near latest point
            string cur_val_str = "%d".printf ((int) Math.round (tests[last_idx].wpm));
            cr.set_font_size (10.0);
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
            Cairo.TextExtents lte;
            cr.text_extents (cur_val_str, out lte);
            double val_x = pts[last_idx].x - lte.width / 2.0;
            double val_y = pts[last_idx].y - 8.0;
            if (val_y < top_m + 2.0) val_y = pts[last_idx].y + 16.0;
            cr.move_to (val_x, val_y);
            cr.show_text (cur_val_str);

            // Min and Max scale labels on left
            cr.set_font_size (8.5);
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.35);

            string max_s = "%d".printf ((int) Math.round (max_wpm));
            Cairo.TextExtents mxe;
            cr.text_extents (max_s, out mxe);
            cr.move_to (left_m - mxe.width - 6.0, top_m + mxe.height / 2.0);
            cr.show_text (max_s);

            string min_s = "%d".printf ((int) Math.round (min_wpm));
            Cairo.TextExtents mne;
            cr.text_extents (min_s, out mne);
            cr.move_to (left_m - mne.width - 6.0, top_m + plot_h + mne.height / 2.0);
            cr.show_text (min_s);
        }

        private void draw_spline (Cairo.Context cr, ChartPoint[] pts) {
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
        }

        private bool on_query_tooltip (int x, int y, bool keyboard_mode, Gtk.Tooltip tooltip) {
            if (tests == null || tests.length < 2) return false;

            int w = get_width ();
            double left_m = 32.0;
            double right_m = 56.0;
            double plot_w = w - left_m - right_m;

            if (x < left_m - 12.0 || x > left_m + plot_w + 12.0) return false;

            int n = (int) tests.length;
            int closest = -1;
            double min_dist = 99999.0;

            for (int i = 0; i < n; i++) {
                double px = left_m + ((double) i / (double) (n - 1)) * plot_w;
                double dist = Math.fabs (x - px);
                if (dist < min_dist) {
                    min_dist = dist;
                    closest = i;
                }
            }

            if (closest < 0 || min_dist > 24.0) return false;

            var t = tests[closest];
            string mode_str = (t.mode == "words") ? "words %d".printf (t.mode_limit) : "time %ds".printf (t.mode_limit);

            string tip_text = "%s\nSpeed: %.1f WPM (raw %.1f)\nAccuracy: %.1f%%\nConsistency: %.0f%%".printf (
                mode_str,
                t.wpm,
                t.raw_wpm,
                t.accuracy,
                t.consistency
            );

            tooltip.set_text (tip_text);
            return true;
        }
    }
}
