# M4 — session store and management (`sessions.blood`)

**Goal:** local persistence + API calls for Hermes sessions.

**Files owned:** `sessions.blood`, `sessions_tests.blood` (only these).

**Public API (namespace bhermes):**
- `pub struct Store { path: str, last_session: str, pinned: Vec<str> }`
- `pub fn store_load(path: str) -> Store` (missing file → defaults; tolerate garbage → defaults)
- `pub fn store_save(st: Store) -> bool needs { std.sys.Fs }` — JSON file
  `{"last_session":"…","pinned":["…"]}`; create parent dirs
- `pub fn store_last(st: Store) -> str`, `pub fn store_set_last(mut st: Store, id: str)`,
  `pub fn store_toggle_pin(mut st: Store, id: str) -> bool`
- API wrappers (use `do_get`/`do_post_json` already in `main.blood`):
  - `pub fn api_create_session(base: str, key: str, title: str) -> (bool, str)` — POST /api/sessions
    body `{"title":"…"}`, returns (ok, id|error)
  - `pub fn api_delete_session(base: str, key: str, id: str) -> bool` — DELETE /api/sessions/{id}
  - `pub fn api_rename_session(base: str, key: str, id: str, title: str) -> bool` — PATCH
    /api/sessions/{id} body `{"title":"…"}`
  (if `http.ClientRequest.delete/patch` exist use them; otherwise document what is missing.)

**Acceptance:** unit tests for store round-trip, defaults on missing/garbage, last_session,
pin toggle (no network in tests); API wrappers compiled and used by the window later.

**Verify:** `blood check` + `blood test` in `repos/bhermes`; report numbers + what API helpers exist.
