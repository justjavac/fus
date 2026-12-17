// Bundling: concatenating several CSS or JavaScript files from the static
// directories into one output file.
//
// Planning is shared by `build` and `check`, so the asset count and the
// diagnostics cannot drift: both resolve inputs against the same roots in the
// same order and refuse the same bundles.
//
// The inputs are still copied to the output unchanged — a page may keep linking
// the individual files — so a bundle is an additional output, not a replacement.

///|
/// One planned bundle: the output path and the bytes that will be written.
pub struct BundleOutput {
  output : String
  content : String
}

///|
/// The result of planning every configured bundle.
///
/// `problems` are phrased for the user and name the bundle and the file; a
/// bundle with a problem is left out of `outputs`.
pub struct BundlePlan {
  outputs : Array[BundleOutput]
  problems : Array[String]
}

///|
/// Find one bundle input across the asset roots.
///
/// `roots` are ordered lowest priority first, exactly like the asset copy:
/// non-page files from the content root, the theme chain, then the site's
/// `static/`. The last root holding the file wins.
async fn resolve_bundle_input(roots : Array[String], rel : String) -> String? {
  let mut found : String? = None
  for root in roots {
    let candidate = @core.join_path(root, rel)
    if @fs.exists(candidate) && @fs.kind(candidate) == Regular {
      found = Some(candidate)
    }
  }
  found
}

///|
/// Plan every configured bundle against the asset roots.
///
/// `taken` answers whether an output path is already claimed by a copied asset
/// or the built-in stylesheet: a bundle never overwrites one. A bundle whose
/// input is missing or unreadable, whose JavaScript is an ES module, or whose
/// output collides with a published file is reported and skipped. A CSS input
/// in another directory has its relative `url()`/`@import` references re-anchored
/// to the output location instead of being refused.
pub async fn plan_bundles(
  cfg : @config.Config,
  roots : Array[String],
  taken : (String) -> Bool,
) -> BundlePlan {
  let outputs : Array[BundleOutput] = []
  let problems : Array[String] = []
  for bundle in cfg.bundles {
    if taken(bundle.output) {
      problems.push(
        "bundle \{bundle.output}: output collides with a file the site already publishes",
      )
      continue
    }
    let ext = @core.extname(bundle.output).to_lower()
    let out_dir = @core.dirname(bundle.output)
    let parts : Array[String] = []
    let mut ok = true
    for file in bundle.files {
      let source = match resolve_bundle_input(roots, file) {
        Some(path) => path
        None => {
          problems.push(
            "bundle \{bundle.output}: input \{file} not found under the content directory, static/ or the theme",
          )
          ok = false
          break
        }
      }
      let text = @fs.read_text(source) catch {
        _ => {
          problems.push("bundle \{bundle.output}: cannot read \{file}")
          ok = false
          ""
        }
      }
      if !ok {
        break
      }
      if ext == ".js" && has_esm(text) {
        problems.push(
          "bundle \{bundle.output}: \{file} is an ES module (`import`/`export`); modules cannot be concatenated",
        )
        ok = false
        break
      }
      // A stylesheet bundled from another directory keeps pointing at its own
      // images and imports: relative references are re-anchored to the output
      // location before the text is minified or joined.
      let text = if ext == ".css" && @core.dirname(file) != out_dir {
        rewrite_css_refs(text, file, bundle.output)
      } else {
        text
      }
      // Minify each part before joining: a JS line break stays a boundary
      // between files, and CSS keeps its own trailing-semicolon cleanup.
      let part = if bundle.minify {
        minify_asset_text(file, text)
      } else {
        text
      }
      parts.push(@core.trim_end(part))
    }
    if !ok {
      continue
    }
    let joined = StringBuilder(capacity=256)
    for i, part in parts {
      if i > 0 {
        joined.write_char('\n')
      }
      joined.write_string(part)
    }
    outputs.push(BundleOutput::{
      output: bundle.output,
      content: joined.to_string() + "\n",
    })
  }
  BundlePlan::{ outputs, problems, }
}

///|
/// The output name of a bundle, fingerprinted when `assetHash` is on.
///
/// `plan_assets` and the write step must agree on this name, so both call here.
pub fn bundle_target(
  cfg : @config.Config,
  output : String,
  content : String,
) -> String {
  if !cfg.asset_hash {
    return output
  }
  fingerprinted_name(output, bytes_hash(@utf8.encode(content)))
}

///|
/// Whether a JavaScript file uses ES module syntax.
///
/// Comments and indentation are stripped first, so a `// import ...` line in a
/// comment cannot trigger it and `import x` after leading spaces still does.
/// `import(...)` — the dynamic form, valid in a classic script — is allowed.
fn has_esm(text : StringView) -> Bool {
  for line in @core.lines(compact_js(text)) {
    let trimmed = @core.trim(line)
    if trimmed.has_prefix("import ") ||
      trimmed.has_prefix("import{") ||
      trimmed.has_prefix("import*") ||
      trimmed.has_prefix("import'") ||
      trimmed.has_prefix("import\"") ||
      trimmed.has_prefix("export ") ||
      trimmed.has_prefix("export{") ||
      trimmed.has_prefix("export*") {
      return true
    }
  }
  false
}

///|
/// Rewrite relative `url(...)` and `@import "..."` references so they resolve
/// to the same file from the bundle's output directory.
///
/// Only the reference text changes: comments, unrelated strings, absolute URLs,
/// root-relative URLs, `data:` URLs, `#fragment`s and protocol-relative `//host`
/// URLs are copied byte for byte. Query and fragment tails (`?v=1`, `#iefix`)
/// stay attached to the rewritten path, and the quote style is kept.
fn rewrite_css_refs(
  text : String,
  input_rel : String,
  output_rel : String,
) -> String {
  let s = text
  let n = s.length()
  let input_dir = @core.dirname(input_rel)
  let output_dir = @core.dirname(output_rel)
  let out = StringBuilder(capacity=n)
  let mut i = 0
  while i < n {
    let c = @core.char_at(s, i)
    if c == '/' && i + 1 < n && @core.char_at(s, i + 1) == '*' {
      let end = skip_comment(s, i + 2)
      out.write_string(@core.slice(s, i, end))
      i = end
      continue
    }
    if c == '@' && matches_ci(s, i, "@import") {
      out.write_string("@import")
      let mut j = i + 7
      while j < n && is_css_space(@core.char_at(s, j)) {
        out.write_char(@core.char_at(s, j))
        j += 1
      }
      if j < n {
        let q = @core.char_at(s, j)
        if q == '"' || q == '\'' {
          let (found, next) = read_quoted_ref(s, j, q)
          out.write_char(q)
          out.write_string(rebase_ref(found, input_dir, output_dir))
          out.write_char(q)
          i = next
          continue
        }
      }
      i += 7
      continue
    }
    if (c == 'u' || c == 'U') && matches_ci(s, i, "url(") {
      out.write_string(@core.slice(s, i, i + 4))
      let mut j = i + 4
      while j < n && is_css_space(@core.char_at(s, j)) {
        out.write_char(@core.char_at(s, j))
        j += 1
      }
      if j < n {
        let q = @core.char_at(s, j)
        if q == '"' || q == '\'' {
          let (found, next) = read_quoted_ref(s, j, q)
          out.write_char(q)
          out.write_string(rebase_ref(found, input_dir, output_dir))
          out.write_char(q)
          i = next
          continue
        }
        let start = j
        while j < n && @core.char_at(s, j) != ')' {
          j += 1
        }
        let raw = @core.trim(@core.slice(s, start, j))
        out.write_string(rebase_ref(raw, input_dir, output_dir))
        if j < n {
          out.write_char(')')
          j += 1
        }
        i = j
        continue
      }
    }
    if c == '"' || c == '\'' {
      let next = skip_quoted(s, i, c)
      out.write_string(@core.slice(s, i, next))
      i = next
      continue
    }
    out.write_char(c)
    i += 1
  }
  out.to_string()
}

///|
/// Re-anchor one reference from `input_dir` to `output_dir`.
fn rebase_ref(
  found : String,
  input_dir : String,
  output_dir : String,
) -> String {
  if !is_relative_ref(found) {
    return found
  }
  // A query or fragment is not part of the path and stays attached.
  let n = found.length()
  let mut cut = n
  let mut k = 0
  while k < n {
    let ch = @core.char_at(found, k)
    if ch == '?' || ch == '#' {
      cut = k
      break
    }
    k += 1
  }
  let path_part = @core.slice(found, 0, cut)
  let tail = @core.slice(found, cut, n)
  let target = resolve_relative(input_dir, path_part)
  let rebased = relative_from(output_dir, target)
  if rebased == path_part {
    return found
  }
  rebased + tail
}

///|
/// Whether a reference is relative to the stylesheet that contains it.
///
/// Empty references, anything anchored (`/x`, `#x`, `//host`) and any `scheme:`
/// form (`http:`, `data:`, `mailto:`) stay unchanged when the file moves.
fn is_relative_ref(url : String) -> Bool {
  if url == "" {
    return false
  }
  if url.has_prefix("/") || url.has_prefix("#") {
    return false
  }
  let n = url.length()
  let mut k = 0
  while k < n {
    let ch = @core.char_at(url, k)
    if ch == ':' {
      return false
    }
    if ch == '/' || ch == '?' || ch == '#' {
      break
    }
    k += 1
  }
  true
}

///|
/// Split a relative path into segments, dropping empty and `.` parts.
fn path_segments(path : String) -> Array[String] {
  let result : Array[String] = []
  let n = path.length()
  let mut start = 0
  let mut i = 0
  while i <= n {
    if i == n || @core.char_at(path, i) == '/' {
      let seg = @core.slice(path, start, i)
      if seg != "" && seg != "." {
        result.push(seg)
      }
      start = i + 1
    }
    i += 1
  }
  result
}

///|
/// Resolve `path` relative to `dir`, collapsing `.` and `..` lexically.
///
/// A `..` that would climb above the root is kept instead of dropped, so a
/// reference that escaped the static directory keeps its meaning.
fn resolve_relative(dir : String, path : String) -> Array[String] {
  let result : Array[String] = []
  for seg in path_segments(dir) {
    result.push(seg)
  }
  for seg in path_segments(path) {
    if seg == ".." {
      if result.length() > 0 && result[result.length() - 1] != ".." {
        result.pop() |> ignore
      } else {
        result.push("..")
      }
    } else {
      result.push(seg)
    }
  }
  result
}

///|
/// The relative path from `from_dir` to `target`, both relative to the root.
fn relative_from(from_dir : String, target : Array[String]) -> String {
  let from = path_segments(from_dir)
  let mut common = 0
  while common < from.length() &&
        common < target.length() &&
        from[common] == target[common] {
    common += 1
  }
  let parts : Array[String] = []
  for _k in common..<from.length() {
    parts.push("..")
  }
  for k in common..<target.length() {
    parts.push(target[k])
  }
  if parts.is_empty() {
    return "."
  }
  let joined = StringBuilder(capacity=32)
  for i, part in parts {
    if i > 0 {
      joined.write_char('/')
    }
    joined.write_string(part)
  }
  joined.to_string()
}

///|
/// Case-insensitive prefix match at `at`.
fn matches_ci(s : String, at : Int32, needle : String) -> Bool {
  let len = needle.length()
  if at + len > s.length() {
    return false
  }
  @core.slice(s, at, at + len).to_lower() == needle
}

///|
/// Read a quoted reference starting at the opening quote, returning the text
/// and the index just past the closing quote.
fn read_quoted_ref(s : String, at : Int32, quote : Char) -> (String, Int32) {
  let n = s.length()
  let buf = StringBuilder(capacity=16)
  let mut j = at + 1
  while j < n {
    let c = @core.char_at(s, j)
    if c == '\\' && j + 1 < n {
      buf.write_char(@core.char_at(s, j + 1))
      j += 2
      continue
    }
    if c == quote {
      return (@core.trim(buf.to_string()), j + 1)
    }
    buf.write_char(c)
    j += 1
  }
  (@core.trim(buf.to_string()), n)
}

///|
/// Skip a quoted string, returning the index just past its closing quote.
fn skip_quoted(s : String, at : Int32, quote : Char) -> Int32 {
  let n = s.length()
  let mut j = at + 1
  while j < n {
    let c = @core.char_at(s, j)
    if c == '\\' && j + 1 < n {
      j += 2
      continue
    }
    j += 1
    if c == quote {
      return j
    }
  }
  n
}
