// Read-only validation of a site: configuration, layouts, includes, URLs and
// drafts. Shares the scanner from `build`, so a change to permalink rules or
// page extensions cannot make `check` disagree with a real build.

///|
/// Severity of one validation finding.
pub enum IssueLevel {
  Error
  Warning
}

///|
/// One finding produced by `check_site`.
///
/// `message` is written for humans and names the offending file, layout or key.
pub struct CheckIssue {
  level : IssueLevel
  message : String
}

///|
/// The severity of an issue as a lowercase word, for consoles and CI logs.
pub fn CheckIssue::level_name(self : CheckIssue) -> String {
  match self.level {
    Error => "error"
    Warning => "warning"
  }
}

///|
/// Result of `check_site`.
///
/// `errors` and `warnings` are counts, `issues` holds every finding in
/// discovery order, and `pages`/`assets` report how much input was scanned.
/// A report with zero errors means a build would very likely succeed.
pub struct CheckReport {
  errors : Int32
  warnings : Int32
  pages : Int32
  assets : Int32
  issues : Array[CheckIssue]
}

///|
/// Whether the site passed validation, i.e. no errors were found.
pub fn CheckReport::is_ok(self : CheckReport) -> Bool {
  self.errors == 0
}

// Append one finding to a report under construction.

///|
fn report_issue(
  issues : Array[CheckIssue],
  level : IssueLevel,
  message : String,
) -> Unit {
  issues.push(CheckIssue::{ level, message, })
}

// Remove `{% raw %}...{% endraw %}` sections before scanning for `include`
// targets: documentation pages quote templates and those examples are not real
// references.

///|
fn without_raw(text : String) -> String {
  let out = StringBuilder(capacity=text.length())
  let mut cursor = 0
  while true {
    let open = match find_at(text, "{% raw", cursor) {
      Some(i) => i
      None => break
    }
    out.write_string(@core.slice(text, cursor, open))
    let close = match find_at(text, "{% endraw", open) {
      Some(i) => i
      None => break
    }
    cursor = close + 9
    while cursor < text.length() && text[cursor] != '}' {
      cursor += 1
    }
    if cursor < text.length() {
      cursor += 1
    }
  }
  if cursor < text.length() {
    out.write_string(@core.slice(text, cursor, text.length()))
  }
  out.to_string()
}

// Drop fenced code blocks. A page that documents `{% include "menu.jinja" %}`
// is showing syntax, not rendering it, and reporting the sample as a missing
// include is the kind of warning that teaches people to ignore warnings.

///|
fn without_fences(text : String) -> String {
  let out = StringBuilder(capacity=text.length())
  let mut cursor = 0
  while true {
    let open = match find_at(text, "```", cursor) {
      Some(i) => i
      None => break
    }
    out.write_string(@core.slice(text, cursor, open))
    // Skip the info string (`yaml`, `jinja`, ...) to the end of its line.
    let mut line_end = open + 3
    while line_end < text.length() && text[line_end] != '\n' {
      line_end = line_end + 1
    }
    let close = match find_at(text, "```", line_end) {
      Some(i) => i
      None => break
    }
    let mut after = close + 3
    while after < text.length() && text[after] != '\n' {
      after = after + 1
    }
    cursor = if after < text.length() { after + 1 } else { after }
  }
  if cursor < text.length() {
    out.write_string(@core.slice(text, cursor, text.length()))
  }
  out.to_string()
}

// Drop inline code spans, so a page that writes `` `{% include "x" %}` `` in a
// sentence is not read as a directive either.

///|
fn without_code_spans(text : String) -> String {
  let out = StringBuilder(capacity=text.length())
  let mut cursor = 0
  while true {
    let open = match find_at(text, "`", cursor) {
      Some(i) => i
      None => break
    }
    out.write_string(@core.slice(text, cursor, open))
    let close = match find_at(text, "`", open + 1) {
      Some(i) => i
      None => break
    }
    // A space keeps `a`b` from being glued into `ab`.
    out.write_string(" ")
    cursor = close + 1
  }
  if cursor < text.length() {
    out.write_string(@core.slice(text, cursor, text.length()))
  }
  out.to_string()
}

// Collect `include "name"` targets from template and page text.

///|
fn scan_includes(text : String, on_name : (String) -> Unit) -> Unit {
  let mut from = 0
  while true {
    let at = match find_at(text, "include", from) {
      Some(i) => i
      None => return
    }
    from = at + 7
    let mut i = from
    while i < text.length() && (text[i] == ' ' || text[i] == '\t') {
      i += 1
    }
    if i >= text.length() {
      return
    }
    let quote = text[i]
    if quote != '"' && quote != '\'' {
      continue
    }
    let mut end = i + 1
    while end < text.length() && text[end] != quote {
      end += 1
    }
    if end >= text.length() {
      return
    }
    on_name(@core.slice(text, i + 1, end))
    from = end + 1
  }
}

// Generator templates and the generator that renders them. `llms-full` is
// written by `llms` alongside `llms.txt`, and `feed` is the alias of `rss`.

///|
fn generator_templates() -> Array[(String, String)] {
  [
    ("sitemap", "sitemap"),
    ("rss", "rss"),
    ("robots", "robots"),
    ("llms", "llms"),
    ("llms-full", "llms"),
  ]
}

// Return the layout that repeats when a chain loops back, or None.

///|
fn layout_cycle(parents : Map[String, String], start : String) -> String? {
  let seen : Array[String] = []
  let mut current = start
  let mut result : String? = None
  let mut done = false
  while !done {
    if seen.contains(current) {
      result = Some(current)
      done = true
    } else {
      seen.push(current)
      match parents.get(current) {
        Some(p) => if p == "" { done = true } else { current = p }
        None => done = true
      }
    }
  }
  result
}

///|
/// Validate a site without writing any output, using the built-in formats.
pub async fn check_site(
  options : @build.BuildOptions,
  render~ : Bool = true,
) -> CheckReport {
  check_site_with(
    options,
    @formats.FormatRegistry::builtin(),
    @content.ContentRegistry::builtin(),
    render~,
  )
}

///|
/// Validate a site with an explicit format registry.
///
/// Checks the configuration file, the content and layout directories, front
/// matter delimiters, layout chains, `include` targets, duplicate permalinks,
/// unknown generators and skipped drafts. Only reads files: `_site` and
/// `.fus-cache` are never modified, so this is safe to run in CI.
pub async fn check_site_with(
  options : @build.BuildOptions,
  formats : @formats.FormatRegistry,
  contents : @content.ContentRegistry,
  render~ : Bool = true,
) -> CheckReport {
  let issues : Array[CheckIssue] = []
  let config_path = @config.resolve_config_path(options.root, options.config)
  let config_text = @core.read_text_or(config_path, "")
  if @core.trim(config_text) == "" {
    report_issue(
      issues,
      Error,
      "no configuration at \{config_path}; create one with `fus init` or pass --config",
    )
  } else {
    let parsed = formats.parse(
      config_text,
      @formats.format_of_path(config_path),
    )
    if @core.keys(parsed).length() == 0 {
      report_issue(
        issues,
        Error,
        "cannot parse \{config_path}; check indentation and quoting",
      )
    }
  }
  let cfg = @config.load_config_with(
    options.root,
    options.config,
    options.dest,
    options.force,
    formats,
    contents,
  )
  // A switch no generator answers to, or a `generate` value of the wrong shape.
  // Reported instead of dropped in silence: that silence is how a misspelled
  // `search` looked like a working configuration.
  for problem in cfg.generate_problems {
    report_issue(issues, Warning, problem)
  }
  // A bundle whose shape is wrong never reaches the build, so it is an error
  // here rather than a warning: the declared output would simply not exist.
  for problem in cfg.bundle_problems {
    report_issue(issues, Error, problem)
  }
  if cfg.generate_legacy {
    report_issue(
      issues,
      Warning,
      "`plugins` is deprecated; switch generators on and off under `generate`, such as `generate: { search: true }`",
    )
  }
  // Sitemaps and feeds are built from absolute links, so they are skipped when
  // `site.url` is empty. Only warn when the site named such a generator itself:
  // the default set runs everywhere, and a site with no public URL — a preview,
  // an intranet build — is not broken for having no sitemap.
  if cfg.generate_set && @build.str_field(cfg.site_data, "url", "") == "" {
    let needs : Array[String] = []
    for name in ["sitemap", "rss", "jsonfeed"] {
      if cfg.generate.contains(name) {
        needs.push(name)
      }
    }
    if needs.length() > 0 {
      report_issue(
        issues,
        Warning,
        "generators \{needs.join(", ")} need `site.url`; they are skipped until it is set",
      )
    }
  }
  let theme = @build.resolve_theme(cfg)
  match theme {
    @build.NoTheme =>
      if cfg.theme != "" {
        report_issue(
          issues,
          Error,
          "theme directory \{cfg.theme_path()} does not exist, and no built-in theme has that name",
        )
      }
    _ => ()
  }
  let source_root = cfg.source_path()
  match cfg.source_error() {
    Some(message) => report_issue(issues, Error, message)
    None => ()
  }
  // A generator owns a fixed path, and the build keeps the site's copy when both
  // write it. That is the right resolution, but a configured generator that
  // produces nothing looks broken, so name the colliding file here. Assets come
  // from `static/` (theme first, then site) and from any non-page file under the
  // content root, exactly like the build.
  let site_files : Map[String, String] = Map([])
  let asset_roots : Array[String] = []
  // A theme chain contributes from the root parent down to the active child, so
  // an asset the child does not override still resolves through its parent.
  for theme_root in cfg.theme_roots {
    asset_roots.push(@core.join_path(theme_root, cfg.static_dir))
  }
  asset_roots.push(@core.join_path(cfg.root, cfg.static_dir))
  for root in asset_roots {
    if @fs.exists(root) {
      for rel in @core.collect_files(root, fn(_) { false }) {
        site_files.set(rel, @core.join_path(root, rel))
      }
    }
  }
  if @fs.exists(source_root) {
    for rel in @core.collect_files(source_root, fn(_) { false }) {
      if !@build.is_page_file(rel, cfg) {
        site_files.set(rel, @core.join_path(source_root, rel))
      }
    }
  }
  for name in cfg.generate {
    for rel in @build.generator_outputs(name) {
      match site_files.get(rel) {
        Some(src) =>
          report_issue(
            issues,
            Warning,
            "\{src} already publishes \{rel}; the \"\{name}\" generator is skipped",
          )
        None => ()
      }
    }
  }
  // Everything the build may write, used to validate internal links. Generated
  // pagination pages are accepted by pattern because their count depends on
  // the pages collected below.
  let outputs : Map[String, Bool] = Map([])
  for rel, _ in site_files {
    outputs.set(rel, true)
  }
  if theme == @build.BuiltinTheme {
    for entry in @theme.assets() {
      let (rel, _) = entry
      outputs.set(rel, true)
    }
  }
  for name in cfg.generate {
    for rel in @build.generator_outputs(name) {
      outputs.set(rel, true)
    }
  }
  // Layouts and includes: theme files are defaults, site files override them.
  let layout_root = @core.join_path(cfg.root, cfg.layouts_dir)
  let include_root = @core.join_path(cfg.root, cfg.includes_dir)
  let layout_texts : Map[String, String] = Map([])
  // Layouts and includes that exist as files (theme directory or site). The
  // compiled defaults are names in `layout_texts` too, so they cannot be used to
  // tell whether a site brought its own `base`.
  let disk_layouts : Map[String, Bool] = Map([])
  let disk_includes : Map[String, Bool] = Map([])
  let include_names : Map[String, Bool] = Map([])
  let include_texts : Map[String, String] = Map([])
  let layout_roots : Array[String] = []
  let include_roots : Array[String] = []
  // The built-in theme is the lowest-priority source, exactly as in the build:
  // a theme on disk and the site both override it. Its layouts are compiled, so
  // they contribute a name and a known parent instead of a text to parse; an
  // empty text marks the compiled placeholder.
  let compiled_parents : Map[String, String] = Map([])
  if theme == @build.BuiltinTheme {
    for name in @theme.layout_names() {
      compiled_parents.set(name, if name == "post" { "base" } else { "" })
      layout_texts.set(name, "")
    }
  }
  for theme_root in cfg.theme_roots {
    layout_roots.push(@core.join_path(theme_root, cfg.layouts_dir))
    include_roots.push(@core.join_path(theme_root, cfg.includes_dir))
  }
  layout_roots.push(layout_root)
  include_roots.push(include_root)
  for root in layout_roots {
    if @fs.exists(root) {
      for rel in @core.collect_files(root, fn(_) { false }) {
        if !@build.is_page_file(rel, cfg) {
          continue
        }
        let name = @core.strip_ext(rel)
        disk_layouts.set(name, true)
        layout_texts.set(
          name,
          @core.read_text_or(@core.join_path(root, rel), ""),
        )
      }
    }
  }
  for root in include_roots {
    if @fs.exists(root) {
      for rel in @core.collect_files(root, fn(_) { false }) {
        if !@build.is_page_file(rel, cfg) {
          continue
        }
        let name = @core.strip_ext(rel)
        disk_includes.set(name, true)
        include_names.set(name, true)
        include_names.set(rel, true)
        // The bare name is enough: scanning both spellings would report every
        // missing target twice.
        include_texts.set(
          name,
          @core.read_text_or(@core.join_path(root, rel), ""),
        )
      }
    }
  }
  // A generator template only runs when its generator is on. Saying nothing here
  // makes a forgotten switch look like a broken override. The lookup
  // accepts `_layouts` as well as `_includes`, exactly like the build.
  let layout_names : Array[String] = []
  let layout_parents : Map[String, String] = Map([])
  for name, text in layout_texts {
    layout_names.push(name)
    let parent = if text == "" {
      match compiled_parents.get(name) {
        Some(p) => p
        None => ""
      }
    } else {
      let (meta, _) = @formats.split_front_matter_with(text, formats)
      @build.str_field(meta, "layout", "")
    }
    if parent != "" {
      layout_parents.set(name, parent)
    }
  }
  for entry in generator_templates() {
    let (template, generator) = entry
    let present = include_names.get(template).unwrap_or(false) ||
      layout_names.contains(template)
    if present && !cfg.generate.contains(generator) {
      report_issue(
        issues,
        Warning,
        "template \"\{template}\" has no effect: turn \"\{generator}\" on under `generate`",
      )
    }
  }
  if layout_names.length() == 0 && cfg.default_layout != "" {
    report_issue(
      issues,
      Error,
      "no layouts found in \{cfg.layouts_dir} or the theme",
    )
  }
  let includes_ready = include_names.length() > 0
  let reported_cycles : Array[String] = []
  for name in layout_names {
    let parent = match layout_parents.get(name) {
      Some(p) => p
      None => ""
    }
    if parent != "" &&
      !layout_names.contains(parent) &&
      !layout_names.contains(@core.strip_ext(parent)) {
      report_issue(
        issues,
        Error,
        "layout \"\{name}\" extends missing layout \"\{parent}\"",
      )
    }
    match layout_cycle(layout_parents, name) {
      Some(loop_name) =>
        if !reported_cycles.contains(loop_name) {
          reported_cycles.push(loop_name)
          report_issue(
            issues,
            Error,
            "layout \"\{name}\" is in a cycle through \"\{loop_name}\"",
          )
        }
      None => ()
    }
    match layout_texts.get(name) {
      Some(text) =>
        scan_includes(without_fences(without_raw(text)), fn(target) {
          if includes_ready && !include_names.contains(target) {
            report_issue(
              issues,
              Warning,
              "layout \"\{name}\" includes missing \"\{target}\"",
            )
          }
        })
      None => ()
    }
  }
  // Includes include too. A layout that pulls in `header.jinja`, which in turn
  // pulls in a renamed `menu.jinja`, otherwise failed silently at render time —
  // the engine writes `<!-- missing template -->` into the page.
  for name, text in include_texts {
    scan_includes(without_fences(without_raw(text)), fn(target) {
      if includes_ready && !include_names.contains(target) {
        report_issue(
          issues,
          Warning,
          "include \"\{name}\" includes missing \"\{target}\"",
        )
      }
    })
  }
  // Pages: front matter, layouts, permalinks and duplicates.
  let prefixes = @build.content_prefixes(cfg)
  let permalinks : Map[String, String] = Map([])
  let link_checks : Array[(String, String, Array[String])] = []
  let mut pages = 0
  // Assets are collected by output path: `static/` from the theme chain, the
  // site's own `static/`, non-page files under the content root and the built-in
  // stylesheet. Keeping one entry per path is what makes an override count once
  // instead of once per source, and it is the set `build` plans.
  let asset_paths : Map[String, Bool] = Map([])
  if @fs.exists(source_root) {
    for
      rel in @core.collect_files(source_root, fn(p) {
        @build.is_excluded(p, cfg, prefixes)
      }) {
      if rel == "" {
        continue
      }
      if !@build.is_page_file(rel, cfg) {
        asset_paths.set(rel, true)
        continue
      }
      let text = @core.read_text_or(@core.join_path(source_root, rel), "")
      if @formats.has_unclosed_front_matter(text) {
        report_issue(
          issues,
          Error,
          "\{rel}: front matter opens but never closes",
        )
      }
      let (front, body) = @formats.split_front_matter_with(text, formats)
      match
        @build.page_shell(
          body,
          front,
          cfg,
          fn(name) {
            layout_names.contains(name.to_owned()) ||
            layout_names.contains(@core.strip_ext(name))
          },
          theme != @build.NoTheme,
        ) {
        @build.Missing(layout) =>
          report_issue(
            issues,
            Error,
            "\{rel}: layout \"\{layout}\" not found in \{cfg.layouts_dir}",
          )
        @build.NoLayout =>
          report_issue(
            issues,
            Warning,
            "\{rel}: no layout applied, so the page is written as an HTML fragment; add `layout:` or a _layouts/base.jinja",
          )
        _ => ()
      }
      let url = @build.page_url(cfg, front, rel)
      if url == "" {
        report_issue(
          issues,
          Warning,
          "\{rel}: permalink produced an empty URL, page is skipped",
        )
      } else {
        let dest = @build.url_to_dest(url)
        match permalinks.get(dest) {
          Some(other) => {
            outputs.set(dest, true)
            report_issue(
              issues,
              Error,
              "\{rel}: output \{dest} collides with \{other}",
            )
          }
          None => {
            permalinks.set(dest, rel)
            outputs.set(dest, true)
          }
        }
      }
      if @build.str_field(front, "title", "") == "" {
        report_issue(issues, Warning, "\{rel}: no title in front matter")
      }
      if @build.bool_field(front, "draft") && !options.drafts {
        report_issue(
          issues,
          Warning,
          "\{rel}: draft, excluded unless --drafts is passed",
        )
      }
      let clean_body = without_code_spans(without_fences(without_raw(body)))
      if url != "" {
        let targets : Array[String] = []
        for target in collect_links(clean_body) {
          if !is_external_link(target) && !is_template_link(target) {
            targets.push(target)
          }
        }
        link_checks.push((rel, url, targets))
      }
      scan_includes(clean_body, fn(target) {
        if includes_ready && !include_names.contains(target) {
          report_issue(
            issues,
            Warning,
            "\{rel}: includes missing \"\{target}\"",
          )
        }
      })
      pages += 1
    }
  }
  // Static assets: the theme chain first, then the site, so the site copy of a
  // name replaces the theme's — exactly the precedence the build applies.
  for root in asset_roots {
    if @fs.exists(root) {
      for rel in @core.collect_files(root, fn(_) { false }) {
        asset_paths.set(rel, true)
      }
    }
  }
  let mut assets = 0
  for _rel, _ in asset_paths {
    assets += 1
  }
  // The built-in stylesheet is written only when the compiled shell can still
  // be used: a site `base` layout (or an include shadowing it) links its own
  // CSS. `build` gates the same write on the same conditions, so both commands
  // count the same assets on the same site.
  if theme == @build.BuiltinTheme &&
    pages > 0 &&
    !disk_layouts.contains("base") &&
    !disk_includes.contains("base") {
    for entry in @theme.assets() {
      let (rel, _text) = entry
      if !asset_paths.contains(rel) {
        assets += 1
      }
    }
  }
  // Bundles: resolved against the same roots in the same order as the build —
  // content root, theme chain, site `static/` — and refused by the same rules,
  // so a bundle the build would skip is an error here and the asset count stays
  // equal on both sides. Every output joins `outputs`, so a page linking to a
  // bundle is not reported as a broken link.
  let bundle_roots : Array[String] = [source_root]
  for root in asset_roots {
    bundle_roots.push(root)
  }
  let embedded_names : Map[String, Bool] = Map([])
  if theme == @build.BuiltinTheme &&
    pages > 0 &&
    !disk_layouts.contains("base") &&
    !disk_includes.contains("base") {
    for entry in @theme.assets() {
      let (rel, _text) = entry
      embedded_names.set(rel, true)
    }
  }
  let bundle_plan = @build.plan_bundles(cfg, bundle_roots, fn(rel) {
    asset_paths.contains(rel) || embedded_names.contains(rel)
  })
  for problem in bundle_plan.problems {
    report_issue(issues, Error, problem)
  }
  for bundle in bundle_plan.outputs {
    outputs.set(bundle.output, true)
    assets += 1
  }
  // Validate links only after every page has contributed its output path, so a
  // page may link forward to one that is scanned later.
  for entry in link_checks {
    let (rel, url, targets) = entry
    for target in targets {
      let mut found = false
      for dest in link_dest_candidates(url, target) {
        if outputs.get(dest) is Some(_) || is_pagination_dest(dest) {
          found = true
          break
        }
      }
      if !found {
        report_issue(
          issues,
          Error,
          "\{rel}: broken internal link \"\{target}\"",
        )
      }
    }
  }
  // A template that fails to compile does not raise: the engine writes an HTML
  // comment into the page and the build ships it. That made `check` green on a
  // site whose pages were visibly broken. The probe below runs the real
  // pipeline with writes turned off, so it sees the same data, collections,
  // page fields and engine selection the build does, and reports one error per
  // offending source file. `--no-render` skips it for a structural-only pass.
  if render {
    let probe = @build.BuildOptions::without_writes(options)
    let rendered = @build.build_site_with(probe, formats, contents, None)
    for src in rendered.template_errors {
      report_issue(
        issues,
        Error,
        "\{src}: template error; the page renders an HTML comment instead of content",
      )
    }
  }
  let mut errors = 0
  let mut warnings = 0
  for issue in issues {
    match issue.level {
      Error => errors += 1
      Warning => warnings += 1
    }
  }
  CheckReport::{ errors, warnings, pages, assets, issues, }
}

// Find a substring from an index without checking boundaries.

///|
fn find_at(s : StringView, needle : StringView, from : Int32) -> Int32? {
  if from >= s.length() {
    return None
  }
  match s[from:s.length()].find(needle) {
    Some(i) => Some(from + i)
    None => None
  }
}
