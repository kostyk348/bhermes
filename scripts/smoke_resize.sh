#!/bin/sh
# smoke_resize.sh — the window follows XConfigureNotify: resized to 1280x820, layout adapts (input at the bottom).
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8803}"
OUTP="${OUT:-docs/resized.png}"
BODY='{"sessions":[{"id":"s1","title":"Resize test"}],"messages":[{"role":"user","content":"hello"},{"role":"assistant","content":"# Heading\n- one\n- two\nplain tail"}],"choices":[{"message":{"content":"ok"}}]}'
LEN=$(printf '%s' "$BODY" | wc -c)
OUT="$(mktemp)"
SDIR="${HOME:-/tmp}/.local/share/bhermes"
mkdir -p "$SDIR"
printf '%s' '{"last_session":"s1","pinned":[]}' > "$SDIR/store.json"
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
xdotool windowsize "$WIN" 1280 820 2>/dev/null || true
sleep 1.2
import -window "$WIN" "$OUTP" 2>/dev/null || true
xdotool key Escape 2>/dev/null || true
sleep 0.5
kill "$PID" 2>/dev/null || true
kill "$SRV" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
rm -f "$OUT"
DIM="$(identify -format '%wx%h' "$OUTP" 2>/dev/null || echo none)"
[ "$DIM" = "1280x820" ] || { echo "FAIL: screenshot is $DIM, expected 1280x820"; exit 1; }
echo "SMOKE_RESIZE OK ($OUTP $DIM)"
