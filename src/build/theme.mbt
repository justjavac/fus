// Theme resolution: where a site's layouts, data and assets come from.
//
// A theme name can mean two different things. If `themes/<name>` exists on disk
// it wins, because that is a theme the site owns and can edit. Otherwise a name
// that matches the theme compiled into the binary selects the built-in one, so a
// site with only a config file and a content folder still gets a document shell.
//
// Both the build and the validator resolve the theme through this file. When the
// two disagreed, `check` reported layouts the build had quietly found elsewhere.

///|
/// Where a site's theme comes from.
#derive(Eq)
pub(all) enum ThemeSource {
  /// `theme: none`, or a name that resolves to neither a directory nor the
  /// built-in theme.
  NoTheme
  /// A directory addressed from the site root (`themes/<name>`, `./shared`).
  DiskTheme(String)
  /// The theme compiled into the binary.
  BuiltinTheme
}

///|
/// Pick the theme for a loaded configuration.
///
/// A directory on disk always wins over the built-in theme of the same name, so
/// `theme: fus` keeps working for a site that vendored and edited that theme.
pub async fn resolve_theme(cfg : @config.Config) -> ThemeSource {
  let path = cfg.theme_path()
  // `exists` raises on a path the platform cannot even represent (`D:/x`
  // joined onto a site root on Windows). That is a configuration mistake the
  // caller reports, not a reason to abort the build.
  let on_disk = if path == "" {
    false
  } else {
    @fs.exists(path) catch {
      _ => false
    }
  }
  if on_disk {
    DiskTheme(path)
  } else if @theme.has(cfg.theme_name) {
    BuiltinTheme
  } else {
    NoTheme
  }
}

///|
/// The theme's absolute directory, or `""` when there is no directory to read.
pub fn theme_path(source : ThemeSource) -> String {
  match source {
    DiskTheme(path) => path
    _ => ""
  }
}

///|
/// Static assets of the built-in theme, as `(file name, contents)`.
pub fn builtin_assets() -> Array[(String, String)] {
  @theme.assets()
}

///|
/// Revision of the compiled theme, for the build cache key.
pub fn theme_signature() -> String {
  @theme.signature()
}

///|
/// Whether the built-in theme provides `layout`, compiled.
///
/// The build and `check` both answer "does this layout exist" through one
/// function, so a name the build can render is never reported as missing.
pub fn builtin_layout(layout : StringView) -> Bool {
  @theme.has_layout(layout)
}

///|
/// The search metadata of one page: title, canonical URL, Open Graph values,
/// the JSON-LD block and the `hreflang` set.
///
/// The built-in shell and an ejected `base.jinja` have to agree on what a page
/// says about itself, so both read this structure instead of recomputing it.
pub struct Seo {
  title : String
  description : String
  canonical : String
  site_title : String
  og_type : String
  og_title : String
  og_locale : String
  json_ld : String
  alternates : Array[@theme.ThemeAlternate]
}

///|
/// Resolve the metadata of a page context (the value layouts see as `page`).
pub fn seo_of(page : Json) -> Seo {
  let site = @core.get(page, "site")
  let page_title = str_field(page, "title", "")
  let site_title = str_field(site, "title", "")
  let lang = match str_field(page, "lang", "") {
    "" => "en"
    value => value
  }
  let base = str_field(page, "base", "")
  let url = @core.strip_trailing_slash(str_field(site, "url", ""))
  let page_url = str_field(page, "url", "")
  let canonical = if url == "" { "" } else { "\{url}\{page_url}" }
  let description = str_field(page, "description", "")
  let home = page_url == "\{base}/"
  let dated = str_field(page, "date", "") != ""
  // A page without front matter inherits `site.title` through the context
  // merge. Appending the site title again would render "Name · Name", so the
  // suffix is only added when the two actually differ.
  let title = if page_title != "" {
    if site_title != "" && page_title != site_title {
      "\{page_title} · \{site_title}"
    } else {
      page_title
    }
  } else if site_title != "" {
    site_title
  } else {
    "Home"
  }
  Seo::{
    title,
    description,
    canonical,
    site_title: if site_title == "" {
      "Home"
    } else {
      site_title
    },
    og_type: if dated && !home {
      "article"
    } else {
      "website"
    },
    og_title: if page_title != "" {
      page_title
    } else if site_title != "" {
      site_title
    } else {
      "Home"
    },
    og_locale: og_locale(lang),
    json_ld: structured_data(
      page,
      if page_title != "" {
        page_title
      } else {
        title
      },
      description,
      canonical,
      lang,
    ),
    alternates: theme_alternates(page, url),
  }
}

///|
/// The same metadata as JSON, exposed to layouts as `page.seo`.
pub fn Seo::to_json(self : Seo) -> Json {
  let list : Array[Json] = []
  for item in self.alternates {
    list.push(
      @core.jobj([
        ("code", @core.jstr(item.code)),
        ("url", @core.jstr(item.url)),
      ]),
    )
  }
  @core.jobj([
    ("title", @core.jstr(self.title)),
    ("description", @core.jstr(self.description)),
    ("canonical", @core.jstr(self.canonical)),
    ("site_title", @core.jstr(self.site_title)),
    ("og_type", @core.jstr(self.og_type)),
    ("og_title", @core.jstr(self.og_title)),
    ("og_locale", @core.jstr(self.og_locale)),
    ("json_ld", @core.jstr(self.json_ld)),
    ("alternates", @core.jarr(list)),
  ])
}

///|
/// Render a compiled layout, returning its HTML and the layout that wraps it.
///
/// `None` means the name is not compiled and the caller should look for a file
/// in `_layouts` instead. `base` returns `""` as its parent: it is the shell.
///
/// `slot` resolves one fragment of the shell (`head`, `header`, `menu`,
/// `footer`, `pagination`): a file in the site wins, the compiled fragment is
/// the fallback, and an empty string means "nothing here".
pub fn render_builtin(
  layout : StringView,
  page : Json,
  body : String,
  slot : (StringView) -> String,
) -> (String, String)? {
  let lang = match str_field(page, "lang", "") {
    "" => "en"
    value => value
  }
  let base = str_field(page, "base", "")
  let root = str_field(page, "root", "")
  match layout {
    "base" => {
      let seo = seo_of(page)
      let html = @theme.render_shell(
        @theme.ThemeMeta::{
          lang,
          title: seo.title,
          description: seo.description,
          canonical: seo.canonical,
          site_title: seo.site_title,
          base,
          root,
          alternates: seo.alternates,
          og_type: seo.og_type,
          og_title: seo.og_title,
          og_locale: seo.og_locale,
          json_ld: seo.json_ld,
        },
        footer_note(page),
        slot("head"),
        slot("header"),
        slot("footer"),
        if is_paginated(page) && pagination_links(page) {
          slot("pagination")
        } else {
          ""
        },
        body,
      )
      Some((html, ""))
    }
    "post" => {
      let date = str_field(page, "date", "")
      // The built-in theme is English-only, like its other fixed strings.
      let date_text = if date == "" {
        ""
      } else {
        @core.format_date(date, "en")
      }
      Some(
        (
          @theme.render_article(
            str_field(page, "title", ""),
            date,
            date_text,
            body,
          ),
          "base",
        ),
      )
    }
    _ => None
  }
}

///|
/// Resolve one shell slot, preferring the site over the compiled fragment.
///
/// `head` has no compiled default: it is the injection point for extra `<meta>`,
/// fonts or analytics, and renders nothing until the site provides it.
pub fn theme_slot(
  name : StringView,
  page : Json,
  env : @engine.TemplateEnv,
) -> String {
  match env.sources.get(name.to_owned()) {
    Some(_) => @core.trim_end(@engine.render_template(name, page, env))
    None => compiled_slot(name, page, env)
  }
}

// A compiled slot, trimmed the same way as a site one so the layout supplies
// the newline.

///|
fn compiled_slot(
  name : StringView,
  page : Json,
  env : @engine.TemplateEnv,
) -> String {
  let site = @core.get(page, "site")
  let base = str_field(page, "base", "")
  let root = str_field(page, "root", "")
  match name {
    "header" =>
      @core.trim_end(
        @theme.render_header(
          base,
          root,
          match str_field(site, "title", "") {
            "" => "Home"
            value => value
          },
          theme_slot("menu", page, env),
        ),
      )
    "menu" => @core.trim_end(@theme.render_menu(base, root, has_blog(page)))
    "footer" => @core.trim_end(@theme.render_footer(footer_note(page)))
    "pagination" => {
      let pagination = @core.get(page, "pagination")
      let prev = json_str(pagination, "prev")
      let next = json_str(pagination, "next")
      // A listing with a single page carries a `pagination` object with no
      // links; rendering it would leave an empty `<nav>` behind.
      if prev == "" && next == "" {
        return ""
      }
      @core.trim_end(
        @theme.render_pagination(root, prev != "", prev, next != "", next),
      )
    }
    _ => ""
  }
}

// Whether the page is one slice of a paginated listing.

///|
fn is_paginated(page : Json) -> Bool {
  match @core.get(page, "pagination") {
    Json::Object(_) => true
    _ => false
  }
}

// `paginationLinks: false` opts out of the default prev/next links, for a
// listing that already renders its own.

///|
fn pagination_links(page : Json) -> Bool {
  match @core.get(page, "paginationLinks") {
    Json::False => false
    _ => true
  }
}

// The `·` suffix the footer puts before its credit line.

///|
fn footer_note(page : Json) -> String {
  match str_field(@core.get(page, "site"), "description", "") {
    "" => ""
    description => "\{description} · "
  }
}

// `hreflang` links for a multilingual page, plus `x-default`.
//
// A translation entry whose URL fell back to the language's home page is not
// the same document, so it is skipped: a wrong `hreflang` tells a search engine
// that two different pages are translations. The current language is always
// kept — a self-referencing `hreflang` belongs in the set.

///|
fn theme_alternates(page : Json, url : String) -> Array[@theme.ThemeAlternate] {
  let result : Array[@theme.ThemeAlternate] = []
  if url == "" {
    return result
  }
  let mut default_url = ""
  for item in @core.as_array(@core.get(page, "translations")) {
    if !bool_field(item, "translated") && !bool_field(item, "active") {
      continue
    }
    let href = "\{url}\{str_field(item, "url", "")}"
    result.push(@theme.ThemeAlternate::{
      code: str_field(item, "code", ""),
      url: href,
    })
    if bool_field(item, "default") {
      default_url = href
    }
  }
  if result.length() <= 1 {
    // A page that exists in a single language has no translation set to
    // declare; a lone self-reference is noise.
    return []
  }
  if default_url != "" {
    result.push(@theme.ThemeAlternate::{ code: "x-default", url: default_url, })
  }
  result
}

// `og:locale` prefers `language_TERRITORY`. Only the codes whose default
// territory is unambiguous are expanded; anything else keeps its plain code
// rather than an invented one.

///|
fn og_locale(lang : StringView) -> String {
  match lang.to_owned() {
    "en" => "en_US"
    "zh" | "zh-Hans" => "zh_CN"
    "zh-Hant" => "zh_TW"
    "ja" => "ja_JP"
    "ko" => "ko_KR"
    other => other
  }
}

// A JSON-LD document for the page, or `""` when there is no absolute URL to
// describe. `@type` follows what the page actually is: the language root is the
// site, a dated page is a post, a paginated listing is a collection.

///|
fn structured_data(
  page : Json,
  name : String,
  description : String,
  canonical : String,
  lang : String,
) -> String {
  if canonical == "" {
    return ""
  }
  let kind = if str_field(page, "url", "") == "\{str_field(page, "base", "")}/" {
    "WebSite"
  } else if str_field(page, "date", "") != "" {
    "BlogPosting"
  } else if is_paginated(page) {
    "CollectionPage"
  } else {
    "WebPage"
  }
  let entries : Array[(String, Json)] = [
    ("@context", @core.jstr("https://schema.org")),
    ("@type", @core.jstr(kind)),
    ("name", @core.jstr(name)),
  ]
  if description != "" {
    entries.push(("description", @core.jstr(description)))
  }
  entries.push(("url", @core.jstr(canonical)))
  entries.push(("inLanguage", @core.jstr(lang)))
  if kind == "BlogPosting" {
    entries.push(("headline", @core.jstr(name)))
    entries.push(("datePublished", @core.jstr(str_field(page, "date", ""))))
  }
  escape_script_json(@core.display(@core.jobj(entries)))
}

// Keep the JSON value intact while preventing `</script>` from closing the host
// tag early; the escapes are decoded by whoever parses the block. Same rule as
// the `json` filter the template engines expose.

///|
fn escape_script_json(json : String) -> String {
  json
  .replace_all(old="<", new="\\u003c")
  .replace_all(old=">", new="\\u003e")
  .replace_all(old="&", new="\\u0026")
}

// Whether the site has at least one page in the `blog` collection.

///|
fn has_blog(page : Json) -> Bool {
  match @core.get(@core.get(page, "collections"), "blog") {
    Json::Array(items) => !items.is_empty()
    _ => false
  }
}

// A string field that may be absent or `null` (pagination links are).

///|
fn json_str(value : Json, key : StringView) -> String {
  match @core.get(value, key) {
    Json::String(s) => s
    _ => ""
  }
}

///|
/// Whether a body already is a whole HTML document.
///
/// A page that opens with `<!doctype>` or `<html>` brought its own shell; wrapping
/// it in `base` would nest two documents. Templates that emit a full page are
/// common enough that the check is worth the two string comparisons.
pub fn is_document(body : StringView) -> Bool {
  let text = @core.trim(body).to_lower()
  text.has_prefix("<!doctype") || text.has_prefix("<html")
}

///|
/// What wraps a page body.
pub(all) enum PageShell {
  /// The body is the document: it brought a doctype/html tag, or the page said
  /// `layout: none`.
  Document
  /// Nothing names a layout and no fallback exists, so the body is written as a
  /// fragment. Usually an accident.
  NoLayout
  /// The page named a layout that is not registered.
  Missing(String)
  /// The named layout will be applied.
  Applied(String)
}

///|
/// Decide the shell for a page.
///
/// One decision, used by the build and by the validator, so a page can never be
/// reported as shellless by one and wrapped by the other. `has_layout` answers
/// whether a layout name is registered; `themed` says whether a theme is in
/// charge, which is what allows the `base` fallback.
pub fn page_shell(
  body : String,
  front : Json,
  cfg : @config.Config,
  has_layout : (StringView) -> Bool,
  themed : Bool,
) -> PageShell {
  let name = str_field(front, "layout", cfg.default_layout)
  if name == "none" {
    Document
  } else if name != "" {
    if has_layout(name) {
      Applied(name)
    } else {
      Missing(name)
    }
  } else if themed && !is_document(body) && has_layout("base") {
    Applied("base")
  } else if is_document(body) {
    Document
  } else {
    NoLayout
  }
}
