// Path handling. Every path in the pipeline uses forward slashes, so Windows
// input is normalized before anything else looks at it.

///|
/// Join a base path and a relative name using forward slashes.
pub fn join_path(base : String, name : StringView) -> String {
  let tail = name.trim()
  if tail.length() == 0 {
    return base
  }
  if base == "" || base == "." {
    return tail.to_owned()
  }
  if tail[0] == '/' {
    return "\{base}\{tail}"
  }
  if base.has_suffix("/") {
    return "\{base}\{tail}"
  }
  "\{base}/\{tail}"
}

///|
/// Convert Windows separators to forward slashes.
pub fn normalize_slashes(path : StringView) -> String {
  path.replace_all(old="\\", new="/").to_owned()
}

///|
/// Return the parent directory portion of a path.
pub fn dirname(path : StringView) -> String {
  let p = normalize_slashes(path)
  match rfind(p, "/") {
    Some(i) => if i == 0 { "/" } else { slice(p, 0, i) }
    None => "."
  }
}

///|
/// Return the final component of a path.
pub fn basename(path : StringView) -> String {
  let p = normalize_slashes(path)
  match rfind(p, "/") {
    Some(i) => slice(p, i + 1, p.length())
    None => p
  }
}

///|
/// Return the dotted extension of a path, or an empty string.
pub fn extname(path : StringView) -> String {
  let name = basename(path)
  match rfind(name, ".") {
    Some(i) => slice(name, i, name.length()).to_lower()
    None => ""
  }
}

///|
/// Remove the final extension from a path.
pub fn strip_ext(path : StringView) -> String {
  let p = normalize_slashes(path)
  match rfind(p, ".") {
    Some(i) => slice(p, 0, i)
    None => p
  }
}

///|
/// Turn a relative source path into a canonical site URL.
pub fn to_url(path : StringView) -> String {
  let p = normalize_slashes(path)
    .replace_all(old="/index.html", new="/")
    .replace_all(old="/index.htm", new="/")
  let with_slash = if p.has_prefix("/") { p } else { "/\{p}" }
  if with_slash == "/" {
    "/"
  } else if with_slash.has_suffix("/") {
    with_slash
  } else {
    "\{with_slash}/"
  }
}
