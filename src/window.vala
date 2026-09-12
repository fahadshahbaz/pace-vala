namespace Pace {
    public class Window : Adw.ApplicationWindow {
        public Window (Adw.Application app) {
            Object (
                application: app,
                title: "pace",
                default_width: 800,
                default_height: 480
            );

            setup_ui ();
        }

        private void setup_ui () {
            var content = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);

            var header = new Adw.HeaderBar ();
            content.append (header);

            var label = new Gtk.Label ("pace — touch typing");
            label.add_css_class ("title-1");
            label.vexpand = true;
            label.hexpand = true;
            content.append (label);

            set_content (content);
        }
    }
}
