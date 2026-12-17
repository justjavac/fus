// Site configuration. `fus.config.yaml` is the canonical format; any registered
// data format works too, and command-line flags override file values.

///|
/// One selectable language of a multi-language site.
///
/// `code` is the directory name under the content root and the URL prefix;
/// `name` is how a language switcher labels it.
pub struct Lang {
  code : String
  name : String
}

///|
/// One CSS or JavaScript bundle declared under `bundles:`.
///
/// `output` is a path under the output directory; `files` are paths under the
/// static directories, concatenated in order. `minify` defaults to whether the
/// `minify` generator is on.
pub struct Bundle {
  output : String
  files : Array[String]
  minify : Bool
}

///|
/// Normalized site configuration.
///
/// Created by `load_config` from `fus.config.yaml` with command-line overrides.
/// Fields cover content locations (`source`, `dest`, `static_dir`), template
/// locations (`layouts_dir`, `includes_dir`, `data_dir`), URL rules
/// (`permalink`, `paginate_size`), and built-in switches (`generate`, `ignore`,
/// `page_exts`). `site_data` and `globals` are exposed to templates as `site`
/// and `config`.
pub struct Config {
  root : String
  source : String
  dest : String
  layouts_dir : String
  includes_dir : String
  data_dir : String
  static_dir : String
  output_dir : String
  ignore : Array[String]
  page_exts : Array[String]
  engine : @engine.EngineKind
  permalink : String
  default_layout : String
  paginate_size : Int32
  /// Front-matter fields that produce taxonomy index and term pages.
  taxonomies : Array[String]
  /// Rename CSS and JavaScript assets to include a content hash.
  asset_hash : Bool
  /// Add intrinsic width/height to local `<img>` tags when the image header
  /// can be read without a codec dependency.
  image_dimensions : Bool
  /// Additional source representations written next to the HTML page, such as
  /// `md` or `txt`. Empty by default.
  alternate_outputs : Array[String]
  /// Version directory names under `docs/`, such as `v1` and `v2`.
  docs_versions : Array[String]
  /// The version `docsLatest` links should prefer, or empty for the last entry.
  docs_latest : String
  /// Built-in output generators that run, in the order they run. `config`
  /// normalises `generate` — and the deprecated `plugins` list — into this set,
  /// so the build never has to interpret the configuration.
  generate : Array[String]
  /// Whether the site configured the generator set at all. A skip caused by a
  /// missing `site.url` is only worth a warning when the site asked for that
  /// generator rather than inheriting it.
  generate_set : Bool
  /// Whether the site still used the deprecated `plugins` list, which `check`
  /// reports so a site can migrate to `generate`.
  generate_legacy : Bool
  /// Problems with the generator configuration, phrased for the user: an
  /// unknown switch, or a `generate` value that is neither a switch block nor
  /// a boolean. `check` and the build both report them; dropping a typo in
  /// silence is how `search` came to look broken.
  generate_problems : Array[String]
  /// CSS/JavaScript bundles, in declaration order.
  bundles : Array[Bundle]
  /// Problems with the `bundles` shape, phrased for the user.
  bundle_problems : Array[String]
  default_lang : String
  languages : Array[Lang]
  base_path : String
  /// Directory of the theme relative to the site root, or `""` when the site
  /// asked for no theme (`theme: none`).
  theme : String
  /// The theme name as written in the config, trimmed. Distinct from `theme`
  /// because a name resolves to a directory on disk *or* to the built-in theme;
  /// `""` means the site opted out.
  theme_name : String
  /// Absolute theme directories from the root parent to the active child.
  /// Empty for `theme: none` and for the built-in theme.
  theme_roots : Array[String]
  site_data : Json
  globals : Json
  raw : Json
}

// Coerce a JSON value into an array of display strings.

///|
fn string_list(value : Json, fallback : Array[String]) -> Array[String] {
  match value {
    Json::Array(items) => {
      let result : Array[String] = []
      for item in items {
        result.push(@core.display(item))
      }
      result
    }
    _ => fallback
  }
}

// Read a string field with a fallback.

///|
fn string_value(value : Json, fallback : String) -> String {
  match value {
    Json::String(s) => s
    Json::Null => fallback
    _ => @core.display(value)
  }
}

// The generators a site gets without asking: every file a static site is
// expected to publish. `search` and `minify` are deliberately not part of it —
// `search` writes a second copy of every page body, and `minify` rewrites the
// bytes of every page and of every shrunk asset, so turning either on silently
// changes the output of every existing site. A site that wants them switches
// them on.

///|
/// Every generator this binary ships, in the order the build runs them.
///
/// The set is closed: a name that is not here is an unknown generator, which
/// `check` reports. `minify` writes no file of its own — it rewrites pages
/// while they render and shrinks CSS/JS as they are copied — but it is switched
/// on the same way.
pub fn generator_names() -> Array[String] {
  ["sitemap", "rss", "jsonfeed", "robots", "llms", "search", "minify"]
}

///|
fn default_generators() -> Array[String] {
  ["sitemap", "rss", "jsonfeed", "robots", "llms"]
}

// Normalize one name from the config: trim, lowercase, and accept `feed` as the
// older spelling of `rss`.

///|
fn generator_name(raw : String) -> String {
  let name = @core.trim(raw).to_lower()
  if name == "feed" {
    "rss"
  } else {
    name
  }
}

// Reorder a requested set into the order the build runs generators in, so the
// result does not depend on how the config happened to spell it.

///|
fn in_generator_order(names : Array[String]) -> Array[String] {
  let ordered : Array[String] = []
  for name in generator_names() {
    if names.contains(name) {
      ordered.push(name)
    }
  }
  ordered
}

// Read `generate:` as a block of switches. A key the site leaves out keeps its
// default, which is what makes `generate: { search: true }` enough to add one
// generator to the standard set.

///|
fn generators_from_block(
  block : Json,
  problems : Array[String],
) -> Array[String] {
  // Normalize the keys first: `feed` is the older spelling of `rss`, and a key
  // written in another case names the same generator. Anything left over is a
  // misspelling, which `check` reports instead of ignoring.
  let switches : Map[String, Json] = Map([])
  for key in @core.keys(block) {
    let name = generator_name(key)
    if generator_names().contains(name) {
      switches.set(name, @core.get(block, key))
    } else {
      problems.push("unknown generator \"\{@core.trim(key)}\"; it is ignored")
    }
  }
  let enabled : Array[String] = []
  for name in generator_names() {
    match switches.get(name) {
      None => if default_generators().contains(name) { enabled.push(name) }
      Some(value) => if @core.truthy(value) { enabled.push(name) }
    }
  }
  enabled
}

// Read the deprecated `plugins: [...]` list: an exhaustive set, so `[]` turns
// every generator off. Kept so a site written for 0.1.x keeps building.

///|
fn generators_from_list(
  values : Json,
  problems : Array[String],
) -> Array[String] {
  let wanted : Array[String] = []
  for value in @core.as_array(values) {
    let raw = @core.display(value)
    let name = generator_name(raw)
    if generator_names().contains(name) {
      wanted.push(name)
    } else {
      problems.push("unknown generator \"\{@core.trim(raw)}\"; it is ignored")
    }
  }
  in_generator_order(wanted)
}

///|
/// Read the generator switches.
///
/// `generate` takes a block of booleans (`generate: { search: true }`), `true`
/// for the default set and `false` for none. The deprecated `plugins` list is
/// read when `generate` is absent and means exactly the names it lists.
fn generate_value(raw : Json, problems : Array[String]) -> Array[String] {
  match @core.get(raw, "generate") {
    Json::Null =>
      match @core.get(raw, "plugins") {
        Json::Null => default_generators()
        legacy => generators_from_list(legacy, problems)
      }
    Json::Object(_) =>
      generators_from_block(@core.get(raw, "generate"), problems)
    Json::True => default_generators()
    Json::False => []
    // The two shapes a 0.1.x site is likely to write out of habit. Both are
    // refused with the shape that works: quietly building the default set is
    // exactly how a site ends up with a sitemap it thought it had turned off.
    Json::Array(_) => {
      problems.push(
        "`generate` takes a block of switches, not a list: write `generate: { search: true }`",
      )
      []
    }
    _ => {
      problems.push("`generate` must be a map of switches, or `true` / `false`")
      []
    }
  }
}

// Normalize a bundle path: trim, drop a leading `/` or `./`, reject anything
// that could climb out of its directory or is not a file path.

///|
fn bundle_path(raw : Json) -> String? {
  match raw {
    Json::String(s) => {
      let mut p = @core.trim(s)
      while p.has_prefix("./") || p.has_prefix("/") {
        p = if p.has_prefix("./") {
          @core.slice(p, 2, p.length())
        } else {
          @core.slice(p, 1, p.length())
        }
      }
      if p == "" || p.has_suffix("/") || p.contains("\\") {
        None
      } else {
        let mut escapes = false
        for segment in p.split("/") {
          if segment == ".." {
            escapes = true
          }
        }
        if escapes {
          None
        } else {
          Some(p)
        }
      }
    }
    _ => None
  }
}

///|
/// Read `bundles:` — a list of `{ output, files, minify? }` entries.
///
/// Shape problems are collected, not dropped: a bundle the build cannot honour
/// has to be reported by `check` instead of silently producing nothing.
fn parse_bundles(
  raw : Json,
  minify_default : Bool,
) -> (Array[Bundle], Array[String]) {
  let bundles : Array[Bundle] = []
  let problems : Array[String] = []
  match raw {
    Json::Null => ()
    Json::Array(items) => {
      let seen : Map[String, Bool] = Map([])
      let mut index = 0
      for item in items {
        index += 1
        let output = match bundle_path(@core.get(item, "output")) {
          Some(value) => value
          None => ""
        }
        if output == "" {
          problems.push(
            "bundle #\{index}: `output` must be a relative path under the output directory",
          )
          continue
        }
        let ext = @core.extname(output).to_lower()
        if ext != ".css" && ext != ".js" {
          problems.push(
            "bundle \{output}: `output` must end in `.css` or `.js`",
          )
          continue
        }
        let files : Array[String] = []
        let mut files_ok = true
        match @core.get(item, "files") {
          Json::Array(entries) =>
            for entry in entries {
              match bundle_path(entry) {
                Some(path) =>
                  if @core.extname(path).to_lower() == ext {
                    files.push(path)
                  } else {
                    problems.push(
                      "bundle \{output}: input \{path} must be a \{ext} file",
                    )
                    files_ok = false
                  }
                None => {
                  // A non-string or unsafe path is a mistake the site owner
                  // has to fix; dropping it silently would hide the typo.
                  problems.push(
                    "bundle \{output}: every `files` entry must be a relative path under static/",
                  )
                  files_ok = false
                }
              }
            }
          _ => {
            problems.push(
              "bundle \{output}: `files` must be a non-empty list of paths under static/",
            )
            files_ok = false
          }
        }
        // One bad entry invalidates the whole bundle: building it from the
        // remaining files would silently publish a partial concatenation.
        if !files_ok {
          continue
        }
        if files.is_empty() {
          problems.push(
            "bundle \{output}: `files` must be a non-empty list of paths under static/",
          )
          continue
        }
        if seen.contains(output) {
          problems.push("bundle \{output}: output is declared more than once")
          continue
        }
        let minify = match @core.get(item, "minify") {
          Json::True => true
          Json::False => false
          _ => minify_default
        }
        seen.set(output, true)
        bundles.push(Bundle::{ output, files, minify, })
      }
    }
    _ =>
      problems.push("`bundles` must be a list of `{ output, files }` objects")
  }
  (bundles, problems)
}

// Normalize a deployment prefix: no trailing slash, leading slash, or empty.

///|
fn normalize_base(value : String) -> String {
  let mut text = @core.trim(value)
  if text == "" || text == "/" {
    return ""
  }
  if !text.has_prefix("/") {
    text = "/\{text}"
  }
  while text.length() > 1 && text.has_suffix("/") {
    text = text[:text.length() - 1].to_owned()
  }
  text
}

///|
/// Read the `theme` key.
///
/// A missing key selects the built-in theme, so a site that only has a config
/// file and a content folder still renders inside a document. `none`, `off`,
/// `false` and an empty value opt out; anything else is a name or a path.
fn theme_value(value : Json) -> String {
  match value {
    Json::Null => @theme.name
    Json::True => @theme.name
    Json::False => ""
    Json::String(raw) => {
      let text = @core.trim(raw)
      match text.to_lower() {
        "none" | "off" | "false" | "" => ""
        _ => text
      }
    }
    other => @core.display(other)
  }
}

///|
/// Resolve a theme value to a directory under the site root. Bare names use
/// `themes/<name>`; paths containing a slash or starting with `.` / `/` are
/// taken as written and then resolved against the root, so a theme next door
/// (`../shared/theme`) works too.
fn theme_directory(name : StringView) -> String {
  let text = @core.trim(name)
  if text == "" {
    ""
  } else if text.has_prefix("/") ||
    text.has_prefix(".") ||
    text.find("/") != None {
    @core.normalize_slashes(text)
  } else {
    "themes/\{text}"
  }
}

// Read a theme's optional defaults. A theme may ship `theme.yaml` (or
// `theme.yml`, `theme.json`, `theme.toml`, `theme.ini`, or `fus.config.yaml`)
// with the same keys as `fus.config.yaml`.

///|
async fn theme_config(path : String, formats : @formats.FormatRegistry) -> Json {
  for
    name in [
      "theme.yaml", "theme.yml", "theme.json", "theme.toml", "theme.ini", "fus.config.yaml",
    ] {
    let full = @core.join_path(path, name)
    let text = @core.read_text_or(full, "")
    if text != "" {
      return formats.parse(text, @formats.format_of_path(full))
    }
  }
  Json::object(Map([]))
}

// A parent written as `..` or a path is relative to the child theme; a bare
// name means `themes/<name>` at the site root.

///|
fn theme_parent_dir(current : String, parent : StringView) -> String {
  let text = @core.trim(parent)
  if text == "" || text == "none" {
    ""
  } else if text.has_prefix(".") ||
    text.has_prefix("/") ||
    text.find("/") != None {
    @core.collapse_dots(@core.normalize_slashes(@core.join_path(current, text)))
  } else {
    "themes/\{text}"
  }
}

// Resolve `extends` recursively, parent first. Cycles stop at the first path
// already seen, so a mistaken theme graph cannot loop forever.

///|
async fn theme_chain(
  root : String,
  current : String,
  formats : @formats.FormatRegistry,
  seen : Map[String, Bool],
) -> Array[String] {
  if current == "" || seen.contains(current) {
    return []
  }
  seen.set(current, true)
  let absolute = @core.join_path(root, current)
  // `theme: fus` normalises to `themes/fus` even when nothing is there, because
  // that name also selects the built-in theme. A path that does not exist
  // contributes nothing, so the chain stays empty for the built-in theme.
  let exists = @fs.exists(absolute) catch { _ => false }
  if !exists {
    return []
  }
  let config = theme_config(absolute, formats)
  let parent = theme_parent_dir(
    current,
    string_value(@core.get(config, "extends"), ""),
  )
  let parent_exists = if parent == "" {
    false
  } else {
    @fs.exists(@core.join_path(root, parent)) catch {
      _ => false
    }
  }
  let result = if parent == "" || seen.contains(parent) || !parent_exists {
    []
  } else {
    theme_chain(root, parent, formats, seen)
  }
  result.push(absolute)
  result
}

// Read the `i18n` block into (default language, language list).

///|
fn parse_languages(i18n : Json) -> (String, Array[Lang]) {
  let names = @core.get(i18n, "names")
  let result : Array[Lang] = []
  for item in @core.as_array(@core.get(i18n, "languages")) {
    match item {
      Json::String(code) => {
        let name = string_value(
          @core.get(names, code),
          @i18n.display_name(code),
        )
        result.push(Lang::{ code, name, })
      }
      Json::Object(_) => {
        let code = string_value(@core.get(item, "code"), "")
        if code != "" {
          let name = string_value(
            @core.get(item, "name"),
            string_value(@core.get(names, code), @i18n.display_name(code)),
          )
          result.push(Lang::{ code, name, })
        }
      }
      _ => ()
    }
  }
  let mut default_lang = string_value(@core.get(i18n, "default"), "")
  if default_lang == "" && result.length() > 0 {
    default_lang = result[0].code
  }
  if default_lang != "" && !result.any(fn(l) { l.code == default_lang }) {
    result.push(Lang::{
      code: default_lang,
      name: string_value(
        @core.get(names, default_lang),
        @i18n.display_name(default_lang),
      ),
    })
  }
  (default_lang, result)
}

///|
/// Path of the configuration file a build would read.
///
/// `config_path` wins when given. Otherwise the first existing file of
/// `fus.config.yaml`, `.yml`, `.json`, `.toml`, `.ini` is used, and finally the
/// YAML path so that callers always have something to create or report.
pub async fn resolve_config_path(
  root : String,
  config_path : String?,
) -> String {
  match config_path {
    // A relative override is resolved against `--root`, not the process cwd:
    // `fus build --root my-site --config custom.yaml` must read my-site's file.
    Some(p) =>
      if @core.is_absolute(p) {
        @core.normalize_slashes(p)
      } else {
        @core.join_path(root, @core.normalize_slashes(p))
      }
    None => {
      let default = @core.join_path(root, "fus.config.yaml")
      let candidates = [
        "fus.config.yaml", "fus.config.yml", "fus.config.json", "fus.config.toml",
        "fus.config.ini",
      ]
      for name in candidates {
        let path = @core.join_path(root, name)
        if @fs.exists(path) {
          return path
        }
      }
      default
    }
  }
}

///|
/// Load and normalize a site configuration with the built-in registries.
///
/// `root` is the site directory. `config_path` overrides the default file,
/// `dest_override` overrides the configured output directory and `force`
/// disables reading the cache manifest. Formats follow the file extension.
pub async fn load_config(
  root : String,
  config_path : String?,
  dest_override : String?,
  force : Bool,
) -> Config {
  load_config_with(
    root,
    config_path,
    dest_override,
    force,
    @formats.FormatRegistry::builtin(),
    @content.ContentRegistry::builtin(),
  )
}

///|
/// Load configuration with explicit registries.
///
/// Use this to add data formats or page formats: the configuration file is
/// parsed by `formats`, and the default `pageExtensions` come from `contents`.
pub async fn load_config_with(
  root : String,
  config_path : String?,
  dest_override : String?,
  force : Bool,
  formats : @formats.FormatRegistry,
  contents : @content.ContentRegistry,
) -> Config {
  let path = resolve_config_path(root, config_path)
  let text = @core.read_text_or(path, "")
  if text != "" && !@formats.parse_ok(text, @formats.format_of_path(path)) {
    println("warning: could not parse \{path}; falling back to defaults")
  }
  let site_raw = if text == "" {
    Json::object(Map([]))
  } else {
    formats.parse(text, @formats.format_of_path(path))
  }
  // Theme values are defaults: the site's own config always wins, key by key.
  // No `theme` key means the built-in theme, so a site with nothing but a config
  // file and a content folder still gets a document shell. `theme: none` opts
  // out and keeps the old "render the body only" behaviour.
  let theme_name = theme_value(@core.get(site_raw, "theme"))
  let theme_dir = theme_directory(theme_name)
  let theme_roots = if theme_dir == "" {
    []
  } else {
    theme_chain(root, theme_dir, formats, Map([]))
  }
  let mut theme_raw = Json::object(Map([]))
  for path in theme_roots {
    theme_raw = @core.merge(theme_raw, theme_config(path, formats))
  }
  let raw = @core.merge(theme_raw, site_raw)
  // `content` is the default because every other directory in a site —
  // `_layouts`, `_includes`, `_data`, `static`, `themes` — is a sibling of it.
  // Rooting the scan at `.` made `content/index.md` publish to `/content/`,
  // which looked like a bug to anyone who assumed the usual layout.
  let source = string_value(@core.get(raw, "srcDir"), "content")
  let dest = match dest_override {
    Some(d) => d
    None => string_value(@core.get(raw, "dest"), "_site")
  }
  let ignore_default = [
    "_site", ".git", ".fus-cache", "_build", "node_modules", ".DS_Store", "AGENTS.md",
  ]
  let ignore = string_list(@core.get(raw, "ignore"), ignore_default)
  // The output directory is ignored only where it actually sits inside the
  // scanned tree. Matching its base name hid unrelated content folders: with
  // `srcDir: content` and `dest: public`, `content/public/` disappeared from
  // the site even though the output goes to `<root>/public`.
  let source_norm = @core.collapse_dots(source)
  let dest_norm = @core.collapse_dots(dest)
  if source_norm == "" {
    ignore.push(dest_norm)
  } else if dest_norm.has_prefix("\{source_norm}/") {
    ignore.push(
      @core.slice(dest_norm, source_norm.length() + 1, dest_norm.length()),
    )
  }
  ignore.push(@core.basename(string_value(@core.get(raw, "dataDir"), "_data")))
  // The configuration file is not content, even when `srcDir` is the site root.
  ignore.push(@core.basename(path))
  if theme_dir != "" {
    ignore.push(@core.normalize_slashes(theme_dir))
  }
  let (default_lang, languages) = parse_languages(@core.get(raw, "i18n"))
  let base_path = normalize_base(string_value(@core.get(raw, "assetBase"), ""))
  // `site` always has a `url` key, even when the config omits it. `title`,
  // `description` and `url` are also read from the top level, so the smallest
  // possible config — one file, no `site:` block — still names the site. The
  // `site:` block always wins.
  let site_data = match @core.get(raw, "site") {
    Json::Object(map) => {
      let copy : Map[String, Json] = Map([])
      for key, value in map {
        copy.set(key, value)
      }
      for key in ["title", "description", "url"] {
        if copy.get(key) == None {
          match @core.get(raw, key) {
            Json::Null => ()
            value => copy.set(key, value)
          }
        }
      }
      if copy.get("url") == None {
        copy.set("url", Json::string(""))
      }
      Json::object(copy)
    }
    _ => {
      let copy : Map[String, Json] = Map([])
      for key in ["title", "description", "url"] {
        match @core.get(raw, key) {
          Json::Null => ()
          value => copy.set(key, value)
        }
      }
      if copy.get("url") == None {
        copy.set("url", Json::string(""))
      }
      Json::object(copy)
    }
  }
  {
    let config_map = match raw {
      Json::Object(m) => m
      _ => Map([])
    }
    config_map.set("force", Json::boolean(force))
  }
  // `globals.config` points back at the configuration, and the configuration
  // contains `globals`: building that view from copies is what keeps the tree
  // acyclic. Sharing the map here used to make `raw.stringify()` recurse until
  // the stack died, so a site with a `globals:` block crashed the build.
  let globals = match @core.get(raw, "globals") {
    Json::Object(map) => {
      let inner : Map[String, Json] = Map([])
      for key, value in map {
        inner.set(key, value)
      }
      let config_view = @core.set(raw, "globals", Json::object(inner))
      let exposed : Map[String, Json] = Map([])
      for key, value in inner {
        exposed.set(key, value)
      }
      exposed.set("config", config_view)
      Json::object(exposed)
    }
    _ => @core.jobj([("config", raw)])
  }
  let generate_problems : Array[String] = []
  let generate = generate_value(raw, generate_problems)
  let (bundles, bundle_problems) = parse_bundles(
    @core.get(raw, "bundles"),
    generate.contains("minify"),
  )
  Config::{
    root,
    source,
    dest,
    layouts_dir: string_value(@core.get(raw, "layouts"), "_layouts"),
    includes_dir: string_value(@core.get(raw, "includes"), "_includes"),
    data_dir: string_value(@core.get(raw, "dataDir"), "_data"),
    static_dir: string_value(@core.get(raw, "static"), "static"),
    output_dir: ".fus-cache",
    ignore,
    // The registry decides the default page extensions, so registering a new
    // content format makes its extension a page by default.
    page_exts: string_list(
      @core.get(raw, "pageExtensions"),
      contents.extensions(),
    ),
    engine: @engine.engine_kind(
      string_value(@core.get(raw, "templateEngine"), "minijinja"),
    ),
    permalink: string_value(@core.get(raw, "permalink"), "/:path/"),
    default_layout: string_value(@core.get(raw, "layout"), ""),
    paginate_size: @core.as_int(@core.get(raw, "paginate")),
    taxonomies: string_list(@core.get(raw, "taxonomies"), []),
    asset_hash: @core.truthy(@core.get(raw, "assetHash")),
    image_dimensions: @core.truthy(@core.get(raw, "imageDimensions")),
    alternate_outputs: string_list(@core.get(raw, "alternateOutputs"), []),
    docs_versions: string_list(@core.get(raw, "docsVersions"), []),
    docs_latest: string_value(@core.get(raw, "docsLatest"), ""),
    generate,
    generate_set: match @core.get(raw, "generate") {
      Json::Null =>
        match @core.get(raw, "plugins") {
          Json::Null => false
          _ => true
        }
      _ => true
    },
    generate_legacy: match @core.get(raw, "plugins") {
      Json::Null => false
      _ => true
    },
    generate_problems,
    bundles,
    bundle_problems,
    default_lang,
    languages,
    base_path,
    theme: theme_dir,
    theme_name,
    theme_roots,
    site_data,
    globals,
    raw,
  }
}

///|
/// Absolute or root-relative path to the content source directory.
pub fn Config::source_path(self : Config) -> String {
  @core.join_path(self.root, self.source)
}

///|
/// Why this site cannot be built, or `None` when it can.
///
/// Shared by `check` and the CLI: a config with no content directory produces
/// a zero-page build, which exits `0` and reads as success to CI. Both entry
/// points report the same message instead.
pub async fn Config::source_error(self : Config) -> String? {
  let path = self.source_path()
  if @fs.exists(path) {
    None
  } else {
    Some("content directory \{path} does not exist")
  }
}

///|
/// Absolute or root-relative path to the generated site directory.
pub fn Config::output_path(self : Config) -> String {
  @core.join_path(self.root, self.dest)
}

///|
/// Path to the incremental cache manifest inside the site root.
pub fn Config::cache_path(self : Config) -> String {
  @core.join_path(self.root, self.output_dir)
}

///|
/// Whether a relative path matches any configured ignore prefix.
pub fn Config::is_ignored(self : Config, relative : StringView) -> Bool {
  self.ignore_pattern(relative) is Some(_)
}

///|
/// The `ignore` entry that excludes a relative path, or `None` when the path is
/// scanned. `pages --explain` needs the name: "matches the ignore list" tells an
/// agent nothing it can act on.
pub fn Config::ignore_pattern(self : Config, relative : StringView) -> String? {
  for pattern in self.ignore {
    let mut p = @core.trim(@core.normalize_slashes(pattern))
    // `ignore: [drafts/]` and `ignore: [drafts]` name the same directory.
    if p.length() > 1 && p.has_suffix("/") {
      p = @core.slice(p, 0, p.length() - 1)
    }
    if p == "" {
      continue
    }
    if relative == p || relative.has_prefix("\{p}/") {
      return Some(pattern)
    }
  }
  None
}

///|
/// Whether the site declares more than one language.
pub fn Config::is_multilingual(self : Config) -> Bool {
  self.languages.length() > 0 && self.default_lang != ""
}

///|
/// Whether `code` is a configured language.
pub fn Config::has_lang(self : Config, code : StringView) -> Bool {
  for lang in self.languages {
    if lang.code == code.to_owned() {
      return true
    }
  }
  false
}

///|
/// How a language is labelled in a switcher, or the uppercase code.
pub fn Config::lang_name(self : Config, code : StringView) -> String {
  for lang in self.languages {
    if lang.code == code.to_owned() {
      return lang.name
    }
  }
  code.to_upper().to_owned()
}

///|
/// The URL prefix of a language, empty for the default one.
pub fn Config::lang_prefix(self : Config, code : StringView) -> String {
  if code == "" || code == self.default_lang {
    ""
  } else {
    "/\{code}"
  }
}

///|
/// Path to the configured theme directory, or an empty string when no theme is
/// used. The site root is always searched after the theme, so site files win.
pub fn Config::theme_path(self : Config) -> String {
  if self.theme == "" {
    ""
  } else {
    @core.join_path(self.root, self.theme)
  }
}
