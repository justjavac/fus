// Facade package.
//
// `justjavac/fus/api` re-exports the public API of every subpackage so embedders
// can import one package, while the implementation stays split by concern. The
// module root is the executable (`src/main.mbt`), not this package:
//
//   core      Json values, text, paths, filesystem helpers
//   formats   data formats (YAML/JSON/TOML/INI/CSV/TSV) and front matter
//   highlight fenced code blocks to hl-* spans
//   markdown  Markdown to HTML
//   i18n      translated strings for multi-language sites
//   engine    template engines (Jinja, Liquid) and site filters
//   content   page formats (Markdown, HTML) and the body pipeline
//   config    configuration loading
//   theme     the theme compiled into the binary
//   build     the build pipeline, collections, pagination, cache, generators
//   check     read-only validation

///|
/// Value helpers, text/path utilities and filesystem helpers.
pub using @core {
  version,
  jstr,
  jbool,
  jnum,
  jobj,
  jarr,
  get,
  get_path,
  set,
  merge,
  as_str,
  as_int,
  as_bool,
  as_array,
  keys,
  display,
  truthy,
  scalar,
  split_top_level,
  split_once,
  has_prefix,
  has_suffix,
  trim,
  slice,
  rfind,
  has_any,
  to_int,
  parse_int,
  parse_double,
  char_at,
  trim_quotes,
  lines,
  join_path,
  normalize_slashes,
  dirname,
  basename,
  extname,
  strip_ext,
  to_url,
  strip_trailing_slash,
  html_escape,
  attr_escape,
  slugify,
  hash,
  hash_bytes,
  escape_script_json,
  format_date,
  ensure_dir,
  write_if_changed,
  read_text_or,
  collect_files,
}

///|
/// Data formats and front matter.
pub using @formats {
  type FormatRegistry,
  parse_format,
  parse_yaml,
  parse_json,
  parse_toml,
  parse_ini,
  format_of_path,
  split_front_matter,
  split_front_matter_with,
  has_unclosed_front_matter,
}

///|
/// Markdown rendering, shortcodes and tables of contents.
pub using @markdown {
  type MarkdownOutput,
  type ShortcodeFn,
  type ShortcodeRegistry,
  type TocEntry,
  render_markdown,
  render_markdown_with,
  render_toc,
}

///|
/// Translations for multi-language sites.
pub using @i18n {catalog, prefix_for, display_name}

///|
/// Syntax highlighting for fenced code blocks.
pub using @highlight {highlight_code, highlight_html}

///|
/// Template engines.
pub using @engine {
  type EngineKind,
  type FilterFn,
  type TemplateEngine,
  type TemplateEnv,
  engine_kind,
  register_filter,
  register_shortcode,
  render_source,
  render_source_of,
  render_template,
  render_layout,
  safe_html,
}

///|
/// Page formats and the body pipeline.
pub using @content {type ContentFormat, type ContentRegistry, render_body}

///|
/// Site configuration.
pub using @config {
  type Config,
  type Bundle,
  load_config,
  load_config_with,
  resolve_config_path,
  generator_names,
}

///|
/// The build pipeline.
pub using @build {
  type Page,
  type BuildOptions,
  type BuildResult,
  make_options,
  default_options,
  build_site,
  build_site_with,
  is_page_file,
  is_excluded,
  split_language,
  resolve_permalink,
  url_to_dest,
  build_collections,
  make_pagination,
  set_path,
  set_str,
  str_field,
  bool_field,
  list_field,
  generator_outputs,
  type BundleOutput,
  type BundlePlan,
  plan_bundles,
  bundle_target,
  minify_html,
  minify_css,
  compact_js,
  minify_asset_text,
  bytes_hash,
  type ThemeSource,
  resolve_theme,
  theme_path,
  theme_signature,
  builtin_layout,
  builtin_assets,
  render_builtin,
  theme_slot,
  page_shell,
  type PageShell,
  is_document,
}

///|
/// Read-only validation.
pub using @check {
  type IssueLevel,
  type CheckIssue,
  type CheckReport,
  check_site,
  check_site_with,
}

///|
/// The command table behind the executable.
///
/// `Outcome` is part of the API. Its constructors are not re-exported — a
/// `using` block carries types and functions, not enum cases — so the method
/// `Outcome::failed` is what an embedder uses to pick an exit status.
pub using @cli {
  type CleanScope,
  type Command,
  type Outcome,
  parse_command,
  parse_options,
  dispatch,
  help,
  init_site,
  init_site_with_force,
  eject_theme,
  build_command,
  check_command,
  clean_site,
  agent_init_command,
  pages_command,
  snapshot_command,
  diff_command,
  print_version,
}
