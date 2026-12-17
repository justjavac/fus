// Markdown footnotes, implemented as a preprocessor because cmark has no
// footnote extension. Definitions are removed from the source; references
// become numbered anchors, and the notes are collected into a section after
// the rendered body.

///|
/// Replace footnote definitions and references, returning the remaining
/// Markdown source and the HTML for the notes section.
pub fn expand_footnotes(text : StringView) -> (String, String) {
  let (source, definitions) = take_definitions(text)
  let ranges = protected_ranges(source)
  let out = StringBuilder(capacity=source.length())
  let numbers : Map[String, Int32] = Map([])
  let used : Array[(String, String)] = []
  let mut i = 0
  let n = source.length()
  while true {
    let at = match @core.find_from(source, "[^", i) {
      Some(pos) => pos
      None => {
        if i < n {
          out.write_string(@core.slice(source, i, n))
        }
        break
      }
    }
    if is_protected(at, ranges) {
      out.write_string(@core.slice(source, i, at + 2))
      i = at + 2
      continue
    }
    let end = match find_char(source, ']', at + 2) {
      Some(pos) => pos
      None => {
        out.write_string(@core.slice(source, i, at + 2))
        i = at + 2
        continue
      }
    }
    let label = @core.slice(source, at + 2, end)
    let body = definitions.get(label)
    if body is None || label == "" {
      out.write_string(@core.slice(source, i, end + 1))
      i = end + 1
      continue
    }
    if at > i {
      out.write_string(@core.slice(source, i, at))
    }
    let number = match numbers.get(label) {
      Some(value) => value
      None => {
        let next = used.length() + 1
        numbers.set(label, next)
        match body {
          Some(note) => used.push((label, note))
          None => ()
        }
        next
      }
    }
    let slug = @core.slugify(label)
    let id = footnote_id(slug, number)
    let ref_id = if number == used.length() {
      " id=\"\{ref_id_for(slug, number)}\""
    } else {
      ""
    }
    out.write_string(
      "<sup class=\"footnote-ref\"\{ref_id}><a href=\"#\{id}\">\{number}</a></sup>",
    )
    i = end + 1
  }
  (out.to_string(), render_notes(used))
}

// Remove `[^label]: note` lines, including indented continuation lines. A
// definition inside a fence is content, not a note.

///|
fn take_definitions(text : StringView) -> (String, Map[String, String]) {
  let ranges = protected_ranges(text)
  let definitions : Map[String, String] = Map([])
  let lines : Array[StringView] = text.to_owned().split("\n").collect()
  let starts : Array[Int32] = []
  let mut offset = 0
  for line in lines {
    starts.push(offset)
    offset += line.length() + 1
  }
  let out = StringBuilder(capacity=text.length())
  let mut cursor = 0
  while cursor < lines.length() {
    let line = lines[cursor]
    let definition = if is_protected(starts[cursor], ranges) {
      None
    } else {
      parse_definition(line)
    }
    match definition {
      Some((label, first)) =>
        if !definitions.contains(label) {
          let mut body = first
          let mut next = cursor + 1
          while next < lines.length() && is_indented(lines[next]) {
            if body != "" {
              body = body + "\n"
            }
            body = body + @core.trim(lines[next])
            next += 1
          }
          definitions.set(label, body)
          cursor = next
          continue
        }
      None => ()
    }
    if cursor > 0 {
      out.write_string("\n")
    }
    out.write_string(line.to_owned())
    cursor += 1
  }
  (out.to_string(), definitions)
}

///|
fn parse_definition(line : StringView) -> (String, String)? {
  if !line.has_prefix("[^") {
    return None
  }
  match @core.find_from(line, "]:", 2) {
    Some(at) => {
      let label = @core.slice(line, 2, at)
      if label == "" {
        None
      } else {
        let body = @core.trim(@core.slice(line, at + 2, line.length()))
        Some((label, body))
      }
    }
    None => None
  }
}

///|
fn is_indented(line : StringView) -> Bool {
  line.has_prefix("    ") || line.has_prefix("\t")
}

///|
fn footnote_id(slug : StringView, number : Int32) -> String {
  if slug == "" {
    "fn-" + number.to_string()
  } else {
    "fn-\{slug}"
  }
}

///|
fn ref_id_for(slug : StringView, number : Int32) -> String {
  if slug == "" {
    "fnref-" + number.to_string()
  } else {
    "fnref-\{slug}"
  }
}

///|
fn render_notes(used : Array[(String, String)]) -> String {
  if used.length() == 0 {
    return ""
  }
  let out = StringBuilder()
  out.write_string(
    "<section class=\"footnotes\" aria-label=\"Footnotes\">\n<ol>\n",
  )
  for i = 0; i < used.length(); i = i + 1 {
    let (label, body) = used[i]
    let slug = @core.slugify(label)
    let id = footnote_id(slug, i + 1)
    out.write_string("<li id=\"\{id}\">")
    out.write_string(render_plain(body))
    out.write_string(
      "<a href=\"#\{ref_id_for(slug, i + 1)}\" class=\"footnote-backref\" aria-label=\"Back to reference\">↩</a></li>\n",
    )
  }
  out.write_string("</ol>\n</section>")
  out.to_string()
}
