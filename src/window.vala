[CCode (cname = "gtk_style_context_add_provider_for_display", cheader_filename = "gtk/gtk.h")]
extern void style_context_add_provider_for_display (Gdk.Display display, Gtk.StyleProvider provider, uint priority);

namespace Pace {
    public class Window : Adw.ApplicationWindow {
        private Engine engine;
        private Canvas canvas;

        private Gtk.Stack stack;
        private Gtk.Label hud_progress;
        private Gtk.Label hud_wpm;

        // Flat typography results elements
        private Gtk.Label result_wpm_value;
        private Gtk.Label result_acc_value;
        private Gtk.Label result_raw_value;
        private Gtk.Label result_err_value;
        private Gtk.Label result_time_value;

        private uint timer_source_id = 0;

        public Window (Adw.Application app) {
            Object (
                application: app,
                title: "pace",
                default_width: 860,
                default_height: 520
            );

            engine = new Engine ();
            canvas = new Canvas (engine);

            setup_css ();
            setup_ui ();
            setup_input ();

            engine.state_changed.connect (on_engine_state_changed);
            engine.text_changed.connect (update_hud);

            // Start in 25-word mode
            engine.reset (TestMode.WORDS, 25);
            update_hud ();
        }

        private void setup_css () {
            var provider = new Gtk.CssProvider ();
            provider.load_from_string ("""
                .wpm-hero {
                    font-size: 80px;
                    font-weight: 800;
                    color: #f9e2af;
                    font-family: 'JetBrains Mono', 'Fira Code', monospace;
                }
                .wpm-hero-label {
                    font-size: 16px;
                    font-weight: 600;
                    color: #a6adc8;
                    text-transform: uppercase;
                    letter-spacing: 2px;
                }
                .ghost-hud {
                    font-family: 'JetBrains Mono', 'Fira Code', monospace;
                    font-size: 15px;
                    font-weight: 600;
                    color: #6c7086;
                }
                .stat-val {
                    font-family: 'JetBrains Mono', 'Fira Code', monospace;
                    font-size: 28px;
                    font-weight: 700;
                    color: #cdd6f4;
                }
                .stat-lbl {
                    font-size: 12px;
                    font-weight: 600;
                    color: #7f849c;
                    text-transform: uppercase;
                    letter-spacing: 1.5px;
                }
                .hint-text {
                    font-size: 13px;
                    color: #585b70;
                    font-family: 'JetBrains Mono', monospace;
                }
                .action-button {
                    font-weight: 700;
                    font-size: 15px;
                    padding: 10px 28px;
                    border-radius: 9999px;
                }
            """);

            style_context_add_provider_for_display (
                Gdk.Display.get_default (),
                provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            );
        }

        private void setup_ui () {
            var root = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);

            // Headerbar with mode pills
            var header = new Adw.HeaderBar ();

            var mode_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 4);
            mode_box.add_css_class ("linked");

            var btn_25w = new Gtk.Button.with_label ("25w");
            var btn_50w = new Gtk.Button.with_label ("50w");
            var btn_15s = new Gtk.Button.with_label ("15s");
            var btn_30s = new Gtk.Button.with_label ("30s");

            btn_25w.clicked.connect (() => { engine.reset (TestMode.WORDS, 25); switch_to_typing (); });
            btn_50w.clicked.connect (() => { engine.reset (TestMode.WORDS, 50); switch_to_typing (); });
            btn_15s.clicked.connect (() => { engine.reset (TestMode.TIME, 15); switch_to_typing (); });
            btn_30s.clicked.connect (() => { engine.reset (TestMode.TIME, 30); switch_to_typing (); });

            mode_box.append (btn_25w);
            mode_box.append (btn_50w);
            mode_box.append (btn_15s);
            mode_box.append (btn_30s);

            header.set_title_widget (mode_box);
            root.append (header);

            // Stack for switching between Typing Canvas and Flat Results
            stack = new Gtk.Stack ();
            stack.transition_type = Gtk.StackTransitionType.CROSSFADE;
            stack.vexpand = true;
            stack.hexpand = true;

            // Page 1: Typing View
            var typing_page = new Gtk.Box (Gtk.Orientation.VERTICAL, 16);
            typing_page.margin_top = 24;
            typing_page.margin_bottom = 24;
            typing_page.margin_start = 32;
            typing_page.margin_end = 32;

            // Ghost HUD (subtle progress and live wpm)
            var hud_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            hud_progress = new Gtk.Label ("0 / 25");
            hud_progress.add_css_class ("ghost-hud");

            hud_wpm = new Gtk.Label ("0 wpm");
            hud_wpm.add_css_class ("ghost-hud");

            hud_box.append (hud_progress);
            var hud_spacer = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            hud_spacer.hexpand = true;
            hud_box.append (hud_spacer);
            hud_box.append (hud_wpm);

            typing_page.append (hud_box);

            // Ribbon canvas
            typing_page.append (canvas);

            // Bottom hint
            var hint = new Gtk.Label ("tab to restart  •  esc to reset");
            hint.add_css_class ("hint-text");
            typing_page.append (hint);

            stack.add_named (typing_page, "typing");

            // Page 2: Flat Typographic Results View (NO cards!)
            var results_page = new Gtk.Box (Gtk.Orientation.VERTICAL, 28);
            results_page.valign = Gtk.Align.CENTER;
            results_page.halign = Gtk.Align.CENTER;
            results_page.margin_top = 40;
            results_page.margin_bottom = 40;

            // Hero WPM stat
            var hero_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
            hero_box.halign = Gtk.Align.CENTER;

            result_wpm_value = new Gtk.Label ("0");
            result_wpm_value.add_css_class ("wpm-hero");

            var hero_lbl = new Gtk.Label ("words per minute");
            hero_lbl.add_css_class ("wpm-hero-label");

            hero_box.append (result_wpm_value);
            hero_box.append (hero_lbl);
            results_page.append (hero_box);

            // Grid of sub-stats
            var stats_row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 48);
            stats_row.halign = Gtk.Align.CENTER;

            stats_row.append (make_stat_block ("accuracy", out result_acc_value));
            stats_row.append (make_stat_block ("raw speed", out result_raw_value));
            stats_row.append (make_stat_block ("errors", out result_err_value));
            stats_row.append (make_stat_block ("time", out result_time_value));

            results_page.append (stats_row);

            // Next / Restart Action
            var next_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 8);
            next_box.halign = Gtk.Align.CENTER;

            var next_btn = new Gtk.Button.with_label ("Next Run");
            next_btn.add_css_class ("suggested-action");
            next_btn.add_css_class ("action-button");
            next_btn.clicked.connect (() => {
                restart_test ();
            });

            var restart_hint = new Gtk.Label ("press tab or enter to continue");
            restart_hint.add_css_class ("hint-text");

            next_box.append (next_btn);
            next_box.append (restart_hint);
            results_page.append (next_box);

            stack.add_named (results_page, "results");

            root.append (stack);
            set_content (root);
        }

        private Gtk.Box make_stat_block (string label_text, out Gtk.Label value_label) {
            var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 4);
            box.halign = Gtk.Align.CENTER;

            value_label = new Gtk.Label ("--");
            value_label.add_css_class ("stat-val");

            var lbl = new Gtk.Label (label_text);
            lbl.add_css_class ("stat-lbl");

            box.append (value_label);
            box.append (lbl);
            return box;
        }

        private void setup_input () {
            var controller = new Gtk.EventControllerKey ();
            controller.key_pressed.connect (on_key_pressed);
            ((Gtk.Widget) this).add_controller (controller);
        }

        private bool on_key_pressed (Gtk.EventControllerKey ctrl, uint keyval, uint keycode, Gdk.ModifierType state) {
            // Quick restart with Tab or Escape
            if (keyval == Gdk.Key.Tab || keyval == Gdk.Key.Escape) {
                restart_test ();
                return true;
            }

            // If on results page, Enter or Space restarts test
            if (stack.visible_child_name == "results") {
                if (keyval == Gdk.Key.Return || keyval == Gdk.Key.KP_Enter || keyval == Gdk.Key.space) {
                    restart_test ();
                    return true;
                }
                return false;
            }

            // Backspace handling
            if (keyval == Gdk.Key.BackSpace) {
                bool is_ctrl = (state & Gdk.ModifierType.CONTROL_MASK) != 0;
                engine.handle_backspace (is_ctrl);
                return true;
            }

            // Printable character handling
            unichar c = Gdk.keyval_to_unicode (keyval);
            if (c >= 32 && c != 127) {
                engine.handle_key (c);
                return true;
            }

            return false;
        }

        private void on_engine_state_changed (EngineState state) {
            if (state == EngineState.RUNNING) {
                start_timer_tick ();
            } else if (state == EngineState.COMPLETED) {
                stop_timer_tick ();
                show_results ();
            }
        }

        private void start_timer_tick () {
            if (timer_source_id == 0) {
                timer_source_id = GLib.Timeout.add (100, () => {
                    engine.tick ();
                    update_hud ();
                    return (engine.state == EngineState.RUNNING) ? Source.CONTINUE : Source.REMOVE;
                });
            }
        }

        private void stop_timer_tick () {
            if (timer_source_id != 0) {
                GLib.Source.remove (timer_source_id);
                timer_source_id = 0;
            }
        }

        private void update_hud () {
            if (engine.mode == TestMode.WORDS) {
                hud_progress.set_text ("%d / %d words".printf (engine.current_word_index, engine.mode_limit));
            } else {
                double remaining = engine.get_remaining_seconds ();
                hud_progress.set_text ("%.1fs remaining".printf (remaining));
            }

            int wpm = (int) Math.round (engine.get_net_wpm ());
            hud_wpm.set_text ("%d wpm".printf (wpm));
        }

        private void show_results () {
            int net_wpm = (int) Math.round (engine.get_net_wpm ());
            int raw_wpm = (int) Math.round (engine.get_raw_wpm ());
            int acc = (int) Math.round (engine.get_accuracy ());
            double elapsed = engine.get_elapsed_seconds ();

            result_wpm_value.set_text ("%d".printf (net_wpm));
            result_acc_value.set_text ("%d%%".printf (acc));
            result_raw_value.set_text ("%d wpm".printf (raw_wpm));
            result_err_value.set_text ("%d".printf (engine.error_keystrokes));
            result_time_value.set_text ("%.1fs".printf (elapsed));

            stack.visible_child_name = "results";
        }

        private void restart_test () {
            stop_timer_tick ();
            engine.reset (engine.mode, engine.mode_limit);
            switch_to_typing ();
            update_hud ();
        }

        private void switch_to_typing () {
            stack.visible_child_name = "typing";
        }
    }
}
