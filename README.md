<div align="center">
  <img src="data/dev.fahadshahbaz.pace.png" alt="Pace" width="128" height="128" />

  # Pace (Vala / GTK4 — Legacy)

  **A minimalistic, keyboard-centric typing experience**

  Original GTK4 and Libadwaita desktop app written in Vala, inspired by [Monkeytype](https://monkeytype.com).
</div>

> **Moved to Rust + Rune:** Active development has moved to **[github.com/fahadshahbaz/pace](https://github.com/fahadshahbaz/pace)** — rebuilt in Rust with [Rune](https://github.com/anomalyco/rune) for GPU-accelerated rendering and cross-platform support across **Linux, macOS, and Windows** (without GTK4/Libadwaita lock-in).
>
> This repository is preserved as the original Linux GTK4/Vala version. Your existing `~/.config/pace/config.ini` and `~/.local/share/pace/pace.db` carry over directly to the new version.

## Features

- **Keyboard-Centric Interface**: Full control via floating Command Palette (`Tab` or `Ctrl+K`) without taking your hands off the keyboard.
- **Fluid Typing Canvas**: 3-line rolling paragraph layout with subpixel glyph metrics and GPU-interpolated smooth caret glide.
- **Modes and Modifiers**:
  - Word limits: 10, 25, 50, 100 words.
  - Timed limits: 15, 30, 60, 120 seconds.
  - Punctuation modifier: Capitalization, periods, commas, quotes, and semicolons.
  - Numbers modifier: Real-world numerical tokens (currencies, percentages, thousands, and dates) interspersed naturally.
  - Dictionaries: Embedded English 200, English 1k, English 5k, and English 10k wordlists.
- **Mechanical Audio Feedback**: Authentic NovelKeys Cream and Akko Lavender switch acoustics driven by an asynchronous PulseAudio C backend.
- **Local Stats and Analytics**:
  - Detailed results: Net WPM, Raw WPM, Accuracy, Consistency, and exact character breakdown.
  - Stats view: Personal best tracking, test history, and 52-week activity heatmaps stored locally in SQLite (`~/.local/share/pace/`).
  - Targeted practice: Press `p` on the results view to immediately practice your missed words.
- **Appearance and Themes**:
  - Caret styles: Line, Block, Underline, with toggleable smooth motion.
  - Font scaling: 26px to 52px monospace typography (`Ctrl+=`, `Ctrl+-`, `Ctrl+0`).
  - Preset themes: Serika Dark, Tokyo Night, Catppuccin Mocha, One Dark Pro, Dracula, Nord, Gruvbox Dark, Rosé Pine, and more.

## Keybindings

### While Typing

- `Tab` or `Ctrl+K`: Toggle Command Palette
- `Escape`: Restart test with new words
- `Shift+Tab`: Switch to next theme
- `Ctrl+Backspace`: Delete entire word
- `Backspace`: Delete character

### On Results Screen

- `Enter`: Repeat same words
- `Escape`: Start new test
- `p`: Practice missed error words
- `s`: Open stats dashboard

## Building from Source

### Dependencies

**Arch Linux / CachyOS:**
```sh
sudo pacman -S vala meson ninja gtk4 libadwaita sqlite libpulse
```

**Fedora:**
```sh
sudo dnf install vala meson ninja-build gtk4-devel libadwaita-devel sqlite-devel pulseaudio-libs-devel
```

**Ubuntu / Debian:**
```sh
sudo apt install valac meson ninja-build libgtk-4-dev libadwaita-1-dev libsqlite3-dev libpulse-dev
```

### Build & Run

```sh
meson setup build
meson compile -C build
./build/pace
```

### Installation

**Install for current user (`~/.local`, no root required):**
```sh
meson setup build --prefix="$HOME/.local"
meson install -C build
```

**Install system-wide:**
```sh
meson setup build --prefix=/usr
sudo meson install -C build
```

## Running Tests

```sh
meson test -C build --print-errorlogs
```

## Acknowledgements & Credits

Heavily inspired by [Monkeytype](https://monkeytype.com) and its community. Detailed attribution for third-party audio recordings, dictionaries, and icons can be found in [CREDITS.md](CREDITS.md).

## License

Pace is free software licensed under the [GNU General Public License v3.0](LICENSE) (GPL-3.0).
