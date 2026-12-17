// Source ranges that a Markdown preprocessor must leave alone: fenced code,
// inline code spans and `{% raw %}` blocks. A docs site has to be able to show
// shortcode and footnote syntax without it being expanded.

///|
priv struct Protected {
  start : Int32
  end : Int32
}

///|
fn protected_ranges(text : StringView) -> Array[Protected] {
  let ranges : Array[Protected] = []
  let n = text.length()
  let mut i = 0
  let mut line_start = true
  while i < n {
    let c = @core.char_at(text, i)
    if line_start && (c == ' ' || c == '\t') {
      i += 1
      continue
    }
    if line_start && (c == '`' || c == '~') {
      match fence_marker(text, i, c) {
        Some(count) =>
          match fence_end(text, i, c, count) {
            Some(end) => {
              ranges.push(Protected::{ start: i, end, })
              i = end
              line_start = true
              continue
            }
            None => {
              ranges.push(Protected::{ start: i, end: n, })
              break
            }
          }
        None => ()
      }
    }
    match @core.find_from(text, "{% raw", i) {
      Some(at) if at == i =>
        match raw_end(text, i) {
          Some(end) => {
            ranges.push(Protected::{ start: i, end, })
            i = end
            line_start = false
            continue
          }
          None => {
            ranges.push(Protected::{ start: i, end: n, })
            break
          }
        }
      _ => ()
    }
    if c == '`' {
      match code_span_end(text, i) {
        Some(end) => {
          ranges.push(Protected::{ start: i, end, })
          i = end
          line_start = false
          continue
        }
        None => ()
      }
    }
    if c == '\n' {
      line_start = true
    } else if c != ' ' && c != '\t' {
      line_start = false
    }
    i += 1
  }
  ranges
}

///|
fn is_protected(pos : Int32, ranges : Array[Protected]) -> Bool {
  for range in ranges {
    if pos >= range.start && pos < range.end {
      return true
    }
  }
  false
}

// Number of consecutive fence characters at `start`, or `None` when fewer
// than three. The closing fence may not be shorter than the opening one.

///|
fn fence_marker(text : StringView, start : Int32, marker : Char) -> Int32? {
  let mut i = start
  let mut count = 0
  while i < text.length() && @core.char_at(text, i) == marker {
    count += 1
    i += 1
  }
  if count >= 3 {
    Some(count)
  } else {
    None
  }
}

///|
fn fence_end(
  text : StringView,
  start : Int32,
  marker : Char,
  count : Int32,
) -> Int32? {
  let n = text.length()
  let mut i = start
  while i < n {
    let nl = match find_char(text, '\n', i) {
      Some(at) => at
      None => n
    }
    let mut k = i
    while k < nl &&
          (@core.char_at(text, k) == ' ' || @core.char_at(text, k) == '\t') {
      k += 1
    }
    let mut run = k
    let mut found = 0
    while run < nl && @core.char_at(text, run) == marker {
      found += 1
      run += 1
    }
    while run < nl && @core.char_at(text, run) == ' ' {
      run += 1
    }
    if found >= count && run == nl {
      return Some(if nl < n { nl + 1 } else { nl })
    }
    i = if nl < n { nl + 1 } else { n }
  }
  None
}

///|
fn code_span_end(text : StringView, start : Int32) -> Int32? {
  let mut run = start
  let mut count = 0
  while run < text.length() && @core.char_at(text, run) == '`' {
    count += 1
    run += 1
  }
  let n = text.length()
  let mut i = run
  while i < n {
    if @core.char_at(text, i) == '`' {
      let mut end = i
      let mut found = 0
      while end < n && @core.char_at(text, end) == '`' {
        found += 1
        end += 1
      }
      if found == count {
        return Some(end)
      }
      i = end
    } else {
      i += 1
    }
  }
  None
}

///|
fn raw_end(text : StringView, start : Int32) -> Int32? {
  match @core.find_from(text, "%}", start) {
    Some(tag_end) => {
      let after = tag_end + 2
      match @core.find_from(text, "{% endraw", after) {
        Some(close) =>
          match @core.find_from(text, "%}", close + 9) {
            Some(close_end) => Some(close_end + 2)
            None => None
          }
        None => None
      }
    }
    None => None
  }
}

///|
fn find_char(text : StringView, target : Char, from : Int32) -> Int32? {
  let mut i = from
  while i < text.length() {
    if @core.char_at(text, i) == target {
      return Some(i)
    }
    i += 1
  }
  None
}
