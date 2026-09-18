# pace

Native GTK4/libadwaita typing app written in Vala.

## Installation

### Arch Linux / CachyOS (AUR)

Once published to the AUR, install using `paru`:

```sh
paru -S pace-git
```

Or clone and build with `makepkg`:

```sh
git clone https://aur.archlinux.org/pace-git.git  # or clone this repo
cd pace-git
makepkg -si
```

### Manual Build & Run

```sh
meson setup build
meson compile -C build
./build/pace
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
