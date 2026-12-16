// Build pipeline: config -> templates -> data -> scan -> collections -> render
// -> assets -> generators -> cache.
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
  let themed = match theme {
    NoTheme => false
    _ => true
  }
  // The validator renders the site without writing it: creating the output
  // directory would already be a side effect `check` promises not to have.
  if !options.render_only {
    @core.ensure_dir(output_root) |> ignore
  }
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
  load_templates(cfg, env, shared_sources, cfg.theme_roots)
  debug_step("loading data")
  let data = load_data(cfg, shared_sources, formats, cfg.theme_roots)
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
  // Taxonomy pages are derived from the scanned pages, so they are added before
  // the aggregate signature: changing a tag must invalidate /tags/ as well as
  // the page that carries it.
  let taxonomy = build_taxonomies(pages, cfg, base_ctx)
  for page in taxonomy.pages {
    pages.push(page)
  }
  // Assets are planned before pages render: a fingerprinted CSS/JS name has to
  // be known when the HTML is rewritten, not after it has been written.
  for theme_root in cfg.theme_roots {
    let theme_static = @core.join_path(theme_root, cfg.static_dir)
    for rel in @core.collect_files(theme_static, fn(_) { false }) {
      assets.push((theme_static, rel))
    }
  }
  let static_root = @core.join_path(cfg.root, cfg.static_dir)
  for rel in @core.collect_files(static_root, fn(_) { false }) {
    assets.push((static_root, rel))
  }
  let use_embedded = theme == BuiltinTheme &&
    !env.sources.contains("base") &&
    !pages.is_empty()
  let embedded_assets : Array[(String, String)] = if use_embedded {
    @theme.assets()
  } else {
    []
  }
  // Bundles are concatenated before pages render: their content decides a
  // fingerprinted name, and `rewrite_asset_urls` has to know that name while
  // the HTML is being built.
  let bundle_roots : Array[String] = [source_root]
  for theme_root in cfg.theme_roots {
    bundle_roots.push(@core.join_path(theme_root, cfg.static_dir))
  }
  bundle_roots.push(static_root)
  let taken : Map[String, Bool] = Map([])
  for (_asset_root, rel) in assets {
    taken.set(rel, true)
  }
  for (rel, _text) in embedded_assets {
    taken.set(rel, true)
  }
  let bundle_plan = plan_bundles(cfg, bundle_roots, fn(rel) {
    taken.contains(rel)
  })
  let asset_plan = plan_assets(
    assets,
    embedded_assets,
    bundle_plan.outputs,
    cfg,
  )
  for (rel, target) in asset_plan.entries() {
    if rel != target {
      shared_sources.write_string(rel)
      shared_sources.write_string(target)
    }
  }
  for (rel, size) in asset_plan.image_entries() {
    shared_sources.write_string(rel)
    shared_sources.write_string("\{size.width}x\{size.height}")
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
  let shrink = cfg.generate.contains("minify")
  let collections = build_collections(pages)
  let lang_index = build_lang_index(pages)
  let needs_collections = uses_collections(pages, env)
  let generated : Array[Page] = []
  let mut skipped = 0
  let mut writes = 0
  // Rendered documents wait here until a batch is handed to the IO worker pool,
  // so writing a page overlaps with rendering the next one. Bounded by
  // `write_batch_size`; `render_only` never fills it.
  let mut pending : Array[(String, String)] = []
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
      page,
      collections,
      cfg,
      lang_index,
      taxonomy.links,
      needs_collections,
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
    let output = rewrite_asset_urls(output, asset_plan)
    let output = rewrite_image_dimensions(
      output,
      asset_plan.images,
      cfg.base_path,
    )
    if !options.render_only {
      pending.push((out_path, output))
      if pending.length() >= write_batch_size {
        writes += write_batch(pending)
        pending = []
      }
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
        // Generators skip paginated pages, but `generated` still counts them as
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
          generated: true,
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
      let ctx = attach_taxonomy_links(
        attach_languages(ctx, cfg, lang_index),
        page,
        taxonomy.links,
      )
      let ctx = attach_alternates(ctx, page, cfg)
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
      let output = rewrite_asset_urls(output, asset_plan)
      let output = rewrite_image_dimensions(
        output,
        asset_plan.images,
        cfg.base_path,
      )
      if !options.render_only {
        pending.push((out_path, output))
        if pending.length() >= write_batch_size {
          writes += write_batch(pending)
          pending = []
        }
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
        generated: true,
        skip: false,
      })
    }
  }
  // Everything rendered so far must be on disk before assets, generators and
  // the stale-output pass run: they compare against the output tree.
  if !options.render_only && pending.length() > 0 {
    writes += write_batch(pending)
    pending = []
  }
  debug_step("assets")
  // `assets` reports the planned set, not the files copied this run: a cached
  // rebuild copies nothing, and "0 assets" for a site that has a stylesheet
  // reads as if the asset had disappeared. Work per run is `writes`/`skipped`.
  let asset_total = asset_plan.count()
  // A render-only pass copies nothing: `check` must leave `_site` untouched.
  if !options.render_only {
    let (_asset_copied, asset_skipped, asset_writes) = copy_assets(
      assets,
      output_root,
      cached_files,
      new_files,
      cache_valid,
      asset_plan.targets,
      shrink,
    )
    skipped += asset_skipped
    writes += asset_writes
  }
  // The built-in stylesheet is linked by the compiled `base`, so it is worth
  // writing only when that layout can still be used: a site that overrides
  // `base` links its own CSS. Whether a page was rendered is not a signal —
  // a fully cached build renders nothing and must still claim the file, or the
  // stale-output pass deletes a stylesheet the site uses.
  if !options.render_only && !embedded_assets.is_empty() {
    let (_embedded_written, extra_skipped, extra_writes) = write_embedded_assets(
      embedded_assets,
      output_root,
      cached_files,
      new_files,
      cache_valid,
      asset_plan.targets,
      shrink,
    )
    skipped += extra_skipped
    writes += extra_writes
  }
  // Bundles are written after the assets they read: a site asset shadows a
  // theme file of the same name, and the plan already resolved that.
  if !options.render_only && bundle_plan.outputs.length() > 0 {
    let (_bundle_written, bundle_skipped, bundle_writes) = write_bundles(
      bundle_plan.outputs,
      output_root,
      cached_files,
      new_files,
      cache_valid,
      asset_plan.targets,
    )
    skipped += bundle_skipped
    writes += bundle_writes
  }
  debug_step("alternate outputs")
  // Write source representations after assets so an asset with the same name
  // wins, just as it does for every other generated file.
  for page in pages {
    if page.generated || page.paginated {
      continue
    }
    for format in cfg.alternate_outputs {
      if format != "md" && format != "txt" {
        continue
      }
      let dest_rel = alternate_dest(page.url, format)
      if new_files.contains(dest_rel) {
        continue
      }
      let digest = @core.hash(
        "alternate:\{dest_rel}:\{page_hash_of(page)}:\{shared_hash}",
      )
      new_files.set(dest_rel, @core.jstr(digest))
      let out_path = @core.join_path(output_root, dest_rel)
      let text = @core.trim(page.body) + "\n"
      if !options.render_only && @core.write_if_changed(out_path, text) {
        writes += 1
      }
    }
  }
  debug_step("generators")
  let all_outputs : Array[Page] = []
  for p in pages {
    all_outputs.push(p)
  }
  for p in generated {
    all_outputs.push(p)
  }
  // Every path this build already writes. Generators are last, so without this
  // set a `static/robots.txt` would be silently replaced by the `robots`
  // generator: same name, later writer, and the site's own file loses.
  let reserved : Map[String, Bool] = Map([])
  for key in new_files.keys() {
    reserved.set(key, true)
  }
  let blocked_generators : Array[String] = []
  let deferred_generators : Array[String] = []
  // Generators write files; a render-only pass has nothing to do with them, and
  // their templates are covered by the layout/include checks.
  if !options.render_only {
    for name in cfg.generate {
      // Generator outputs join the manifest so that switching a generator off
      // later removes the file it used to write.
      let report = run_generator(
        name, cfg, all_outputs, site_ctx, env, reserved,
      )
      for rel in report.written {
        new_files.set(
          rel,
          @core.jstr(
            @core.hash("generator:\{rel}:\{shared_hash}:\{aggregate_hash}"),
          ),
        )
        reserved.set(rel, true)
      }
      for rel in report.blocked {
        blocked_generators.push(rel)
      }
      for rel in report.deferred {
        deferred_generators.push(rel)
      }
    }
  }
  debug_step("removing stale outputs")
  // Outputs from deleted pages, renamed permalinks, removed assets or disabled
  // generators would otherwise stay on disk forever and remain publicly
  // reachable. Everything in the manifest is a file this build wrote once, so
  // anything the current build did not claim is stale. `check` deletes nothing.
  if !options.render_only {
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
  }
  debug_step("writing manifest")
  // `check` runs this pass render-only; writing a manifest there would be the
  // one thing that changes the site behind the user's back.
  if !options.render_only {
    write_manifest(cfg.cache_path(), shared_hash, aggregate_hash, new_files)
    |> ignore
  }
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
  if !blocked_generators.is_empty() {
    warnings.push(
      "generator output skipped: the site already writes \{blocked_generators.join(", ")}. Rename the site file, or turn that generator off under `generate`.",
    )
  }
  if !deferred_generators.is_empty() && cfg.generate_set {
    warnings.push(
      "\{deferred_generators.join(", ")} not written: they need `site.url`. Set it in the configuration to publish absolute links.",
    )
  }
  // Silence here would let a site keep a key that the documentation no longer
  // mentions; `check` reports the same deprecation.
  if cfg.generate_legacy {
    warnings.push(
      "`plugins` is deprecated; switch generators on and off under `generate` instead.",
    )
  }
  for problem in cfg.generate_problems {
    warnings.push(problem)
  }
  for problem in cfg.bundle_problems {
    warnings.push(problem)
  }
  for problem in bundle_plan.problems {
    warnings.push(problem)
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
    template_errors,
    // `@env.now()` is already in milliseconds; dividing by 1e6 reported 0 ms
    // for every build.
    elapsed_ms: (@env.now() - started).reinterpret_as_int64(),
  }
}
