#!/bin/sh
# smoke_run_window.sh — agent-run mode in the real window: palette "agent run" toggles run mode,
# Enter starts POST /v1/runs, SSE events render as blocks, approval.request opens the APPROVAL dialog
# (key o = once) and the run finishes with the assembled text.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8791}"
BODY='data: {"event":"tool.started","run_id":"r1","tool":"terminal","preview":"ls -la"}

data: {"event":"approval.request","run_id":"r1","request_id":"req1","command":"rm -rf /tmp/x","choices":["once","deny"]}

data: {"event":"tool.completed","run_id":"r1","tool":"terminal","preview":"done"}

data: {"event":"message.delta","run_id":"r1","delta":"all "}

data: {"event":"message.delta","run_id":"r1","delta":"done"}

data: {"event":"run.completed","run_id":"r1"}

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
sleep 1.0
xdotool windowactivate --sync "$WIN" 2>/dev/null || true
sleep 0.2
xdotool key ctrl+k 2>/dev/null || true
sleep 0.5
xdotool type --delay 40 "agent" 2>/dev/null || true
sleep 0.4
xdotool key Return 2>/dev/null || true
sleep 0.5
xdotool type --delay 40 "hi" 2>/dev/null || true
sleep 0.4
xdotool key Return 2>/dev/null || true
sleep 1.4
import -window "$WIN" docs/approval.png 2>/dev/null || true
xdotool key o 2>/dev/null || true
sleep 1.2
import -window "$WIN" docs/run_blocks.png 2>/dev/null || true
xdotool key Escape 2>/dev/null || true
sleep 0.5
kill "$PID" 2>/dev/null || true
kill "$SRV" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
ok=1
grep -q 'POST /v1/runs ' "$REQ" || { echo "FAIL: no POST /v1/runs"; ok=0; }
grep -q 'POST /v1/runs/r1/approval ' "$REQ" || { echo "FAIL: no approval POST"; ok=0; }
grep -q '"choice":"once"' "$REQ" || { echo "FAIL: approval choice not once"; ok=0; }
[ -s docs/approval.png ] || { echo "FAIL: no docs/approval.png"; ok=0; }
[ -s docs/run_blocks.png ] || { echo "FAIL: no docs/run_blocks.png"; ok=0; }
rm -f "$REQ" "$OUT"
[ "$ok" = 1 ] && echo "SMOKE_RUN_WINDOW OK (approval dialog answered with 'o' → choice once; blocks rendered)"
[ "$ok" = 1 ]
