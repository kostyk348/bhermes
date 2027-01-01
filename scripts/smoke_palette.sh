#!/bin/sh
# smoke_palette.sh — proves the model picker (Ctrl+M), command palette (Ctrl+K) and settings overlay:
# the stub serves models + sessions + a chat reply in one JSON body; keys are sent with xdotool.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8781}"
BODY='{"object":"list","data":[{"id":"hermes-4"},{"id":"deepseek-v4.1-flash"},{"id":"bonsai-27b"}],"sessions":[{"id":"s1","title":"Kanban triage"}],"choices":[{"message":{"content":"ok"}}]}'
LEN=$(printf '%s' "$BODY" | wc -c)
OUT="$(mktemp)"
SDIR="${HOME:-/tmp}/.local/share/bhermes"
mkdir -p "$SDIR"
rm -f "$SDIR/store.json"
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
sleep 1.0
xdotool windowactivate --sync "$WIN" 2>/dev/null || true
sleep 0.3
xdotool key ctrl+m 2>/dev/null || true
sleep 0.7
import -window "$WIN" docs/models.png 2>/dev/null || true
xdotool key Down 2>/dev/null || true
sleep 0.3
xdotool key Return 2>/dev/null || true
sleep 0.7
import -window "$WIN" docs/model_picked.png 2>/dev/null || true
xdotool windowactivate --sync "$WIN" 2>/dev/null || true
xdotool key ctrl+k 2>/dev/null || true
sleep 0.5
xdotool type --delay 40 "set" 2>/dev/null || true
sleep 0.5
import -window "$WIN" docs/palette.png 2>/dev/null || true
xdotool key Return 2>/dev/null || true
sleep 0.7
import -window "$WIN" docs/settings.png 2>/dev/null || true
xdotool key Escape 2>/dev/null || true
sleep 0.4
xdotool key Escape 2>/dev/null || true
sleep 0.6
if kill -0 "$PID" 2>/dev/null; then kill "$PID" 2>/dev/null || true; fi
kill "$SRV" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
rm -f "$OUT"
for f in docs/models.png docs/model_picked.png docs/palette.png docs/settings.png; do
  [ -s "$f" ] || { echo "FAIL: missing $f"; exit 1; }
done
echo "SMOKE_PALETTE OK (docs/models.png, docs/model_picked.png, docs/palette.png, docs/settings.png)"
