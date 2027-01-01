#!/bin/sh
# smoke_repl.sh — multi-turn REPL check: a keep-listening nc stub answers both turns,
# and the second request must carry the assistant's first reply in its history.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8766}"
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
printf 'first\nsecond\nexit\n' | HERMES_API_URL="http://127.0.0.1:$PORT" HERMES_API_KEY=k timeout 20 "$B" repl > "$OUT" 2>&1 || true
sleep 0.2
kill "$SRV" 2>/dev/null || true
wait "$SRV" 2>/dev/null || true
grep -c 'hermes> pong from stub' "$OUT" | grep -q '^2$' || { echo "FAIL: expected 2 replies"; cat "$OUT"; rm -f "$REQ" "$OUT"; exit 1; }
BODIES=$(tr -d '\r' < "$REQ" | grep -o '"messages":\[[^]]*\]' || true)
printf '%s' "$BODIES" | tail -1 | grep -q '"role":"assistant","content":"pong from stub"' || { echo "FAIL: second request has no assistant history"; printf '%s\n' "$BODIES" | tail -1; rm -f "$REQ" "$OUT"; exit 1; }
ROLES=$(printf '%s' "$BODIES" | tail -1 | grep -o '"role"' | wc -l)
rm -f "$REQ" "$OUT"
echo "SMOKE_REPL OK (2 turns; second request carries ${ROLES} messages incl. assistant)"
