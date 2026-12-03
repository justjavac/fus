// Markdown rendering, backed by `moonbit-community/cmark` (CommonMark + GFM).

///|
/// Render a Markdown document to HTML.
///
/// CommonMark plus GFM tables, task lists and strikethrough, with an `id`
/// attribute added to every heading so anchors keep working, and `hl-*` spans
/// added to fenced code blocks that name a language. Raw HTML is passed
/// through: page bodies are trusted content.
pub fn render_markdown(text : StringView) -> String {
  let html = @cmark_html.render(text.to_owned(), safe=false, strict=false) catch {
    _ => return @core.html_escape(text)
  }
  @highlight.highlight_html(add_heading_ids(html))
}

// Insert `id="slug"` into every `<h1>`..`<h6>` element, de-duplicating repeated
// headings the way static site generators usually do (`intro`, `intro-2`).

///|
fn add_heading_ids(html : String) -> String {
  let out = StringBuilder(capacity=html.length() + 32)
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
        i = end + closing.length()
      }
      None => {
        out.write_string("<h")
        i = open + 2
      }
    }
  }
  out.to_string()
}

// Drop inline markup so a heading's text can be slugified.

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

// Position of `needle` in `text` at or after `from`.

///|
fn find_text(text : String, needle : StringView, from : Int32) -> Int32? {
  let n = needle.length()
  if n == 0 {
    return Some(from)
  }
  let limit = text.length() - n
  let mut i = from
  while i <= limit {
    if @core.slice(text, i, i + n) == needle.to_owned() {
      return Some(i)
    }
    i += 1
  }
  None
}
