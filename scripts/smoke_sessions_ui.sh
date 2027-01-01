#!/bin/sh
# smoke_sessions_ui.sh — session management from the window: palette "new session" / "rename session" /
# "delete session" drive POST /api/sessions, PATCH /api/sessions/{id}, DELETE /api/sessions/{id}.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8799}"
BODY='{"sessions":[{"id":"s1","title":"Old name"}],"choices":[{"message":{"content":"ok"}}]}'
LEN=$(printf '%s' "$BODY" | wc -c)
REQ="$(mktemp)"
OUT="$(mktemp)"
SDIR="${HOME:-/tmp}/.local/share/bhermes"
mkdir -p "$SDIR"
rm -f "$SDIR/store.json"
(
  while true; do
    printf 'HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "$LEN" "$BODY"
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
sleep 1.2
xdotool windowactivate --sync "$WIN" 2>/dev/null || true
xdotool windowfocus --sync "$WIN" 2>/dev/null || true
sleep 0.5
# 1) new session
xdotool key --clearmodifiers ctrl+k 2>/dev/null || true
sleep 0.6
xdotool type --delay 40 "new session" 2>/dev/null || true
sleep 0.4
xdotool key Return 2>/dev/null || true
sleep 0.6
import -window "$WIN" docs/session_prompt.png 2>/dev/null || true
xdotool type --delay 40 "My new" 2>/dev/null || true
sleep 0.4
xdotool key Return 2>/dev/null || true
sleep 0.9
# 2) rename session
xdotool key --clearmodifiers ctrl+k 2>/dev/null || true
sleep 0.6
xdotool type --delay 40 "rename session" 2>/dev/null || true
sleep 0.4
xdotool key Return 2>/dev/null || true
sleep 0.6
xdotool type --delay 40 "Renamed" 2>/dev/null || true
sleep 0.4
xdotool key Return 2>/dev/null || true
sleep 0.9
# 3) delete session
xdotool key --clearmodifiers ctrl+k 2>/dev/null || true
sleep 0.6
xdotool type --delay 40 "delete session" 2>/dev/null || true
sleep 0.4
xdotool key Return 2>/dev/null || true
sleep 0.9
import -window "$WIN" docs/session_mgmt.png 2>/dev/null || true
xdotool key Escape 2>/dev/null || true
sleep 0.5
kill "$PID" 2>/dev/null || true
kill "$SRV" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
ok=1
grep -q 'POST /api/sessions ' "$REQ" || { echo "FAIL: no POST /api/sessions"; ok=0; }
grep -q 'PATCH /api/sessions/s1 ' "$REQ" || { echo "FAIL: no PATCH /api/sessions/s1"; ok=0; }
grep -q 'DELETE /api/sessions/s1 ' "$REQ" || { echo "FAIL: no DELETE /api/sessions/s1"; ok=0; }
grep -q '"title":"Renamed"' "$REQ" || { echo "FAIL: rename title not sent"; ok=0; }
grep -q '"title":"My new"' "$REQ" || { echo "FAIL: create title not sent"; ok=0; }
[ -s docs/session_prompt.png ] || { echo "FAIL: no docs/session_prompt.png"; ok=0; }
grep -ao '"title":"[^"]*"' "$REQ" | head -6 || true
rm -f "$REQ" "$OUT"
[ "$ok" = 1 ] && echo "SMOKE_SESSIONS_UI OK (POST create, PATCH rename, DELETE)"
[ "$ok" = 1 ]
