#!/bin/sh
# smoke.sh — end-to-end check of bhermes against a stub Hermes API server (nc one-shot HTTP).
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8765}"
BODY='{"id":"stub","object":"chat.completion","choices":[{"index":0,"message":{"role":"assistant","content":"pong from stub"}}]}'
LEN=$(printf '%s' "$BODY" | wc -c)
REQ="$(mktemp)"
( printf 'HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "$LEN" "$BODY"; sleep 1 ) | nc -l -p "$PORT" > "$REQ" 2>/dev/null &
NC_PID=$!
sleep 0.4
OUT="$(HERMES_API_URL="http://127.0.0.1:$PORT" HERMES_API_KEY="test-key" "$B" chat "ping" 2>&1)" || { echo "FAIL chat: $OUT"; kill "$NC_PID" 2>/dev/null || true; exit 1; }
wait "$NC_PID" 2>/dev/null || true
printf '%s' "$OUT" | grep -q 'pong from stub' || { echo "FAIL: reply was: $OUT"; exit 1; }
grep -q 'POST /v1/chat/completions' "$REQ" || { echo "FAIL: wrong request line"; head -3 "$REQ"; exit 1; }
grep -qi 'authorization: Bearer test-key' "$REQ" || { echo "FAIL: no bearer header"; head -8 "$REQ"; exit 1; }
grep -q '"messages"' "$REQ" || { echo "FAIL: no messages in body"; head -12 "$REQ"; exit 1; }
rm -f "$REQ"
echo "SMOKE OK (bhermes: chat POST, bearer auth, JSON body, reply parsed)"
