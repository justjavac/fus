// Filesystem helpers. Everything here is async and native-only.

///|
/// Ensure a directory (and all parents) exists. Handles Windows drive prefixes.
pub async fn ensure_dir(path : StringView) -> Unit {
  let normalized = normalize_slashes(path)
  if normalized == "" || normalized == "." || @fs.exists(normalized) {
    return
  }
  let absolute = normalized.has_prefix("/") ||
    (normalized.length() > 1 && normalized[1] == ':')
  let parts = normalized.split("/")
  let acc = StringBuilder(capacity=normalized.length())
  let mut first = true
  for part in parts {
    let seg = part.to_owned()
    if seg == "" {
      continue
    }
    if first && seg.has_suffix(":") {
      acc.write_string(seg)
      first = false
      continue
    }
    if !acc.is_empty() {
      acc.write_string("/")
    } else if absolute {
      acc.write_string("/")
    }
    acc.write_string(seg)
    let dir = acc.to_string()
    if !@fs.exists(dir) {
      @fs.mkdir(dir)
    }
    first = false
  }
}

///|
/// Write a file only when its content actually changed.
/// Returns true when a write happened.
pub async fn write_if_changed(path : StringView, content : String) -> Bool {
  if @fs.exists(path) {
    let old = @fs.read_text(path) catch { _ => "" }
    if old == content {
      return false
    }
  }
  ensure_dir(dirname(path))
  @fs.write_text(path, content)
  true
}

///|
/// Read a UTF-8 file, returning a fallback when it cannot be read.
pub async fn read_text_or(path : StringView, fallback : String) -> String {
  @fs.read_text(path) catch {
    _ => fallback
  }
}

///|
/// Walk a directory tree and return every regular file, relative to `base`.
///
/// Results are sorted so build output is deterministic. `exclude` receives a
/// full path (normalized to forward slashes) and prunes whole subtrees as well
/// as single files: a site whose `srcDir` is the site root keeps its config
/// file and `static` folder next to its pages, and both must stay out of the
/// content scan.
pub async fn collect_files(
  base : String,
  exclude : (String) -> Bool,
) -> Array[String] {
  let result : Array[String] = []
  if !@fs.exists(base) {
    return result
  }
  @fs.walk(
    base,
    async fn(dir, files) {
      let base_norm = normalize_slashes(base)
      for name in files {
        let full = normalize_slashes(join_path(dir, name))
        if exclude(full) {
          continue
        }
        if @fs.kind(full) != Regular {
          continue
        }
        let relative = if full.has_prefix(base_norm) {
          let tail = slice(full, base_norm.length(), full.length())
          if tail.has_prefix("/") {
            slice(tail, 1, tail.length())
          } else {
            tail
          }
        } else {
          name
        }
        result.push(normalize_slashes(relative))
      }
    },
    exclude~,
  )
  result.sort_by(fn(a, b) { compare_lex(a, b) })
  result
}
