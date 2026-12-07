// Markdown rendering, backed by `moonbit-community/cmark` (CommonMark + GFM).
// Shortcodes, footnotes and the table of contents are handled here so every
// caller of `render_markdown` gets the same document features.

///|
/// One heading collected while anchors are added. `text` has inline markup
/// removed, so it is safe to use as a link label.
pub struct TocEntry {
  level : Int32
  id : String
  text : String
}

///|
/// The rendered HTML and the headings found while rendering it.
pub struct MarkdownOutput {
  html : String
  toc : Array[TocEntry]
}

///|
/// Render a Markdown document to HTML.
///
/// CommonMark plus GFM tables, task lists and strikethrough, with an `id`
/// attribute added to every heading so anchors keep working, shortcodes and
/// footnotes expanded, and `hl-*` spans added to fenced code blocks that name
/// a language. Raw HTML is passed through: page bodies are trusted content.
pub fn render_markdown(text : StringView) -> String {
  render_markdown_with(text, ShortcodeRegistry::builtin(), 6).html
}

///|
/// Render Markdown with an explicit shortcode registry and TOC depth.
///
/// `max_level` limits which headings reach `toc` and a `{{< toc >}}` call; pass
/// `6` for every heading. The returned HTML is identical to `render_markdown`
/// apart from shortcode registrations.
pub fn render_markdown_with(
  text : StringView,
  shortcodes : ShortcodeRegistry,
  max_level : Int32,
) -> MarkdownOutput {
  let expanded = shortcodes.expand(text)
  let (source, footnotes) = expand_footnotes(expanded)
  let html = @cmark_html.render(source, safe=false, strict=false) catch {
    _ => return MarkdownOutput::{ html: @core.html_escape(text), toc: [], }
  }
  let (with_ids, toc) = add_heading_ids(html)
  let with_toc = replace_toc(with_ids, render_toc(toc, max_level))
  let with_notes = if footnotes == "" {
    with_toc
  } else {
    "\{with_toc}\{footnotes}"
  }
  MarkdownOutput::{ html: @highlight.highlight_html(with_notes), toc, }
}

///|
/// Render collected headings as a navigation list. `max_level` keeps deeper
/// headings out of the list without changing their `id` anchors.
pub fn render_toc(entries : Array[TocEntry], max_level : Int32) -> String {
  let visible : Array[TocEntry] = []
  for entry in entries {
    if entry.level >= 1 && entry.level <= max_level {
      visible.push(entry)
    }
  }
  if visible.length() == 0 {
    return ""
  }
  let out = StringBuilder()
  out.write_string(
    "<nav class=\"fus-toc\" aria-label=\"Table of contents\"><ol>",
  )
  for entry in visible {
    let text = @core.html_escape(entry.text)
    let id = @core.html_escape(entry.id)
    out.write_string(
      "<li class=\"fus-toc-l\{entry.level}\"><a href=\"#\{id}\">\{text}</a></li>",
    )
  }
  out.write_string("</ol></nav>")
  out.to_string()
}

// Render Markdown used inside a shortcode or a footnote. It gets highlighting
// but not a second round of anchor, footnote or shortcode expansion.

///|
fn render_plain(text : StringView) -> String {
  let html = @cmark_html.render(text.to_owned(), safe=false, strict=false) catch {
    _ => return @core.html_escape(text)
  }
  @highlight.highlight_html(html)
}

// Insert `id="slug"` into every `<h1>`..`<h6>` and return the headings that
// were seen, de-duplicating repeated ones the way static site generators do.

///|
fn add_heading_ids(html : String) -> (String, Array[TocEntry]) {
  let out = StringBuilder(capacity=html.length() + 32)
  let toc : Array[TocEntry] = []
  let n = html.length()
  let seen : Map[String, Int32] = Map([])
  let mut i = 0
  while i < n {
    // Jump straight to the next `<h` and copy the text in between verbatim, so
    // CJK and emoji pass through untouched and the scan never indexes a
    // surrogate pair one unit at a time.
    let open = match find_text(html, "<h", i) {
      Some(at) => at
      None => {
        out.write_string(@core.slice(html, i, n))
        break
      }
    }
    if open > i {
      out.write_string(@core.slice(html, i, open))
    }
    let level = if open + 2 < n { @core.char_at(html, open + 2) } else { 'x' }
    if level < '1' ||
      level > '6' ||
      open + 3 >= n ||
      @core.char_at(html, open + 3) != '>' {
      out.write_string("<h")
      i = open + 2
      continue
    }
    let level_num = level.to_int() - '0'.to_int()
    let closing = "</h\{level}>"
    match find_text(html, closing, open + 4) {
      Some(end) => {
        let inner = @core.slice(html, open + 4, end)
        let base = @core.slugify(plain_text(inner))
        let key = if base == "" { "section" } else { base }
        let count = match seen.get(key) {
          Some(c) => c + 1
          None => 1
        }
        seen.set(key, count)
        let id = if count == 1 { key } else { "\{key}-\{count}" }
        out.write_string("<h\{level} id=\"\{@core.html_escape(id)}\">")
        out.write_string(inner)
        out.write_string(closing)
        toc.push(TocEntry::{ level: level_num, id, text: plain_text(inner), })
        i = end + closing.length()
      }
      None => {
        out.write_string("<h")
        i = open + 2
      }
    }
  }
  (out.to_string(), toc)
}

// Drop inline markup so a heading's text can be slugified and linked.

///|
fn plain_text(html : StringView) -> String {
  let out = StringBuilder(capacity=html.length())
  let chars = html.to_array()
  let mut in_tag = false
  for c in chars {
    if c == '<' {
      in_tag = true
    } else if c == '>' && in_tag {
      in_tag = false
    } else if !in_tag {
      out.write_char(c)
    }
  }
  let text = out.to_string()
  let text = text.replace_all(old="&amp;", new="&")
  let text = text.replace_all(old="&lt;", new="<")
  let text = text.replace_all(old="&gt;", new=">")
  let text = text.replace_all(old="&quot;", new="\"")
  let text = text.replace_all(old="&#39;", new="'")
  @core.trim(text)
}

///|
fn replace_toc(html : String, toc : StringView) -> String {
  let placeholder = "<!--fus-toc-->"
  let out = StringBuilder(capacity=html.length() + toc.length())
  let mut i = 0
  while true {
    let at = match find_text(html, placeholder, i) {
      Some(pos) => pos
      None => {
        if i < html.length() {
          out.write_string(@core.slice(html, i, html.length()))
        }
        break
      }
    }
    out.write_string(@core.slice(html, i, at))
    out.write_string(toc.to_owned())
    i = at + placeholder.length()
  }
  out.to_string()
}

// Position of `needle` in `text` at or after `from`.

///|
fn find_text(text : StringView, needle : StringView, from : Int32) -> Int32? {
  if from > text.length() {
    return None
  }
  match text[from:text.length()].find(needle) {
    Some(at) => Some(from + at)
    None => None
  }
}
