namespace Pace {
    public class ConfigStore : Object {
        private static ConfigStore? default_instance = null;
        private string file_path;

        public string theme_id { get; set; default = "serika-dark"; }
        public TestMode mode { get; set; default = TestMode.WORDS; }
        public int word_limit { get; set; default = 25; }
        public int time_limit { get; set; default = 30; }
        public string language { get; set; default = "english_200"; }
        public bool punctuation { get; set; default = false; }
        public bool numbers { get; set; default = false; }
        public int min_accuracy { get; set; default = 0; }
        public bool smooth_caret { get; set; default = true; }
        public CaretStyle caret_style { get; set; default = CaretStyle.LINE; }
        public int font_size { get; set; default = 0; }
        public TextAlign text_align { get; set; default = TextAlign.LEFT; }
        public TestWidth test_width { get; set; default = TestWidth.NORMAL; }
        public int window_width { get; set; default = 1000; }
        public int window_height { get; set; default = 600; }
        public bool window_maximized { get; set; default = false; }
        public string sound_click { get; set; default = "nk_creams"; }
        public double sound_volume { get; set; default = 0.5; }

        public static ConfigStore get_default (string? custom_path = null) {
            if (default_instance == null) {
                default_instance = new ConfigStore (custom_path);
            }
            return default_instance;
        }

        public static void set_default_instance (ConfigStore? instance) {
            default_instance = instance;
        }

        public ConfigStore (string? custom_path = null) {
            if (custom_path != null) {
                file_path = custom_path;
            } else {
                string config_dir = GLib.Path.build_filename (GLib.Environment.get_user_config_dir (), "pace");
                GLib.DirUtils.create_with_parents (config_dir, 0755);
                file_path = GLib.Path.build_filename (config_dir, "config.ini");
            }
            load ();
        }

        public void load () {
            if (!GLib.FileUtils.test (file_path, GLib.FileTest.EXISTS)) {
                return;
            }

            var kf = new GLib.KeyFile ();
            try {
                kf.load_from_file (file_path, GLib.KeyFileFlags.NONE);
            } catch (GLib.Error e) {
                debug ("Failed to load config file from %s: %s (using defaults)", file_path, e.message);
                return;
            }

            string tid = get_string_val (kf, "Theme", "id", theme_id);
            if (tid.length > 0) theme_id = tid;

            string m = get_string_val (kf, "Mode", "type", "words");
            mode = (m == "time") ? TestMode.TIME : TestMode.WORDS;

            int wl = get_int_val (kf, "Mode", "word_limit", word_limit);
            if (wl == 10 || wl == 25 || wl == 50 || wl == 100) word_limit = wl;

            int tl = get_int_val (kf, "Mode", "time_limit", time_limit);
            if (tl == 15 || tl == 30 || tl == 60 || tl == 120) time_limit = tl;

            string lang = get_string_val (kf, "Typing", "language", language);
            if (lang == "english_1k" || lang == "english_200" || lang == "english_5k" || lang == "english_10k") language = lang;

            punctuation = get_bool_val (kf, "Typing", "punctuation", punctuation);
            numbers = get_bool_val (kf, "Typing", "numbers", numbers);
            int ma = get_int_val (kf, "Typing", "min_accuracy", min_accuracy);
            if (ma >= 0 && ma <= 100) min_accuracy = ma;
            smooth_caret = get_bool_val (kf, "Caret", "smooth", smooth_caret);

            string s = get_string_val (kf, "Caret", "style", "line");
            caret_style = (s == "block") ? CaretStyle.BLOCK : ((s == "underline") ? CaretStyle.UNDERLINE : CaretStyle.LINE);

            int fs = get_int_val (kf, "Appearance", "font_size", font_size);
            if (fs >= 0 && fs <= 72) font_size = fs;

            string ta = get_string_val (kf, "Appearance", "text_align", "left");
            if (ta == "center") text_align = TextAlign.CENTER;
            else if (ta == "right") text_align = TextAlign.RIGHT;
            else if (ta == "justify") text_align = TextAlign.JUSTIFY;
            else text_align = TextAlign.LEFT;

            string tw = get_string_val (kf, "Appearance", "test_width", "normal");
            if (tw == "wide") test_width = TestWidth.WIDE;
            else if (tw == "max") test_width = TestWidth.MAX;
            else test_width = TestWidth.NORMAL;

            int w = get_int_val (kf, "Window", "width", window_width);
            if (w >= 400 && w <= 7680) window_width = w;

            int h = get_int_val (kf, "Window", "height", window_height);
            if (h >= 300 && h <= 4320) window_height = h;

            window_maximized = get_bool_val (kf, "Window", "maximized", window_maximized);

            string sc = get_string_val (kf, "Sound", "click", sound_click);
            if (sc == "off" || sc == "nk_creams" || sc == "akko_lavenders") sound_click = sc;

            double v = get_double_val (kf, "Sound", "volume", sound_volume);
            if (v >= 0.0 && v <= 1.0) sound_volume = v;
        }

        private string get_string_val (GLib.KeyFile kf, string group, string key, string def) {
            try { return kf.has_key (group, key) ? kf.get_string (group, key) : def; }
            catch (GLib.Error e) { return def; }
        }

        private int get_int_val (GLib.KeyFile kf, string group, string key, int def) {
            try { return kf.has_key (group, key) ? kf.get_integer (group, key) : def; }
            catch (GLib.Error e) { return def; }
        }

        private bool get_bool_val (GLib.KeyFile kf, string group, string key, bool def) {
            try { return kf.has_key (group, key) ? kf.get_boolean (group, key) : def; }
            catch (GLib.Error e) { return def; }
        }

        private double get_double_val (GLib.KeyFile kf, string group, string key, double def) {
            try { return kf.has_key (group, key) ? kf.get_double (group, key) : def; }
            catch (GLib.Error e) { return def; }
        }

        public void save () {
            var kf = new GLib.KeyFile ();

            kf.set_string ("Theme", "id", theme_id);
            string mode_str = (mode == TestMode.TIME) ? "time" : "words";
            kf.set_string ("Mode", "type", mode_str);
            kf.set_integer ("Mode", "word_limit", word_limit);
            kf.set_integer ("Mode", "time_limit", time_limit);
            kf.set_string ("Typing", "language", language);
            kf.set_boolean ("Typing", "punctuation", punctuation);
            kf.set_boolean ("Typing", "numbers", numbers);
            kf.set_integer ("Typing", "min_accuracy", min_accuracy);
            kf.set_boolean ("Caret", "smooth", smooth_caret);

            string style_str = "line";
            if (caret_style == CaretStyle.BLOCK) style_str = "block";
            else if (caret_style == CaretStyle.UNDERLINE) style_str = "underline";
            kf.set_string ("Caret", "style", style_str);

            kf.set_integer ("Appearance", "font_size", font_size);
            string ta_str = "left";
            if (text_align == TextAlign.CENTER) ta_str = "center";
            else if (text_align == TextAlign.RIGHT) ta_str = "right";
            else if (text_align == TextAlign.JUSTIFY) ta_str = "justify";
            kf.set_string ("Appearance", "text_align", ta_str);

            string tw_str = "normal";
            if (test_width == TestWidth.WIDE) tw_str = "wide";
            else if (test_width == TestWidth.MAX) tw_str = "max";
            kf.set_string ("Appearance", "test_width", tw_str);
            kf.set_integer ("Window", "width", window_width);
            kf.set_integer ("Window", "height", window_height);
            kf.set_boolean ("Window", "maximized", window_maximized);
            kf.set_string ("Sound", "click", sound_click);
            kf.set_double ("Sound", "volume", sound_volume);

            try {
                string dir = GLib.Path.get_dirname (file_path);
                GLib.DirUtils.create_with_parents (dir, 0755);
                kf.save_to_file (file_path);
            } catch (GLib.Error e) {
                debug ("Failed to save config to %s: %s", file_path, e.message);
            }
        }
    }
}
