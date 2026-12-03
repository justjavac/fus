// Json is the universal value type of the builder. Front matter, data files,
// template contexts, the cache manifest and generated feeds all use it.

///|
/// Build a JSON string value.
pub fn jstr(s : StringView) -> Json {
  Json::string(s.to_owned())
}

///|
/// Build a JSON boolean value.
pub fn jbool(b : Bool) -> Json {
  Json::boolean(b)
}

///|
/// Build a JSON number value.
pub fn jnum(n : Double) -> Json {
  Json::number(n)
}

///|
/// Build a JSON object from key/value pairs, retaining insertion order.
pub fn jobj(entries : Array[(String, Json)]) -> Json {
  let map : Map[String, Json] = Map([])
  for (key, value) in entries {
    map.set(key, value)
  }
  Json::object(map)
}

///|
/// Build a JSON array from values.
pub fn jarr(items : Array[Json]) -> Json {
  Json::array(items)
}

///|
/// Read a key from a JSON object, returning null for other kinds.
/// 
/// Use `get_path` for dotted and indexed paths.
pub fn get(value : Json, key : StringView) -> Json {
  match value {
    Json::Object(map) =>
      match map.get(key.to_owned()) {
        Some(found) => found
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
/// Read a dotted JSON path such as `site.author.name` or `posts.0.title`.
/// 
/// Numeric segments index arrays. Any missing segment returns null, which
/// keeps template lookups total.
pub fn get_path(value : Json, path : StringView) -> Json {
  let mut current = value
  for part in path.split(".") {
    let key = part.to_owned()
    if key == "" {
      continue
    }
    current = match current {
      Json::Object(_) => get(current, key)
      Json::Array(items) =>
        match parse_int(key) {
          Some(i) if i >= 0 && i < items.length() => items[i]
          _ => Json::null()
        }
      _ => Json::null()
    }
    if current == Json::null() {
      return Json::null()
    }
  }
  current
}

///|
/// Return a copy of an object with one key replaced or added.
/// 
/// Non-object inputs are converted to a fresh object so context building never
/// needs a mutable binding.
pub fn set(value : Json, key : String, item : Json) -> Json {
  // Copy instead of mutating: `set(ctx, "site", ctx)` is a common pattern in the
  // build pipeline, and sharing the map would create a self-referential value
  // that any deep copy (template engines, JSON serialisation) cannot survive.
  let result : Map[String, Json] = Map([])
  match value {
    Json::Object(existing) =>
      for k, v in existing {
        result.set(k, v)
      }
    _ => ()
  }
  result.set(key, item)
  Json::object(result)
}

///|
/// Deep merge used for layout data, global data and page front matter.
/// Values from `extra` win; objects are merged recursively.
pub fn merge(base : Json, extra : Json) -> Json {
  match (base, extra) {
    (Json::Object(left), Json::Object(right)) => {
      let result : Map[String, Json] = Map([])
      for (key, value) in left {
        result.set(key, value)
      }
      for (key, value) in right {
        let merged = match result.get(key) {
          Some(old) => merge(old, value)
          None => value
        }
        result.set(key, merged)
      }
      Json::object(result)
    }
    _ => extra
  }
}

///|
/// Convert a JSON value to a plain string, using its representation for scalars.
pub fn as_str(value : Json) -> String {
  match value {
    Json::String(s) => s
    _ => display(value)
  }
}

///|
/// Convert a JSON number or numeric string to an integer, or zero.
pub fn as_int(value : Json) -> Int32 {
  match value {
    Json::Number(n, ..) => n.to_int()
    Json::String(s) =>
      match parse_int(s) {
        Some(i) => i
        None => 0
      }
    _ => 0
  }
}

///|
/// Interpret a JSON value with template-style truthiness.
pub fn as_bool(value : Json) -> Bool {
  match value {
    Json::True => true
    Json::False => false
    Json::String(s) => s != "" && s != "false" && s != "0"
    Json::Number(n, ..) => n != 0.0
    _ => false
  }
}

///|
/// Return the array inside a JSON value, or an empty array.
pub fn as_array(value : Json) -> Array[Json] {
  match value {
    Json::Array(items) => items
    _ => []
  }
}

///|
/// List the keys of a JSON object in insertion order.
pub fn keys(value : Json) -> Array[String] {
  match value {
    Json::Object(map) => {
      let result : Array[String] = []
      for (key, _) in map {
        result.push(key)
      }
      result
    }
    _ => []
  }
}

///|
/// Render a JSON value as human-readable template text.
pub fn display(value : Json) -> String {
  match value {
    Json::String(s) => s
    Json::Null => ""
    Json::True => "true"
    Json::False => "false"
    Json::Number(n, ..) =>
      if n == n.to_int().to_double() {
        "\{n.to_int()}"
      } else {
        @json.Json::stringify(@json.Json::number(n))
      }
    _ => @json.Json::stringify(value)
  }
}

///|
/// Apply template truthiness, treating "false" and "0" strings as false.
pub fn truthy(value : Json) -> Bool {
  match value {
    Json::Null => false
    Json::True => true
    Json::False => false
    Json::Number(n, ..) => n != 0.0
    Json::String(s) => s != "" && s != "false" && s != "0"
    Json::Array(items) => items.length() > 0
    Json::Object(map) => map.length() > 0
  }
}

///|
/// Parse a scalar from YAML/front matter, keeping dates and versions as strings.
pub fn scalar(raw : StringView) -> Json {
  let s = raw.trim()
  if s.length() == 0 || s == "~" || s == "null" || s == "Null" || s == "NULL" {
    return Json::null()
  }
  if s == "true" || s == "True" || s == "TRUE" || s == "yes" || s == "on" {
    return Json::boolean(true)
  }
  if s == "false" || s == "False" || s == "FALSE" || s == "no" || s == "off" {
    return Json::boolean(false)
  }
  let first = char_at(s, 0)
  if first == '"' || first == '\'' {
    let unquoted = trim_quotes(s)
    if first == '"' {
      return Json::string(unescape(unquoted))
    }
    return Json::string(unquoted)
  }
  if first == '[' && s.has_suffix("]") {
    let inner = slice(s, 1, s.length() - 1)
    let items : Array[Json] = []
    for part in split_top_level(inner, ',') {
      if trim(part) != "" {
        items.push(scalar(part))
      }
    }
    return Json::array(items)
  }
  if first == '{' && s.has_suffix("}") {
    let inner = slice(s, 1, s.length() - 1)
    let entries : Array[(String, Json)] = []
    for part in split_top_level(inner, ',') {
      match split_once(part, ':') {
        Some((k, v)) => entries.push((trim_quotes(k), scalar(v)))
        None => ()
      }
    }
    return jobj(entries)
  }
  let numeric = s.to_owned().replace_all(old="_", new="")
  match parse_double(numeric) {
    Some(n) => Json::number(n, repr=numeric)
    None => Json::string(s.to_owned())
  }
}

///|
/// Split on a delimiter that is not nested in quotes or brackets.
pub fn split_top_level(s : StringView, delimiter : Char) -> Array[String] {
  let result : Array[String] = []
  let buf = StringBuilder(capacity=s.length())
  let mut depth = 0
  let mut quote : Char? = None
  let mut escaped = false
  for c in s {
    if escaped {
      buf.write_char(c)
      escaped = false
      continue
    }
    if c == '\\' && quote is Some(_) {
      buf.write_char(c)
      escaped = true
      continue
    }
    if quote is Some(q) {
      buf.write_char(c)
      if c == q {
        quote = None
      }
      continue
    }
    if c == '"' || c == '\'' {
      quote = Some(c)
      buf.write_char(c)
      continue
    }
    if c == '[' || c == '{' || c == '(' {
      depth += 1
    } else if c == ']' || c == '}' || c == ')' {
      depth -= 1
    }
    if c == delimiter && depth == 0 {
      result.push(buf.to_string())
      buf.reset()
    } else {
      buf.write_char(c)
    }
  }
  result.push(buf.to_string())
  result
}

///|
/// Split at the first delimiter outside quotes, returning both halves.
pub fn split_once(s : StringView, delimiter : Char) -> (String, String)? {
  let mut quote : Char? = None
  let mut depth = 0
  let chars = s.to_array()
  for i = 0; i < chars.length(); i = i + 1 {
    let c = chars[i]
    if quote is Some(q) {
      if c == q {
        quote = None
      }
      continue
    }
    if c == '"' || c == '\'' {
      quote = Some(c)
      continue
    }
    if c == '[' || c == '{' {
      depth += 1
    } else if c == ']' || c == '}' {
      depth -= 1
    } else if c == delimiter && depth == 0 {
      return Some((slice(s, 0, i), slice(s, i + 1, s.length())))
    }
  }
  None
}

// Decode backslash escapes in a scalar.

///|
fn unescape(s : StringView) -> String {
  s
  .replace_all(old="\\n", new="\n")
  .replace_all(old="\\t", new="\t")
  .replace_all(old="\\\"", new="\"")
  .to_owned()
}
