# M2 — SSE streaming parser (`sse.blood`)

**Goal:** parse Server-Sent Events so the window can show tokens as they arrive.

**Files owned:** `sse.blood`, `sse_tests.blood` (only these).

**Public API (namespace bhermes):**
- `pub struct SseEvent { event: str, data: str }`
- `pub fn sse_parse_chunk(buf: str, from: u64) -> (Vec<SseEvent>, u64)` — feed a growing buffer +
  offset; returns complete events (`data:` lines joined with `\n`, `event:` field, ignores comments
  starting with `:` and blank-line event separators) and the new offset to resume from (the position
  after the last complete event, so partial trailing data stays for the next call).
- `pub fn sse_delta_text(data: str) -> str` — from an OpenAI-style chunk
  `{"choices":[{"delta":{"content":"..."}}]}` extract `content` (use existing `extract_str`),
  return "" when absent; handle the terminal `data: [DONE]`.
- `pub fn sse_full_text(events: Vec<SseEvent>) -> str` — concatenate `sse_delta_text` over events.

**Acceptance:** unit tests in `sse_tests.blood` cover: multi-line `data:` joined by `\n`; comments
ignored; `[DONE]` yields empty delta; partial chunk (no trailing blank line) is not emitted and
resumes correctly on the next call; `event: message` captured; delta JSON with an escaped `\"`.

**Verify:** `BLOOD_CACHE_DIR=/tmp/blood-cache BLOOD_TOOLCHAIN=0.0.28 blood check` and
`blood test` in `repos/bhermes` (all tests green, report the numbers).
