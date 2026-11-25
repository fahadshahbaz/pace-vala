namespace Pace {
    public class Application : Adw.Application {
        private const OptionEntry[] OPTIONS = {
            { "version", 'v', 0, OptionArg.NONE, null, "Show version information and exit", null },
            { null }
        };

        public Application () {
            Object (
                application_id: "dev.fahadshahbaz.pace",
                flags: ApplicationFlags.DEFAULT_FLAGS
            );
            add_main_option_entries (OPTIONS);
        }

        protected override int handle_local_options (GLib.VariantDict options) {
            if (options.contains ("version")) {
                print ("Pace 0.1.0\n");
                return 0;
            }
            return -1;
        }

        protected override void activate () {
            var window = active_window;
            if (window == null) {
                window = new Pace.Window (this);
            }
            window.present ();
        }

        protected override void shutdown () {
            SoundManager.get_default ().cleanup ();
            base.shutdown ();
        }

        public static int main (string[] args) {
            var app = new Application ();
            return app.run (args);
        }
    }
}
