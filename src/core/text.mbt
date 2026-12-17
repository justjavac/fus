// String and numeric helpers shared by every stage of the build.

///|
/// Check whether a string starts with a prefix.
pub fn has_prefix(s : String, prefix : StringView) -> Bool {
  s.has_prefix(prefix)
}

///|
/// Check whether a string ends with a suffix.
pub fn has_suffix(s : String, suffix : StringView) -> Bool {
  s.has_suffix(suffix)
}

///|
/// Trim ASCII whitespace from both ends and return an owned string.
pub fn trim(s : StringView) -> String {
  s.trim().to_owned()
}

///|
/// Trim ASCII whitespace from the end only, keeping leading indentation.
///
/// Theme slots are HTML fragments placed at a known indentation; a file ends
/// with a newline the layout already provides, so only the end is trimmed.
pub fn trim_end(s : StringView) -> String {
  let mut end = s.length()
  while end > 0 {
    let c = s[end - 1]
    if c == ' ' || c == '\n' || c == '\t' || c == '\r' {
      end = end - 1
    } else {
      break
    }
  }
  s[0:end].to_owned()
}

///|
/// Compare two strings character by character.
///
/// `String::compare` orders the shorter string first, which is fine for
/// equality but wrong for paths and titles: `index.md` would sort before
/// `blog/index.md`, and `Third Post` before `Second Post`. Build order reaches
/// the sitemap, the feeds and the cache key, so it has to be the obvious
/// lexicographic one.
pub fn compare_lex(a : StringView, b : StringView) -> Int32 {
  let limit = if a.length() < b.length() { a.length() } else { b.length() }
  let mut i = 0
  while i < limit {
    let ca = a[i]
    let cb = b[i]
    if ca < cb {
      return -1
    }
    if ca > cb {
      return 1
    }
    i = i + 1
  }
  if a.length() < b.length() {
    -1
  } else if a.length() > b.length() {
    1
  } else {
    0
  }
}

///|
/// Return a substring using code-unit indices, the same unit
/// `String::length()` counts. Indices must be within bounds.
pub fn slice(s : StringView, start : Int32, end : Int32) -> String {
  s[start:end].to_owned()
}

///|
/// Find `needle` in `text` at or after `from`.
///
/// Returns `None` when `from` is past the end or the needle does not occur.
/// Shared by the scanners in `minify`, `check`, `markdown` and `highlight` so
/// they agree on the boundary case.
pub fn find_from(
  text : StringView,
  needle : StringView,
  from : Int32,
) -> Int32? {
  if from < 0 || from > text.length() {
    return None
  }
  match text[from:text.length()].find(needle) {
    Some(at) => Some(from + at)
    None => None
  }
}

///|
/// Whether `text` has `needle` starting exactly at character index `at`.
pub fn starts_at(text : StringView, at : Int32, needle : StringView) -> Bool {
  if at < 0 || at + needle.length() > text.length() {
    false
  } else {
    text[at:at + needle.length()] == needle
  }
}

///|
/// Last occurrence of a substring, implemented with StringView::find so
/// it also works for multi-byte Unicode separators.
pub fn rfind(s : StringView, needle : StringView) -> Int32? {
  if needle.length() == 0 {
    return Some(s.length())
  }
  let mut result : Int32? = None
  let mut offset = 0
  while offset + needle.length() <= s.length() {
    match s[offset:s.length()].find(needle) {
      Some(i) => {
        result = Some(offset + i)
        // Advance by one, not by the needle length: `rfind("aaa", "aa")`
        // must report the overlapping match at index 1.
        offset = offset + i + 1
      }
      None => break
    }
  }
  result
}

///|
/// Check whether any character of a set occurs in the input.
pub fn has_any(s : StringView, chars : StringView) -> Bool {
  s.iter().any(fn(c) { chars.iter().any(fn(x) { x == c }) })
}

///|
/// Read digits as an integer, ignoring any non-digit character; a `-`
/// anywhere in the input negates the result. For strict validation use
/// `parse_int`.
pub fn to_int(s : StringView) -> Int32 {
  let mut n = 0
  let mut negative = false
  for c in s {
    if c == '-' {
      negative = true
    } else if c >= '0' && c <= '9' {
      n = n * 10 + (c.to_int() - '0'.to_int())
    }
  }
  if negative {
    -n
  } else {
    n
  }
}

///|
/// Parse an optionally signed decimal integer.
pub fn parse_int(s : StringView) -> Int32? {
  let t = s.trim()
  if t.length() == 0 {
    return None
  }
  let mut n = 0
  let mut negative = false
  let mut seen = false
  for c in t {
    if (c == '-' || c == '+') && !seen {
      negative = c == '-'
    } else if c >= '0' && c <= '9' {
      n = n * 10 + (c.to_int() - '0'.to_int())
      seen = true
    } else {
      return None
    }
  }
  if seen {
    Some(if negative { -n } else { n })
  } else {
    None
  }
}

///|
/// Parse a decimal or floating point number, rejecting trailing junk.
pub fn parse_double(s : StringView) -> Double? {
  let t = s.trim()
  if !has_any(t, "0123456789") {
    return None
  }
  let chars = t.to_array()
  let mut i = 0
  let mut sign = 1.0
  if chars.length() > 0 && (chars[0] == '-' || chars[0] == '+') {
    if chars[0] == '-' {
      sign = -1.0
    }
    i += 1
  }
  let mut value = 0.0
  let mut digits = 0
  while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
    value = value * 10.0 + (chars[i].to_int() - '0'.to_int()).to_double()
    digits += 1
    i += 1
  }
  if i < chars.length() && chars[i] == '.' {
    i += 1
    let mut scale = 0.1
    while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
      value += (chars[i].to_int() - '0'.to_int()).to_double() * scale
      scale *= 0.1
      digits += 1
      i += 1
    }
  }
  if digits == 0 || i < chars.length() {
    return None
  }
  Some(sign * value)
}

///|
/// Return the character at a UTF-16 code-unit index.
///
/// Indexes are code units, the same unit `String::length()` counts, so
/// `char_at(s, i)` and `s[a:b]` agree on non-ASCII text. The lookup is O(1);
/// the previous implementation called `to_array()` on every access, which made
/// any per-character loop quadratic (a 30-page site spent 12 s in `minify`).
///
/// An index past the end panics, like ordinary indexing. An index that lands on
/// the second half of a surrogate pair (only possible when a caller steps
/// through an emoji one code unit at a time) returns U+FFFD instead, so a blind
/// scan cannot crash a build.
pub fn char_at(s : StringView, index : Int32) -> Char {
  match s.get_char(index) {
    Some(c) => c
    None =>
      if index < 0 || index >= s.length() {
        s.to_array()[index]
      } else {
        '\u{FFFD}'
      }
  }
}

///|
/// Remove one pair of matching single or double quotes.
pub fn trim_quotes(s : StringView) -> String {
  let t = s.trim()
  if t.length() >= 2 {
    let first = t[0]
    let last = t[t.length() - 1]
    if (first == '"' && last == '"') || (first == '\'' && last == '\'') {
      return slice(t, 1, t.length() - 1)
    }
  }
  t.to_owned()
}

///|
/// Split text into lines without keeping the trailing empty line of a
/// newline-terminated document.
pub fn lines(text : StringView) -> Array[String] {
  let result : Array[String] = []
  for part in text.split("\n") {
    let line = part.to_owned()
    if line.has_suffix("\r") {
      result.push(slice(line, 0, line.length() - 1))
    } else {
      result.push(line)
    }
  }
  if result.length() > 0 && result[result.length() - 1] == "" {
    ignore(result.remove(result.length() - 1))
  }
  result
}

///|
/// Escape text for use in HTML element content.
pub fn html_escape(s : StringView) -> String {
  if !has_any(s, "<>&\"'") {
    return s.to_owned()
  }
  let buf = StringBuilder(capacity=s.length())
  for c in s {
    match c {
      '<' => buf.write_string("&lt;")
      '>' => buf.write_string("&gt;")
      '&' => buf.write_string("&amp;")
      '"' => buf.write_string("&quot;")
      '\'' => buf.write_string("&#39;")
      _ => buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
/// Escape text for use inside a quoted HTML attribute.
pub fn attr_escape(s : StringView) -> String {
  html_escape(s)
}

///|
/// Stable heading slugs. ASCII words are lower-cased; non-ASCII characters are
/// kept so Chinese and other headings do not all collapse to `section-N`.
pub fn slugify(s : StringView) -> String {
  let buf = StringBuilder(capacity=s.length())
  let mut dashed = false
  let mut written = 0
  for c in s.to_lower() {
    let is_word = (c >= 'a' && c <= 'z') ||
      (c >= '0' && c <= '9') ||
      c == '_' ||
      c.to_int() > 127
    if is_word {
      buf.write_char(c)
      written += 1
      dashed = false
    } else if !dashed && written > 0 {
      buf.write_char('-')
      written += 1
      dashed = true
    }
  }
  let out = buf.to_string()
  if out.has_suffix("-") {
    slice(out, 0, out.length() - 1)
  } else {
    out
  }
}

///|
/// Escape `<`, `>` and `&` as JSON unicode escapes so a JSON document can sit
/// inside a `<script>` element without closing the tag early. Whoever parses
/// the block decodes them back to the original characters.
pub fn escape_script_json(s : StringView) -> String {
  s
  .replace_all(old="<", new="\\u003c")
  .replace_all(old=">", new="\\u003e")
  .replace_all(old="&", new="\\u0026")
  .to_owned()
}

///|
/// 64-bit FNV-1a over raw bytes, rendered as 16 lowercase hex digits.
///
/// Snapshot hashing uses this directly so binary assets (images, fonts) hash
/// their real content instead of failing a UTF-8 decode and collapsing to the
/// empty-string hash.
pub fn hash_bytes(bytes : Bytes) -> String {
  let mut h : UInt64 = 14695981039346656037UL
  for b in bytes {
    h = (h ^ b.to_uint64()) * 1099511628211UL
  }
  let buf = StringBuilder(capacity=16)
  let digits = [
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f',
  ]
  for shift in [60, 56, 52, 48, 44, 40, 36, 32, 28, 24, 20, 16, 12, 8, 4, 0] {
    let nib = (h >> shift) & 0xfUL
    buf.write_char(digits[nib.to_int()])
  }
  buf.to_string()
}

///|
/// 64-bit FNV-1a, used for content hashes in the incremental cache.
pub fn hash(s : StringView) -> String {
  hash_bytes(@utf8.encode(s))
}

// Read one date field without slicing past a malformed or short input.

///|
fn date_part(
  s : StringView,
  start : Int32,
  end : Int32,
  fallback : String,
) -> String {
  if s.length() >= end {
    slice(s, start, end)
  } else {
    fallback
  }
}

///|
/// Human-readable timestamp, using only lexical parsing so the builder
/// stays locale-independent.
pub fn format_date(value : StringView, format : StringView) -> String {
  let s = value.trim()
  let date = if s.length() >= 10 { slice(s, 0, 10) } else { s.to_owned() }
  let time = if s.length() >= 19 && (s[10] == 'T' || s[10] == ' ') {
    slice(s, 11, 19)
  } else {
    "00:00:00"
  }
  let year = date_part(date, 0, 4, "0000")
  let month = date_part(date, 5, 7, "01")
  let day = date_part(date, 8, 10, "01")
  let hour = slice(time, 0, 2)
  let minute = slice(time, 3, 5)
  let second = slice(time, 6, 8)
  match format.to_owned() {
    "long" => "\{year}年\{to_int(month)}月\{to_int(day)}日"
    "zh" => "\{year}年\{to_int(month)}月\{to_int(day)}日"
    "en" => "\{month_name(month)} \{to_int(day)}, \{year}"
    "short" => date
    "YY" => slice(year, 2, 4)
    "MMM" => month_name(month)
    "time" => time
    "iso" => date
    "rfc822" => "\{day} \{month_name(month)} \{year}"
    "full" => "\{date} \{time}"
    other =>
      other
      .replace_all(old="YYYY", new=year)
      .replace_all(old="yyyy", new=year)
      .replace_all(old="MM", new=month)
      .replace_all(old="DD", new=day)
      .replace_all(old="dd", new=day)
      .replace_all(old="HH", new=hour)
      .replace_all(old="mm", new=minute)
      .replace_all(old="SS", new=second)
  }
}

// Map a numeric month to its English abbreviation.

///|
fn month_name(month : StringView) -> String {
  match month.to_owned() {
    "01" => "Jan"
    "02" => "Feb"
    "03" => "Mar"
    "04" => "Apr"
    "05" => "May"
    "06" => "Jun"
    "07" => "Jul"
    "08" => "Aug"
    "09" => "Sep"
    "10" => "Oct"
    "11" => "Nov"
    "12" => "Dec"
    _ => "Jan"
  }
}
