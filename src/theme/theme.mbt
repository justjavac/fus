// The theme that ships inside the binary.
//
// A site with a config file and a content folder and nothing else gets this
// theme: layouts, a stylesheet and the shell around every page. It is the answer
// to "where does the HTML document come from" for a site that never wrote one.
//
// The layouts are compiled from `templates/*.mtpl` by `justjavac/template`
// (see `tpl.mbt`), so rendering a page costs no template parsing. The stylesheet
// stays a string: it is an asset, not a template.

///|
/// The name a site uses to select this theme.
///
/// `theme: fus` picks it explicitly; omitting `theme` picks it by default, and
/// `theme: none` turns it off.
pub let name : String = "fus"

///|
/// Whether `value` names the built-in theme.
///
/// Comparison is case-insensitive and ignores surrounding spaces, so `Fus` and
/// ` fus ` both resolve here; a path such as `themes/fus` does not.
pub fn has(value : StringView) -> Bool {
  @core.trim(value).to_lower() == name
}

// Names of the compiled layouts, in the order the build tries them.

///|
/// Layout names the built-in theme provides.
///
/// `base` is the document shell; `post` is an article wrapper that `base`
/// then wraps. Names carry no extension: a site overrides them with any engine
/// (`_layouts/base.liquid` replaces the compiled `base`).
pub fn layout_names() -> Array[String] {
  ["base", "post"]
}

///|
/// Whether `layout` is one of the compiled layouts.
pub fn has_layout(layout : StringView) -> Bool {
  layout_names().contains(layout.to_owned())
}

///|
/// Slot names the built-in theme fills in.
///
/// A slot is a fragment of `base` a site can replace on its own: a file called
/// `head`, `header`, `menu`, `footer` or `pagination` in `_layouts` or
/// `_includes` wins over the compiled default, and the rest of the shell stays.
/// `head` has no default — it is an injection point that renders nothing.
pub fn slot_names() -> Array[String] {
  ["head", "header", "menu", "footer", "pagination"]
}

///|
/// Whether `slot` is a slot the built-in theme renders.
pub fn has_slot(slot : StringView) -> Bool {
  slot_names().contains(slot.to_owned())
}

///|
/// A revision of the compiled theme, folded into the build cache key.
///
/// The hash of `templates/*.mtpl`; `theme_test.mbt` recomputes it and fails when
/// a template changed without updating this string. A stale value would leave
/// cached pages with the previous markup after an upgrade.
pub fn signature() -> String {
  "fus-theme/f40603bee42e5dbb"
}

///|
/// Static assets of the built-in theme.
///
/// The theme keeps its whole look in one stylesheet, which the base layout links
/// at `<base>/style.css`.
pub fn assets() -> Array[(String, String)] {
  [("style.css", stylesheet())]
}

// The whole look of the theme: readable defaults, one column, no JavaScript.

///|
fn stylesheet() -> String {
  let text =
    #|:root {
    #|  color-scheme: light dark;
    #|  --bg: #ffffff;
    #|  --text: #1c1c1e;
    #|  --muted: #6b6b70;
    #|  --line: #e4e4e7;
    #|  --panel: #f6f6f7;
    #|  --accent: #2563eb;
    #|}
    #|
    #|@media (prefers-color-scheme: dark) {
    #|  :root {
    #|    --bg: #111113;
    #|    --text: #e8e8ea;
    #|    --muted: #9a9aa2;
    #|    --line: #2a2a2f;
    #|    --panel: #19191c;
    #|    --accent: #7aa2ff;
    #|  }
    #|}
    #|
    #|*,
    #|*::before,
    #|*::after {
    #|  box-sizing: border-box;
    #|}
    #|
    #|html {
    #|  -webkit-text-size-adjust: 100%;
    #|}
    #|
    #|body {
    #|  margin: 0;
    #|  background: var(--bg);
    #|  color: var(--text);
    #|  font: 16px/1.7 ui-sans-serif, system-ui, -apple-system, "Segoe UI", Roboto,
    #|    "Helvetica Neue", Arial, "Noto Sans", "PingFang SC", "Hiragino Sans GB",
    #|    "Microsoft YaHei", sans-serif;
    #|}
    #|
    #|a {
    #|  color: var(--accent);
    #|  text-decoration: none;
    #|}
    #|
    #|a:hover {
    #|  text-decoration: underline;
    #|}
    #|
    #|.site-header {
    #|  display: flex;
    #|  flex-wrap: wrap;
    #|  align-items: baseline;
    #|  justify-content: space-between;
    #|  gap: 12px 24px;
    #|  max-width: 46rem;
    #|  margin: 0 auto;
    #|  padding: 28px 24px 20px;
    #|  border-bottom: 1px solid var(--line);
    #|}
    #|
    #|.site-title {
    #|  color: var(--text);
    #|  font-size: 18px;
    #|  font-weight: 650;
    #|  letter-spacing: -0.01em;
    #|}
    #|
    #|.site-nav {
    #|  display: flex;
    #|  gap: 18px;
    #|  font-size: 15px;
    #|}
    #|
    #|.site-nav a {
    #|  color: var(--muted);
    #|}
    #|
    #|.site-nav a:hover {
    #|  color: var(--text);
    #|}
    #|
    #|.site-main {
    #|  max-width: 46rem;
    #|  margin: 0 auto;
    #|  padding: 36px 24px 64px;
    #|}
    #|
    #|.site-main > :first-child {
    #|  margin-top: 0;
    #|}
    #|
    #|h1, h2, h3, h4 {
    #|  line-height: 1.3;
    #|  letter-spacing: -0.01em;
    #|  margin: 2em 0 0.6em;
    #|}
    #|
    #|h1 {
    #|  font-size: 2rem;
    #|  margin-top: 0;
    #|}
    #|
    #|h2 {
    #|  font-size: 1.4rem;
    #|}
    #|
    #|p, ul, ol, blockquote, pre, table {
    #|  margin: 0 0 1.1em;
    #|}
    #|
    #|img {
    #|  max-width: 100%;
    #|  height: auto;
    #|}
    #|
    #|blockquote {
    #|  margin-left: 0;
    #|  padding: 0.2em 0 0.2em 1em;
    #|  border-left: 3px solid var(--line);
    #|  color: var(--muted);
    #|}
    #|
    #|code, pre {
    #|  font-family: ui-monospace, SFMono-Regular, "SF Mono", Menlo, Consolas,
    #|    "Liberation Mono", monospace;
    #|  font-size: 0.9em;
    #|}
    #|
    #|code {
    #|  padding: 0.15em 0.35em;
    #|  border-radius: 4px;
    #|  background: var(--panel);
    #|}
    #|
    #|pre {
    #|  overflow-x: auto;
    #|  padding: 14px 16px;
    #|  border: 1px solid var(--line);
    #|  border-radius: 8px;
    #|  background: var(--panel);
    #|}
    #|
    #|pre code {
    #|  padding: 0;
    #|  background: none;
    #|}
    #|
    #|table {
    #|  width: 100%;
    #|  border-collapse: collapse;
    #|  font-size: 0.95em;
    #|}
    #|
    #|th, td {
    #|  padding: 8px 10px;
    #|  border-bottom: 1px solid var(--line);
    #|  text-align: left;
    #|}
    #|
    #|th {
    #|  font-weight: 600;
    #|}
    #|
    #|hr {
    #|  height: 1px;
    #|  margin: 2.4em 0;
    #|  border: 0;
    #|  background: var(--line);
    #|}
    #|
    #|.post-meta {
    #|  color: var(--muted);
    #|  font-size: 14px;
    #|}
    #|
    #|.site-footer {
    #|  max-width: 46rem;
    #|  margin: 0 auto;
    #|  padding: 20px 24px 40px;
    #|  border-top: 1px solid var(--line);
    #|  color: var(--muted);
    #|  font-size: 13px;
    #|}
    #|
    #|.pagination {
    #|  display: flex;
    #|  gap: 16px;
    #|  margin-top: 2.4em;
    #|  padding-top: 1.2em;
    #|  border-top: 1px solid var(--line);
    #|  font-size: 15px;
    #|}
    #|
    #|.pagination-next {
    #|  margin-left: auto;
    #|}
  text
}
