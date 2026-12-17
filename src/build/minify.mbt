// Minification of generated output: HTML pages, CSS and JavaScript assets.
//
// Each format is handled on its own terms. HTML is tag-structured, so a `<`/`>`
// scan copies whole runs. CSS has comments, strings and data URLs, so it is
// scanned character by character with strings protected. JavaScript cannot be
// minified correctly without a parser — joining two lines changes what automatic
// semicolon insertion does, and `//` inside a regex literal is not a comment —
// so it only loses indentation, blank lines and whole-line comments.

///|
/// What the asset pipeline does with a file, chosen by extension.
priv enum AssetKind {
  /// Copy the bytes unchanged.
  Plain
  Css
  Js
}

///|
fn asset_kind(rel : StringView) -> AssetKind {
  match @core.extname(rel).to_lower() {
    ".css" => Css
    ".js" => Js
    _ => Plain
  }
}

///|
/// Whether the asset pipeline would rewrite this file when `minify` is on.
fn shrinks_asset(rel : StringView) -> Bool {
  match asset_kind(rel) {
    Plain => false
    _ => true
  }
}

///|
/// Shrink a text asset by its path. Anything that is not CSS or JavaScript is
/// returned unchanged.
pub fn minify_asset_text(rel : StringView, text : StringView) -> String {
  match asset_kind(rel) {
    Css => minify_css(text)
    Js => compact_js(text)
    Plain => text.to_owned()
  }
}

///|
/// Shrink a binary asset by its path.
///
/// A file that is not valid UTF-8 is returned untouched: rewriting bytes that
/// decode lossily would corrupt an asset whose encoding this build cannot see.
pub fn minify_asset_bytes(rel : StringView, bytes : Bytes) -> Bytes {
  match asset_kind(rel) {
    Plain => bytes
    Css => {
      let text = @utf8.decode(bytes) catch { _ => return bytes }
      @utf8.encode(minify_css(text))
    }
    Js => {
      let text = @utf8.decode(bytes) catch { _ => return bytes }
      @utf8.encode(compact_js(text))
    }
  }
}

///|
/// Remove redundant whitespace from generated HTML.
///
/// Scans for `<` and copies whole runs instead of walking character by
/// character: page text is UTF-16, so per-character scanning both costs a
/// transition per character and can split a surrogate pair.
pub fn minify_html(input : StringView) -> String {
  let s = input.to_owned()
  let n = s.length()
  let result = StringBuilder(capacity=n)
  let mut i = 0
  while i < n {
    let next_tag = match @core.find_from(s, "<", i) {
      Some(at) => at
      None => n
    }
    if next_tag > i {
      result.write_string(flatten_text(@core.slice(s, i, next_tag)))
    }
    if next_tag >= n {
      break
    }
    let end = match @core.find_from(s, ">", next_tag + 1) {
      Some(at) => at
      None => {
        result.write_string(flatten_text(@core.slice(s, next_tag, n)))
        break
      }
    }
    let tag = @core.slice(s, next_tag, end + 1)
    let lower = tag.to_lower()
    let closing = if lower.has_prefix("<pre") {
      Some("</pre>")
    } else if lower.has_prefix("<textarea") {
      Some("</textarea>")
    } else if lower.has_prefix("<script") {
      Some("</script>")
    } else if lower.has_prefix("<style") {
      Some("</style>")
    } else {
      None
    }
    match closing {
      Some(close) =>
        match @core.find_from(s, close, end + 1) {
          Some(close_at) => {
            // `pre`, `textarea`, `script` and `style` keep their bytes intact:
            // whitespace is significant there and `</script>` may sit inside a
            // string literal.
            result.write_string(
              @core.slice(s, next_tag, close_at + close.length()),
            )
            i = close_at + close.length()
            continue
          }
          None => ()
        }
      None => ()
    }
    result.write_string(flatten_text(tag))
    i = end + 1
  }
  @core.trim(result.to_string()) + "\n"
}

// Collapse newlines and tabs to single spaces, leaving everything else alone.

///|
fn flatten_text(text : StringView) -> String {
  text.replace_all(old="\n", new=" ").replace_all(old="\t", new=" ").to_owned()
}

///|
/// Remove comments and redundant whitespace from a stylesheet.
///
/// Comments are dropped, strings are copied verbatim, and a space survives only
/// where removing it could join two tokens: never next to `+` or `-` (`calc()`
/// requires those spaces) and never before `:` (a descendant selector would
/// become a pseudo-class). A `;` right before `}` is dropped, which needs the
/// semicolon to be held back until the next significant character decides.
pub fn minify_css(input : StringView) -> String {
  let s = input.to_owned()
  let n = s.length()
  let result = StringBuilder(capacity=n)
  let mut i = 0
  let mut last : Char = '\u{0000}'
  let mut space = false
  let mut semicolon = false
  while i < n {
    let c = @core.char_at(s, i)
    if c == '/' && i + 1 < n && @core.char_at(s, i + 1) == '*' {
      i = skip_comment(s, i + 2)
      continue
    }
    if is_css_space(c) {
      space = true
      i += 1
      continue
    }
    if c == ';' {
      semicolon = true
      space = false
      i += 1
      continue
    }
    if semicolon {
      // `color: red;}` loses the semicolon; anything else keeps it.
      if c != '}' {
        result.write_char(';')
        last = ';'
      }
      semicolon = false
    }
    if space && css_keeps_space(last, c) {
      result.write_char(' ')
      last = ' '
    }
    space = false
    // An escape protects the next character, including a space: `.a\ b` is one
    // token, so the space cannot be treated as a separator.
    if c == '\\' && i + 1 < n {
      let escaped = @core.char_at(s, i + 1)
      result.write_char(c)
      result.write_char(escaped)
      last = escaped
      i += 2
      continue
    }
    if c == '"' || c == '\'' {
      i = copy_quoted(s, i, c, result)
      last = c
      continue
    }
    result.write_char(c)
    last = c
    i += 1
  }
  if semicolon {
    result.write_char(';')
  }
  result.to_string()
}

///|
fn is_css_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r'
}

///|
/// Whether a space between `prev` and `next` has to survive.
fn css_keeps_space(prev : Char, next : Char) -> Bool {
  if prev == '\u{0000}' {
    return false
  }
  if css_tight_after(prev) || css_tight_before(next) {
    return false
  }
  true
}

///|
/// Characters that need no space after them.
///
/// `}` is safe: `.a{} .b` and `.a{}.b` mean the same thing. `)` is not: the
/// space in `:not(a) b` is a descendant combinator.
fn css_tight_after(c : Char) -> Bool {
  c == '{' ||
  c == '}' ||
  c == '(' ||
  c == ';' ||
  c == ':' ||
  c == ',' ||
  c == '>' ||
  c == '~' ||
  c == '='
}

///|
/// Characters that need no space before them.
fn css_tight_before(c : Char) -> Bool {
  c == '{' ||
  c == '}' ||
  c == ';' ||
  c == ',' ||
  c == ')' ||
  c == '>' ||
  c == '~' ||
  c == '='
}

///|
/// Skip a `/* ... */` comment, returning the index after it.
fn skip_comment(s : String, from : Int32) -> Int32 {
  let n = s.length()
  let mut i = from
  while i + 1 < n {
    if @core.char_at(s, i) == '*' && @core.char_at(s, i + 1) == '/' {
      return i + 2
    }
    i += 1
  }
  n
}

///|
/// Copy a quoted string from `i` to just past its closing quote.
///
/// `i` points at the opening quote. A backslash protects the next character, so
/// `content: "\""` does not end early.
fn copy_quoted(
  s : String,
  i : Int32,
  quote : Char,
  result : StringBuilder,
) -> Int32 {
  let n = s.length()
  let mut j = i
  result.write_char(quote)
  j += 1
  while j < n {
    let c = @core.char_at(s, j)
    if c == '\\' && j + 1 < n {
      result.write_char(c)
      result.write_char(@core.char_at(s, j + 1))
      j += 2
      continue
    }
    result.write_char(c)
    j += 1
    if c == quote {
      break
    }
  }
  j
}

///|
/// Compact a JavaScript file without changing what it does.
///
/// Line breaks are preserved on purpose: automatic semicolon insertion depends
/// on them, so joining lines is a behaviour change a parser-free pass cannot
/// reason about. What goes is indentation, blank lines, intra-line whitespace
/// runs and comments — block comments anywhere, replaced by a space when they
/// sat between two tokens — while string literals and template literals are
/// copied byte for byte.
pub fn compact_js(input : StringView) -> String {
  let s = input.to_owned()
  let n = s.length()
  let result = StringBuilder(capacity=n)
  // 0: nothing pending, 1: a space, 2: a line break.
  let mut pending = 0
  let mut written = false
  let mut line_start = true
  let mut last : Char = '\u{0000}'
  let mut i = 0
  while i < n {
    let c = @core.char_at(s, i)
    if c == '"' || c == '\'' || c == '`' {
      if pending == 2 {
        if written {
          result.write_char('\n')
        }
      } else if pending == 1 && written && !line_start {
        result.write_char(' ')
      }
      pending = 0
      i = copy_js_literal(s, i, c, result)
      written = true
      line_start = false
      last = c
      continue
    }
    if c == '/' && i + 1 < n {
      let next = @core.char_at(s, i + 1)
      // `//` starts a comment wherever it can: after a line break, after
      // whitespace, or after the punctuation that can precede a statement.
      // A raw `//` cannot appear inside a regular expression (an inner `/` has
      // to be escaped), so `/foo//2` — a regex divided by 2 — is the only shape
      // this misses, and it keeps the text rather than eating a statement.
      if next == '/' && (line_start || pending != 0 || js_comment_lead(last)) {
        i = skip_line_comment(s, i)
        continue
      }
      if next == '*' {
        let (end, multiline) = skip_block_comment(s, i + 2)
        if multiline {
          pending = 2
        } else if pending == 0 {
          pending = 1
        }
        i = end
        continue
      }
    }
    if is_js_space(c) {
      if c == '\n' || c == '\r' {
        pending = 2
        // The break is pending, not written, but the next token is already at
        // the start of a line: a comment there must still be recognised.
        line_start = true
      } else if pending == 0 {
        pending = 1
      }
      i += 1
      continue
    }
    if pending == 2 {
      if written {
        result.write_char('\n')
      }
    } else if pending == 1 && written && !line_start {
      result.write_char(' ')
    }
    // `pending == 1` at the start of a line is indentation, which is dropped.
    pending = 0
    result.write_char(c)
    written = true
    line_start = false
    last = c
    i += 1
  }
  @core.trim_end(result.to_string()) + "\n"
}

///|
/// Whether a `//` right after this character starts a comment.
fn js_comment_lead(c : Char) -> Bool {
  c == ';' ||
  c == '{' ||
  c == '}' ||
  c == ')' ||
  c == '(' ||
  c == ',' ||
  c == ']' ||
  c == '='
}

///|
fn is_js_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r'
}

///|
/// Copy a string or template literal from `i` to just past its closing quote.
fn copy_js_literal(
  s : String,
  i : Int32,
  quote : Char,
  result : StringBuilder,
) -> Int32 {
  let n = s.length()
  let mut j = i
  result.write_char(quote)
  j += 1
  while j < n {
    let c = @core.char_at(s, j)
    if c == '\\' && j + 1 < n {
      result.write_char(c)
      result.write_char(@core.char_at(s, j + 1))
      j += 2
      continue
    }
    result.write_char(c)
    j += 1
    if c == quote {
      break
    }
  }
  j
}

///|
/// Skip a whole-line `//` comment, stopping at the line break so the break can
/// still become the line boundary between two statements.
fn skip_line_comment(s : String, from : Int32) -> Int32 {
  let n = s.length()
  let mut i = from
  while i < n {
    let c = @core.char_at(s, i)
    if c == '\n' || c == '\r' {
      return i
    }
    i += 1
  }
  n
}

///|
/// Skip a `/* ... */` block comment, reporting whether it spanned lines.
///
/// A removed comment that contained a newline must leave a line break behind,
/// or two statements on either side of it would join.
fn skip_block_comment(s : String, from : Int32) -> (Int32, Bool) {
  let n = s.length()
  let mut i = from
  let mut multiline = false
  while i + 1 < n {
    let c = @core.char_at(s, i)
    if c == '\n' {
      multiline = true
    }
    if c == '*' && @core.char_at(s, i + 1) == '/' {
      return (i + 2, multiline)
    }
    i += 1
  }
  (n, true)
}
