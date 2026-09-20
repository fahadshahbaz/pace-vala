using Gtk;
using Cairo;

namespace Pace {
    public class HeatmapWidget : Gtk.Box {
        private Gtk.Label lbl_period;
        private Gtk.DrawingArea heatmap_area;
        private Gtk.DrawingArea legend_area;
        private GenericArray<DayActivityItem>? heatmap_items = null;
        private ulong theme_signal_id = 0;

        public HeatmapWidget () {
            Object (orientation: Gtk.Orientation.VERTICAL, spacing: 10);
            add_css_class ("stats-heatmap-box");

            var header_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            var title = new Gtk.Label ("activity heatmap");
            title.add_css_class ("stats-heatmap-header");
            title.xalign = 0;
            title.hexpand = true;
            header_row.append (title);

            lbl_period = new Gtk.Label ("");
            lbl_period.add_css_class ("stats-heatmap-sub");
            lbl_period.xalign = 1.0f;
            header_row.append (lbl_period);
            append (header_row);

            // Cairo DrawingArea for 52-week calendar contribution heatmap
            heatmap_area = new Gtk.DrawingArea ();
            heatmap_area.set_content_width (840);
            heatmap_area.set_content_height (148);
            heatmap_area.hexpand = true;
            heatmap_area.set_draw_func (draw_heatmap);
            heatmap_area.has_tooltip = true;
            heatmap_area.query_tooltip.connect (on_heatmap_query_tooltip);
            append (heatmap_area);

            // Heatmap Legend
            var legend_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
            legend_row.halign = Gtk.Align.END;
            legend_row.add_css_class ("stats-heatmap-legend");
            legend_row.margin_top = 4;
            legend_row.margin_end = 12;

            var less_lbl = new Gtk.Label ("less");
            legend_row.append (less_lbl);

            legend_area = new Gtk.DrawingArea ();
            legend_area.set_content_width (64);
            legend_area.set_content_height (14);
            legend_area.set_draw_func (draw_heatmap_legend);
            legend_row.append (legend_area);

            var more_lbl = new Gtk.Label ("more");
            legend_row.append (more_lbl);

            append (legend_row);

            // Connect theme changes to redraw
            theme_signal_id = ThemeManager.get_default ().theme_changed.connect (() => {
                heatmap_area.queue_draw ();
                legend_area.queue_draw ();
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

        ~HeatmapWidget () {
            if (theme_signal_id != 0) {
                ThemeManager.get_default ().disconnect (theme_signal_id);
                theme_signal_id = 0;
            }
        }

        public void set_items (GenericArray<DayActivityItem>? items, int period_count) {
            heatmap_items = items;
            if (period_count == 1) {
                lbl_period.set_text ("1 test in the last year");
            } else {
                lbl_period.set_text ("%d tests in the last year".printf (period_count));
            }
            heatmap_area.queue_draw ();
        }

        private void draw_heatmap (Gtk.DrawingArea area, Cairo.Context cr, int width, int height) {
            var theme = ThemeManager.get_default ().current_theme;
            var accent = theme.color_caret;
            var text_muted = theme.color_text_default;

            cr.select_font_face ("Adwaita Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.NORMAL);
            cr.set_font_size (9.5);

            double left_margin = 32.0;
            double right_margin = 12.0;
            double top_margin = 22.0;

            double avail_w = (double) width - left_margin - right_margin;
            if (avail_w < 52.0 * 10.0) avail_w = 52.0 * 10.0;
            double step = avail_w / 52.0;
            double cell_gap = 3.5;
            double cell_size = step - cell_gap;
            if (cell_size > 14.0) {
                cell_size = 14.0;
                cell_gap = step - cell_size;
            }
            double corner_rad = cell_size > 10.0 ? 2.5 : 1.8;

            // Draw weekday indicators: mon (0), wed (2), fri (4)
            cr.set_source_rgba (text_muted.red, text_muted.green, text_muted.blue, 0.45);
            cr.move_to (4.0, top_margin + 0 * step + cell_size - 2.5);
            cr.show_text ("mon");
            cr.move_to (4.0, top_margin + 2 * step + cell_size - 2.5);
            cr.show_text ("wed");
            cr.move_to (4.0, top_margin + 4 * step + cell_size - 2.5);
            cr.show_text ("fri");

            if (heatmap_items == null || heatmap_items.length == 0) {
                for (int w = 0; w < 52; w++) {
                    for (int r = 0; r < 7; r++) {
                        double x = left_margin + w * step;
                        double y = top_margin + r * step;
                        draw_rounded_cell (cr, x, y, cell_size, cell_size, corner_rad);
                        cr.set_source_rgba (text_muted.red, text_muted.green, text_muted.blue, 0.12);
                        cr.fill ();
                    }
                }
                return;
            }

            // Month labels along the top (y = 13.0)
            int last_month = -1;
            int last_label_week = -5;

            for (int w = 0; w < 52; w++) {
                int idx = w * 7;
                if (idx < (int) heatmap_items.length) {
                    var item = heatmap_items[idx];
                    var dt = StatsStore.parse_iso_date (item.date_str);
                    if (dt != null) {
                        int m = dt.get_month ();
                        if (last_month == -1) {
                            last_month = m;
                        } else if (m != last_month) {
                            if (w - last_label_week >= 3 && w <= 49) {
                                string m_str = dt.format ("%b").down ();
                                cr.set_source_rgba (text_muted.red, text_muted.green, text_muted.blue, 0.55);
                                cr.move_to (left_margin + w * step, 13.0);
                                cr.show_text (m_str);
                                last_label_week = w;
                            }
                            last_month = m;
                        }
                    }
                }
            }

            // Draw heatmap cells
            for (int i = 0; i < (int) heatmap_items.length; i++) {
                var item = heatmap_items[i];
                if (item.week_index >= 52) continue;

                double x = left_margin + item.week_index * step;
                double y = top_margin + item.day_of_week * step;

                draw_rounded_cell (cr, x, y, cell_size, cell_size, corner_rad);

                if (item.is_future) {
                    cr.set_source_rgba (text_muted.red, text_muted.green, text_muted.blue, 0.03);
                    cr.fill ();
                } else if (item.count == 0) {
                    cr.set_source_rgba (text_muted.red, text_muted.green, text_muted.blue, 0.12);
                    cr.fill ();
                } else if (item.count <= 2) {
                    cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.35);
                    cr.fill ();
                } else if (item.count <= 5) {
                    cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.65);
                    cr.fill ();
                } else {
                    cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
                    cr.fill ();
                }
            }
        }

        private void draw_heatmap_legend (Gtk.DrawingArea area, Cairo.Context cr, int width, int height) {
            var theme = ThemeManager.get_default ().current_theme;
            double cell_size = 11.0;
            double cell_gap = 4.0;
            double corner_rad = 2.5;
            double step = cell_size + cell_gap;
            var accent = theme.color_caret;
            var text_muted = theme.color_text_default;

            // Level 0: empty
            draw_rounded_cell (cr, 0.0, 1.0, cell_size, cell_size, corner_rad);
            cr.set_source_rgba (text_muted.red, text_muted.green, text_muted.blue, 0.12);
            cr.fill ();

            // Level 1: light accent
            draw_rounded_cell (cr, step, 1.0, cell_size, cell_size, corner_rad);
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.35);
            cr.fill ();

            // Level 2: medium accent
            draw_rounded_cell (cr, step * 2, 1.0, cell_size, cell_size, corner_rad);
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 0.65);
            cr.fill ();

            // Level 3: full accent
            draw_rounded_cell (cr, step * 3, 1.0, cell_size, cell_size, corner_rad);
            cr.set_source_rgba (accent.red, accent.green, accent.blue, 1.0);
            cr.fill ();
        }

        private void draw_rounded_cell (Cairo.Context cr, double x, double y, double w, double h, double r) {
            cr.new_sub_path ();
            cr.arc (x + w - r, y + r, r, -Math.PI / 2, 0);
            cr.arc (x + w - r, y + h - r, r, 0, Math.PI / 2);
            cr.arc (x + r, y + h - r, r, Math.PI / 2, Math.PI);
            cr.arc (x + r, y + r, r, Math.PI, 3 * Math.PI / 2);
            cr.close_path ();
        }

        private bool on_heatmap_query_tooltip (int x, int y, bool keyboard_mode, Gtk.Tooltip tooltip) {
            if (heatmap_items == null || heatmap_items.length == 0) return false;

            double left_margin = 32.0;
            double right_margin = 12.0;
            double top_margin = 22.0;
            double avail_w = heatmap_area.get_width () - left_margin - right_margin;
            if (avail_w < 52.0 * 10.0) avail_w = 52.0 * 10.0;
            double step = avail_w / 52.0;

            if (x < left_margin || y < top_margin) return false;

            int w = (int) ((x - left_margin) / step);
            int r = (int) ((y - top_margin) / step);

            if (w < 0 || w >= 52 || r < 0 || r >= 7) return false;

            int idx = w * 7 + r;
            if (idx < 0 || idx >= (int) heatmap_items.length) return false;

            var item = heatmap_items[idx];
            if (item.is_future) return false;

            var dt = StatsStore.parse_iso_date (item.date_str);
            string formatted_date = (dt != null) ? dt.format ("%A, %b %d, %Y") : item.date_str;

            string text;
            if (item.count == 0) {
                text = "%s\nNo tests completed".printf (formatted_date);
            } else if (item.count == 1) {
                text = "%s\n1 test completed".printf (formatted_date);
            } else {
                text = "%s\n%d tests completed".printf (formatted_date, item.count);
            }

            tooltip.set_text (text);
            return true;
        }
    }
}
