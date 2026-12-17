// Rebuild planning for the dev server.
//
// A watcher event is not automatically a rebuild. Editors write swap files,
// `git` rewrites `.git/index`, a formatter leaves a `.bak` behind: none of that
// can reach the output. Planning from the events keeps `fus serve` from
// scanning the whole site for a change that cannot matter, and lets a changed
// stylesheet be copied on its own instead of re-rendering every page.
//
// The plan never decides *how* to render: a `Full` rebuild is the ordinary
// cached build, which already re-renders only the pages whose inputs changed.

///|
/// What one changed file means for the build.
priv enum Reach {
  /// Cannot affect the output: scratch files, ignored directories.
  Unrelated
  /// A static file copied verbatim on its own.
  Asset
  /// Pages, templates, data, config or the page set.
  Rebuild
}

///|
/// What a burst of filesystem events means for the build.
///
/// A `Full` rebuild is the safe answer for anything structural — a page added
/// or removed, a template or data file edited — because those change the input
/// set, not just one file's bytes.
pub(all) enum Rebuild {
  /// Nothing that can reach the output changed.
  Nothing
  /// Only static files changed. Each entry is `(directory relative to the site
  /// root, path inside it)`, which is where the build would have copied it from
  /// and what decides the output path.
  Assets(Array[(String, String)])
  /// Pages, templates, data, config or the page set changed.
  Full
}

///|
/// Plan a rebuild from the events a watcher burst produced.
///
/// Paths in an `@fs.FsEvent` are relative to the watched root, which is the site
/// root here, so they line up with the directory keys of the configuration.
pub fn plan_rebuild(
  events : Array[@fs.FsEvent],
  cfg : @config.Config,
) -> Rebuild {
  let assets : Array[(String, String)] = []
  let mut full = false
  for event in events {
    let step = match event {
      Modify(path) => Some((path, false))
      Create(path) => Some((path, false))
      Remove(path) => Some((path, true))
      // A rename removes one path and creates another; whichever of the two is
      // relevant makes the change structural, because the output path moved.
      Rename(old~, new~) => {
        if !matches_unrelated(old, cfg) || !matches_unrelated(new, cfg) {
          full = true
        }
        None
      }
    }
    let (path, removed) = match step {
      Some(pair) => pair
      None => continue
    }
    match reach_of(path, cfg) {
      Unrelated => ()
      Asset =>
        if removed {
          full = true
        } else {
          match asset_of(path, cfg) {
            Some(entry) => assets.push(entry)
            None => full = true
          }
        }
      Rebuild => full = true
    }
  }
  if full {
    return Full
  }
  if assets.is_empty() {
    return Nothing
  }
  // A fingerprinted name is derived from the file's bytes and every page links
  // it, so the asset cannot be copied on its own: the HTML has to be rewritten
  // in the same pass. The same holds for an image whose intrinsic size a page
  // renders as attributes.
  if cfg.asset_hash {
    return Full
  }
  if cfg.image_dimensions {
    for entry in assets {
      let (_, rel) = entry
      if is_image(rel) {
        return Full
      }
    }
  }
  // `minify` rewrites copied `.css`/`.js` bytes, so a raw copy would replace a
  // shrunk file with its unshrunk source. A bundle output is built from its
  // inputs, so editing one of them needs the bundle regenerated too.
  for entry in assets {
    let (_, rel) = entry
    if cfg.generate.contains("minify") {
      let ext = @core.extname(rel)
      if ext == ".css" || ext == ".js" {
        return Full
      }
    }
    for bundle in cfg.bundles {
      if bundle.files.contains(rel) {
        return Full
      }
    }
  }
  Assets(assets)
}

// Whether a path is irrelevant to the site at all.

///|
fn matches_unrelated(path : String, cfg : @config.Config) -> Bool {
  match reach_of(path, cfg) {
    Unrelated => true
    _ => false
  }
}

///|
fn reach_of(path : String, cfg : @config.Config) -> Reach {
  let rel = strip_dot(@core.normalize_slashes(path))
  if rel == "" || scratch_file(rel) {
    return Unrelated
  }
  // Output, cache and dependency trees. The watcher is told to skip the first
  // two, but `plan_rebuild` is also the unit under test, so it answers for
  // itself. `cfg.ignore` is deliberately not consulted: it describes what the
  // *content scanner* skips, and it contains the config file and the theme
  // directory — both of which do need a rebuild.
  if under(rel, cfg.dest) ||
    under(rel, cfg.output_dir) ||
    under(rel, "_build") ||
    under(rel, "node_modules") ||
    under(rel, ".git") ||
    under(rel, ".hg") ||
    under(rel, ".svn") {
    return Unrelated
  }
  if under(rel, cfg.static_dir) {
    return Asset
  }
  if under(rel, cfg.source) {
    let inside = inside_of(rel, cfg.source)
    if inside == "" {
      // The content directory itself: a create or remove there changes the page
      // set, and nothing else can name it.
      return Rebuild
    }
    if @build.is_page_file(inside, cfg) {
      return Rebuild
    }
    return Asset
  }
  // Layouts, includes, data, the config file, the theme: everything else.
  Rebuild
}

///|
fn asset_of(path : String, cfg : @config.Config) -> (String, String)? {
  let rel = strip_dot(@core.normalize_slashes(path))
  if under(rel, cfg.static_dir) && inside_of(rel, cfg.static_dir) != "" {
    return Some((cfg.static_dir, inside_of(rel, cfg.static_dir)))
  }
  if under(rel, cfg.source) && inside_of(rel, cfg.source) != "" {
    return Some((cfg.source, inside_of(rel, cfg.source)))
  }
  None
}

// `./content/x` and `content//x` arrive from the platform with different
// spellings; the configuration stores plain relative paths.

///|
fn strip_dot(path : String) -> String {
  if path.has_prefix("./") {
    @core.slice(path, 2, path.length())
  } else {
    path
  }
}

///|
fn under(path : String, dir : StringView) -> Bool {
  let root = @core.collapse_dots(@core.normalize_slashes(dir))
  root != "" && (path == root || path.has_prefix("\{root}/"))
}

///|
fn inside_of(path : String, dir : StringView) -> String {
  let root = @core.collapse_dots(@core.normalize_slashes(dir))
  if root == "" || !path.has_prefix("\{root}/") {
    return ""
  }
  @core.slice(path, root.length() + 1, path.length())
}

// Editor and VCS scratch files: a site never publishes them and the scan never
// reads them as content. A site that really publishes one of these names is
// naming its assets badly enough that a stale copy until the next save is the
// least of its problems.

///|
fn scratch_file(path : String) -> Bool {
  let name = @core.basename(path)
  if name.has_prefix(".") {
    return true
  }
  name.has_suffix("~") ||
  name.has_suffix(".swp") ||
  name.has_suffix(".swo") ||
  name.has_suffix(".tmp") ||
  name.has_suffix(".bak") ||
  name.has_suffix(".orig") ||
  name.has_suffix(".rej") ||
  (name.has_prefix("#") && name.has_suffix("#"))
}

///|
fn is_image(path : StringView) -> Bool {
  let ext = @core.extname(path).to_lower()
  ext == ".png" ||
  ext == ".jpg" ||
  ext == ".jpeg" ||
  ext == ".gif" ||
  ext == ".webp" ||
  ext == ".bmp"
}
