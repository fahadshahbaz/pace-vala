# Credits & Third-Party Acknowledgements

Pace builds upon and benefits from wonderful open-source projects, datasets, and community assets. This document provides formal attribution and license details for third-party resources used in Pace.

---

### Monkeytype
* **Project:** [Monkeytype](https://monkeytype.com)
* **Repository:** [github.com/monkeytypegame/monkeytype](https://github.com/monkeytypegame/monkeytype)
* **Author / Maintainers:** MiKi and the Monkeytype community
* **License:** [GNU General Public License v3.0 (GPL-3.0)](https://github.com/monkeytypegame/monkeytype/blob/master/LICENSE)

#### Assets and Logic Derived from Monkeytype:
1. **Mechanical Switch Audio Samples:**
   - NovelKeys Cream keypress audio profiles (`data/sounds/nk_creams/`)
   - Akko Lavender Purple keypress audio profiles (`data/sounds/akko_lavenders/`)
2. **Wordlist Dictionaries:**
   - `english_200.txt`, `english_1k.txt`, `english_5k.txt`, and `english_10k.txt` (`data/words/`)
3. **Calculation Formulas:**
   - Net WPM (correct word credit + trailing space)
   - Keystroke-based non-penalizing accuracy model
   - Consistency rating using the Kogasa sigmoid algorithm applied to 1-second burst distributions

---

### Lucide Icons
* **Project:** [Lucide](https://lucide.dev)
* **Repository:** [github.com/lucide-icons/lucide](https://github.com/lucide-icons/lucide)
* **License:** [ISC License](https://github.com/lucide-icons/lucide/blob/main/LICENSE)
* **Used for:** Clean, minimal symbolic action icons in the Mode Bar, Command Palette, and Results view.

---

### Core Libraries & Tooling
* **GTK4 & Libadwaita:** The GNOME Project ([LGPL-2.1+](https://gitlab.gnome.org/GNOME/gtk/-/blob/main/COPYING))
* **PulseAudio (libpulse):** PulseAudio Contributors ([LGPL-2.1+](https://gitlab.freedesktop.org/pulseaudio/pulseaudio/-/blob/master/LICENSE))
* **SQLite3:** D. Richard Hipp / SQLite Consortium ([Public Domain](https://www.sqlite.org/copyright.html))
