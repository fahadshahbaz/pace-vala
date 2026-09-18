#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Pace Installer
#
# Supports:
#   1. Remote one-line install:
#      curl -fsSL https://raw.githubusercontent.com/fahadshahbaz/pace/main/install.sh | bash
#   2. Local repository install:
#      ./install.sh
# ==============================================================================

REPO_URL="https://github.com/fahadshahbaz/pace.git"
REPO_OWNER="fahadshahbaz"
REPO_NAME="pace"
INSTALL_PREFIX="${PACE_INSTALL_PREFIX:-$HOME/.local}"

# Colors
BOLD='\033[1m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[0;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

info() {
    printf "${CYAN}==>${NC} ${BOLD}%s${NC}\n" "$1"
}

success() {
    printf "${GREEN}✓${NC} %s\n" "$1"
}

warn() {
    printf "${YELLOW}warning:${NC} %s\n" "$1"
}

error() {
    printf "${RED}error:${NC} %s\n" "$1" >&2
    exit 1
}

# 1. Platform & Architecture Verification
os="$(uname -s)"
arch="$(uname -m)"

if [ "$os" != "Linux" ]; then
    error "Pace is currently only supported on Linux (native GTK4/Libadwaita)."
fi

case "$arch" in
    x86_64|amd64)
        arch="x86_64"
        ;;
    aarch64|arm64)
        arch="aarch64"
        ;;
    *)
        error "Unsupported architecture: $arch. Pace supports x86_64 and aarch64."
        ;;
esac

# Banner
cat << "EOF"
    ____                 
   / __ \____ _________ 
  / /_/ / __ `/ ___/ _ \
 / ____/ /_/ / /__/  __/
/_/    \__,_/\___/\___/ 
A minimalist, keyboard-centric typing experience

EOF

# 2. Determine execution mode (Local repo vs Remote curl)
SCRIPT_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

CLEANUP_DIR=""
cleanup() {
    if [ -n "$CLEANUP_DIR" ] && [ -d "$CLEANUP_DIR" ]; then
        rm -rf "$CLEANUP_DIR"
    fi
}
trap cleanup EXIT

BUILD_DIR=""
WORK_DIR=""

if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/meson.build" ] && [ -f "$SCRIPT_DIR/src/main.vala" ]; then
    info "Detected local Pace source repository at $SCRIPT_DIR"
    WORK_DIR="$SCRIPT_DIR"
    BUILD_DIR="$SCRIPT_DIR/build"
else
    # Remote mode: check if a precompiled binary release is available
    RELEASE_URL="https://github.com/$REPO_OWNER/$REPO_NAME/releases/latest/download/pace-linux-$arch.tar.gz"
    PREBUILT_FOUND=false

    info "Checking for precompiled releases..."
    if curl -fsSL -I "$RELEASE_URL" >/dev/null 2>&1; then
        PREBUILT_FOUND=true
    fi

    if [ "$PREBUILT_FOUND" = true ]; then
        info "Found prebuilt release. Downloading $RELEASE_URL..."
        CLEANUP_DIR="$(mktemp -d /tmp/pace-install.XXXXXX)"
        curl -fSL --progress-bar "$RELEASE_URL" -o "$CLEANUP_DIR/pace.tar.gz"
        
        info "Extracting files to $INSTALL_PREFIX..."
        mkdir -p "$INSTALL_PREFIX/bin" "$INSTALL_PREFIX/share/applications" "$INSTALL_PREFIX/share/icons/hicolor/scalable/apps"
        tar -xzf "$CLEANUP_DIR/pace.tar.gz" -C "$INSTALL_PREFIX"
    else
        info "Building from source (no precompiled binary found)..."
        if ! command -v git >/dev/null 2>&1; then
            error "'git' is required to clone the repository. Please install git and re-run."
        fi

        CLEANUP_DIR="$(mktemp -d /tmp/pace-install.XXXXXX)"
        info "Cloning repository..."
        if ! git clone --depth 1 "$REPO_URL" "$CLEANUP_DIR/pace" >/dev/null 2>&1; then
            SSH_REPO_URL="git@github.com:$REPO_OWNER/$REPO_NAME.git"
            if ! git clone --depth 1 "$SSH_REPO_URL" "$CLEANUP_DIR/pace" >/dev/null 2>&1; then
                error "Failed to clone repository from $REPO_URL or $SSH_REPO_URL. If the repository is private, ensure your SSH keys or credentials are configured."
            fi
        fi
        WORK_DIR="$CLEANUP_DIR/pace"
        BUILD_DIR="$WORK_DIR/build"
    fi
fi

# 3. If compiling from source, verify build tools and compile
if [ -n "$WORK_DIR" ]; then
    MISSING_TOOLS=()
    for tool in meson ninja valac cc pkg-config; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            MISSING_TOOLS+=("$tool")
        fi
    done

    if [ ${#MISSING_TOOLS[@]} -gt 0 ]; then
        echo ""
        warn "Missing required build tools: ${MISSING_TOOLS[*]}"
        echo ""
        echo "Please install build dependencies using your package manager:"
        if command -v pacman >/dev/null 2>&1; then
            echo "  sudo pacman -S meson ninja vala gcc pkgconf gtk4 libadwaita sqlite"
        elif command -v apt >/dev/null 2>&1; then
            echo "  sudo apt update && sudo apt install meson ninja-build valac gcc pkg-config libgtk-4-dev libadwaita-1-dev libsqlite3-dev"
        elif command -v dnf >/dev/null 2>&1; then
            echo "  sudo dnf install meson ninja-build vala gcc pkgconfig gtk4-devel libadwaita-devel sqlite-devel"
        elif command -v zypper >/dev/null 2>&1; then
            echo "  sudo zypper install meson ninja vala gcc pkg-config gtk4-devel libadwaita-1-devel sqlite3-devel"
        fi
        echo ""
        exit 1
    fi

    # Check required GTK4 / Libadwaita / SQLite development headers
    MISSING_PKGS=()
    for pkg in "gtk4 >= 4.10" "libadwaita-1 >= 1.4" "sqlite3"; do
        if ! pkg-config --exists "$pkg" 2>/dev/null; then
            MISSING_PKGS+=("$pkg")
        fi
    done

    if [ ${#MISSING_PKGS[@]} -gt 0 ]; then
        echo ""
        warn "Missing required development libraries: ${MISSING_PKGS[*]}"
        echo ""
        echo "Install them using:"
        if command -v pacman >/dev/null 2>&1; then
            echo "  sudo pacman -S gtk4 libadwaita sqlite"
        elif command -v apt >/dev/null 2>&1; then
            echo "  sudo apt install libgtk-4-dev libadwaita-1-dev libsqlite3-dev"
        elif command -v dnf >/dev/null 2>&1; then
            echo "  sudo dnf install gtk4-devel libadwaita-devel sqlite-devel"
        fi
        echo ""
        exit 1
    fi

    info "Configuring build with prefix: $INSTALL_PREFIX..."
    meson setup "$BUILD_DIR" "$WORK_DIR" --reconfigure --prefix="$INSTALL_PREFIX" >/dev/null

    info "Compiling Pace..."
    meson compile -C "$BUILD_DIR" >/dev/null

    info "Installing to $INSTALL_PREFIX..."
    meson install -C "$BUILD_DIR" >/dev/null
fi

# 4. Post-installation integration
PACE_BIN="$INSTALL_PREFIX/bin/pace"

# Check runtime libraries via ldd
if [ -f "$PACE_BIN" ] && command -v ldd >/dev/null 2>&1; then
    MISSING_LIBS="$(ldd "$PACE_BIN" 2>/dev/null | sed -n 's/^[[:space:]]*\(.*\) => not found$/\1/p' || true)"
    if [ -n "$MISSING_LIBS" ]; then
        echo ""
        warn "Pace installed, but the following runtime shared libraries are missing:"
        echo "$MISSING_LIBS" | sed 's/^/    /'
        echo "Please install them via your package manager or Pace will fail to launch."
        echo ""
    fi
fi

# Update desktop application and icon databases
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$INSTALL_PREFIX/share/applications" 2>/dev/null || true
fi

if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -t -f "$INSTALL_PREFIX/share/icons/hicolor" 2>/dev/null || true
fi

# 5. Verify PATH
PATH_OK=true
case ":$PATH:" in
    *":$INSTALL_PREFIX/bin:"*)
        ;;
    *)
        PATH_OK=false
        ;;
esac

echo ""
success "Pace installed to $PACE_BIN"
success "Desktop entry registered ($INSTALL_PREFIX/share/applications/dev.fahad.pace.desktop)"
success "Icon installed to $INSTALL_PREFIX/share/icons/hicolor/scalable/apps/dev.fahad.pace.svg"
echo ""

if [ "$PATH_OK" = false ]; then
    warn "$INSTALL_PREFIX/bin is not in your PATH."
    echo "To run 'pace' from anywhere, add it to your shell configuration:"
    case "${SHELL:-}" in
        *zsh)
            echo "  echo 'export PATH=\"$INSTALL_PREFIX/bin:\$PATH\"' >> ~/.zshrc && source ~/.zshrc"
            ;;
        *fish)
            echo "  fish_add_path -U $INSTALL_PREFIX/bin"
            ;;
        *)
            echo "  echo 'export PATH=\"$INSTALL_PREFIX/bin:\$PATH\"' >> ~/.bashrc && source ~/.bashrc"
            ;;
    esac
    echo ""
fi

info "Launch Pace by typing:"
printf "  ${BOLD}pace${NC}  or search for ${BOLD}Pace${NC} in your desktop application menu.\n\n"
