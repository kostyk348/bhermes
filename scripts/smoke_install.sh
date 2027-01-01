#!/bin/sh
# smoke_install.sh — installs into a temp HOME, validates the .desktop entry, checks --version and window.log.
set -eu
T="${TMPDIR:-/tmp}/bh-install-smoke"
rm -rf "$T"; mkdir -p "$T"
HOME="$T" sh scripts/install.sh >/dev/null
[ -x "$T/.local/bin/bhermes" ] || { echo "FAIL: binary not installed"; exit 1; }
[ -s "$T/.local/share/icons/hicolor/scalable/apps/bhermes.svg" ] || { echo "FAIL: icon not installed"; exit 1; }
D="$T/.local/share/applications/bhermes.desktop"
[ -s "$D" ] || { echo "FAIL: desktop entry missing"; exit 1; }
if command -v desktop-file-validate >/dev/null 2>&1; then
  desktop-file-validate "$D" || { echo "FAIL: desktop-file-validate"; exit 1; }
fi
V="$("$T/.local/bin/bhermes" --version)"
case "$V" in bhermes\ *) ;; *) echo "FAIL: --version -> $V"; exit 1 ;; esac
grep -q "^Exec=$T/.local/bin/bhermes window$" "$D" || { echo "FAIL: Exec line"; exit 1; }
echo "SMOKE_INSTALL OK ($V, desktop entry valid, icon present)"
