// Build pipeline: config -> templates -> data -> scan -> collections -> render
// -> assets -> plugins -> cache.
//
// The pipeline knows nothing about individual formats or engines: data is parsed
// by a `FormatRegistry`, page bodies by a `ContentRegistry` and templates by a
// `TemplateEnv`. Adding one of those does not touch this file.

///|
/// Run the full build pipeline with the built-in formats and engines.
pub async fn build_site(options : BuildOptions) -> BuildResult {
  build_site_with(
    options,
    @formats.FormatRegistry::builtin(),
    @content.ContentRegistry::builtin(),
    None,
  )
}

///|
/// Run the build pipeline with explicit extension points.
///
/// `formats` parses configuration, `_data` files and front matter, `contents`
/// turns a templated body into HTML, and `engine_env` supplies the template
/// engines (created from the configuration when omitted). Pass prepared
/// registries to build a site that uses a custom data format, page format or
/// template engine.
pub async fn build_site_with(
  options : BuildOptions,
  formats : @formats.FormatRegistry,
  contents : @content.ContentRegistry,
  engine_env : @engine.TemplateEnv?,
) -> BuildResult {
  let started = @env.now()
  reset_debug_clock()
  let cfg = @config.load_config_with(
    options.root,
    options.config,
    options.dest,
    options.force,
    formats,
    contents,
  )
  debug_step("config loaded")
  let config_path = @config.resolve_config_path(options.root, options.config)
  let source_root = cfg.source_path()
  let output_root = cfg.output_path()
  let theme = resolve_theme(cfg)
  let theme_root = theme_path(theme)
  let themed = match theme {
    NoTheme => false
    _ => true
  }
  @core.ensure_dir(output_root) |> ignore
  let prefixes = content_prefixes(cfg)
  let env = match engine_env {
    Some(ready) => ready
    None => @engine.TemplateEnv::with_engine(cfg.engine)
  }
  // The cache key has two independent halves:
  //   * `shared_hash` covers inputs every page reads (config, layouts,
  //     includes, `_data`, the compiled theme). A change here invalidates all.
  //   * `aggregate_hash` covers the *summaries* other pages display (titles,
  //     dates, URLs, tags). Editing a page's body must NOT change it, so a
  //     prose edit only re-renders that page; editing a title does invalidate
  //     the listings that show it.
  // Keeping bodies out of the aggregate is what makes incremental rebuilds
  // incremental. Both halves must match the manifest before a page is reused.
  let shared_sources = StringBuilder(capacity=512)
  shared_sources.write_string(config_path)
  // `raw` is the merged result of the site config and any theme defaults, so
  // editing theme.yaml invalidates the cache just like editing fus.config.yaml.
  // `force` is a build flag, not site content: including it would make a
  // forced build write a manifest that no later ordinary build can use.
  shared_sources.write_string(cache_stringify_config(cfg.raw))
  // Layouts compiled into the binary are part of the cache key too: changing the
  // built-in theme has to invalidate pages that were rendered with it. The
  // templates themselves are not strings any more, so the package carries a
  // revision instead — `theme_test.mbt` fails when it was not bumped after an
  // edit to a `.mtpl`.
  if theme == BuiltinTheme {
    shared_sources.write_string(theme_signature())
  }
  debug_step("loading layouts")
  load_templates(cfg, env, shared_sources, theme_root)
  debug_step("loading data")
  let data = load_data(cfg, shared_sources, formats, theme_root)
  let site_ctx = @core.merge(cfg.globals, cfg.site_data)
  let base_ctx = @core.set(site_ctx, "site", site_ctx)
  let base_ctx = @core.set(base_ctx, "data", data)
  let base_ctx = @core.set(base_ctx, "config", cfg.raw)
  let manifest = read_manifest(cfg.cache_path())
  let cached_files = @core.get(manifest, "files")
  let new_files : Map[String, Json] = Map([])
  let pages : Array[Page] = []
  let assets : Array[(String, String)] = []
  for
    rel in @core.collect_files(source_root, fn(p) {
      is_excluded(p, cfg, prefixes)
    }) {
    if rel == "" {
      continue
    }
    if is_page_file(rel, cfg) {
      match load_page(cfg, formats, options, source_root, base_ctx, rel) {
        Some(page) => pages.push(page)
        None => ()
      }
    } else {
      assets.push((source_root, rel))
    }
  }
  // Only the fields another page can display belong in the aggregate. The raw
  // body is deliberately absent: a prose edit changes only the edited page's
  // own hash, while a title/date/tag change invalidates the collection and
  // listing pages that read those summaries.
  let aggregate_sources = StringBuilder(capacity=512)
  for page in pages {
    aggregate_sources.write_string(page.dest)
    aggregate_sources.write_string(page.url)
    aggregate_sources.write_string(cache_stringify(page_summary(page.data)))
  }
  debug_step("computing cache")
  let shared_hash = @core.hash(shared_sources.to_string())
  let aggregate_hash = @core.hash(aggregate_sources.to_string())
  let shared_valid = !options.force &&
    @core.get(manifest, "global") == @core.jstr(shared_hash)
  let aggregate_valid = @core.get(manifest, "aggregate") ==
    @core.jstr(aggregate_hash)
  let cache_valid = shared_valid && aggregate_valid
  debug_step("rendering pages")
  // Minify before the file is written: the old post-pass re-read every page
  // from disk and rewrote it, which doubled both the writes and the I/O.
  let shrink = cfg.plugins.contains("minify")
  let collections = build_collections(pages)
  let lang_index = build_lang_index(pages)
  let needs_collections = uses_collections(pages, env)
  let generated : Array[Page] = []
  let mut skipped = 0
  let mut writes = 0
  // Pages that end up with no shell are counted, not printed per page: a site
  // that opted out of the theme would otherwise get one line per file. `check`
  // names the files.
  let shellless : Array[String] = []
  let missing_layouts : Array[String] = []
  let template_errors : Array[String] = []
  for page in pages {
    let out_path = @core.join_path(output_root, page.dest)
    let fresh = page_hash_of(page)
    new_files.set(page.dest, @core.jstr(fresh))
    let key = match @core.get(cached_files, page.dest) {
      Json::String(s) => s
      _ => ""
    }
    if cache_valid && key == fresh && @fs.exists(out_path) {
      skipped += 1
      continue
    }
    let ctx = page_context(
      page, collections, cfg, lang_index, needs_collections,
    )
    let body_html = @content.render_body(
      page.body,
      page.src,
      ctx,
      env,
      contents,
    )
    match
      page_shell(
        body_html,
        ctx,
        cfg,
        fn(name) { layout_exists(name, env, theme) },
        themed,
      ) {
      Missing(_) => missing_layouts.push(page.src)
      NoLayout => shellless.push(page.src)
      _ => ()
    }
    let output = render_page(body_html, ctx, cfg, env, theme, 0)
    // A template that fails to compile renders as an HTML comment. Shipping
    // that comment silently left a broken page in CI green builds; surface it
    // as a warning naming the page instead.
    if has_template_error(output) {
      template_errors.push(page.src)
    }
    let output = if shrink { minify_html(output) } else { output }
    if @core.write_if_changed(out_path, output) {
      writes += 1
    }
  }
  debug_step("pagination")
  for page in pages {
    let page_size = @core.as_int(@core.get(page.data, "paginate"))
    if page_size <= 0 {
      continue
    }
    let collection_name = str_field(page.data, "collectionSrc", "all")
    let scoped = filter_collection(
      collections,
      str_field(page.data, "lang", ""),
    )
    let source_list = @core.as_array(@core.get(scoped, collection_name))
    if source_list.length() <= page_size {
      continue
    }
    let total_pages = (source_list.length() + page_size - 1) / page_size
    for p = 1; p < total_pages; p = p + 1 {
      // A paginated page renders collection summaries and the shared theme, so
      // its key covers the page itself, both halves of the cache signature and
      // the slice index. This is computed before rendering so an unchanged
      // slice can be skipped entirely.
      let fresh = @core.hash(
        "\{page_hash_of(page)}\{p}\{shared_hash}\{aggregate_hash}",
      )
      let url = "\{page.url}page/\{p + 1}/"
      let dest_rel = url_to_dest(url)
      let out_path = @core.join_path(output_root, dest_rel)
      new_files.set(dest_rel, @core.jstr(fresh))
      let key = match @core.get(cached_files, dest_rel) {
        Json::String(s) => s
        _ => ""
      }
      if cache_valid && key == fresh && @fs.exists(out_path) {
        skipped += 1
        // Plugins skip paginated pages, but `generated` still counts them as
        // output so the summary stays stable across a cache hit.
        generated.push(Page::{
          src: page.src,
          dest: dest_rel,
          url,
          data: page.data,
          body: page.body,
          html: page.html,
          output: "",
          paginated: true,
          skip: false,
        })
        continue
      }
      let start = p * page_size
      let end = (start + page_size).min(source_list.length())
      let slice_items : Array[Json] = []
      for i = start; i < end; i = i + 1 {
        slice_items.push(source_list[i])
      }
      let pagination = make_pagination(
        slice_items,
        p + 1,
        page_size,
        source_list.length(),
        page.url,
        total_pages,
      )
      let ctx = @core.set(page.data, "collections", scoped)
      let ctx = @core.set(ctx, "page", page.data)
      let ctx = @core.set(ctx, "pagination", pagination)
      let ctx = attach_languages(ctx, cfg, lang_index)
      let body_html = @content.render_body(
        page.body,
        page.src,
        ctx,
        env,
        contents,
      )
      let output = render_page(body_html, ctx, cfg, env, theme, 0)
      if has_template_error(output) {
        template_errors.push("\{page.src} (page \{p + 1})")
      }
      let output = if shrink { minify_html(output) } else { output }
      if @core.write_if_changed(out_path, output) {
        writes += 1
      }
      generated.push(Page::{
        src: page.src,
        dest: dest_rel,
        url,
        data: ctx,
        body: page.body,
        html: page.html,
        output,
        paginated: true,
        skip: false,
      })
    }
  }
  debug_step("assets")
  // Theme assets are copied first; same-named site files win in `copy_assets`.
  if theme_root != "" {
    let theme_static = @core.join_path(theme_root, cfg.static_dir)
    for rel in @core.collect_files(theme_static, fn(_) { false }) {
      assets.push((theme_static, rel))
    }
  }
  let static_root = @core.join_path(cfg.root, cfg.static_dir)
  for rel in @core.collect_files(static_root, fn(_) { false }) {
    assets.push((static_root, rel))
  }
  let (asset_count, asset_skipped, asset_writes) = copy_assets(
    assets, output_root, cached_files, new_files, cache_valid,
  )
  skipped += asset_skipped
  writes += asset_writes
  let mut asset_total = asset_count
  // The built-in stylesheet is linked by the compiled `base`, so it is worth
  // writing only when that layout can still be used: a site that overrides
  // `base` links its own CSS. Whether a page was rendered is not a signal —
  // a fully cached build renders nothing and must still claim the file, or the
  // stale-output pass deletes a stylesheet the site uses.
  if theme == BuiltinTheme && !env.sources.contains("base") && !pages.is_empty() {
    let (count, extra_skipped, extra_writes) = write_embedded_assets(
      @theme.assets(),
      output_root,
      cached_files,
      new_files,
      cache_valid,
    )
    asset_total += count
    skipped += extra_skipped
    writes += extra_writes
  }
  debug_step("plugins")
  let all_outputs : Array[Page] = []
  for p in pages {
    all_outputs.push(p)
  }
  for p in generated {
    all_outputs.push(p)
  }
  // Every path this build already writes. Plugins are last, so without this set
  // a `static/robots.txt` would be silently replaced by the `robots` plugin:
  // same name, later writer, and the site's own file loses.
  let reserved : Map[String, Bool] = Map([])
  for key in new_files.keys() {
    reserved.set(key, true)
  }
  let blocked_plugins : Array[String] = []
  let deferred_plugins : Array[String] = []
  for plugin in cfg.plugins {
    // Plugin outputs join the manifest so that disabling a plugin later removes
    // the file it used to write.
    let report = run_plugin(plugin, cfg, all_outputs, site_ctx, env, reserved)
    for rel in report.written {
      new_files.set(
        rel,
        @core.jstr(@core.hash("plugin:\{rel}:\{shared_hash}:\{aggregate_hash}")),
      )
      reserved.set(rel, true)
    }
    for rel in report.blocked {
      blocked_plugins.push(rel)
    }
    for rel in report.deferred {
      deferred_plugins.push(rel)
    }
  }
  debug_step("removing stale outputs")
  // Outputs from deleted pages, renamed permalinks, removed assets or disabled
  // plugins would otherwise stay on disk forever and remain publicly reachable.
  // Everything in the manifest is a file this build wrote once, so anything the
  // current build did not claim is stale.
  for key in @core.keys(cached_files) {
    match new_files.get(key) {
      None => {
        let stale = @core.join_path(output_root, key)
        if @fs.exists(stale) && @fs.kind(stale) == Regular {
          @fs.remove(stale, allow_missing=true) |> ignore
        }
      }
      Some(_) => ()
    }
  }
  debug_step("writing manifest")
  write_manifest(cfg.cache_path(), shared_hash, aggregate_hash, new_files)
  |> ignore
  let warnings : Array[String] = []
  if !shellless.is_empty() {
    warnings.push(
      "\{shellless.length()} page(s) have no layout; the output is an HTML fragment. Add `layout:` in front matter, or a `_layouts/base.jinja`, or drop `theme: none`.",
    )
  }
  if !missing_layouts.is_empty() {
    warnings.push(
      "\{missing_layouts.length()} page(s) name a layout that does not exist; those pages were written without it.",
    )
  }
  if !blocked_plugins.is_empty() {
    warnings.push(
      "plugin output skipped: the site already writes \{blocked_plugins.join(", ")}. Rename the site file, or drop that plugin from `plugins`.",
    )
  }
  if !deferred_plugins.is_empty() && cfg.plugins_set {
    warnings.push(
      "\{deferred_plugins.join(", ")} not written: they need `site.url`. Set it in the configuration to publish absolute links.",
    )
  }
  if !template_errors.is_empty() {
    warnings.push(
      "template errors in \{template_errors.length()} page(s): \{template_errors.join(", ")}. The pages were written with a visible error comment; fix the template syntax.",
    )
  }
  BuildResult::{
    pages: pages.length(),
    generated: generated.length(),
    assets: asset_total,
    skipped,
    writes,
    warnings,
    // `@env.now()` is already in milliseconds; dividing by 1e6 reported 0 ms
    // for every build.
    elapsed_ms: (@env.now() - started).reinterpret_as_int64(),
  }
}

// Load layouts and includes into the template environment. Both the bare name
// (`post`) and the file name (`post.jinja`) are registered, so both `layout:
// post` and `include "note.jinja"` resolve. A theme on disk loads first, then
// the site; a later file with the same name replaces an earlier one. Sources
// are collected before registration so an override never leaves the overridden
// version inside the engine.
//
// The built-in theme is compiled (`@theme`), not registered here: it has no
// source to parse and needs no override path. A compiled layout is rendered by
// `render_page` only when no file of that name was registered here.

///|
async fn load_templates(
  cfg : @config.Config,
  env : @engine.TemplateEnv,
  sources : StringBuilder,
  theme_root : String,
) -> Unit {
  let layout_root = @core.join_path(cfg.root, cfg.layouts_dir)
  let include_root = @core.join_path(cfg.root, cfg.includes_dir)
  let roots : Array[String] = []
  if theme_root != "" {
    roots.push(@core.join_path(theme_root, cfg.layouts_dir))
    roots.push(@core.join_path(theme_root, cfg.includes_dir))
  }
  roots.push(layout_root)
  roots.push(include_root)
  let found : Map[String, String] = Map([])
  let kinds : Map[String, String] = Map([])
  for root in roots {
    for rel in @core.collect_files(root, fn(_) { false }) {
      if !is_page_file(rel, cfg) {
        continue
      }
      let text = @core.read_text_or(@core.join_path(root, rel), "")
      sources.write_string(text)
      let dotted = @core.extname(rel)
      let ext = if dotted.has_prefix(".") {
        @core.slice(dotted, 1, dotted.length())
      } else {
        dotted
      }
      found.set(@core.strip_ext(rel), text)
      found.set(rel, text)
      kinds.set(@core.strip_ext(rel), ext)
      kinds.set(rel, ext)
    }
  }
  for name, text in found {
    let ext = match kinds.get(name) {
      Some(kind) => kind
      None => ""
    }
    env.add_with(name, text, ext)
  }
}

// Read `_data` files into one tree. Markdown data files contribute their front
// matter; every format registered in `formats` is accepted. Theme data is the
// base and site data is merged on top, so a partial override keeps the theme's
// other keys.

///|
async fn load_data(
  cfg : @config.Config,
  sources : StringBuilder,
  formats : @formats.FormatRegistry,
  theme_root : String,
) -> Json {
  let from_theme = if theme_root == "" {
    Json::object(Map([]))
  } else {
    read_data_dir(@core.join_path(theme_root, cfg.data_dir), sources, formats)
  }
  let from_site = read_data_dir(
    @core.join_path(cfg.root, cfg.data_dir),
    sources,
    formats,
  )
  @core.merge(from_theme, from_site)
}

// Parse every supported data file of one directory into a flat tree.

///|
async fn read_data_dir(
  data_root : String,
  sources : StringBuilder,
  formats : @formats.FormatRegistry,
) -> Json {
  let data = Json::object(Map([]))
  for rel in @core.collect_files(data_root, fn(_) { false }) {
    let kind = @formats.format_of_path(rel)
    let text = @core.read_text_or(@core.join_path(data_root, rel), "")
    let parsed = if formats.supports(kind) {
      sources.write_string(text)
      formats.parse(text, kind)
    } else if kind == "md" || kind == "markdown" {
      sources.write_string(text)
      let (meta, _) = @formats.split_front_matter(text)
      meta
    } else {
      continue
    }
    set_path(data, @core.strip_ext(rel), parsed)
  }
  data
}

// Read one source file into a page, or `None` when it is skipped.

///|
async fn load_page(
  cfg : @config.Config,
  formats : @formats.FormatRegistry,
  options : BuildOptions,
  source_root : String,
  base_ctx : Json,
  rel : String,
) -> Page? {
  let text = @core.read_text_or(@core.join_path(source_root, rel), "")
  let (front, body) = @formats.split_front_matter_with(text, formats)
  let (lang, page_rel) = split_language(rel, cfg)
  let no_ext = @core.strip_ext(page_rel)
  let url = page_url(cfg, front, rel)
  if url == "" {
    return None
  }
  let draft = bool_field(front, "draft")
  if draft && !options.drafts {
    return None
  }
  let mut data = @core.merge(base_ctx, front)
  // `paginate` in the site config is the default page size for archive pages.
  // Only pages that opt into a collection get the default; applying it to every
  // page would also remove regular posts from their own collections.
  if cfg.paginate_size > 0 && str_field(front, "collectionSrc", "") != "" {
    match @core.get(front, "paginate") {
      Json::Null =>
        data = @core.set(
          data,
          "paginate",
          @core.jnum(cfg.paginate_size.to_double()),
        )
      _ => ()
    }
  }
  data = set_str(data, "url", url)
  data = set_str(data, "src", rel)
  data = set_str(data, "file", @core.basename(rel))
  data = set_str(data, "slug", str_field(front, "slug", @core.basename(no_ext)))
  data = set_str(data, "path", no_ext)
  data = set_str(data, "dir", page_rel)
  data = set_str(data, "lang", lang)
  data = set_str(data, "base", cfg.lang_prefix(lang))
  data = set_str(data, "root", cfg.base_path)
  data = @core.set(
    data,
    "strings",
    @i18n.catalog(@core.get(base_ctx, "data"), lang, cfg.default_lang),
  )
  data = set_str(data, "date", str_field(front, "date", date_from_name(no_ext)))
  data = set_str(
    data,
    "collection",
    str_field(front, "collection", @core.dirname(no_ext)),
  )
  data = set_str(
    data,
    "category",
    str_field(front, "category", str_field(front, "collection", "posts")),
  )
  data = @core.set(data, "draft", @core.jbool(draft))
  data = @core.set(
    data,
    "tags",
    @core.jarr(list_field(front, "tags").map(fn(t) { @core.jstr(t) })),
  )
  Some(Page::{
    src: rel,
    dest: url_to_dest(url),
    url,
    data,
    body,
    html: body,
    output: body,
    paginated: false,
    skip: false,
  })
}

// The cache key of a page: its merged context (front matter included), its raw
// body, the shared hash and the layout it uses.

// `config.force` is a build flag, not site content: normalise it out of cache
// keys so a forced build writes a manifest the next ordinary build can reuse.
// Only the `force` key of an object that *is* the config is removed — a user's
// own front matter field named `force` must still take part in the key.

///|
fn strip_config_force(value : Json, is_config : Bool) -> Json {
  match value {
    Json::Object(map) => {
      let out : Map[String, Json] = Map([])
      for key, item in map {
        if is_config && key == "force" {
          continue
        }
        out.set(key, strip_config_force(item, key == "config"))
      }
      Json::object(out)
    }
    Json::Array(items) =>
      Json::array(items.map(fn(item) { strip_config_force(item, false) }))
    _ => value
  }
}

///|
fn cache_stringify(value : Json) -> String {
  strip_config_force(value, false).stringify()
}

///|
fn cache_stringify_config(value : Json) -> String {
  strip_config_force(value, true).stringify()
}

// The subset of a page's data that other pages can render: collection and
// navigation summaries, dates, titles and URLs. Everything else (the shared
// site graph and the body) is either in `shared_hash` or in the page's own
// hash. Keeping this list explicit is what preserves correctness while letting
// a prose-only edit stay incremental.
//

///|
fn page_summary(data : Json) -> Json {
  let keys = [
    "title", "date", "url", "src", "slug", "path", "dir", "lang", "base", "root",
    "collection", "category", "tags", "permalink", "draft", "order", "weight", "nav",
    "doc", "description",
  ]
  let out : Map[String, Json] = Map([])
  for key in keys {
    let value = @core.get(data, key)
    if value != Json::null() {
      out.set(key, value)
    }
  }
  Json::object(out)
}

///|
fn page_hash_of(page : Page) -> String {
  @core.hash(
    "\{cache_stringify(page.data)}\{page.body}\{str_field(page.data, "layout", "")}",
  )
}

// Both template engines render a compile/render failure as an HTML comment so
// one bad template cannot abort the whole build. Detect that marker before the
// output is written so the build can report it instead of shipping it silently.
//

///|
fn has_template_error(output : String) -> Bool {
  output.contains("<!-- template error") || output.contains("<!-- liquid error")
}

// Build the template context of one page: front matter stays available as flat
// keys, and the same values are nested under `page` so bodies and layouts can
// use one spelling. Page 1 of the page's own pagination is added when the page
// drives a paginated collection.

///|
fn page_context(
  page : Page,
  collections : Json,
  cfg : @config.Config,
  index : Map[String, Map[String, String]],
  use_collections : Bool,
) -> Json {
  let lang = str_field(page.data, "lang", "")
  let page_size = @core.as_int(@core.get(page.data, "paginate"))
  let scoped = if use_collections || page_size > 0 {
    filter_collection(collections, lang)
  } else {
    collection_names(collections)
  }
  let ctx = @core.set(page.data, "collections", scoped)
  let ctx = @core.set(ctx, "page", page.data)
  if page_size <= 0 {
    return attach_languages(ctx, cfg, index)
  }
  let list = @core.as_array(
    @core.get(scoped, str_field(page.data, "collectionSrc", "all")),
  )
  let total_pages = (list.length() + page_size - 1) / page_size
  let first : Array[Json] = []
  for i = 0; i < list.length().min(page_size); i = i + 1 {
    first.push(list[i])
  }
  let ctx = @core.set(
    ctx,
    "pagination",
    make_pagination(first, 1, page_size, list.length(), page.url, total_pages),
  )
  attach_languages(ctx, cfg, index)
}

// Keep only the collection names, each represented by a one-item placeholder
// list. `build_collections` only creates a key for a non-empty collection, and
// the compiled theme checks `page.collections.blog` for non-emptiness to show
// the Blog link; it never reads the item. Templates that iterate are detected
// by `uses_collections` and receive the full lists instead.

///|
fn collection_names(collections : Json) -> Json {
  let out : Map[String, Json] = Map([])
  match collections {
    Json::Object(map) =>
      for key, _value in map {
        out.set(key, Json::array([Json::object(Map([]))]))
      }
    _ => ()
  }
  Json::object(out)
}

// Whether a template *reads* the `collections` variable, as opposed to merely
// mentioning the word in prose, a code fence or a template comment. A false
// positive costs a deep conversion (slower); a false negative ships wrong HTML,
// so the scan deliberately errs toward "yes" whenever the token looks like a
// variable reference.
//

///|
fn is_ident_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') ||
  c == '_'
}

///|
fn is_var_end(c : Char) -> Bool {
  match c {
    '.' | '[' | '|' | ' ' | '}' | '%' | '\n' => true
    _ => false
  }
}

///|
fn reads_collections(text : StringView) -> Bool {
  let s = text.to_owned()
  let len = s.length()
  let mut i = 0
  let mut in_fence = false
  let mut in_comment = false
  while i < len {
    if in_fence {
      if @core.slice(s, i, (i + 3).min(len)) == "```" {
        in_fence = false
        i += 3
      } else {
        i += 1
      }
      continue
    }
    if in_comment {
      if @core.slice(s, i, (i + 2).min(len)) == "#}" {
        in_comment = false
        i += 2
      } else {
        i += 1
      }
      continue
    }
    if @core.slice(s, i, (i + 3).min(len)) == "```" {
      in_fence = true
      i += 3
      continue
    }
    if @core.slice(s, i, (i + 2).min(len)) == "{#" {
      in_comment = true
      i += 2
      continue
    }
    if @core.slice(s, i, (i + 11).min(len)) == "collections" {
      let end = i + 11
      // Word boundaries avoid `mycollections` and `collections_extra`. The
      // right side accepts what follows a variable in Jinja/Liquid; when in
      // doubt we accept, since a false positive only costs a deep conversion.
      let left_ok = i == 0 || !is_ident_char(@core.char_at(s, i - 1))
      let right_ok = end >= len || is_var_end(@core.char_at(s, end))
      if left_ok && right_ok {
        return true
      }
    }
    i += 1
  }
  false
}

// Only templates that actually read `collections` need the derived page lists.
// The compiled built-in theme does not iterate them, so the common case avoids
// converting the whole collection graph for every rendered page. An archive
// page always needs the full lists to build its pagination slice.

///|
fn uses_collections(pages : Array[Page], env : @engine.TemplateEnv) -> Bool {
  for page in pages {
    if reads_collections(page.body) {
      return true
    }
  }
  for _name, source in env.sources {
    if reads_collections(source) {
      return true
    }
  }
  false
}

// Map a page path (without the language prefix) to the URL of every language
// that has a page at that path, so a switcher can link to real translations.

///|
fn build_lang_index(pages : Array[Page]) -> Map[String, Map[String, String]] {
  let index : Map[String, Map[String, String]] = Map([])
  for page in pages {
    let lang = str_field(page.data, "lang", "")
    if lang == "" {
      continue
    }
    let path = str_field(page.data, "path", "")
    let entry = match index.get(path) {
      Some(existing) => existing
      None => {
        let created : Map[String, String] = Map([])
        index.set(path, created)
        created
      }
    }
    entry.set(lang, page.url)
  }
  index
}

// Expose `page.langs` and `page.translations`: one entry per configured
// language, with `active` marking the current one and `url` pointing at the
// translation, or at that language's home page when the page is not translated.

///|
fn attach_languages(
  ctx : Json,
  cfg : @config.Config,
  index : Map[String, Map[String, String]],
) -> Json {
  if !cfg.is_multilingual() {
    return ctx
  }
  let page_data = @core.get(ctx, "page")
  let path = str_field(page_data, "path", "")
  let lang = str_field(page_data, "lang", "")
  let siblings = index.get(path)
  let list : Array[Json] = []
  for item in cfg.languages {
    let url = match siblings {
      Some(translations) =>
        match translations.get(item.code) {
          Some(found) => found
          None => ""
        }
      None => ""
    }
    let target = if url != "" { url } else { "\{cfg.lang_prefix(item.code)}/" }
    list.push(
      @core.jobj([
        ("code", @core.jstr(item.code)),
        ("name", @core.jstr(item.name)),
        ("url", @core.jstr(target)),
        ("active", @core.jbool(item.code == lang)),
        // `url` falls back to the language's home page, so a switcher never
        // 404s. An `hreflang` link is a different claim — that the two URLs are
        // the same page — so the built-in theme needs to tell the two cases
        // apart. `default` names the language `x-default` points at.
        ("translated", @core.jbool(url != "")),
        ("default", @core.jbool(item.code == cfg.default_lang)),
      ]),
    )
  }
  let page = @core.set(page_data, "langs", @core.jarr(list))
  let page = @core.set(page, "translations", @core.jarr(list))
  // Layouts receive the whole context as `page`, page bodies receive the page
  // data as `page`; expose the switcher in both shapes.
  let ctx = @core.set(ctx, "langs", @core.jarr(list))
  let ctx = @core.set(ctx, "translations", @core.jarr(list))
  @core.set(ctx, "page", page)
}

// Copy static assets, returning `(copied, skipped, written)`.

///|
async fn copy_assets(
  assets : Array[(String, String)],
  output_root : String,
  cached_files : Json,
  new_files : Map[String, Json],
  cache_valid : Bool,
) -> (Int32, Int32, Int32) {
  // A site asset replaces a same-named theme asset. Resolve that before
  // checking the cache; otherwise the theme copy can be written first and the
  // site copy skipped as "cached", leaving the theme version in the output.
  let selected : Map[String, String] = Map([])
  for (asset_root, rel) in assets {
    selected.set(rel, asset_root)
  }
  let mut count = 0
  let mut skipped = 0
  let mut writes = 0
  for rel, asset_root in selected {
    let source = @core.join_path(asset_root, rel)
    let target = @core.join_path(output_root, rel)
    // Hash the file's bytes, not its mtime. `touch` changes mtime without
    // changing content, which used to invalidate the asset and force a re-read
    // on every watcher event. A content hash is stable across checkouts and
    // editor save patterns, so only a real change costs work.
    let content = @fs.read_binary(source) catch { _ => continue }
    let asset_hash = "asset:\{rel}:\{bytes_hash(content)}"
    new_files.set(rel, @core.jstr(asset_hash))
    let cached = match @core.get(cached_files, rel) {
      Json::String(s) => s
      _ => ""
    }
    if cache_valid && cached == asset_hash && @fs.exists(target) {
      skipped += 1
      continue
    }
    let old = if @fs.exists(target) {
      @fs.read_binary(target) catch {
        _ => b""
      }
    } else {
      b""
    }
    if old != content {
      @core.ensure_dir(@core.dirname(target)) |> ignore
      @fs.write_binary(target, content)
      writes += 1
    }
    count += 1
  }
  (count, skipped, writes)
}

// Write assets that live in the binary rather than on disk. The manifest key is
// derived from the contents, so editing the built-in stylesheet invalidates it.

///|
async fn write_embedded_assets(
  files : Array[(String, String)],
  output_root : String,
  cached_files : Json,
  new_files : Map[String, Json],
  cache_valid : Bool,
) -> (Int32, Int32, Int32) {
  let mut count = 0
  let mut skipped = 0
  let mut writes = 0
  for (rel, text) in files {
    // A site file of the same name was copied already and owns the manifest
    // entry; writing the built-in copy would overwrite it.
    let claimed = match new_files.get(rel) {
      Some(_) => true
      None => false
    }
    if claimed {
      continue
    }
    let digest = @core.hash("builtin:\{rel}:\{text}")
    new_files.set(rel, @core.jstr(digest))
    let cached = match @core.get(cached_files, rel) {
      Json::String(s) => s
      _ => ""
    }
    let target = @core.join_path(output_root, rel)
    if cache_valid && cached == digest && @fs.exists(target) {
      skipped += 1
      continue
    }
    if @core.write_if_changed(target, text) {
      writes += 1
    }
    count += 1
  }
  (count, skipped, writes)
}

// FNV-1a over the raw bytes. Unlike mtime this is stable across touch, editor
// save patterns and fresh checkouts; an asset is only invalidated when its
// content actually changes. 32 bits is ample for a cache key, and `write_if_changed`
// still compares full bytes before writing.
//

///|
fn bytes_hash(bytes : Bytes) -> String {
  // 31-bit seed/multiplier keep every intermediate inside Int's signed range.
  let mut hash = 216613626
  for byte in bytes {
    hash = ((hash ^ byte.to_int()) * 16777619) & 0x7FFFFFFF
  }
  "\{hash}"
}

// Apply a layout chain to a rendered page body.
//
// A name resolves to a file in `_layouts` first and to a compiled layout of the
// built-in theme second, so a site overrides one layout without giving up the
// rest of the theme.

///|
fn layout_exists(
  name : StringView,
  env : @engine.TemplateEnv,
  theme : ThemeSource,
) -> Bool {
  env.sources.contains(name.to_owned()) ||
  (theme == BuiltinTheme && @theme.has_layout(name))
}

///|
fn render_page(
  body : String,
  ctx : Json,
  cfg : @config.Config,
  env : @engine.TemplateEnv,
  theme : ThemeSource,
  depth : Int32,
) -> String {
  if depth > 8 {
    return body
  }
  // Layouts read the metadata the built-in shell writes through `page.seo`.
  // Resolving it here means an ejected `base.jinja` does not have to rebuild
  // canonical URLs, Open Graph values or JSON-LD in template syntax.
  let ctx = @core.set(ctx, "seo", seo_of(ctx).to_json())
  let themed = match theme {
    NoTheme => false
    _ => true
  }
  let layout_name = match
    page_shell(
      body,
      ctx,
      cfg,
      fn(name) { layout_exists(name, env, theme) },
      themed,
    ) {
    Applied(name) => name
    _ => return body
  }
  match env.sources.get(layout_name) {
    Some(source) => {
      let (front, _template) = @formats.split_front_matter(source)
      let scope = @core.merge(ctx, front)
      let scope = @core.set(scope, "page", ctx)
      // `body` and `content` are injected as trusted HTML by the engine.
      let rendered = @engine.render_layout(layout_name, scope, body, env)
      let parent = str_field(front, "layout", "")
      if parent == "" || parent == layout_name {
        rendered
      } else {
        let parent_ctx = @core.set(scope, "layout", @core.jstr(parent))
        render_page(rendered, parent_ctx, cfg, env, theme, depth + 1)
      }
    }
    None =>
      match
        render_builtin(layout_name, ctx, body, fn(name) {
          theme_slot(name, ctx, env)
        }) {
        Some((rendered, "")) => rendered
        Some((rendered, parent)) => {
          let parent_ctx = @core.set(ctx, "layout", @core.jstr(parent))
          render_page(rendered, parent_ctx, cfg, env, theme, depth + 1)
        }
        None => body
      }
  }
}
