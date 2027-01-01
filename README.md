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

## v0.2.0 — multi-turn REPL and connection retry

`bhermes repl` keeps the conversation client-side and sends the whole history on every turn:

```
$ bhermes repl
bhermes repl — type a message, 'exit' or EOF to quit
you> hello
hermes> hi! how can I help?
you> what is 2+2
hermes> 4
you> exit
```

- new `chat_body_multi(model, roles, contents, session)` builds `{"model":…,"stream":false,"messages":[{role,content},…]}`;
- `read_line()` reads stdin byte-by-byte via `std.os.Libc.read` (no TTY mode needed — works piped);
- `do_post_json` retries a refused connection 4 times with an 80 ms busy-wait (`std.time.wall_ns`), so a
  freshly restarted gateway does not produce a spurious "cannot reach" error;
- `scripts/smoke_repl.sh` runs a keep-listening `nc -lk` stub, pipes `first`, `second`, `exit` into
  `bhermes repl`, asserts **2 replies** and that the **second request carries 3 messages including
  `"role":"assistant"`** → `SMOKE_REPL OK`.

`blood test` — 7 tests (adds `chat_body_multi` order/escaping and `trim_ws`).

## v0.3.0 — a real X11 desktop window on Blood (no Electron)

`bhermes window [--model M]` opens a native 900×560 X11 window and draws the chat with **bloom**
(our software rasterizer: TrueType text, rounded rects, scissor-clipped caret), blitted via `XPutImage`:

```
bhermes window                              # DISPLAY=:0, HERMES_API_URL / HERMES_API_KEY as before
```

- `window.blood`: `extern service X11` (`XOpenDisplay`, `XCreateSimpleWindow`, `XMapWindow`,
  `XSelectInput`, `XPending`, `XNextEvent`, `XLookupKeysym`, `XCreateGC`, `XDefaultVisual/Depth`,
  `XCreateImage`, `XPutImage`, `XFree`, `XDestroyWindow`, `XCloseDisplay`), `Ffi { common: Link { libs: ["X11"] } }`;
- frame pipeline: `bloom.Scene` (header, wrapped message lines coloured per role, input box with orange
  caret, status line) → `bloom.render` → RGBA→BGRX → `XImage` → `XPutImage` → `XFree`;
- keys through `XLookupKeysym`: printable ASCII goes into the input line, BackSpace deletes, **Enter**
  sends the whole history (`chat_body_multi`) to `/v1/chat/completions` and appends the reply,
  **Esc** (or a window-manager close) exits;
- dependency: `Dep { name: "bloom", source: .Git { url: "…/bloom.git", tag: "v0.11.0" }, allow_ffi: true }`
  (the bloom package split into `bloom` lib + `bloom.apps` made this possible).

`scripts/smoke_window.sh` — end-to-end proof: starts an `nc -lk` API stub, launches `bhermes window`,
finds the window with `xdotool search --name '^bhermes$'`, **types `hi` + Return**, asserts the stub
received `"content":"hi"`, takes a screenshot (`magick import -window`), then **Escape** must close the
process → `SMOKE_WINDOW OK`. Screenshot: `docs/window.png` (header, `you: hi`, `hermes: pong from stub`,
orange input box with caret).

## Desktop shell v0.4.0 — sessions, markdown, live SSE

- `window.blood` now has a **sessions sidebar** (`GET /api/sessions` → `parse_sessions`), click or
  Tab+↑/↓+Enter opens a session (`GET /api/sessions/{id}/messages` → `parse_messages` into roles/texts),
  wheel / PageUp-PageDown scroll the transcript, ↑/↓ recall input history, **Ctrl+N** starts a new chat,
  pinned sessions show `★`, the last opened session is restored on start (`sessions.blood` store at
  `~/.local/share/bhermes/store.json`).
- **markdown-lite** (`md.blood`): assistant text goes through `md_lines` + `md_wrap` — `#`/`##`/`###`
  amber headings, `-`/`*` bullets `• `, `>` quotes `▏`, fenced code green and verbatim, `**…**` and
  backticks stripped on inline text.
- **live SSE streaming** (`stream.blood`): `stream_open` → `http.Client.open` (POST with `"stream":true`,
  `ClientTimeout.streaming()`), `stream_poll` feeds `Client.read_body` chunks into `sse_feed`
  (`sse.blood`), tokens are drawn as they arrive into a `live` buffer; when the server answers a plain
  JSON body (no SSE events) the text falls back to `reply_text(raw)`.
- tests: `sse_tests.blood` (11), `md_tests.blood` (9), `sessions_tests.blood` (8), `stream_tests.blood`
  (7) → **46/46** with `blood test`;
- smokes: `scripts/smoke_sessions.sh` → `docs/sessions.png` (sidebar 2 rows + ★, `2 messages`, headings,
  bullets, quote, code block), `scripts/smoke_stream.sh` → `docs/stream_chat.png` (SSE stub: two deltas
  `po` + `ng` render `hermes: pong`, request carries `"stream":true`, status `ok · 4 chars`),
  `scripts/smoke_window.sh` (JSON fallback path).

## Desktop shell v0.4.2 — model picker, command palette, settings

- `models.blood`: `parse_models` (`/v1/models` → ids from `data[].id`, `models[].id|name`, or a
  `models:["a","b"]` string array, deduped) and `pick_model(stored, served, fallback)`;
- **Ctrl+M** opens the model picker overlay (↑↓ select, Enter switches, ● marks the current model);
  the choice is saved in the store (`"model"` field of `sessions.blood` `Store`, survives restarts) and
  is used as `model` in every chat request;
- **Ctrl+K** opens the command palette (`new chat`, `models`, `reload sessions`, `settings`, `quit`),
  typed text filters the list, Enter runs it; **settings** shows api base, current model, served models
  count, store path, sessions/pinned;
- tests: `models_tests.blood` (6) → **52/52** with `blood test`; smoke: `scripts/smoke_palette.sh` →
  `docs/models.png`, `docs/model_picked.png` (`model · deepseek-v4.1-flash`),
  `docs/palette.png` (`COMMANDS > set` → `settings`), `docs/settings.png` (api/model/store/sessions).

## Desktop shell v0.4.4 — run mode in the window (tool blocks + approval dialog)

- palette command **`agent run`** toggles run mode; Enter then sends the prompt as `POST /v1/runs` and
  reads `GET /v1/runs/{id}/events`: `message.delta` streams into the live buffer, `tool.started`,
  `tool.completed`, `subagent.*`, `run.completed` become coloured blocks (`●` amber, `✓` green, `⚠` coral);
- `approval.request` opens the **APPROVAL dialog** (`o`=once, `s`=session, `a`=always, `d`=deny, Esc=deny):
  the command is shown wrapped, the answer is POSTed to `/v1/runs/{id}/approval` and logged as `→ once (true)`;
- blocks are drawn before the assistant answer; smoke `scripts/smoke_run_window.sh` → `docs/approval.png`
  (dialog visible) and `docs/run_blocks.png` (● → ⚠ → → once (true) → ✓ → · run.completed → `hermes: all done`,
  status `run done · 8 chars`).

## Desktop shell v0.4.3 — runs protocol (tool blocks + approvals), headless

- `runs.blood`: `run_start` (POST `/v1/runs`), `run_event_name/lines/text/terminal` for SSE payloads
  (`message.delta`, `tool.started`, `tool.completed`, `approval.request`, `subagent.*`, `run.completed`),
  `run_approve` (POST `/v1/runs/{id}/approval` with `choice` + `request_id`), `run_stop`;
- `stream.blood`: `stream_open_get` (GET SSE with bearer) and raw event capture `stream_take_events`;
- CLI: `bhermes run <input> [--approve once|deny]` prints `● tool …` / `✓ tool …` / `⚠ approval …`, answers the approval, prints the assembled text;
- tests: `runs_tests.blood` (5) → **57/57**; smoke `scripts/smoke_run.sh` → `SMOKE_RUN OK` (tool.started, tool.completed, approval.request→once, 2 deltas, run.completed; wire shows POST `/v1/runs` and `/v1/runs/r1/approval` with `"choice":"once"`).
- window UI for run blocks/approval dialog is the next slice.

## Desktop shell v0.4.5 — cron jobs view (M7-A)

- `jobs.blood`: `parse_jobs` (GET `/api/jobs`, level-1 array objects), `job_line` = `name · schedule_display · next … [paused]`, `job_lines`;
- window: palette command `jobs` → overlay `JOBS ↑↓ · Esc`; `bhermes window --jobs` opens with the overlay;
- tests `jobs_tests.blood` (5) → **62/62**; smoke `scripts/smoke_jobs.sh` → `docs/jobs.png`.

## Install / packaging (v0.5.0)

- `sh scripts/install.sh` installs the binary to `~/.local/bin/bhermes`, the icon (bsvg `bmail` glyph, `docs/icon.svg` + `icon.png` 256px) to `~/.local/share/icons/hicolor/scalable/apps/bhermes.svg`, and `packaging/bhermes.desktop` to `~/.local/share/applications/bhermes.desktop` (`Exec=<bin>/bhermes window`, validated by `desktop-file-validate`);
- the window appends `start api=… model=…` / `quit` lines to `~/.local/share/bhermes/window.log`;
- `bhermes --version` -> `bhermes 0.5.0`; smoke: `scripts/smoke_install.sh` -> `SMOKE_INSTALL OK`.

## Desktop shell v0.5.1 — session management UI + input fixes

- palette: **new session** (prompt → POST `/api/sessions`), **rename session** (prompt → PATCH), **delete session** (DELETE), list reloads after each; prompt overlay (Enter submit, Esc cancel, Backspace);
- fixed X11 event layout: `state` is at offset 80 (was reading offset 72 = x_root, so Ctrl shortcuts opened randomly) and mouse `button` at 84;
- Shift is honoured: `XLookupKeysym(ev, 1)` when ShiftMask is set, so uppercase letters can be typed in the input and prompts;
- smoke `scripts/smoke_sessions_ui.sh` → `SMOKE_SESSIONS_UI OK` (POST `/api/sessions` with `"title":"My new"`, PATCH `s1` with `"title":"Renamed"`, DELETE `s1`), screenshots `docs/session_prompt.png`, `docs/session_mgmt.png`;
- regression: 62/62 tests + smoke_window, smoke_sessions, smoke_stream, smoke_palette, smoke_run, smoke_run_window all OK.

## Desktop shell v0.5.2 — resizable window

- `XSelectInput` now includes `StructureNotifyMask` (131072): `ConfigureNotify` (type 22, width at offset 56, height at 60) sets `Chat.w/h`, the frame is rebuilt at `bloom.scene(st.w, st.h)` and blitted with the new image size; `Expose` (type 12) forces a redraw after the server clears the resized window;
- layout is fluid: sidebar is fixed 230 px, the message area fills `w`, the status line sits `by-28` and the input box `by = h-64`; visible rows are computed from the height;
- smoke `scripts/smoke_resize.sh` → `SMOKE_RESIZE OK` (`docs/resized.png` 1280x820, interface fills the window, input at the bottom).

## Desktop shell v0.5.3 — themes (rig / amber / paper)

- `theme.blood`: `Theme` struct (21 colours) × 3 (`theme_rig`, `theme_amber`, `theme_paper`), `theme_by_name`, `next_theme_name`;
- window: every colour literal in `chat_frame`, `draw_overlay`, `draw_settings`, `draw_approval`, `push_md`, `push_blocks`, `md_color` now comes from the theme; palette `theme` cycles rig → amber → paper and saves `theme` in the store (`sessions.blood` `Store.theme`, restored on start);
- tests: `theme_tests.blood` (3) → **65/65**; smoke `scripts/smoke_theme.sh` → `docs/theme_amber.png` (sepia dark with `you: hello` / `Heading` / `• one` / `plain tail`), `docs/theme_paper.png` (paper light, status `theme · paper`), store saved with `"theme":"paper"`.

**Boundaries (v0.3.0):** single blocking request (the window freezes while the API answers — no worker
thread yet), no scroll wheel, no text selection/clipboard, no IME, no resize handling, fixed 900×560,
one font (DejaVuSans), no tool-approval UI (`/v1/runs` not used yet).
