// Syntax highlighting for fenced code blocks.
//
// The highlighter is deliberately small and dependency-free: it tokenizes one
// language at a time into `hl-*` spans and the site stylesheet decides the
// colours. Unknown languages are passed through untouched, so a page may use any
// fence tag without losing its code.

///|
/// Keywords, comment markers and quote characters of one language.
priv struct LangSpec {
  keywords : Array[String]
  line_comments : Array[String]
  block_comment : Bool
  quotes : String
  key_colon : Bool
}

///|
/// The language spec for a fence tag, or `None` when it is not supported.
fn spec_for(lang : StringView) -> LangSpec? {
  match lang.to_lower() {
    "moonbit" | "mbt" =>
      Some(LangSpec::{
        keywords: [
          "fn", "let", "mut", "pub", "priv", "async", "type", "struct", "enum", "trait",
          "impl", "match", "if", "else", "while", "for", "in", "return", "break",
          "continue", "true", "false", "raise", "catch", "try", "using", "test",
          "const", "extern", "guard", "is", "as", "self", "init", "not", "deriving",
          "where", "with",
        ],
        line_comments: ["//"],
        block_comment: false,
        quotes: "\"'",
        key_colon: false,
      })
    "rust" | "rs" =>
      Some(LangSpec::{
        keywords: [
          "fn", "let", "mut", "pub", "use", "mod", "struct", "enum", "trait", "impl",
          "match", "if", "else", "while", "for", "in", "return", "break", "continue",
          "true", "false", "self", "Self", "crate", "const", "static", "async", "await",
          "move", "ref", "where", "unsafe", "type", "dyn", "loop", "as", "extern",
        ],
        line_comments: ["//"],
        block_comment: true,
        quotes: "\"",
        key_colon: false,
      })
    "javascript" | "js" | "typescript" | "ts" | "jsx" | "tsx" =>
      Some(LangSpec::{
        keywords: [
          "const", "let", "var", "function", "return", "if", "else", "for", "while",
          "of", "in", "new", "class", "extends", "import", "from", "export", "default",
          "async", "await", "try", "catch", "finally", "throw", "typeof", "instanceof",
          "null", "undefined", "true", "false", "this", "interface", "type", "enum",
          "public", "private", "readonly", "as", "satisfies", "void", "switch", "case",
          "break", "continue",
        ],
        line_comments: ["//"],
        block_comment: true,
        quotes: "\"'`",
        key_colon: false,
      })
    "python" | "py" =>
      Some(LangSpec::{
        keywords: [
          "def", "class", "import", "from", "return", "if", "elif", "else", "for",
          "while", "in", "not", "and", "or", "None", "True", "False", "lambda", "with",
          "as", "try", "except", "finally", "raise", "yield", "pass", "break", "continue",
          "global", "nonlocal", "async", "await", "self",
        ],
        line_comments: ["#"],
        block_comment: false,
        quotes: "\"'",
        key_colon: false,
      })
    "go" | "golang" =>
      Some(LangSpec::{
        keywords: [
          "func", "package", "import", "type", "struct", "interface", "map", "chan",
          "go", "defer", "return", "if", "else", "for", "range", "switch", "case",
          "default", "var", "const", "nil", "true", "false", "select", "break", "continue",
          "fallthrough",
        ],
        line_comments: ["//"],
        block_comment: true,
        quotes: "\"`",
        key_colon: false,
      })
    "c" | "h" | "cpp" | "c++" | "cc" =>
      Some(LangSpec::{
        keywords: [
          "int", "char", "void", "return", "if", "else", "for", "while", "struct",
          "typedef", "const", "static", "unsigned", "signed", "long", "short", "float",
          "double", "sizeof", "switch", "case", "break", "continue", "class", "public",
          "private", "namespace", "template", "typename", "using", "new", "delete",
          "nullptr", "true", "false", "include",
        ],
        line_comments: ["//"],
        block_comment: true,
        quotes: "\"'",
        key_colon: false,
      })
    "bash" | "sh" | "shell" | "zsh" | "console" =>
      Some(LangSpec::{
        keywords: [
          "if", "then", "else", "elif", "fi", "for", "in", "do", "done", "while",
          "case", "esac", "function", "return", "local", "export", "set", "source",
          "exit", "cd", "echo", "mkdir", "rm", "cp", "mv",
        ],
        line_comments: ["#"],
        block_comment: false,
        quotes: "\"'`",
        key_colon: false,
      })
    "json" =>
      Some(LangSpec::{
        keywords: ["true", "false", "null"],
        line_comments: [],
        block_comment: false,
        quotes: "\"",
        key_colon: true,
      })
    "yaml" | "yml" | "toml" | "ini" =>
      Some(LangSpec::{
        keywords: ["true", "false", "null", "yes", "no", "on", "off"],
        line_comments: ["#"],
        block_comment: false,
        quotes: "\"'",
        key_colon: true,
      })
    "css" =>
      Some(LangSpec::{
        keywords: ["important", "media", "supports", "keyframes", "import"],
        line_comments: [],
        block_comment: true,
        quotes: "\"'",
        key_colon: true,
      })
    "diff" =>
      Some(LangSpec::{
        keywords: [],
        line_comments: [],
        block_comment: false,
        quotes: "",
        key_colon: false,
      })
    _ => None
  }
}

// Whether a fence tag is markup rather than a programming language.

///|
fn is_markup(lang : StringView) -> Bool {
  match lang.to_lower() {
    "html" | "htm" | "xml" | "svg" | "vue" | "svelte" => true
    _ => false
  }
}

///|
/// Highlight a code block and return HTML with `hl-*` spans.
///
/// The input is plain code (not escaped). Unknown languages are escaped and
/// returned without spans, so callers can always inject the result.
pub fn highlight_code(code : StringView, lang : StringView) -> String {
  if is_markup(lang) {
    return tokenize_markup(code.to_owned())
  }
  match spec_for(lang) {
    Some(spec) => tokenize_code(code.to_owned(), spec)
    None => @core.html_escape(code)
  }
}

// Highlight every `<pre><code class="language-x">` block of a rendered page.

///|
/// Add syntax highlighting to the fenced code blocks of an HTML document.
///
/// Only blocks that carry a `language-` (or `lang-`) class are touched; plain
/// code blocks and inline code are left exactly as they were.
pub fn highlight_html(html : String) -> String {
  let marker = "<pre><code class=\"language-"
  let short_marker = "<pre><code class=\"lang-"
  let out = StringBuilder(capacity=html.length() + 256)
  let mut pos = 0
  let mut running = true
  while running {
    let long_hit = find_text(html, marker, pos)
    let short_hit = find_text(html, short_marker, pos)
    let hit = match (long_hit, short_hit) {
      (Some(a), Some(b)) => Some(if a <= b { a } else { b })
      (Some(a), None) => Some(a)
      (None, Some(b)) => Some(b)
      (None, None) => None
    }
    match hit {
      None => {
        out.write_string(@core.slice(html, pos, html.length()))
        running = false
      }
      Some(start) => {
        let marker_len = if start == long_hit.unwrap_or(-1) {
          marker.length()
        } else {
          short_marker.length()
        }
        let lang_start = start + marker_len
        match find_text(html, "\"", lang_start) {
          None => {
            out.write_string(@core.slice(html, pos, html.length()))
            running = false
          }
          Some(lang_end) => {
            let lang = @core.slice(html, lang_start, lang_end)
            match find_text(html, ">", lang_end) {
              None => {
                out.write_string(@core.slice(html, pos, html.length()))
                running = false
              }
              Some(tag_end) =>
                match find_text(html, "</code>", tag_end + 1) {
                  None => {
                    out.write_string(@core.slice(html, pos, html.length()))
                    running = false
                  }
                  Some(code_end) => {
                    out.write_string(@core.slice(html, pos, tag_end + 1))
                    let raw = unescape(@core.slice(html, tag_end + 1, code_end))
                    out.write_string(highlight_code(raw, lang))
                    pos = code_end
                  }
                }
            }
          }
        }
      }
    }
  }
  out.to_string()
}

// Decode the entities cmark emits inside a code block.
//
// A single pass is used rather than chained `replace` calls: `replace` rewrites
// only the first match, so a block with two quoted strings kept the second
// `&quot;` escaped and the tokenizer swallowed the rest of the line.

///|
fn unescape(text : StringView) -> String {
  let chars = text.to_array()
  let n = chars.length()
  let out = StringBuilder(capacity=n)
  let mut i = 0
  while i < n {
    if chars[i] == '&' {
      if starts_with(chars, i, "&lt;") {
        out.write_char('<')
        i += 4
      } else if starts_with(chars, i, "&gt;") {
        out.write_char('>')
        i += 4
      } else if starts_with(chars, i, "&quot;") {
        out.write_char('"')
        i += 6
      } else if starts_with(chars, i, "&#39;") {
        out.write_char('\'')
        i += 5
      } else if starts_with(chars, i, "&#x27;") {
        out.write_char('\'')
        i += 6
      } else if starts_with(chars, i, "&amp;") {
        out.write_char('&')
        i += 5
      } else {
        out.write_char('&')
        i += 1
      }
    } else {
      out.write_char(chars[i])
      i += 1
    }
  }
  out.to_string()
}

// Position of an ASCII needle at or after `from`.
//
// Matching ASCII bytes cannot start inside a multi-byte UTF-8 sequence, so only
// slices known to sit on an ASCII boundary are compared.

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

// Tokenize one code block.

///|
fn tokenize_code(text : String, spec : LangSpec) -> String {
  let chars = text.to_array()
  let n = chars.length()
  let out = StringBuilder(capacity=text.length() + 64)
  let mut i = 0
  while i < n {
    let c = chars[i]
    if is_space(c) {
      out.write_char(c)
      i += 1
    } else if comment_at(chars, i, spec.line_comments) {
      let start = i
      while i < n && chars[i] != '\n' {
        i += 1
      }
      write_span(out, "hl-com", chars, start, i)
    } else if spec.block_comment && starts_with(chars, i, "/*") {
      let start = i
      let end = match index_of(chars, "*/", i + 2) {
        Some(j) => (j + 2).min(n)
        None => n
      }
      i = end
      write_span(out, "hl-com", chars, start, end)
    } else if is_quote(c, spec.quotes) {
      let start = i
      let end = scan_string(chars, i)
      i = end
      write_span(out, "hl-str", chars, start, end)
    } else if is_digit(c) {
      let start = i
      while i < n && is_number_char(chars[i]) {
        i += 1
      }
      write_span(out, "hl-num", chars, start, i)
    } else if is_ident_start(c) {
      let start = i
      while i < n && is_ident_char(chars[i]) {
        i += 1
      }
      let word = slice_chars(chars, start, i)
      let mut next = i
      while next < n && chars[next] == ' ' {
        next += 1
      }
      if spec.keywords.contains(word) {
        write_span(out, "hl-kw", chars, start, i)
      } else if spec.key_colon &&
        next < n &&
        (chars[next] == ':' || chars[next] == '=') {
        write_span(out, "hl-attr", chars, start, i)
      } else if next < n && chars[next] == '(' {
        write_span(out, "hl-fn", chars, start, i)
      } else if word.length() > 0 && word[0] >= 'A' && word[0] <= 'Z' {
        write_span(out, "hl-typ", chars, start, i)
      } else {
        write_span(out, "", chars, start, i)
      }
    } else if is_operator(c) {
      let start = i
      while i < n && is_operator(chars[i]) {
        i += 1
      }
      write_span(out, "hl-op", chars, start, i)
    } else {
      write_escaped(out, c)
      i += 1
    }
  }
  out.to_string()
}

// Tokenize a markup block: tags, attribute names, quoted values and comments.

///|
fn tokenize_markup(text : String) -> String {
  let chars = text.to_array()
  let n = chars.length()
  let out = StringBuilder(capacity=text.length() + 64)
  let mut i = 0
  while i < n {
    if starts_with(chars, i, "<!--") {
      let start = i
      let end = match index_of(chars, "-->", i + 4) {
        Some(j) => (j + 3).min(n)
        None => n
      }
      i = end
      write_span(out, "hl-com", chars, start, end)
    } else if chars[i] == '<' {
      let (fragment, next) = tokenize_tag(chars, i)
      out.write_string(fragment)
      i = next
    } else if chars[i] == '&' {
      // Entities were decoded before tokenising, so re-escape the literal.
      write_escaped(out, '&')
      i += 1
    } else {
      write_escaped(out, chars[i])
      i += 1
    }
  }
  out.to_string()
}

// One `<tag attr="value">` run, starting at `<`.

///|
fn tokenize_tag(chars : Array[Char], start : Int32) -> (String, Int32) {
  let n = chars.length()
  let out = StringBuilder(capacity=64)
  out.write_string("&lt;")
  let mut i = start + 1
  if i < n && chars[i] == '/' {
    out.write_char('/')
    i += 1
  }
  let name_start = i
  while i < n && is_tag_char(chars[i]) {
    i += 1
  }
  if i > name_start {
    write_span(out, "hl-tag", chars, name_start, i)
  }
  let mut closed = false
  while i < n && !closed {
    let c = chars[i]
    if c == '>' {
      out.write_string("&gt;")
      i += 1
      closed = true
    } else if c == '"' || c == '\'' {
      let start = i
      let end = scan_string(chars, i)
      i = end
      write_span(out, "hl-str", chars, start, end)
    } else if is_space(c) {
      out.write_char(c)
      i += 1
    } else if c == '=' {
      out.write_string("=")
      i += 1
    } else if is_ident_start(c) {
      let attr_start = i
      while i < n && (is_ident_char(chars[i]) || chars[i] == '-') {
        i += 1
      }
      write_span(out, "hl-attr", chars, attr_start, i)
    } else {
      write_escaped(out, c)
      i += 1
    }
  }
  (out.to_string(), i)
}

// End index of a quoted string starting at `i`, honouring backslash escapes.

///|
fn scan_string(chars : Array[Char], i : Int32) -> Int32 {
  let n = chars.length()
  let quote = chars[i]
  let mut j = i + 1
  let mut done = false
  while j < n && !done {
    if chars[j] == '\\' {
      j += 2
    } else if chars[j] == quote {
      j += 1
      done = true
    } else {
      j += 1
    }
  }
  j.min(n)
}

// Write one token wrapped in a span; an empty class writes plain text.

///|
fn write_span(
  out : StringBuilder,
  class : StringView,
  chars : Array[Char],
  start : Int32,
  end : Int32,
) -> Unit {
  if class == "" {
    for k = start; k < end; k = k + 1 {
      write_escaped(out, chars[k])
    }
    return
  }
  out.write_string("<span class=\"")
  out.write_string(class.to_owned())
  out.write_string("\">")
  for k = start; k < end; k = k + 1 {
    write_escaped(out, chars[k])
  }
  out.write_string("</span>")
}

///|
fn write_escaped(out : StringBuilder, c : Char) -> Unit {
  if c == '<' {
    out.write_string("&lt;")
  } else if c == '>' {
    out.write_string("&gt;")
  } else if c == '&' {
    out.write_string("&amp;")
  } else {
    out.write_char(c)
  }
}

///|
fn slice_chars(chars : Array[Char], start : Int32, end : Int32) -> String {
  let out = StringBuilder(capacity=end - start)
  for i = start; i < end; i = i + 1 {
    out.write_char(chars[i])
  }
  out.to_string()
}

///|
fn starts_with(chars : Array[Char], i : Int32, prefix : StringView) -> Bool {
  let target = prefix.to_array()
  if i + target.length() > chars.length() {
    return false
  }
  for k = 0; k < target.length(); k = k + 1 {
    if chars[i + k] != target[k] {
      return false
    }
  }
  true
}

///|
fn index_of(chars : Array[Char], needle : StringView, from : Int32) -> Int32? {
  let target = needle.to_array()
  if target.length() == 0 {
    return Some(from)
  }
  let mut i = from
  while i + target.length() <= chars.length() {
    if starts_with(chars, i, needle) {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
fn comment_at(chars : Array[Char], i : Int32, prefixes : Array[String]) -> Bool {
  for prefix in prefixes {
    if starts_with(chars, i, prefix) {
      return true
    }
  }
  false
}

///|
fn is_quote(c : Char, quotes : String) -> Bool {
  for q in quotes {
    if c == q {
      return true
    }
  }
  false
}

///|
fn is_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r'
}

///|
fn is_letter(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn is_ident_start(c : Char) -> Bool {
  is_letter(c) || c == '_' || c == '$' || c == '@'
}

///|
fn is_ident_char(c : Char) -> Bool {
  is_letter(c) || is_digit(c) || c == '_' || c == '$' || c == '@'
}

///|
fn is_tag_char(c : Char) -> Bool {
  is_letter(c) || is_digit(c) || c == '-' || c == ':' || c == '_'
}

///|
fn is_number_char(c : Char) -> Bool {
  is_digit(c) || is_letter(c) || c == '.' || c == '_' || c == 'x' || c == '+'
}

///|
fn is_operator(c : Char) -> Bool {
  c == '+' ||
  c == '-' ||
  c == '*' ||
  c == '/' ||
  c == '%' ||
  c == '=' ||
  c == '<' ||
  c == '>' ||
  c == '!' ||
  c == '&' ||
  c == '|' ||
  c == '^' ||
  c == '~' ||
  c == '?' ||
  c == ':'
}
