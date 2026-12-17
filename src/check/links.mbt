// Internal-link extraction for `fus check`.
//
// Only prose links are scanned: callers pass a body with fenced code, inline
// code and `{% raw %}` blocks removed. External schemes are left alone; a
// broken internal link is an Error so CI can gate on it.

///|
/// All Markdown inline-link and HTML href/src targets in a body.
pub fn collect_links(text : StringView) -> Array[String] {
  let result : Array[String] = []
  collect_markdown_links(text, result)
  collect_html_attr(text, "href", result)
  collect_html_attr(text, "src", result)
  result
}

///|
/// Whether a target is handled outside the local output tree.
pub fn is_external_link(target : StringView) -> Bool {
  let value = target.to_lower()
  value.has_prefix("http://") ||
  value.has_prefix("https://") ||
  value.has_prefix("//") ||
  value.has_prefix("mailto:") ||
  value.has_prefix("tel:") ||
  value.has_prefix("data:") ||
  value.has_prefix("javascript:") ||
  value.has_prefix("#")
}

///|
/// Whether a target contains a template expression. Its destination is only
/// known at render time, so `check` must not treat it as a broken link.
pub fn is_template_link(target : StringView) -> Bool {
  target.contains("{{") || target.contains("{%")
}

///|
/// Output-relative file paths a link may resolve to. A `.md` target accepts
/// both the clean URL (`blog/other/`) and a literal `.html` sibling.
pub fn link_dest_candidates(
  base_url : StringView,
  target : StringView,
) -> Array[String] {
  let clean = clean_target(target)
  if clean == "" || is_external_link(clean) || is_template_link(clean) {
    return []
  }
  let path = if clean.has_prefix("/") {
    normalize_url(clean)
  } else {
    normalize_url("\{dirname_of_url(base_url)}\{clean}")
  }
  if path.has_suffix(".md") || path.has_suffix(".markdown") {
    let stem = @core.strip_ext(path)
    ["\{stem}/index.html", "\{stem}.html", @build.url_to_dest(path)]
  } else {
    [@build.url_to_dest(path)]
  }
}

///|
/// Pagination pages are generated after the first page and are not present in
/// the source scan, but they are valid link targets.
pub fn is_pagination_dest(dest : StringView) -> Bool {
  let parts = dest.to_owned().split("/")
  let mut previous = ""
  for part in parts {
    let seg = part.to_owned()
    if previous == "page" && seg != "" && @core.parse_int(seg) is Some(_) {
      return true
    }
    previous = seg
  }
  false
}

// Collect `[label](target)` links. The target is the first whitespace-delimited
// token, so an optional Markdown title does not become part of the URL.

///|
fn collect_markdown_links(text : StringView, result : Array[String]) -> Unit {
  let mut from = 0
  while true {
    let open = match @core.find_from(text, "](", from) {
      Some(i) => i
      None => return
    }
    let start = open + 2
    let mut end = start
    while end < text.length() && @core.char_at(text, end) != ')' {
      end += 1
    }
    if end >= text.length() {
      return
    }
    let raw = @core.slice(text, start, end)
    let target = first_token(raw)
    if target != "" {
      result.push(target)
    }
    from = end + 1
  }
}

// Collect `href="..."` and `src="..."` attributes.

///|
fn collect_html_attr(
  text : StringView,
  attr : StringView,
  result : Array[String],
) -> Unit {
  let mut from = 0
  while true {
    let at = match @core.find_from(text, attr, from) {
      Some(i) => i
      None => return
    }
    from = at + attr.length()
    let mut i = from
    while i < text.length() {
      let c = @core.char_at(text, i)
      if c != ' ' && c != '\t' {
        break
      }
      i += 1
    }
    if i >= text.length() || @core.char_at(text, i) != '=' {
      continue
    }
    i += 1
    while i < text.length() {
      let c = @core.char_at(text, i)
      if c != ' ' && c != '\t' {
        break
      }
      i += 1
    }
    if i >= text.length() {
      return
    }
    let quote = @core.char_at(text, i)
    if quote != '"' && quote != '\'' {
      continue
    }
    let start = i + 1
    let mut end = start
    while end < text.length() && @core.char_at(text, end) != quote {
      end += 1
    }
    if end >= text.length() {
      return
    }
    result.push(@core.slice(text, start, end))
    from = end + 1
  }
}

// Drop a query string and fragment, leaving the path.

///|
fn clean_target(target : StringView) -> String {
  let text = target.to_owned()
  let mut end = 0
  while end < text.length() {
    let c = @core.char_at(text, end)
    if c == '#' || c == '?' {
      break
    }
    end += 1
  }
  @core.slice(text, 0, end)
}

///|
fn first_token(text : StringView) -> String {
  let mut end = 0
  while end < text.length() {
    let c = @core.char_at(text, end)
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      break
    }
    end += 1
  }
  @core.slice(text, 0, end)
}

// The directory part of a page URL, always ending in `/`.

///|
fn dirname_of_url(url : StringView) -> String {
  let text = url.to_owned()
  let mut i = text.length() - 1
  while i >= 0 && @core.char_at(text, i) != '/' {
    i -= 1
  }
  if i < 0 {
    "/"
  } else {
    @core.slice(text, 0, i + 1)
  }
}

// Resolve `.` and `..` segments without touching the host or scheme: callers
// only pass local paths here.

///|
fn normalize_url(path : StringView) -> String {
  let trailing = path.has_suffix("/")
  let parts = path.to_owned().split("/")
  let out : Array[String] = []
  for part in parts {
    let seg = part.to_owned()
    if seg == "" || seg == "." {
      continue
    }
    if seg == ".." {
      if out.length() > 0 {
        ignore(out.remove(out.length() - 1))
      }
      continue
    }
    out.push(seg)
  }
  if out.length() == 0 {
    "/"
  } else {
    let normalized = "/\{out.join("/")}"
    if trailing {
      "\{normalized}/"
    } else {
      normalized
    }
  }
}
