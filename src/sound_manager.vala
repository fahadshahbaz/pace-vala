namespace Pace {
    [CCode (cname = "pace_sound_backend_init", cheader_filename = "sound_backend.h")]
    extern void sound_backend_init ();

    [CCode (cname = "pace_sound_backend_cleanup", cheader_filename = "sound_backend.h")]
    extern void sound_backend_cleanup ();

    [CCode (cname = "pace_sound_backend_play_click", cheader_filename = "sound_backend.h")]
    extern void sound_backend_play_click (string? pack_name, double volume);

    [CCode (cname = "pace_sound_backend_is_ready", cheader_filename = "sound_backend.h")]
    extern bool sound_backend_is_ready ();

    public class SoundManager : Object {
        private static SoundManager? default_instance = null;

        public static SoundManager get_default () {
            if (default_instance == null) {
                default_instance = new SoundManager ();
            }
            return default_instance;
        }

        public static void set_default_instance (SoundManager? instance) {
            default_instance = instance;
        }

        public bool enabled { get; set; default = true; }

        public string sound_pack {
            get { return _sound_pack; }
            set {
                _sound_pack = value;
                enabled = (value != "off");
                if (enabled) {
                    sound_backend_init ();
                } else {
                    sound_backend_cleanup ();
                }
                var config = ConfigStore.get_default ();
                config.sound_click = value;
                config.save ();
            }
        }
        private string _sound_pack = "nk_creams";

        public double volume {
            get { return _volume; }
            set {
                _volume = value.clamp (0.0, 1.0);
                var config = ConfigStore.get_default ();
                config.sound_volume = _volume;
                config.save ();
            }
        }
        private double _volume = 0.5;

        public SoundManager () {
            var config = ConfigStore.get_default ();
            _sound_pack = config.sound_click;
            enabled = (config.sound_click != "off");
            _volume = config.sound_volume;

            if (enabled) {
                sound_backend_init ();
            }
        }

        public void play_click () {
            if (!enabled || sound_pack == "off") return;
            sound_backend_play_click (sound_pack, volume);
        }

        public void cleanup () {
            sound_backend_cleanup ();
        }

        public bool is_ready () {
            return sound_backend_is_ready ();
        }
    }
}
