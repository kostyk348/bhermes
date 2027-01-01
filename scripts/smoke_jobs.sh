#!/bin/sh
# smoke_jobs.sh — the cron jobs overlay: Ctrl+K → "jobs" → overlay JOBS with name · schedule · next.
set -eu
B="${BIN:-./target/bhermes}"
PORT="${PORT:-8795}"
BODY='{"jobs":[{"id":"j1","name":"daily-digest","schedule_display":"every day at 9am","next_run_at":"2026-12-14T09:00:00+03:00","state":"paused"},{"id":"j2","name":"inbox-triage","schedule_display":"every 1h","next_run_at":"2026-12-13T15:00:00+03:00","state":"active"}]}'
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
HERMES_API_URL="http://127.0.0.1:$PORT" HERMES_API_KEY=k "$B" window --jobs > "$OUT" 2>&1 &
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
sleep 1.2
import -window "$WIN" docs/jobs.png 2>/dev/null || true
kill "$PID" 2>/dev/null || true
kill "$SRV" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
rm -f "$OUT"
if [ -s docs/jobs.png ]; then echo "SMOKE_JOBS OK (docs/jobs.png)"; else echo "FAIL: no docs/jobs.png"; exit 1; fi
