#!/bin/sh
# install.sh — installs bhermes: binary, icon, .desktop entry.
# Honours HOME and BIN_DIR (default ~/.local/bin) so it can be tested in a temp prefix.
set -eu
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
APP_DIR="$HOME/.local/share/applications"
ICON_DIR="$HOME/.local/share/icons/hicolor/scalable/apps"
DATA_DIR="$HOME/.local/share/bhermes"
mkdir -p "$BIN_DIR" "$APP_DIR" "$ICON_DIR" "$DATA_DIR"
install -m 0755 target/bhermes "$BIN_DIR/bhermes"
install -m 0644 docs/icon.svg "$ICON_DIR/bhermes.svg"
sed "s|^Exec=.*|Exec=${BIN_DIR}/bhermes window|" packaging/bhermes.desktop > "$APP_DIR/bhermes.desktop"
if command -v update-desktop-database >/dev/null 2>&1; then update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true; fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then gtk-update-icon-cache -q -t "$HOME/.local/share/icons/hicolor" >/dev/null 2>&1 || true; fi
echo "installed: $BIN_DIR/bhermes, $ICON_DIR/bhermes.svg, $APP_DIR/bhermes.desktop"
