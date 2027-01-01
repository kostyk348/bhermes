#!/bin/sh
# smoke_window.sh — the real X11 chat window of bhermes:
# opens the window, types "hi" + Enter against a stub API, expects a reply, closes with Escape.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8767}"
BODY='{"choices":[{"message":{"content":"pong from stub"}}]}'
LEN=$(printf '%s' "$BODY" | wc -c)
REQ="$(mktemp)"
OUT="$(mktemp)"
(
  while true; do
    printf 'HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "$LEN" "$BODY"
    sleep 0.1
  done
) | nc -lk -p "$PORT" > "$REQ" 2>/dev/null &
SRV=$!
sleep 0.4
HERMES_API_URL="http://127.0.0.1:$PORT" HERMES_API_KEY=k "$B" window > "$OUT" 2>&1 &
PID=$!
sleep 1
WIN=""
i=0
while [ $i -lt 30 ]; do
  WIN="$(xdotool search --name '^bhermes$' 2>/dev/null | head -1 || true)"
  [ -n "$WIN" ] && break
  sleep 0.3
  i=$((i + 1))
done
[ -n "$WIN" ] || { echo "FAIL: window not found"; cat "$OUT"; kill "$PID" "$SRV" 2>/dev/null || true; exit 1; }
sleep 0.6
if command -v magick >/dev/null 2>&1; then
  magick import -window "$WIN" /tmp/bhermes-window.png 2>/dev/null || true
fi
xdotool windowactivate --sync "$WIN" 2>/dev/null || true
sleep 0.2
xdotool type --window "$WIN" --delay 40 "hi" 2>/dev/null || xdotool type --delay 40 "hi" 2>/dev/null || true
sleep 0.4
xdotool key --window "$WIN" Return 2>/dev/null || xdotool key Return 2>/dev/null || true
sleep 1.5
if command -v magick >/dev/null 2>&1; then
  magick import -window "$WIN" /tmp/bhermes-window-reply.png 2>/dev/null || true
fi
grep -q '"content":"hi"' "$REQ" || { echo "FAIL: no chat request with 'hi'"; head -c 400 "$REQ"; kill "$PID" "$SRV" 2>/dev/null || true; exit 1; }
xdotool key --window "$WIN" Escape 2>/dev/null || xdotool key Escape 2>/dev/null || true
sleep 0.6
if kill -0 "$PID" 2>/dev/null; then kill "$PID" 2>/dev/null || true; echo "FAIL: window did not close on Escape"; kill "$SRV" 2>/dev/null || true; exit 1; fi
kill "$SRV" 2>/dev/null || true
wait "$SRV" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
rm -f "$REQ" "$OUT"
echo "SMOKE_WINDOW OK (X11 window opened by bhermes, typed 'hi' sent to API, Escape closed it)"
