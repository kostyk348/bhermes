# bhermes — Hermes Agent API client in Blood

A native Blood client for the Hermes Agent **API server** (`gateway/platforms/api_server.py`, OpenAI-compatible):
one static binary, no Electron, no Python. Replaces the need to launch the desktop shell for plain chat
and for health/model checks.

```sh
export HERMES_API_URL=http://127.0.0.1:8642     # default
export HERMES_API_KEY=...                       # API_SERVER_KEY of the gateway's api_server platform

bhermes health                                  # GET  /health
bhermes models                                  # GET  /v1/models
bhermes chat "ping"                             # POST /v1/chat/completions  (stream:false)
bhermes chat "hi" --model hermes-4 --session s1 # optional model / session_id
```

The Hermes side must have the gateway **api_server** platform enabled (`~/.hermes/config.yaml`, gateway
`platforms.api_server`) and an `API_SERVER_KEY`; then the API listens on `http://localhost:8642/v1`.

## Build and test

```sh
export BLOOD_CACHE_DIR=/tmp/blood-cache
blood pkg lock && blood check
blood build -o target/bhermes
blood test            # 5 unit tests: json_escape, chat_body, extract_str (\u00xx), reply_text, find_sub
sh scripts/smoke.sh   # SMOKE OK: nc stub server, checks POST /v1/chat/completions + Bearer + JSON body
```

`scripts/smoke.sh` spins a one-shot `nc -l` HTTP stub, runs `bhermes chat "ping"` against it and asserts
the reply is parsed (`pong from stub`), the request line is `POST /v1/chat/completions`, the
`Authorization: Bearer test-key` header is sent and the body carries `"messages"`.

## Honest boundaries (v0.1.0)

- Non-streaming only (`stream:false`); SSE streaming is not parsed yet.
- No tool-call/approval handling, no runs API (`/v1/runs`), no multi-turn memory (each `chat` is a fresh
  request unless `--session` is used and the server honours `session_id`).
- Reply extraction is a string scanner (`choices[0].message.content`, `/v1/responses` `content`, or
  `error.message`), not a full JSON parser — enough for plain text answers.
- Terminal/CLI only: a graphical window (bloom raster + window host) is the next slice.

Dependencies: Blood's own `http` + `tls` packages (locked in `package.lock`). License: MIT.
