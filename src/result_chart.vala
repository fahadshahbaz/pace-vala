namespace Pace {
    public class ResultChart : Gtk.Box {
        private Gtk.DrawingArea chart_area;
        private GenericArray<TimelineSample>? samples = null;
        private ulong theme_signal_id = 0;

        public ResultChart () {
            Object (
                orientation: Gtk.Orientation.VERTICAL,
                spacing: 8
            );
        }

        construct {
            add_css_class ("result-chart-box");
            hexpand = true;

            // Header row with subtle title and legend
            var header_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            header_row.valign = Gtk.Align.CENTER;

            var title_lbl = new Gtk.Label ("pace curve");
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
            chart_area.set_content_height (115);
            chart_area.set_content_width (580);
            chart_area.hexpand = true;
            chart_area.set_draw_func (draw_chart);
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
            var item = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 5);
            item.valign = Gtk.Align.CENTER;

            var dot = new Gtk.DrawingArea ();
            dot.set_content_width (10);
            dot.set_content_height (10);
            dot.valign = Gtk.Align.CENTER;

            dot.set_draw_func ((area, cr, w, h) => {
                var theme = ThemeManager.get_default ().current_theme;
                if (css_type == "legend-net") {
                    var c = theme.color_caret;
                    cr.set_source_rgba (c.red, c.green, c.blue, 1.0);
                    cr.rectangle (0, 3.5, 10, 3);
                    cr.fill ();
                } else if (css_type == "legend-raw") {
                    var c = theme.color_text_default;
                    cr.set_source_rgba (c.red, c.green, c.blue, 0.6);
                    cr.rectangle (0, 4, 3, 2);
                    cr.rectangle (5, 4, 3, 2);
                    cr.fill ();
                } else {
                    var c = theme.color_text_error;
                    cr.set_source_rgba (c.red, c.green, c.blue, 1.0);
                    cr.arc (5, 5, 3.5, 0, 2 * Math.PI);
                    cr.fill ();
                }
            });

            var lbl = new Gtk.Label (label_text);
            lbl.add_css_class ("result-chart-legend-lbl");

            item.append (dot);
            item.append (lbl);
            return item;
        }

        public void set_timeline (GenericArray<TimelineSample>? timeline) {
            samples = timeline;
            chart_area.queue_draw ();
        }

        private void draw_chart (Gtk.DrawingArea area, Cairo.Context cr, int width, int height) {
            var theme = ThemeManager.get_default ().current_theme;
            var accent = theme.color_caret;
            var muted = theme.color_text_default;
            var err_col = theme.color_text_error;

            double left_m = 34.0;
            double right_m = 16.0;
            double top_m = 10.0;
            double bottom_m = 22.0;

            double plot_w = width - left_m - right_m;
            double plot_h = height - top_m - bottom_m;

            if (plot_w <= 20 || plot_h <= 20) return;

            cr.select_font_face ("Adwaita Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.NORMAL);
            cr.set_font_size (9.5);

            // Compute data ranges
            double max_wpm = 40.0;
            int max_sec = 1;

            if (samples != null && samples.length > 0) {
                for (int i = 0; i < (int) samples.length; i++) {
                    var s = samples[i];
                    if (s.second > max_sec) max_sec = s.second;
                    if (s.raw_wpm > max_wpm) max_wpm = s.raw_wpm;
                    if (s.wpm > max_wpm) max_wpm = s.wpm;
                }
            }

            // Headroom ceiling (round up to multiple of 20)
            max_wpm = Math.ceil (max_wpm / 20.0) * 20.0;
            if (max_wpm < 40.0) max_wpm = 40.0;

            // Draw horizontal grid lines & Y-axis labels
            int num_grid = 3;
            for (int g = 0; g <= num_grid; g++) {
                double val = (max_wpm / num_grid) * g;
                double y = top_m + plot_h - (val / max_wpm) * plot_h;

                // Faint reference line
                cr.set_source_rgba (muted.red, muted.green, muted.blue, (g == 0) ? 0.20 : 0.08);
                cr.set_line_width (1.0);
                cr.move_to (left_m, y);
                cr.line_to (left_m + plot_w, y);
                cr.stroke ();

                // Y-axis numerical label
                cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.55);
                cr.move_to (4.0, y + 3.5);
                cr.show_text ("%d".printf ((int) val));
            }

            // Draw X-axis time tick labels
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.55);
            cr.move_to (left_m, top_m + plot_h + 16.0);
            cr.show_text ("0s");

            if (max_sec > 1) {
                int mid_sec = max_sec / 2;
                double mid_x = left_m + ((double) mid_sec / (double) max_sec) * plot_w;
                cr.move_to (mid_x - 6.0, top_m + plot_h + 16.0);
                cr.show_text ("%ds".printf (mid_sec));

                cr.move_to (left_m + plot_w - 14.0, top_m + plot_h + 16.0);
                cr.show_text ("%ds".printf (max_sec));
            }

            if (samples == null || samples.length == 0) return;

            int n = (int) samples.length;

            // 1. Draw Raw WPM (dashed line)
            cr.save ();
            cr.set_dash ({4.0, 3.0}, 0);
            cr.set_source_rgba (muted.red, muted.green, muted.blue, 0.40);
            cr.set_line_width (1.3);

            cr.move_to (left_m, top_m + plot_h);
            for (int i = 0; i < n; i++) {
                var s = samples[i];
                double x = left_m + ((double) s.second / (double) max_sec) * plot_w;
                double y = top_m + plot_h - (s.raw_wpm / max_wpm) * plot_h;
                cr.line_to (x, y);
            }
            cr.stroke ();
            cr.restore ();

            // 2. Draw Net WPM Area Fill (Gradient)
            cr.save ();
            var gradient = new Cairo.Pattern.linear (0, top_m, 0, top_m + plot_h);
            gradient.add_color_stop_rgba (0.0, accent.red, accent.green, accent.blue, 0.25);
            gradient.add_color_stop_rgba (0.8, accent.red, accent.green, accent.blue, 0.05);
            gradient.add_color_stop_rgba (1.0, accent.red, accent.green, accent.blue, 0.0);

            cr.move_to (left_m, top_m + plot_h);
            double last_x = left_m;
            for (int i = 0; i < n; i++) {
                var s = samples[i];
                double x = left_m + ((double) s.second / (double) max_sec) * plot_w;
                double y = top_m + plot_h - (s.wpm / max_wpm) * plot_h;
                cr.line_to (x, y);
                last_x = x;
            }
            cr.line_to (last_x, top_m + plot_h);
            cr.close_path ();
            cr.set_source (gradient);
            cr.fill ();
            cr.restore ();

            // 3. Draw Net WPM Stroke (Glowing Main Line)
            cr.save ();
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
            cr.set_line_width (2.4);
            cr.set_line_cap (Cairo.LineCap.ROUND);
            cr.set_line_join (Cairo.LineJoin.ROUND);

            cr.move_to (left_m, top_m + plot_h);
            for (int i = 0; i < n; i++) {
                var s = samples[i];
                double x = left_m + ((double) s.second / (double) max_sec) * plot_w;
                double y = top_m + plot_h - (s.wpm / max_wpm) * plot_h;
                cr.line_to (x, y);
            }
            cr.stroke ();
            cr.restore ();

            // 4. Draw Error Markers
            for (int i = 0; i < n; i++) {
                var s = samples[i];
                if (s.errors > 0) {
                    double x = left_m + ((double) s.second / (double) max_sec) * plot_w;
                    double y = top_m + plot_h - (s.wpm / max_wpm) * plot_h;

                    // Error circle marker with glow
                    cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 0.35);
                    cr.arc (x, y, 5.0, 0, 2 * Math.PI);
                    cr.fill ();

                    cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 1.0);
                    cr.arc (x, y, 3.0, 0, 2 * Math.PI);
                    cr.fill ();

                    if (s.errors > 1) {
                        cr.set_font_size (8.5);
                        cr.set_source_rgba (err_col.red, err_col.green, err_col.blue, 1.0);
                        cr.move_to (x - 3.0, y - 7.0);
                        cr.show_text ("%d".printf (s.errors));
                    }
                }
            }
        }
    }
}
