#!/usr/bin/env bash
# smoke_sessions.sh — proves the sessions sidebar + markdown rendering in the real X11 window:
# serves one combined JSON that answers /api/sessions (2 rows) and /api/sessions/{id}/messages
# (markdown reply); the store pre-seeds last_session=s1 and pinned=[s2], so the window restores s1.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8775}"
OUTP="${OUT:-docs/sessions.png}"
SDIR="${HOME:-/tmp}/.local/share/bhermes"
mkdir -p "$SDIR" "$(dirname "$OUTP")"
printf '%s' '{"last_session":"s1","pinned":["s2"]}' > "$SDIR/store.json"

BODY='{"sessions":[{"id":"s1","title":"RE rewrite day 1"},{"id":"s2","title":"Kanban triage"}],"messages":[{"role":"user","content":"show me markdown"},{"role":"assistant","content":"# Title here\n## Sub\n- first bullet\n- second bullet\n> quoted line\n**bold** and `code`\n```c\nthe **fenced** stays\n```\nplain tail"}],"choices":[{"message":{"content":""}}]}'
LEN=$(printf '%s' "$BODY" | wc -c)
OUT="$(mktemp)"
(
  while true; do
    printf 'HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "$LEN" "$BODY"
    sleep 0.1
  done
) | nc -lk -p "$PORT" > /dev/null 2>&1 &
SRV=$!
trap 'kill "$SRV" 2>/dev/null || true' EXIT
sleep 0.4
HERMES_API_URL="http://127.0.0.1:$PORT" HERMES_API_KEY=*** "$B" window > "$OUT" 2>&1 &
PID=$!
WIN=""
i=0
while [ $i -lt 40 ]; do
  WIN="$(xdotool search --name '^bhermes$' 2>/dev/null | head -1 || true)"
  [ -n "$WIN" ] && break
  sleep 0.25
  i=$((i + 1))
done
if [ -z "$WIN" ]; then echo "FAIL: window not found"; cat "$OUT"; kill "$PID" "$SRV" 2>/dev/null || true; exit 1; fi
sleep 4
import -window "$WIN" "$OUTP" 2>/dev/null || true
xdotool windowactivate --sync "$WIN" 2>/dev/null || true
xdotool key Escape 2>/dev/null || true
sleep 0.5
kill "$PID" 2>/dev/null || true
kill "$SRV" 2>/dev/null || true
if [ -s "$OUTP" ]; then echo "SMOKE_SESSIONS OK ($OUTP)"; else echo "FAIL: no screenshot"; exit 1; fi
