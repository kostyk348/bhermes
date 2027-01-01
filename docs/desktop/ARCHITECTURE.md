# Hermes Desktop → Blood: architecture and migration map

Source of truth for the map: CapsuleCraft 2.17.1 ingest of `~/.hermes/hermes-agent/apps/desktop`
(`--ingest-project`), `.capsule/` in that folder — **3843 modules, 28 subsystems, 13 docs, 91 TODO
comments**, `--verify-project`: `3886 capsules valid, 7769 wiki-links resolved, PASSED`.

## 1. What is being replaced (measured)

| subsystem | TS/TSX files | LOC | what it is |
|---|---|---|---|
| `electron/` | 638 | 140 782 | main process: backend child spawn / discovery / health, API transport, updater, tray & minimize, app menu, IPC bridges |
| `src/app/` | 1104 | 269 520 | views: chat, session, settings, right-sidebar, command-palette, gateway, messaging, profiles, capabilities, starmap, artifacts, agents, overlays, hud, webhooks, quick-entry, context-menu, wake-indicator, pet-overlay |
| `src/components/` | 576 | 96 330 | UI kit: chat, assistant-ui, onboarding, free-tier, remote-setup, particles, shared-metrics, pet, tips, ui, pane-shell |
| `src/store/` | 372 | 88 760 | state stores |
| `src/lib/` | 386 | 61 368 | helpers |
| `src/plugins/` | 192 | 61 488 | plugin host & plugins |
| `src/i18n/` | 180 | 56 942 | 2 locales × many strings |
| `src/api/` | 18 | 3 951 | HTTP/WS client |
| `src/sdk/` | 17 | 5 300 | plugin SDK |
| `src/themes/` | 29 | 4 847 | themes/tokens |
| `src/hooks/`, `src/types/` | 13 | 2 717 | hooks + types |
| **total** | **~3 500** | **~660 000** | plus `e2e/` (playwright) and `scripts/` |

Everything below is the **Blood** target: one static binary, X11 window, software rasterizer, no
Electron/Chromium/Node, no Python.

## 2. Target architecture (layers, bottom-up)

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ apps layer (bhermes): window.blood — app shell, layout, event loop, input    │
│   sidebar | chat view | composer | status bar | command palette | settings   │
├──────────────────────────────────────────────────────────────────────────────┤
│ app modules (bhermes): sessions.blood · sse.blood · md.blood · theme.blood   │
│   keys.blood · models.blood · store.blood (JSON on disk)                      │
├──────────────────────────────────────────────────────────────────────────────┤
│ transport (bhermes main.blood): do_get / do_post_json / do_post_sse          │
│   http.Client (Blood pkg) → Hermes API server (gateway ai_server :8642/v1)   │
│   health · models · /api/sessions · /api/sessions/{id}/messages ·            │
│   /v1/chat/completions · /api/sessions/{id}/chat/stream (SSE)                │
├──────────────────────────────────────────────────────────────────────────────┤
│ UI toolkit (bloom, git dep v0.11.0): Scene/Shape SDF-AA rasterizer, TrueType │
│   text (bloom.font), widgets (button/toggle/slider/checkbox/list_row/        │
│   text_input/panel/scrollbar), scissor clip, render → RGBA                   │
├──────────────────────────────────────────────────────────────────────────────┤
│ platform (bx11): extern service X11 — XOpenDisplay, XCreateSimpleWindow,     │
│   XSelectInput, XMapWindow, XPending/XNextEvent, XLookupKeysym, XCreateImage,│
│   XPutImage, XFree; Link { libs: ["X11"] }                                    │
└──────────────────────────────────────────────────────────────────────────────┘
```

Electron → Blood mapping:

| Electron/React piece | Blood replacement |
|---|---|
| Electron main + BrowserWindow | `bx11` X11 window (`bhermes/window.blood`) |
| Chromium renderer + React DOM + CSS | `bloom` rasterizer + `bloom` widgets (`bloom` lib) |
| `src/api` HTTP client + IPC bridge | `bhermes` `do_get`/`do_post_json`/`do_post_sse` to the gateway API |
| Electron backend child spawn | not needed: speak to the Hermes gateway `api_server` HTTP API |
| `localStorage` / stores | `store.blood`: JSON files under `~/.local/share/bhermes/` |
| electron-updater | out of scope (rebuild/push binary) |
| tray/minimize, native menus | X11 window title/state; later a status icon |
| i18n layer | one language at first (EN/RU strings inline) |
| plugin host (`src/plugins`) | phase M5: Blood-side hooks, or shell out to `agent-sidecar` |
| Playwright e2e | `xdotool`-driven smokes + `magick import -window` screenshots + `blood test` |

## 3. Milestones

| id | scope | status |
|---|---|---|
| **M0** | X11 window + blit + keys, bloom frames | ✅ `bx11` v0.1.0, `bloom` v0.11.0, `bhermes` window v0.3.0 |
| **M1** | sessions sidebar (GET /api/sessions), open session (GET …/messages), scroll, input history, Ctrl+N, clicks, pinned ★, restore last session | ✅ `bhermes` v0.4.0, `scripts/smoke_sessions.sh` + `docs/sessions.png` |
| **M2** | SSE streaming end-to-end: `sse.blood` (11 tests) + `stream.blood` (`stream_open` via `http.Client.open`, `stream_poll` via `Client.read_body`, live token rendering, JSON fallback) | ✅ `smoke_stream.sh` + `docs/stream_chat.png` |
| **M3** | markdown-lite (`md.blood`: `md_lines`, `md_wrap`, 9 tests) — wired into `chat_frame` (headings amber, bullets, quote, code green) | ✅ |
| **M4** | session store (`sessions.blood`) + UI: last session restored on start, ★ pinned, palette new/rename/delete session with prompt overlay | ✅ `smoke_sessions_ui.sh` |
| **M5** | models picker (Ctrl+M, `/v1/models` → `parse_models`, chosen model kept in the store), command palette (Ctrl+K, 5 commands, filter), settings overlay | ✅ `smoke_palette.sh` + `docs/{models,model_picked,palette,settings}.png` |
| **M6** | `/v1/runs` end-to-end: `runs.blood` + window run mode (palette `agent run`), coloured tool blocks (`●`/`✓`/`⚠`), APPROVAL dialog (o=once s=session a=always d=deny), streamed text | ✅ `smoke_run.sh` + `smoke_run_window.sh` (docs/approval.png, docs/run_blocks.png) |
| **M7** | cron jobs view (`jobs.blood` parse_jobs/job_line, palette `jobs`, `window --jobs`, overlay) ✅; kanban/gateway views, plugin host, i18n ⏳ | 🚧 `smoke_jobs.sh` + docs/jobs.png |
| **M8** | packaging: `docs/icon.svg`+`icon.png` (bsvg icon), `packaging/bhermes.desktop` (validated), `scripts/install.sh` (bin+icon+desktop), `window.log` (start/quit lines), `--version` 0.5.0, release v0.5.0 | ✅ `smoke_install.sh` |

## 4. File ownership (one writer per file)

| module | files (in `repos/bhermes/`) | owner agent |
|---|---|---|
| app shell | `window.blood`, `main.blood` | main (forgessa) |
| SSE parser | `sse.blood`, `sse_tests.blood` | subagent A |
| markdown-lite | `md.blood`, `md_tests.blood` | subagent B |
| session store | `sessions.blood`, `sessions_tests.blood` | subagent C |
| theme/keys/models | `theme.blood`, `keys.blood`, `models.blood` | later wave |

Rules: a subagent edits only its own files; runs
`BLOOD_CACHE_DIR=/tmp/blood-cache BLOOD_TOOLCHAIN=0.0.28 blood check` and `blood test`;
reports real test output; no new dependencies (only Blood std + `http`/`tls`/`bloom` already in
`package.blood`).

## 5. Verification gates

- `blood check` + `blood test` in `repos/bhermes`;
- `sh scripts/smoke.sh` (chat POST/Bearer/JSON), `sh scripts/smoke_repl.sh` (2 turns, history),
  `sh scripts/smoke_window.sh` (X11 window, typed `hi`, Escape closes) + `docs/window.png`;
- vision audit of screenshots before every push;
- after each wave: `CapsuleCraft --ingest-project` + `--verify-project` on `apps/desktop` to refresh
  the map (this file) — and mark done items in `plans/*.md`.

## 6. Honest boundaries

- The full desktop (660k LOC, 3.5k files, plugins, i18n, e2e) is a **program**, not a turn: the map above
  is the plan; M0–M4 are the "can I use it daily" core (chat + sessions + streaming + markdown).
- Electron-only features (auto-update, tray, native menus, plugin marketplace, pet overlay, starmap)
  are deferred to M5–M8 with no promise of 1:1 parity.
- The Blood client speaks to the Hermes **gateway api_server** (`HERMES_API_URL`/`HERMES_API_KEY`);
  without that server running it shows "sessions unavailable" instead of pretending.
