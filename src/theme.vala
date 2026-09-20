namespace Pace {
    public class Theme : Object {
        public string id { get; construct set; }
        public string name { get; construct set; }
        public string description { get; construct set; }

        // Hex / RGBA color strings for CSS
        public string bg_color { get; construct set; }
        public string surface_color { get; construct set; }
        public string sub_surface_color { get; construct set; }
        public string border_color { get; construct set; }
        public string card_bg_color { get; private set; }
        public string card_hover_bg_color { get; private set; }
        public string text_color { get; construct set; }
        public string text_muted_color { get; construct set; }
        public string text_subtle_color { get; construct set; }
        public string accent_color { get; construct set; }
        public string error_color { get; construct set; }
        public string overflow_color { get; construct set; }

        // Parsed Gdk.RGBA values for Cairo/Pango canvas drawing
        public Gdk.RGBA color_bg;
        public Gdk.RGBA color_text_default;
        public Gdk.RGBA color_text_correct;
        public Gdk.RGBA color_text_error;
        public Gdk.RGBA color_text_overflow;
        public Gdk.RGBA color_caret;
        public Gdk.RGBA color_caret_inverted;

        public Theme (string id, string name, string description,
                      string bg_color, string surface_color, string sub_surface_color, string border_color,
                      string text_color, string text_muted_color, string text_subtle_color,
                      string accent_color, string error_color, string overflow_color) {
            Object (
                id: id,
                name: name,
                description: description,
                bg_color: bg_color,
                surface_color: surface_color,
                sub_surface_color: sub_surface_color,
                border_color: border_color,
                text_color: text_color,
                text_muted_color: text_muted_color,
                text_subtle_color: text_subtle_color,
                accent_color: accent_color,
                error_color: error_color,
                overflow_color: overflow_color
            );

            color_bg = parse_color (bg_color);
            var surf = parse_color (surface_color);

            // Compute dark, non-washed-out card backgrounds across all themes
            int cr = (int) Math.round ((color_bg.red * 0.72f + surf.red * 0.28f) * 255.0);
            int cg = (int) Math.round ((color_bg.green * 0.72f + surf.green * 0.28f) * 255.0);
            int cb = (int) Math.round ((color_bg.blue * 0.72f + surf.blue * 0.28f) * 255.0);
            card_bg_color = "rgb(%d, %d, %d)".printf (cr, cg, cb);

            int hr = (int) Math.round ((color_bg.red * 0.45f + surf.red * 0.55f) * 255.0);
            int hg = (int) Math.round ((color_bg.green * 0.45f + surf.green * 0.55f) * 255.0);
            int hb = (int) Math.round ((color_bg.blue * 0.45f + surf.blue * 0.55f) * 255.0);
            card_hover_bg_color = "rgb(%d, %d, %d)".printf (hr, hg, hb);

            color_text_default = parse_color (text_muted_color);
            color_text_correct = parse_color (text_color);
            color_text_error = parse_color (error_color);
            color_text_overflow = parse_color (overflow_color);
            color_caret = parse_color (accent_color);
            color_caret_inverted = parse_color (bg_color);
        }

        public static Gdk.RGBA parse_color (string spec) {
            var rgba = Gdk.RGBA ();
            if (!rgba.parse (spec)) {
                // Fallback default
                rgba.red = 1.0f;
                rgba.green = 1.0f;
                rgba.blue = 1.0f;
                rgba.alpha = 1.0f;
            }
            return rgba;
        }

        public string to_css () {
            var sb = new StringBuilder ();

            sb.append_printf ("""
                @define-color canvas_bg %s;
                @define-color caret_gold %s;
                @define-color caret_lime %s;
                @define-color text_correct %s;
                @define-color text_error %s;
                @define-color text_overflow %s;
                @define-color text_muted %s;
                @define-color text_subtle %s;
                @define-color theme_accent %s;

                window.pace-window,
                .pace-window {
                    background-color: %s;
                    color: %s;
                }

                .pace-window headerbar {
                    background-color: transparent;
                }

                .mode-btn,
                .mode-btn image,
                .mode-pill {
                    color: %s;
                }

                .mode-btn:hover,
                .mode-btn:hover image,
                .mode-pill:hover {
                    color: %s;
                }

                .mode-btn.active,
                .mode-btn.active image,
                .mode-pill.active {
                    color: %s;
                }

                .live-hud,
                .hud-accent,
                .ghost-hud {
                    color: %s;
                }

                .language-badge {
                    color: %s;
                }

                .language-badge:hover {
                    color: %s;
                }

                .keycap {
                    color: %s;
                    background-color: %s;
                    border: 1px solid %s;
                }

                .hint-text {
                    color: %s;
                }

                .hero-lbl,
                .wpm-hero-label,
                .stat-lbl,
                .stat-sublbl {
                    color: %s;
                }

                .wpm-hero,
                .wpm-hero-val,
                .acc-hero-val,
                .stat-val {
                    color: %s;
                }

                .pb-badge {
                    color: %s;
                    background-color: %s;
                    border: 1px solid %s;
                }

                .icon-action-btn,
                .icon-action-btn image {
                    color: %s;
                }

                .icon-action-btn:hover,
                .icon-action-btn:hover image {
                    color: %s;
                }

                .icon-action-btn:active,
                .icon-action-btn:active image {
                    color: %s;
                }

                /* Stats Page Theming */
                .stats-title {
                    color: %s;
                }

                .stats-back-btn {
                    color: %s;
                }

                .stats-back-btn:hover {
                    color: %s;
                    background-color: %s;
                }

                .stats-action-btn,
                .stats-clear-btn {
                    color: %s;
                    background-color: %s;
                    outline-color: %s;
                }

                .stats-action-btn:hover,
                .stats-clear-btn:hover {
                    color: %s;
                    background-color: %s;
                    outline-color: %s;
                }

                .stats-vital-card,
                .stats-heatmap-box,
                .stats-momentum-box,
                .stats-card {
                    background-color: %s;
                    border-color: %s;
                }

                .stats-vital-lbl,
                .stats-vital-sub,
                .stats-heatmap-sub,
                .stats-momentum-sub,
                .stats-heatmap-legend,
                .momentum-header,
                .momentum-avg,
                .stats-card-title {
                    color: %s;
                }

                .stats-card-val {
                    color: %s;
                }

                .stats-section-title {
                    color: %s;
                }

                .stats-pb-grid {
                    background-color: %s;
                    border-color: %s;
                }

                .pb-cell-title {
                    color: %s;
                }

                .pb-cell-val {
                    color: %s;
                }

                .stats-history-header {
                    color: %s;
                    border-bottom: 1px solid %s;
                }

                .stats-history-row {
                    background-color: %s;
                    border-color: %s;
                }

                .stats-history-row:hover {
                    background-color: %s;
                }

                .hist-col-date {
                    color: %s;
                }

                .hist-col-mode {
                    color: %s;
                }

                .hist-col-wpm {
                    color: %s;
                }

                .hist-col-raw {
                    color: %s;
                }

                .hist-col-acc {
                    color: %s;
                }

                .stats-empty-label {
                    color: %s;
                }

                /* Command Palette Styles */
                .command-palette-backdrop {
                    background-color: rgba(0, 0, 0, 0.52);
                }

                .command-palette-card {
                    background-color: %s;
                    border: 0 solid %s;
                    border-radius: 10px;
                    box-shadow: 0 20px 45px rgba(0, 0, 0, 0.55);
                }

                .command-palette-search-box {
                    border-bottom: 0 solid %s;
                    min-height: 46px;
                    padding: 0 16px;
                }

                .command-palette-prompt {
                    color: %s;
                    font-family: 'Adwaita Sans', sans-serif;
                    font-size: 16px;
                    font-weight: 400;
                    opacity: 0.7;
                }

                .command-palette-entry {
                    color: %s;
                    font-family: 'Adwaita Sans', sans-serif;
                    font-size: 15px;
                    background: transparent;
                    border: none;
                    box-shadow: none;
                    outline: none;
                    padding: 0;
                    min-height: 0;
                }

                .command-palette-entry:focus {
                    outline: none;
                    box-shadow: none;
                }

                .command-palette-list {
                    background-color: transparent;
                }

                .command-palette-row {
                    min-height: 40px;
                    padding: 0 12px;
                    border-radius: 6px;
                    margin: 0 6px;
                    transition: background-color 100ms ease;
                }

                .command-palette-row:hover {
                    background-color: %s;
                }

                .command-row-title {
                    font-family: 'Adwaita Sans', sans-serif;
                    font-size: 14px;
                    font-weight: 500;
                    color: %s;
                }

                .command-palette-row:selected .command-row-title {
                    color: %s;
                }

                .command-row-desc {
                    font-family: 'Adwaita Sans', sans-serif;
                    font-size: 12px;
                    color: %s;
                }

                .command-badge {
                    font-family: 'Adwaita Sans', sans-serif;
                    font-size: 11px;
                    font-weight: 600;
                    color: %s;
                    background-color: %s;
                    border: 1px solid %s;
                    border-radius: 4px;
                    padding: 2px 6px;
                }

                .command-palette-footer {
                    border-top: 1px solid %s;
                    padding: 8px 16px;
                }
            """,
                bg_color, accent_color, accent_color, text_color, error_color, overflow_color, text_muted_color, text_subtle_color, accent_color,
                bg_color, text_color,
                text_muted_color,
                text_color,
                accent_color,
                accent_color,
                text_muted_color,
                text_color,
                text_subtle_color, surface_color, border_color,
                text_muted_color,
                text_muted_color,
                accent_color,
                accent_color, surface_color, border_color,
                text_muted_color,
                text_color,
                accent_color,
                text_color,
                text_subtle_color,
                accent_color, surface_color,
                error_color, surface_color, border_color,
                text_color, error_color, error_color,
                card_bg_color, border_color,
                text_subtle_color,
                accent_color,
                text_color,
                card_bg_color, border_color,
                text_muted_color,
                text_color,
                text_muted_color, border_color,
                card_bg_color, border_color,
                card_hover_bg_color,
                text_subtle_color,
                text_color,
                accent_color,
                text_muted_color,
                text_color,
                text_muted_color,
                surface_color, border_color,
                border_color,
                accent_color,
                text_color,
                sub_surface_color,
                text_color,
                accent_color,
                text_muted_color,
                text_subtle_color, bg_color, border_color,
                border_color
            );

            int r = (int) Math.round (color_caret.red * 255.0);
            int g = (int) Math.round (color_caret.green * 255.0);
            int b = (int) Math.round (color_caret.blue * 255.0);

            sb.append_printf ("""
                .command-palette-list { padding-bottom: 6px; }
                .command-palette-row:selected { background-color: %s; }
                .command-palette-row:selected .command-row-title { color: %s; }
                .command-palette-entry { caret-color: %s; }
                .command-palette-empty { padding: 12px 18px; color: %s; }
                .language-badge, .language-badge image { color: %s; }
                .language-badge:hover, .language-badge:hover image { color: %s; }
                .pb-badge {
                    color: %s;
                    background-color: rgba(%d, %d, %d, 0.12);
                    border: 1px solid rgba(%d, %d, %d, 0.35);
                }
                .wpm-hero-val,
                .acc-hero-val,
                .stat-val,
                .stats-card-val,
                .stats-vital-val,
                .momentum-best,
                .stats-filter-pill.active,
                .hist-col-wpm {
                    color: %s;
                }
            """, text_color, surface_color, accent_color, text_muted_color, text_muted_color, text_color,
                 accent_color, r, g, b, r, g, b, accent_color);
            return sb.str;
        }
    }

    public class ThemeManager : Object {
        private static ThemeManager? instance = null;

        public GenericArray<Theme> themes { get; private set; }
        public Theme current_theme { get; private set; }

        public signal void theme_changed (Theme new_theme);

        public static ThemeManager get_default () {
            if (instance == null) {
                instance = new ThemeManager ();
            }
            return instance;
        }

        private ThemeManager () {
            themes = new GenericArray<Theme> ();
            register_themes ();

            string saved_id = ConfigStore.get_default ().theme_id;
            current_theme = get_theme_by_id (saved_id) ?? get_theme_by_id ("serika-dark") ?? themes[0];
        }

        private void register_themes () {
            // 1. Serika Dark (Monkeytype Classic)
            themes.add (new Theme (
                "serika-dark", "Serika Dark", "Classic Monkeytype yellow gold on charcoal",
                "#1e1e1e", "#2c2e31", "#3b3e42", "rgba(255, 255, 255, 0.08)",
                "#e6e6e6", "#646669", "#7f849c",
                "#e2b714", "#e06c75", "#ca4754"
            ));

            // 2. Tokyo Night
            themes.add (new Theme (
                "tokyo-night", "Tokyo Night", "Dark indigo theme celebrating downtown Tokyo",
                "#1a1b26", "#24283b", "#2f3549", "rgba(122, 162, 247, 0.18)",
                "#c0caf5", "#565f89", "#7aa2f7",
                "#7aa2f7", "#f7768e", "#db4b4b"
            ));

            // 3. Catppuccin Mocha
            themes.add (new Theme (
                "catppuccin-mocha", "Catppuccin Mocha", "Soothing pastel dark theme with lavender mauve accent",
                "#1e1e2e", "#313244", "#45475a", "rgba(205, 214, 244, 0.12)",
                "#cdd6f4", "#6c7086", "#a6adc8",
                "#cba6f7", "#f38ba8", "#eba0ac"
            ));

            // 4. One Dark Pro
            themes.add (new Theme (
                "one-dark-pro", "One Dark Pro", "Atom-inspired iconic developer theme with vivid cyan",
                "#282c34", "#21252b", "#353b45", "rgba(255, 255, 255, 0.08)",
                "#abb2bf", "#5c6370", "#7f849c",
                "#61afef", "#e06c75", "#be5046"
            ));

            // 5. Dracula
            themes.add (new Theme (
                "dracula", "Dracula", "Famous dark theme with electric purple and vibrant pink",
                "#282a36", "#343746", "#44475a", "rgba(189, 147, 249, 0.18)",
                "#f8f8f2", "#6272a4", "#8be9fd",
                "#bd93f9", "#ff5555", "#ff5555"
            ));

            // 6. Nord
            themes.add (new Theme (
                "nord", "Nord", "Arctic, north-bluish clean and elegant color palette",
                "#2e3440", "#3b4252", "#434c5e", "rgba(136, 192, 208, 0.18)",
                "#eceff4", "#4c566a", "#81a1c1",
                "#88c0d0", "#bf616a", "#d08770"
            ));

            // 7. Gruvbox Dark
            themes.add (new Theme (
                "gruvbox-dark", "Gruvbox Dark", "Retro groove warm colors with sunny gold accent",
                "#282828", "#3c3836", "#504945", "rgba(250, 189, 47, 0.18)",
                "#ebdbb2", "#928374", "#a89984",
                "#fabd2f", "#fb4934", "#cc241d"
            ));

            // 8. Rosé Pine
            themes.add (new Theme (
                "rose-pine", "Rosé Pine", "All natural pine, faux fur and cozy dark warmth",
                "#191724", "#1f1d2e", "#26233a", "rgba(235, 188, 186, 0.18)",
                "#e0def4", "#6e6a86", "#908caa",
                "#ebbcba", "#eb6f92", "#b4637a"
            ));
        }

        public Theme? get_theme_by_id (string id) {
            for (int i = 0; i < (int) themes.length; i++) {
                if (themes[i].id == id) {
                    return themes[i];
                }
            }
            return null;
        }

        public bool set_theme_by_id (string id) {
            var t = get_theme_by_id (id);
            if (t != null) {
                set_theme (t);
                return true;
            }
            return false;
        }

        public void set_theme (Theme theme) {
            if (current_theme.id == theme.id) {
                return;
            }
            current_theme = theme;
            var cfg = ConfigStore.get_default ();
            cfg.theme_id = theme.id;
            cfg.save ();
            theme_changed (current_theme);
        }
    }
}
