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
/// Whether a path is absolute: a leading `/`, a Windows drive (`C:`), or a
/// UNC path (`//server`). Used to resolve a `--config` override against the
/// site root only when it is actually relative.
pub fn is_absolute(path : StringView) -> Bool {
  let p = normalize_slashes(path)
  p.has_prefix("/") || (p.length() >= 2 && p[1] == ':')
}

///|
/// Remove trailing slashes, keeping a lone `/`.
///
/// Site URLs are joined with page URLs, and every page URL starts with `/`: a
/// `site.url` of `https://example.com/` would otherwise produce
/// `https://example.com//about/` in the sitemap, the feed and `canonical`.
pub fn strip_trailing_slash(text : StringView) -> String {
  let mut end = text.length()
  while end > 1 && text[end - 1] == '/' {
    end = end - 1
  }
  text[0:end].to_owned()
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
/// Return the dotted extension of a path, or an empty string. A leading dot
/// names a hidden file (`.gitignore`), not an extension.
pub fn extname(path : StringView) -> String {
  let name = basename(path)
  match rfind(name, ".") {
    Some(i) if i > 0 => slice(name, i, name.length()).to_lower()
    _ => ""
  }
}

///|
/// Remove the final extension from a path. Like `extname`, a leading dot only
/// is kept and a dot in a directory segment is not an extension.
pub fn strip_ext(path : StringView) -> String {
  let p = normalize_slashes(path)
  let name = basename(p)
  match rfind(name, ".") {
    Some(i) if i > 0 => slice(p, 0, p.length() - (name.length() - i))
    _ => p
  }
}

///|
/// Drop `.` and empty segments so two paths can be compared segment by segment.
///
/// `..` is kept: resolving it needs a base directory this layer does not have.
pub fn collapse_dots(path : StringView) -> String {
  let parts : Array[String] = []
  for part in normalize_slashes(path).split("/") {
    if part == "" || part == "." {
      continue
    }
    parts.push(part.to_owned())
  }
  parts.join("/")
}

///|
/// Turn a relative source path into a canonical site URL.
///
/// The final segment decides the shape: `index.html` becomes the directory
/// URL (`blog/index.html` → `/blog/`), a file such as `assets/logo.png` keeps
/// its extension and gets no trailing slash, and anything else is treated as a
/// directory and ends in `/`. Leading `./` segments are ignored.
pub fn to_url(path : StringView) -> String {
  let mut p = normalize_slashes(path)
  while p.has_prefix("./") {
    p = slice(p, 2, p.length())
  }
  let name = basename(p)
  let body = if name == "index.html" || name == "index.htm" {
    match rfind(p, "/") {
      Some(i) => if i == 0 { "" } else { slice(p, 0, i) }
      None => ""
    }
  } else {
    p
  }
  let rooted = if body == "" {
    "/"
  } else if body.has_prefix("/") {
    body
  } else {
    "/\{body}"
  }
  if rooted == "/" || rooted.has_suffix("/") || extname(rooted) != "" {
    rooted
  } else {
    "\{rooted}/"
  }
}
