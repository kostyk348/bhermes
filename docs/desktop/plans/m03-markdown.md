# M3 — markdown-lite for assistant messages (`md.blood`)

**Goal:** turn assistant markdown into a flat list of styled lines the window can draw.

**Files owned:** `md.blood`, `md_tests.blood` (only these).

**Public API (namespace bhermes):**
- `pub struct MdLine { text: str, style: str }` where `style` is one of
  `"h1" | "h2" | "h3" | "bullet" | "code" | "quote" | "text"`.
- `pub fn md_lines(src: str) -> Vec<MdLine>`:
  - `# `, `## `, `### ` → heading styles (the marker is stripped);
  - `- ` / `* ` → `"bullet"` with text `"• " + rest`;
  - a line starting with ```` ``` ```` toggles a code fence (inside → `"code"`, fence lines dropped);
  - lines starting with `> ` → `"quote"` (marker stripped, prefixed with `"▏"`);
  - inline cleanup for every non-code line: strip `**bold**` markers (keep the words), drop backticks
    around inline code (keep text).
- `pub fn md_wrap(line: MdLine, fbytes: [u8], size: f32, max_w: f32) -> Vec<str>` — wrap using
  `bloom.text_width` (the app layer passes the font bytes).

**Acceptance:** tests for headings/bullets/fences/quote/inline cleanup, `md_lines("")` empty,
unterminated fence still yields code lines at the end.

**Verify:** `blood check` + `blood test` in `repos/bhermes`; report numbers.
