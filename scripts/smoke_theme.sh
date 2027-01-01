#!/bin/sh
# smoke_theme.sh — themes: start in "amber" from the store, palette `theme` cycles to "paper" (saved).
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8811}"
BODY='{"sessions":[{"id":"s1","title":"Theme test"}],"messages":[{"role":"user","content":"hello"},{"role":"assistant","content":"# Heading\n- one\n- two\nplain tail"}],"choices":[{"message":{"content":"ok"}}]}'
LEN=$(printf '%s' "$BODY" | wc -c)
OUT="$(mktemp)"
SDIR="${HOME:-/tmp}/.local/share/bhermes"
mkdir -p "$SDIR"
printf '%s' '{"last_session":"s1","pinned":[],"theme":"amber"}' > "$SDIR/store.json"
(
  while true; do
    printf 'HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "$LEN" "$BODY"
    sleep 0.1
  done
) | nc -lk -p "$PORT" > /dev/null 2>&1 &
SRV=$!
trap 'kill "$SRV" 2>/dev/null || true' EXIT
sleep 0.4
HERMES_API_URL="http://127.0.0.1:$PORT" HERMES_API_KEY=k "$B" window > "$OUT" 2>&1 &
PID=$!
WIN=""
i=0
while [ $i -lt 40 ]; do
  WIN="$(xdotool search --name '^bhermes$' 2>/dev/null | head -1 || true)"
  [ -n "$WIN" ] && break
  sleep 0.25
  i=$((i + 1))
done
[ -n "$WIN" ] || { echo "FAIL: window not found"; cat "$OUT"; kill "$PID" "$SRV" 2>/dev/null || true; exit 1; }
sleep 1.2
import -window "$WIN" docs/theme_amber.png 2>/dev/null || true
xdotool windowactivate --sync "$WIN" 2>/dev/null || true
xdotool windowfocus --sync "$WIN" 2>/dev/null || true
sleep 0.4
xdotool key --clearmodifiers ctrl+k 2>/dev/null || true
sleep 0.6
xdotool type --delay 40 "theme" 2>/dev/null || true
sleep 0.4
xdotool key Return 2>/dev/null || true
sleep 0.8
import -window "$WIN" docs/theme_paper.png 2>/dev/null || true
xdotool key Escape 2>/dev/null || true
sleep 0.4
kill "$PID" 2>/dev/null || true
kill "$SRV" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
rm -f "$OUT"
grep -q '"theme":"paper"' "$SDIR/store.json" || { echo "FAIL: store theme not saved as paper: $(cat "$SDIR/store.json")"; exit 1; }
[ -s docs/theme_amber.png ] || { echo "FAIL: no docs/theme_amber.png"; exit 1; }
[ -s docs/theme_paper.png ] || { echo "FAIL: no docs/theme_paper.png"; exit 1; }
echo "SMOKE_THEME OK (amber from store → palette theme → paper saved)"
