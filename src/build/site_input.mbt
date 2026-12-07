// Input loading for the build: templates, `_data` files and source pages.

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
  theme_roots : Array[String],
) -> Unit {
  let layout_root = @core.join_path(cfg.root, cfg.layouts_dir)
  let include_root = @core.join_path(cfg.root, cfg.includes_dir)
  let roots : Array[String] = []
  for theme_root in theme_roots {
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
  theme_roots : Array[String],
) -> Json {
  let mut from_theme = Json::object(Map([]))
  for theme_root in theme_roots {
    from_theme = @core.merge(
      from_theme,
      read_data_dir(@core.join_path(theme_root, cfg.data_dir), sources, formats),
    )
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
  match docs_version_of(page_rel, cfg) {
    Some((version, tail)) => {
      let latest = if cfg.docs_latest != "" {
        cfg.docs_latest
      } else {
        cfg.docs_versions[cfg.docs_versions.length() - 1]
      }
      let no_ext = @core.strip_ext(tail)
      let suffix = if no_ext == "index" || no_ext == "" {
        ""
      } else {
        "\{no_ext}/"
      }
      let versions : Array[Json] = []
      for item in cfg.docs_versions {
        versions.push(
          @core.jobj([
            ("code", @core.jstr(item)),
            ("label", @core.jstr(item)),
            (
              "url",
              @core.jstr("\{cfg.lang_prefix(lang)}/docs/\{item}/\{suffix}"),
            ),
            ("active", @core.jbool(item == version)),
            ("latest", @core.jbool(item == latest)),
          ]),
        )
      }
      data = set_str(data, "version", version)
      data = set_str(data, "versionPath", tail)
      data = @core.set(data, "latest", @core.jbool(version == latest))
      data = @core.set(data, "versions", @core.jarr(versions))
    }
    None => ()
  }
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
    generated: false,
    skip: false,
  })
}
