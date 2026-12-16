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
/// input is missing, whose JavaScript is an ES module, or whose CSS would
/// resolve a relative URL differently from its new location is reported and
/// skipped.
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
            "bundle \{bundle.output}: input \{file} not found under static/ or the theme",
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
      if ext == ".css" && @core.dirname(file) != out_dir {
        let refs = css_relative_refs(text)
        if refs.length() > 0 {
          problems.push(
            "bundle \{bundle.output}: \{file} uses relative url(\{refs[0]}) which would resolve differently from \{bundle.output}; use a root-relative URL or place the output next to the input",
          )
          ok = false
          break
        }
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
/// Collect relative `url(...)` and `@import "..."` references in a stylesheet.
///
/// Comments and unrelated strings are skipped. A reference is relative when it
/// is neither empty nor anchored: `/x`, `#x`, `//host`, `http:`, `https:` and
/// `data:` all survive a move unchanged.
fn css_relative_refs(input : StringView) -> Array[String] {
  let s = input.to_owned()
  let n = s.length()
  let refs : Array[String] = []
  let mut i = 0
  while i < n {
    let c = @core.char_at(s, i)
    if c == '/' && i + 1 < n && @core.char_at(s, i + 1) == '*' {
      i = skip_comment(s, i + 2)
      continue
    }
    if c == '@' && matches_ci(s, i, "@import") {
      let mut j = i + 7
      while j < n && is_css_space(@core.char_at(s, j)) {
        j += 1
      }
      if j < n {
        let q = @core.char_at(s, j)
        if q == '"' || q == '\'' {
          let (found, next) = read_quoted_ref(s, j, q)
          record_ref(refs, found)
          i = next
          continue
        }
      }
      i += 7
      continue
    }
    if (c == 'u' || c == 'U') && matches_ci(s, i, "url(") {
      let mut j = i + 4
      while j < n && is_css_space(@core.char_at(s, j)) {
        j += 1
      }
      if j < n {
        let q = @core.char_at(s, j)
        if q == '"' || q == '\'' {
          let (found, next) = read_quoted_ref(s, j, q)
          record_ref(refs, found)
          i = next
          continue
        }
        let start = j
        while j < n && @core.char_at(s, j) != ')' {
          j += 1
        }
        record_ref(refs, @core.trim(@core.slice(s, start, j)))
        i = if j < n { j + 1 } else { n }
        continue
      }
    }
    if c == '"' || c == '\'' {
      i = skip_quoted(s, i, c)
      continue
    }
    i += 1
  }
  refs
}

///|
fn record_ref(refs : Array[String], url : String) -> Unit {
  if url == "" {
    return
  }
  if url.has_prefix("/") ||
    url.has_prefix("#") ||
    url.has_prefix("data:") ||
    url.has_prefix("http:") ||
    url.has_prefix("https:") {
    return
  }
  refs.push(url)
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
