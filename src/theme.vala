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
        public Gdk.RGBA color_surface;
        public Gdk.RGBA color_border;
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
            color_surface = surf;
            color_border = parse_color (border_color);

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
                @define-color theme_surface %s;
                @define-color theme_sub_surface %s;
                @define-color theme_border %s;
                @define-color card_bg %s;
                @define-color card_hover_bg %s;

                window.pace-window,
                .pace-window {
                    background-color: @canvas_bg;
                    color: @text_correct;
                }

                .pace-window headerbar {
                    background-color: transparent;
                }

                .mode-btn,
                .mode-btn image,
                .mode-pill {
                    color: @text_muted;
                }

                .mode-btn:hover,
                .mode-btn:hover image,
                .mode-pill:hover {
                    color: @text_correct;
                }

                .mode-btn.active,
                .mode-btn.active image,
                .mode-pill.active {
                    color: @theme_accent;
                }

                .live-hud,
                .hud-accent,
                .ghost-hud {
                    color: @theme_accent;
                }

                .live-hud.hud-error,
                .hud-accent.hud-error {
                    color: @text_error;
                }

                .language-badge,
                .language-badge image {
                    color: @text_muted;
                }

                .language-badge:hover,
                .language-badge:hover image {
                    color: @text_correct;
                }

                .keycap {
                    color: @text_subtle;
                    background-color: @theme_surface;
                    border: 1px solid @theme_border;
                }

                .hint-text {
                    color: @text_muted;
                }

                .hero-lbl,
                .wpm-hero-label,
                .stat-lbl,
                .stat-sublbl {
                    color: @text_muted;
                }

                .wpm-hero,
                .wpm-hero-val,
                .acc-hero-val,
                .stat-val,
                .stats-card-val,
                .stats-vital-val,
                .momentum-best,
                .stats-filter-pill.active,
                .hist-col-wpm {
                    color: @theme_accent;
                }

                .pb-badge {
                    color: @theme_accent;
                    background-color: alpha(@theme_accent, 0.12);
                    border: 1px solid alpha(@theme_accent, 0.35);
                }

                .icon-action-btn,
                .icon-action-btn image {
                    color: @text_muted;
                }

                .icon-action-btn:hover,
                .icon-action-btn:hover image {
                    color: @text_correct;
                }

                .icon-action-btn:active,
                .icon-action-btn:active image {
                    color: @theme_accent;
                }

                /* Stats Page Theming */
                .stats-title {
                    color: @text_correct;
                }

                .stats-back-btn {
                    color: @text_subtle;
                }

                .stats-back-btn:hover {
                    color: @theme_accent;
                    background-color: @theme_surface;
                }

                .stats-action-btn {
                    color: @text_correct;
                    background-color: @theme_surface;
                    outline-color: @theme_border;
                }

                .stats-action-btn:hover {
                    color: @theme_accent;
                    background-color: @theme_sub_surface;
                    outline-color: @theme_accent;
                }

                .stats-clear-btn {
                    color: @text_error;
                    background-color: @theme_surface;
                    outline-color: @theme_border;
                }

                .stats-clear-btn:hover {
                    color: @text_correct;
                    background-color: @text_error;
                    outline-color: @text_error;
                }

                .stats-vital-card,
                .stats-heatmap-box,
                .stats-momentum-box,
                .stats-card {
                    background-color: @card_bg;
                    border-color: @theme_border;
                }

                .stats-vital-lbl,
                .stats-vital-sub,
                .stats-heatmap-sub,
                .stats-momentum-sub,
                .stats-heatmap-legend,
                .momentum-header,
                .momentum-avg,
                .stats-card-title {
                    color: @text_subtle;
                }

                .stats-section-title {
                    color: @text_correct;
                }

                .stats-pb-grid {
                    background-color: @card_bg;
                    border-color: @theme_border;
                }

                .pb-cell-title {
                    color: @text_muted;
                }

                .pb-cell-val {
                    color: @text_correct;
                }

                .stats-history-header {
                    color: @text_muted;
                    border-bottom: 1px solid @theme_border;
                }

                .stats-history-row {
                    background-color: @card_bg;
                    border-color: @theme_border;
                }

                .stats-history-row:hover {
                    background-color: @card_hover_bg;
                }

                .hist-col-date {
                    color: @text_subtle;
                }

                .hist-col-mode {
                    color: @text_correct;
                }

                .hist-col-raw {
                    color: @text_muted;
                }

                .hist-col-acc {
                    color: @text_correct;
                }

                .stats-empty-label {
                    color: @text_muted;
                }

                /* Command Palette Styles */
                .command-palette-backdrop {
                    background-color: rgba(0, 0, 0, 0.52);
                }

                .command-palette-card {
                    background-color: @theme_surface;
                    border: 0 solid @theme_border;
                    border-radius: 10px;
                    box-shadow: 0 20px 45px rgba(0, 0, 0, 0.55);
                }

                .command-palette-search-box {
                    border-bottom: 0 solid @theme_border;
                    min-height: 46px;
                    padding: 0 16px;
                }

                .command-palette-prompt {
                    color: @theme_accent;
                    font-family: 'Adwaita Sans', sans-serif;
                    font-size: 16px;
                    font-weight: 400;
                    opacity: 0.7;
                }

                .command-palette-entry {
                    color: @text_correct;
                    caret-color: @theme_accent;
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
                    padding-bottom: 6px;
                }

                .command-palette-row {
                    min-height: 40px;
                    padding: 0 12px;
                    border-radius: 6px;
                    margin: 0 6px;
                    transition: background-color 100ms ease;
                }

                .command-palette-row:hover {
                    background-color: @theme_sub_surface;
                }

                .command-palette-row:selected {
                    background-color: @text_correct;
                }

                .command-palette-row:selected .command-row-title {
                    color: @theme_surface;
                }

                .command-row-title {
                    font-family: 'Adwaita Sans', sans-serif;
                    font-size: 14px;
                    font-weight: 500;
                    color: @text_correct;
                }

                .command-palette-empty {
                    padding: 12px 18px;
                    color: @text_muted;
                }
            """,
                bg_color, accent_color, accent_color, text_color, error_color, overflow_color,
                text_muted_color, text_subtle_color, accent_color,
                surface_color, sub_surface_color, border_color,
                card_bg_color, card_hover_bg_color
            );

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
                "one-dark-pro", "One Dark Pro", "Atom-inspired iconic developer theme with deep dark and blue tint",
                "#21252b", "#232a36", "#2c3545", "rgba(97, 175, 239, 0.18)",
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

            // 9. GitHub Dark
            themes.add (new Theme (
                "github", "GitHub Dark", "GitHub's classic dark theme with vibrant emerald green",
                "#212830", "#2d333b", "#373e47", "rgba(65, 206, 92, 0.18)",
                "#ccdae6", "#788386", "#8b949e",
                "#41ce5c", "#c23e3a", "#c23e3a"
            ));

            // 10. Iceberg Dark
            themes.add (new Theme (
                "iceberg-dark", "Iceberg Dark", "Crisp cold slate with frosty icy blue accent",
                "#161821", "#1e2132", "#272c42", "rgba(132, 160, 198, 0.18)",
                "#c6c8d1", "#595e76", "#6b7089",
                "#84a0c6", "#e27878", "#e2a478"
            ));

            // 11. Lime
            themes.add (new Theme (
                "lime", "Lime", "Punchy fresh lime green on sleek industrial slate",
                "#7c878e", "#6c767c", "#5d666c", "rgba(147, 194, 71, 0.22)",
                "#bfcfdc", "#4b5257", "#3b4247",
                "#93c247", "#ea4221", "#7e2a33"
            ));

            // 12. Superuser
            themes.add (new Theme (
                "superuser", "Superuser", "Cyberpunk hacker dark with glowing neon mint accent",
                "#262a33", "#1f232c", "#2d323d", "rgba(67, 255, 175, 0.18)",
                "#e5f7ef", "#526777", "#6b8296",
                "#43ffaf", "#ff5f5f", "#d22a2a"
            ));

            // 13. Terminal
            themes.add (new Theme (
                "terminal", "Terminal", "Vintage UNIX console with classic phosphor green",
                "#191a1b", "#222425", "#2c2e30", "rgba(121, 166, 23, 0.18)",
                "#e7eae0", "#48494b", "#66686b",
                "#79a617", "#a61717", "#731010"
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

        public void next_theme () {
            if (themes.length == 0) {
                return;
            }
            int cur_idx = -1;
            for (int i = 0; i < (int) themes.length; i++) {
                if (themes[i].id == current_theme.id) {
                    cur_idx = i;
                    break;
                }
            }
            int next_idx = (cur_idx + 1) % (int) themes.length;
            set_theme (themes[next_idx]);
        }
    }
}
