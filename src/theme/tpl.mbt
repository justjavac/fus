// The built-in theme, compiled.
//
// The layouts are `.mtpl` files rendered by `justjavac/template`: the codegen
// turns them into plain MoonBit, so a page costs no template parsing at all.
// `tpl.generated.mbt` is checked in; regenerate it with the command in
// `AGENTS.md` after editing a `.mtpl`.
//
// `base` is split into slots (`head`, `header`, `menu`, `footer`,
// `pagination`). Each slot is a fragment rendered on its own, so a site can
// replace one piece without copying the shell — the build resolves a site file
// first and falls back to the compiled function here.

///|
/// One `hreflang` link: a language code and the absolute URL of that page in it.
///
/// `x-default` is passed in as an ordinary entry, so the template only loops.
pub(all) struct ThemeAlternate {
  code : String
  url : String
}

///|
#tpl.path("templates/base.mtpl")
pub(all) struct ThemeBase {
  lang : String
  title : String
  description : String
  canonical : String
  base : String
  root : String
  site_title : String
  alternates : Array[ThemeAlternate]
  og_type : String
  og_title : String
  og_locale : String
  json_ld : String
  footer_note : String
  has_head : Bool
  head : @template.SafeHtml
  header : @template.SafeHtml
  has_pagination : Bool
  pagination : @template.SafeHtml
  footer : @template.SafeHtml
  body : @template.SafeHtml
}

///|
/// Everything `<head>` needs, grouped so `render_shell` does not grow to fifteen
/// positional strings — the previous version mixed up `base` and `root` once.
pub(all) struct ThemeMeta {
  lang : String
  title : String
  description : String
  canonical : String
  site_title : String
  base : String
  root : String
  alternates : Array[ThemeAlternate]
  og_type : String
  og_title : String
  og_locale : String
  json_ld : String
}

///|
#tpl.path("templates/post.mtpl")
pub(all) struct ThemePost {
  title : String
  date : String
  date_text : String
  body : @template.SafeHtml
}

///|
#tpl.path("templates/header.mtpl")
pub(all) struct ThemeHeader {
  base : String
  root : String
  site_title : String
  menu : @template.SafeHtml
}

///|
#tpl.path("templates/menu.mtpl")
pub(all) struct ThemeMenu {
  base : String
  root : String
  has_blog : Bool
}

///|
#tpl.path("templates/footer.mtpl")
pub(all) struct ThemeFooter {
  footer_note : String
}

///|
#tpl.path("templates/pagination.mtpl")
pub(all) struct ThemePagination {
  root : String
  has_prev : Bool
  prev : String
  has_next : Bool
  next : String
}

// `render` is a method of the generated `Render` impl, which MoonBit does not
// promote to `page.render()` here. These helpers keep the trait call and the
// error path inside the package, so the build only sees `String -> String`.

///|
/// Render the document shell around `body`.
///
/// `meta.root` is the deployment prefix (`assetBase`), `meta.base` the language
/// prefix: the stylesheet lives at `<root>/style.css`, while a link to the home
/// page of the current language is `<root><base>/`.
pub fn render_shell(
  meta : ThemeMeta,
  footer_note : String,
  head : String,
  header : String,
  footer : String,
  pagination : String,
  body : String,
) -> String {
  let has_pagination = pagination != ""
  let page = ThemeBase::{
    lang: meta.lang,
    title: meta.title,
    description: meta.description,
    canonical: meta.canonical,
    base: meta.base,
    root: meta.root,
    site_title: meta.site_title,
    alternates: meta.alternates,
    og_type: meta.og_type,
    og_title: meta.og_title,
    og_locale: meta.og_locale,
    json_ld: meta.json_ld,
    footer_note,
    has_head: head != "",
    head: @template.safe_html(head),
    header: @template.safe_html(header),
    has_pagination,
    pagination: @template.safe_html(pagination),
    footer: @template.safe_html(footer),
    body: @template.safe_html(body),
  }
  @template.Render::render(page) catch {
    _ => "<!-- theme: base render failed -->\n\{body}"
  }
}

///|
/// Render one article, without the shell around it.
pub fn render_article(
  title : String,
  date : String,
  date_text : String,
  body : String,
) -> String {
  let page = ThemePost::{
    title,
    date,
    date_text,
    body: @template.safe_html(body),
  }
  @template.Render::render(page) catch {
    _ => body
  }
}

///|
/// Render the site header, wrapping the already rendered `menu`.
pub fn render_header(
  base : String,
  root : String,
  site_title : String,
  menu : String,
) -> String {
  let page = ThemeHeader::{
    base,
    root,
    site_title,
    menu: @template.safe_html(menu),
  }
  @template.Render::render(page) catch {
    _ => menu
  }
}

///|
/// Render the default navigation items.
pub fn render_menu(base : String, root : String, has_blog : Bool) -> String {
  let page = ThemeMenu::{ base, root, has_blog, }
  @template.Render::render(page) catch {
    _ => ""
  }
}

///|
/// Render the default footer.
pub fn render_footer(footer_note : String) -> String {
  let page = ThemeFooter::{ footer_note, }
  @template.Render::render(page) catch {
    _ => ""
  }
}

///|
/// Render the previous/next links of a paginated listing.
pub fn render_pagination(
  root : String,
  has_prev : Bool,
  prev : String,
  has_next : Bool,
  next : String,
) -> String {
  let page = ThemePagination::{ root, has_prev, prev, has_next, next, }
  @template.Render::render(page) catch {
    _ => ""
  }
}
