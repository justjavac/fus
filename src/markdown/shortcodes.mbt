// Hugo-style shortcodes, expanded before the template engine sees a page.
//
// `{{< name key="value" >}}` is a short call; `{{< note >}}...{{< /note >}}`
// passes a Markdown body. Shortcodes are expanded outside code fences, inline
// code and `{% raw %}` blocks, so a docs page can show the syntax verbatim.

///|
/// A shortcode receives its attributes and its Markdown body (empty for a
/// self-closing call) and returns trusted HTML.
pub type ShortcodeFn = (Map[String, String], String) -> String

///|
/// A registry of shortcodes, keyed by name.
pub struct ShortcodeRegistry {
  shortcodes : Map[String, ShortcodeFn]
}

///|
/// An empty registry.
pub fn ShortcodeRegistry::new() -> ShortcodeRegistry {
  ShortcodeRegistry::{ shortcodes: Map([]), }
}

///|
/// A registry with `toc`, `note`, `warning`, `tip`, `figure` and `details`.
pub fn ShortcodeRegistry::builtin() -> ShortcodeRegistry {
  let registry = ShortcodeRegistry::new()
  registry.register("toc", fn(_attrs, _body) { "<!--fus-toc-->" })
  for name in ["note", "warning", "tip"] {
    let kind = name
    registry.register(name, fn(_attrs, body) {
      "<aside class=\"admonition \{kind}\">\{render_plain(body)}</aside>"
    })
  }
  registry.register("figure", fn(attrs, _body) {
    let src = @core.html_escape(attr(attrs, "src"))
    let alt = @core.html_escape(attr(attrs, "alt"))
    let caption = attr(attrs, "caption")
    if caption == "" {
      "<figure><img src=\"\{src}\" alt=\"\{alt}\"></figure>"
    } else {
      "<figure><img src=\"\{src}\" alt=\"\{alt}\"><figcaption>\{render_plain(caption)}</figcaption></figure>"
    }
  })
  registry.register("details", fn(attrs, body) {
    let summary = @core.html_escape(attr(attrs, "summary"))
    "<details><summary>\{summary}</summary>\{render_plain(body)}</details>"
  })
  registry
}

///|
/// Add or replace a shortcode.
pub fn ShortcodeRegistry::register(
  self : ShortcodeRegistry,
  name : StringView,
  shortcode : ShortcodeFn,
) -> Unit {
  self.shortcodes.set(name.to_owned(), shortcode)
}

///|
/// Expand every known shortcode in `text`. Unknown names are left in place.
pub fn ShortcodeRegistry::expand(
  self : ShortcodeRegistry,
  text : StringView,
) -> String {
  let ranges = protected_ranges(text)
  let out = StringBuilder(capacity=text.length())
  let mut i = 0
  let n = text.length()
  while true {
    let at = match @core.find_from(text, "{{<", i) {
      Some(pos) => pos
      None => {
        if i < n {
          out.write_string(@core.slice(text, i, n))
        }
        break
      }
    }
    if is_protected(at, ranges) {
      out.write_string(@core.slice(text, i, at + 3))
      i = at + 3
      continue
    }
    if at > i {
      out.write_string(@core.slice(text, i, at))
    }
    let close = match @core.find_from(text, ">}}", at + 3) {
      Some(pos) => pos
      None => {
        out.write_string("{{<")
        i = at + 3
        continue
      }
    }
    let inner = @core.trim(@core.slice(text, at + 3, close))
    let (name, attrs) = parse_tag(inner)
    let shortcode = self.shortcodes.get(name)
    if shortcode is None {
      out.write_string(@core.slice(text, at, close + 3))
      i = close + 3
      continue
    }
    let mut body = ""
    let mut after = close + 3
    if paired(name) {
      let ending = "{{< /" + name + " >}}"
      match @core.find_from(text, ending, after) {
        Some(body_end) => {
          body = @core.slice(text, after, body_end)
          after = body_end + ending.length()
        }
        None => ()
      }
    }
    match shortcode {
      Some(render) => out.write_string(render(attrs, body))
      None => ()
    }
    i = after
  }
  out.to_string()
}

// Attributes are `key="value"` or `key='value'` pairs after the name. Unquoted
// values are accepted too, which makes `src=logo.png` work in a short call.

///|
fn parse_tag(inner : StringView) -> (String, Map[String, String]) {
  let attrs : Map[String, String] = Map([])
  let mut name = ""
  let mut first = true
  for token in split_tokens(inner) {
    if first {
      name = token
      first = false
      continue
    }
    let eq = match @core.find_from(token, "=", 0) {
      Some(at) => at
      None => continue
    }
    let key = @core.trim(@core.slice(token, 0, eq))
    let value = @core.trim(@core.slice(token, eq + 1, token.length()))
    let unquoted = if value.length() >= 2 &&
      (
        (value.has_prefix("\"") && value.has_suffix("\"")) ||
        (value.has_prefix("'") && value.has_suffix("'"))
      ) {
      @core.slice(value, 1, value.length() - 1)
    } else {
      value
    }
    attrs.set(key, unquoted)
  }
  (name, attrs)
}

///|
fn attr(attrs : Map[String, String], key : StringView) -> String {
  match attrs.get(key.to_owned()) {
    Some(value) => value
    None => ""
  }
}

///|
fn paired(name : StringView) -> Bool {
  name == "note" || name == "warning" || name == "tip" || name == "details"
}

// Split on runs of whitespace, keeping quoted attribute values together.

///|
fn split_tokens(text : StringView) -> Array[String] {
  let tokens : Array[String] = []
  let mut start = -1
  let mut quote : Char? = None
  let mut i = 0
  while i < text.length() {
    let c = @core.char_at(text, i)
    match quote {
      Some(q) => if c == q { quote = None }
      None =>
        if c == '"' || c == '\'' {
          quote = Some(c)
        } else if is_space(c) && start >= 0 {
          tokens.push(@core.slice(text, start, i))
          start = -1
        } else if !is_space(c) && start < 0 {
          start = i
        }
    }
    i += 1
  }
  if start >= 0 {
    tokens.push(@core.slice(text, start, text.length()))
  }
  tokens
}

///|
fn is_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r'
}
