<div align="center">
  <img src="data/dev.fahadshahbaz.pace.png" alt="Pace" width="128" height="128" />

  # Pace

  **A minimalistic, keyboard-centric typing experience**

  Native GTK4 and Libadwaita typing app written in Vala, inspired by [Monkeytype](https://monkeytype.com).
</div>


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


## Command line

- **Tab** or **Ctrl+K**: toggle the floating command bar.
- Type to search; an empty query keeps the bar compact.
- **Up/Down**: navigate results (wraps at either end).
- **Enter** or click a result: run the command.
- **Escape** or click outside: close without restarting the test.
- Outside the bar, **Escape** or **Shift+Tab** starts a new test.
- On the results page, **Enter** repeats the same words and **Space** starts a
  new test.

Search themes, languages (english 1k / english 200), word/time modes, smooth caret on/off,
caret shapes, font sizes, next test, or repeat test. Active settings have a check mark. Repeat preserves
words and clears typing/statistics; next test shuffles a new word list.
Settings are session-only. Opening the bar does not pause a running timed test.
The original smooth caret, rolling scroll, block shape, and font size remain the defaults.

## Tests

```sh
meson test -C build --print-errorlogs
```

Widget tests require a working graphical display.

## Acknowledgements

Heavily inspired by [Monkeytype](https://monkeytype.com) and its community.

