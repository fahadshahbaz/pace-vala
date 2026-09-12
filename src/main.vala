namespace Pace {
    public class Application : Adw.Application {
        public Application () {
            Object (
                application_id: "com.github.fahadshahbaz.pace",
                flags: ApplicationFlags.DEFAULT_FLAGS
            );
        }

        protected override void activate () {
            var window = active_window;
            if (window == null) {
                window = new Pace.Window (this);
            }
            window.present ();
        }

        public static int main (string[] args) {
            var app = new Application ();
            return app.run (args);
        }
    }
}
