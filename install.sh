#!/bin/bash
set -e

echo "Building and installing Pace locally to ~/.local..."

# Set up the build directory with the local user prefix
meson setup build --reconfigure --prefix="$HOME/.local"

# Compile the project
meson compile -C build

# Install the executable, desktop file, and icons
meson install -C build

# Update desktop database so the launcher sees it immediately
update-desktop-database ~/.local/share/applications || true

echo "Installation complete! You should now be able to launch 'Pace' from your app launcher."
