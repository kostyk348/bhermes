#!/bin/sh
# smoke_run.sh — headless /v1/runs flow: start run, read SSE events (tool blocks, approval), answer approval, print text.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8786}"
BODY='data: {"event":"tool.started","run_id":"r1","tool":"terminal","preview":"ls -la"}

data: {"event":"tool.completed","run_id":"r1","tool":"terminal","preview":"3 files"}

data: {"event":"approval.request","run_id":"r1","request_id":"req1","command":"rm -rf /tmp/x","choices":["once","deny"]}

data: {"event":"message.delta","run_id":"r1","delta":"hi "}

data: {"event":"message.delta","run_id":"r1","delta":"there"}

data: {"event":"run.completed","run_id":"r1"}

'
LEN=$(printf '%s' "$BODY" | wc -c)
REQ="$(mktemp)"
OUT="$(mktemp)"
(
  while true; do
    printf 'HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "$LEN" "$BODY"
    sleep 0.1
  done
) | nc -lk -p "$PORT" > "$REQ" 2>/dev/null &
SRV=$!
trap 'kill "$SRV" 2>/dev/null || true' EXIT
sleep 0.4
HERMES_API_URL="http://127.0.0.1:$PORT" HERMES_API_KEY=k "$B" run "do the thing" --approve once > "$OUT" 2>&1 || true
sleep 0.2
kill "$SRV" 2>/dev/null || true
cat "$OUT"
ok=1
grep -q 'run r1' "$OUT" || { echo "FAIL: no run id line"; ok=0; }
grep -q '● terminal ls -la' "$OUT" || { echo "FAIL: no tool.started line"; ok=0; }
grep -q '✓ terminal 3 files' "$OUT" || { echo "FAIL: no tool.completed line"; ok=0; }
grep -q '⚠ approval req1: rm -rf /tmp/x' "$OUT" || { echo "FAIL: no approval line"; ok=0; }
grep -q -- '-> once (true)' "$OUT" || { echo "FAIL: no approval answer line"; ok=0; }
grep -q 'hi there' "$OUT" || { echo "FAIL: no assembled text"; ok=0; }
grep -q 'POST /v1/runs ' "$REQ" || { echo "FAIL: no POST /v1/runs on the wire"; ok=0; }
grep -q 'POST /v1/runs/r1/approval ' "$REQ" || { echo "FAIL: no approval POST on the wire"; ok=0; }
grep -q '"choice":"once"' "$REQ" || { echo "FAIL: approval body has no choice"; ok=0; }
rm -f "$REQ" "$OUT"
[ "$ok" = 1 ] && echo "SMOKE_RUN OK (events: tool.started, tool.completed, approval.request→once, 2 deltas, run.completed)"
[ "$ok" = 1 ]
