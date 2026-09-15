namespace Pace {
    public delegate void CommandCallback ();

    public class CommandItem : Object {
        public string id { get; construct set; }
        public string title { get; construct set; }
        public string subtitle { get; construct set; }
        public string category { get; construct set; }
        public string badge { get; construct set; }
        public CommandCallback? action;

        public CommandItem (string id, string title, string subtitle, string category, string badge, owned CommandCallback? action = null) {
            Object (
                id: id,
                title: title,
                subtitle: subtitle,
                category: category,
                badge: badge
            );
            this.action = (owned) action;
        }

        public bool matches (string query) {
            if (query == "") {
                return true;
            }
            string q = query.down ();
            return title.down ().contains (q) ||
                   subtitle.down ().contains (q) ||
                   category.down ().contains (q) ||
                   id.down ().contains (q);
        }
    }

    public class CommandRow : Gtk.ListBoxRow {
        public CommandItem item { get; construct set; }

        public CommandRow (CommandItem item) {
            Object (item: item);
            add_css_class ("command-palette-row");

            var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            box.valign = Gtk.Align.CENTER;

            // Left column: Category badge + Title + Subtitle
            var left_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            left_box.hexpand = true;

            var title_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
            var title_lbl = new Gtk.Label (item.title);
            title_lbl.add_css_class ("command-row-title");
            title_lbl.halign = Gtk.Align.START;

            var cat_lbl = new Gtk.Label (item.category);
            cat_lbl.add_css_class ("command-badge");
            cat_lbl.halign = Gtk.Align.START;

            title_box.append (title_lbl);
            title_box.append (cat_lbl);

            var desc_lbl = new Gtk.Label (item.subtitle);
            desc_lbl.add_css_class ("command-row-desc");
            desc_lbl.halign = Gtk.Align.START;

            left_box.append (title_box);
            left_box.append (desc_lbl);
            box.append (left_box);

            if (item.badge != "") {
                var badge_lbl = new Gtk.Label (item.badge);
                badge_lbl.add_css_class ("keycap");
                badge_lbl.valign = Gtk.Align.CENTER;
                box.append (badge_lbl);
            }

            set_child (box);
        }
    }

    public class CommandPalette : Gtk.Box {
        private Gtk.Entry search_entry;
        private Gtk.ListBox list_box;
        private Gtk.Box card;
        private GenericArray<CommandItem> items;

        public bool is_open { get; private set; default = false; }
        public signal void closed ();

        public CommandPalette () {
            Object (
                orientation: Gtk.Orientation.VERTICAL,
                spacing: 0,
                hexpand: true,
                vexpand: true
            );

            items = new GenericArray<CommandItem> ();
            add_css_class ("command-palette-backdrop");

            // Floating card
            card = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            card.add_css_class ("command-palette-card");
            card.halign = Gtk.Align.CENTER;
            card.valign = Gtk.Align.CENTER;
            card.width_request = 560;
            card.margin_top = 48;
            card.margin_bottom = 48;

            // 1. Search Bar
            var search_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
            search_box.add_css_class ("command-palette-search-box");
            search_box.valign = Gtk.Align.CENTER;

            var prompt_lbl = new Gtk.Label (">");
            prompt_lbl.add_css_class ("command-palette-prompt");

            search_entry = new Gtk.Entry ();
            search_entry.placeholder_text = "Type a command or search themes, modes...";
            search_entry.hexpand = true;
            search_entry.add_css_class ("command-palette-entry");
            search_entry.changed.connect (on_search_changed);

            var esc_lbl = new Gtk.Label ("esc");
            esc_lbl.add_css_class ("keycap");

            search_box.append (prompt_lbl);
            search_box.append (search_entry);
            search_box.append (esc_lbl);
            card.append (search_box);

            // 2. Command List
            var scroll = new Gtk.ScrolledWindow ();
            scroll.min_content_height = 260;
            scroll.max_content_height = 360;
            scroll.propagate_natural_height = true;
            scroll.hscrollbar_policy = Gtk.PolicyType.NEVER;

            list_box = new Gtk.ListBox ();
            list_box.add_css_class ("command-palette-list");
            list_box.selection_mode = Gtk.SelectionMode.SINGLE;
            list_box.row_activated.connect (on_row_activated);

            scroll.set_child (list_box);
            card.append (scroll);

            // 3. Footer Hints
            var footer = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16);
            footer.add_css_class ("command-palette-footer");
            footer.halign = Gtk.Align.START;

            var hint_nav = make_hint ("↑↓", "navigate");
            var hint_sel = make_hint ("↵", "select");
            var hint_cls = make_hint ("esc", "close");

            footer.append (hint_nav);
            footer.append (hint_sel);
            footer.append (hint_cls);
            card.append (footer);

            append (card);

            // Click outside card to dismiss
            var click_gesture = new Gtk.GestureClick ();
            click_gesture.released.connect ((n_press, x, y) => {
                // If clicked outside card, close
                int card_w = card.get_width ();
                int card_h = card.get_height ();
                int win_w = get_width ();
                int win_h = get_height ();

                int card_x = (win_w - card_w) / 2;
                int card_y = (win_h - card_h) / 2;

                if (x < card_x || x > card_x + card_w || y < card_y || y > card_y + card_h) {
                    close ();
                }
            });
            add_controller (click_gesture);

            set_visible (false);
        }

        private Gtk.Widget make_hint (string key, string text) {
            var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
            var k = new Gtk.Label (key);
            k.add_css_class ("keycap");
            var t = new Gtk.Label (text);
            t.add_css_class ("hint-text");
            box.append (k);
            box.append (t);
            return box;
        }

        public void add_command (CommandItem item) {
            items.add (item);
            var row = new CommandRow (item);
            list_box.append (row);
        }

        public void clear_commands () {
            items = new GenericArray<CommandItem> ();
            for (var child = list_box.get_first_child (); child != null; ) {
                var next = child.get_next_sibling ();
                list_box.remove (child);
                child = next;
            }
        }

        public void open () {
            is_open = true;
            set_visible (true);
            search_entry.set_text ("");
            filter_items ("");
            select_first_visible ();
            search_entry.grab_focus ();
        }

        public void close () {
            if (!is_open) return;
            is_open = false;
            set_visible (false);
            closed ();
        }

        public void toggle () {
            if (is_open) {
                close ();
            } else {
                open ();
            }
        }

        public void select_prev () {
            var sel = list_box.get_selected_row ();
            Gtk.ListBoxRow? prev = null;
            for (var child = list_box.get_first_child (); child != null; child = child.get_next_sibling ()) {
                var row = child as Gtk.ListBoxRow;
                if (row != null && row.get_visible ()) {
                    if (row == sel) {
                        if (prev != null) {
                            list_box.select_row (prev);
                        }
                        return;
                    }
                    prev = row;
                }
            }
            if (prev != null) {
                list_box.select_row (prev);
            }
        }

        public void select_next () {
            var sel = list_box.get_selected_row ();
            bool found_sel = (sel == null);
            for (var child = list_box.get_first_child (); child != null; child = child.get_next_sibling ()) {
                var row = child as Gtk.ListBoxRow;
                if (row != null && row.get_visible ()) {
                    if (found_sel) {
                        list_box.select_row (row);
                        return;
                    }
                    if (row == sel) {
                        found_sel = true;
                    }
                }
            }
        }

        public void activate_selected () {
            var sel = list_box.get_selected_row () as CommandRow;
            if (sel != null) {
                execute_item (sel.item);
            }
        }

        private void on_row_activated (Gtk.ListBoxRow row) {
            var crow = row as CommandRow;
            if (crow != null) {
                execute_item (crow.item);
            }
        }

        private void execute_item (CommandItem item) {
            close ();
            if (item.action != null) {
                item.action ();
            }
        }

        private void on_search_changed () {
            filter_items (search_entry.get_text ());
            select_first_visible ();
        }

        private void filter_items (string query) {
            for (var child = list_box.get_first_child (); child != null; child = child.get_next_sibling ()) {
                var crow = child as CommandRow;
                if (crow != null) {
                    bool visible = crow.item.matches (query);
                    crow.set_visible (visible);
                }
            }
        }

        private void select_first_visible () {
            for (var child = list_box.get_first_child (); child != null; child = child.get_next_sibling ()) {
                var row = child as Gtk.ListBoxRow;
                if (row != null && row.get_visible ()) {
                    list_box.select_row (row);
                    return;
                }
            }
            list_box.unselect_all ();
        }
    }
}
