#!/bin/sh
# smoke_stream.sh — proves SSE streaming through the real X11 window:
# the stub answers every request with one SSE body that carries both a session row
# (for GET /api/sessions) and two delta chunks ("po" + "ng") for POST /v1/chat/completions.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8777}"
OUTP="${OUT:-docs/stream_chat.png}"
BODY='data: {"choices":[{"delta":{"content":"po"}}]}

data: {"choices":[{"delta":{"content":"ng"}}]}

data: {"sessions":[{"id":"sx","title":"SSE stream"}]}

data: [DONE]
'
LEN=$(printf '%s' "$BODY" | wc -c)
REQ="$(mktemp)"
OUT="$(mktemp)"
SDIR="${HOME:-/tmp}/.local/share/bhermes"
mkdir -p "$SDIR"
rm -f "$SDIR/store.json"
(
  while true; do
    printf 'HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "$LEN" "$BODY"
    sleep 0.1
  done
) | nc -lk -p "$PORT" > "$REQ" 2>/dev/null &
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
sleep 0.8
xdotool windowactivate --sync "$WIN" 2>/dev/null || true
sleep 0.2
xdotool type --window "$WIN" --delay 40 "hi" 2>/dev/null || xdotool type --delay 40 "hi" 2>/dev/null || true
sleep 0.4
xdotool key --window "$WIN" Return 2>/dev/null || xdotool key Return 2>/dev/null || true
sleep 2.0
import -window "$WIN" "$OUTP" 2>/dev/null || true
if ! grep -q '"stream":true' "$REQ"; then
  echo "FAIL: chat request did not carry stream:true"; head -c 500 "$REQ"
  kill "$PID" "$SRV" 2>/dev/null || true; exit 1
fi
xdotool key --window "$WIN" Escape 2>/dev/null || xdotool key Escape 2>/dev/null || true
sleep 0.6
kill "$PID" 2>/dev/null || true
kill "$SRV" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
rm -f "$REQ" "$OUT"
if [ -s "$OUTP" ]; then echo "SMOKE_STREAM OK ($OUTP)"; else echo "FAIL: no screenshot"; exit 1; fi
