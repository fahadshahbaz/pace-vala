namespace Pace {
    public delegate void CommandCallback ();
    public delegate bool CommandActive ();

    public class CommandItem : Object {
        public string id;
        public string title;
        public string subtitle;
        public string category;
        public string? swatch;
        public CommandCallback? action;
        public CommandActive? active;

        public CommandItem (string id, string title, string subtitle, string category, string badge = "",
                            owned CommandCallback? action = null, owned CommandActive? active = null,
                            string? swatch = null) {
            this.id = id;
            this.title = title;
            this.subtitle = subtitle;
            this.category = category;
            this.action = (owned) action;
            this.active = (owned) active;
            this.swatch = swatch;
        }

        private static bool is_word_char (char c) {
            return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.';
        }

        private static bool contains_word (string text, string token) {
            int start = 0;
            int tlen = token.length;
            while (true) {
                int idx = text.index_of (token, start);
                if (idx < 0) return false;
                bool before_ok = (idx == 0) || !is_word_char (text[idx - 1]);
                int after_idx = idx + tlen;
                bool after_ok = (after_idx >= text.length) || !is_word_char (text[after_idx]);
                if (before_ok && after_ok) return true;
                start = idx + 1;
            }
        }

        public int score (string query) {
            string q = query.strip ().down ();
            if (q == "") return -1;
            string t = title.down ();
            string key = (title + " " + subtitle + " " + category + " " + id).down ();
            int result = key.has_prefix (q) ? 100 : (key.contains (q) ? 50 : 0);
            foreach (string token in q.split_set (" \t\r\n")) {
                if (token == "") continue;
                if (!key.contains (token)) return -1;
                result += 20;
                if (t.contains (token)) result += 10;
                if (contains_word (t, token)) result += 25;
                else if (contains_word (key, token)) result += 15;
            }
            return result;
        }

        public bool matches (string query) { return score (query) >= 0; }
    }

    public class CommandRow : Gtk.ListBoxRow {
        public CommandItem item;

        public CommandRow (CommandItem item) {
            this.item = item;
            add_css_class ("command-palette-row");
            focusable = false;
            var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            var dot = new Gtk.DrawingArea ();
            dot.set_size_request (14, 14);
            dot.valign = Gtk.Align.CENTER;
            if (item.swatch != null) {
                var color = Theme.parse_color (item.swatch);
                dot.set_draw_func ((area, cr, w, h) => {
                    cr.set_source_rgba (color.red, color.green, color.blue, color.alpha);
                    cr.arc (w / 2.0, h / 2.0, 5, 0, 2 * Math.PI);
                    cr.fill ();
                });
            }
            box.append (dot);
            string title = item.title;
            if (item.active != null && item.active ()) {
                int separator = title.index_of (" > ");
                title = separator >= 0 ? title.substring (0, separator + 3) + "✓ " + title.substring (separator + 3) : "✓ " + title;
            }
            var label = new Gtk.Label (title);
            label.add_css_class ("command-row-title");
            label.halign = Gtk.Align.START;
            label.ellipsize = Pango.EllipsizeMode.END;
            label.hexpand = true;
            box.append (label);
            set_child (box);
        }
    }

    public class CommandPalette : Gtk.Box {
        private Gtk.Entry search_entry;
        private Gtk.ListBox list_box;
        private Gtk.Box card;
        private Gtk.ScrolledWindow scroll;
        private GenericArray<CommandItem> items = new GenericArray<CommandItem> ();
        public bool is_open { get; private set; default = false; }
        public signal void closed ();

        public CommandPalette () {
            Object (orientation: Gtk.Orientation.VERTICAL, spacing: 0, hexpand: true, vexpand: true);
            add_css_class ("command-palette-backdrop");
            card = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            card.add_css_class ("command-palette-card");
            card.halign = Gtk.Align.CENTER;
            card.valign = Gtk.Align.START;
            card.width_request = 580;
            card.margin_top = 140;
            card.margin_bottom = 16;
            var search_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            search_box.add_css_class ("command-palette-search-box");
            var icon = new Gtk.Image.from_icon_name ("system-search-symbolic");
            icon.pixel_size = 17;
            icon.add_css_class ("command-palette-prompt");
            search_box.append (icon);
            search_entry = new Gtk.Entry ();
            search_entry.placeholder_text = "Search...";
            search_entry.hexpand = true;
            search_entry.add_css_class ("command-palette-entry");
            search_entry.changed.connect (refilter);
            search_box.append (search_entry);
            card.append (search_box);
            scroll = new Gtk.ScrolledWindow ();
            scroll.max_content_height = 320;
            scroll.propagate_natural_height = true;
            scroll.hscrollbar_policy = Gtk.PolicyType.NEVER;
            list_box = new Gtk.ListBox ();
            list_box.add_css_class ("command-palette-list");
            list_box.selection_mode = Gtk.SelectionMode.SINGLE;
            list_box.activate_on_single_click = true;
            list_box.row_activated.connect ((row) => {
                var command = row as CommandRow;
                if (command != null) execute_item (command.item);
            });
            var empty = new Gtk.Label ("No matching commands");
            empty.add_css_class ("command-palette-empty");
            list_box.set_placeholder (empty);
            scroll.set_child (list_box);
            card.append (scroll);
            append (card);
            var click = new Gtk.GestureClick ();
            click.button = Gdk.BUTTON_PRIMARY;
            click.released.connect ((n, x, y) => {
                // Use actual allocation, not an assumed vertically centered card.
                Graphene.Rect bounds;
                if (card.compute_bounds (this, out bounds) &&
                    (x < bounds.get_x () || x > bounds.get_x () + bounds.get_width () ||
                     y < bounds.get_y () || y > bounds.get_y () + bounds.get_height ())) close ();
            });
            add_controller (click);
            scroll.visible = false;
            visible = false;
        }

        public void add_command (CommandItem item) { items.add (item); }
        public GenericArray<CommandItem> get_all_commands () { return items; }
        public void clear_commands () { items = new GenericArray<CommandItem> (); refilter (); }
        public void open () {
            is_open = true;
            visible = true;
            search_entry.text = "";
            refilter ();
            search_entry.grab_focus ();
        }
        public void close () {
            if (!is_open) return;
            is_open = false;
            visible = false;
            search_entry.text = "";
            closed ();
        }
        public void toggle () { if (is_open) close (); else open (); }
        public void select_prev () { navigate (-1); }
        public void select_next () { navigate (1); }
        private void navigate (int delta) {
            int count = 0;
            while (list_box.get_row_at_index (count) != null) count++;
            if (count == 0) return;
            var selected = list_box.get_selected_row ();
            int index = selected == null ? 0 : (selected.get_index () + delta + count) % count;
            var row = list_box.get_row_at_index (index);
            list_box.select_row (row);
            Graphene.Rect bounds;
            if (row.compute_bounds (list_box, out bounds)) {
                var adjustment = scroll.vadjustment;
                double top = bounds.get_y ();
                double bottom = top + bounds.get_height ();
                if (top < adjustment.value) adjustment.value = top;
                else if (bottom > adjustment.value + adjustment.page_size)
                    adjustment.value = bottom - adjustment.page_size;
            }
        }
        public void activate_selected () {
            var row = list_box.get_selected_row () as CommandRow;
            if (is_open && row != null) execute_item (row.item);
        }
        private void execute_item (CommandItem item) {
            close ();
            if (item.action != null) item.action ();
        }
        private void refilter () {
            while (list_box.get_first_child () != null) {
                // The placeholder is managed by ListBox; remove only rows.
                var row = list_box.get_row_at_index (0);
                if (row == null) break;
                list_box.remove (row);
            }
            string query = search_entry.text.strip ();
            scroll.visible = query != "";
            if (query == "") return;
            var ranked = new GenericArray<CommandItem> ();
            for (int i = 0; i < items.length; i++)
                if (items[i].matches (query)) ranked.add (items[i]);
            ranked.sort_with_data ((a, b) => b.score (query) - a.score (query));
            for (int i = 0; i < int.min ((int) ranked.length, 15); i++)
                list_box.append (new CommandRow (ranked[i]));
            list_box.select_row (list_box.get_row_at_index (0));
            scroll.vadjustment.value = 0;
        }
    }
}
