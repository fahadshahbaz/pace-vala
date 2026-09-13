#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

cd "${ROOT_DIR}"

echo "=== Building test-window-modes harness ==="
mkdir -p build/test-window-modes.p

valac -C --pkg gtk4 --pkg libadwaita-1 --pkg pango --pkg gio-2.0 --pkg gobject-2.0 --pkg glib-2.0 --target-glib 2.70 \
  --directory build/test-window-modes.p \
  tests/test_window_modes.vala src/window.vala src/canvas.vala src/engine.vala

cc -o build/test-window-modes \
  build/test-window-modes.p/tests/test_window_modes.c \
  build/test-window-modes.p/src/window.c \
  build/test-window-modes.p/src/canvas.c \
  build/test-window-modes.p/src/engine.c \
  build/pace-resources.c \
  -Wno-discarded-qualifiers -Wno-unused-parameter -Wno-unused-variable -Wno-incompatible-pointer-types \
  $(pkg-config --cflags --libs gtk4 libadwaita-1 pango) -lm

echo "=== Running test-window-modes test suite ==="
./build/test-window-modes --verbose
