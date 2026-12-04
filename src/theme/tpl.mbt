// The built-in theme, compiled.
//
// The layouts are `.mtpl` files rendered by `justjavac/template`: the codegen
// turns them into plain MoonBit, so a page costs no template parsing at all.
// `tpl.generated.mbt` is checked in; regenerate it with the command in
// `AGENTS.md` after editing a `.mtpl`.

///|
#tpl.path("templates/base.mtpl")
pub(all) struct ThemeBase {
  lang : String
  title : String
  description : String
  canonical : String
  site_title : String
  base : String
  has_blog : Bool
  footer_note : String
  body : @template.SafeHtml
}

///|
#tpl.path("templates/post.mtpl")
pub(all) struct ThemePost {
  title : String
  date : String
  date_text : String
  body : @template.SafeHtml
}

// `render` is a method of the generated `Render` impl, which MoonBit does not
// promote to `page.render()` here. These two helpers keep the trait call and the
// error path inside the package, so the build only sees `String -> String`.

///|
/// Render the document shell around `body`.
pub fn render_shell(
  lang : String,
  title : String,
  description : String,
  canonical : String,
  site_title : String,
  base : String,
  has_blog : Bool,
  footer_note : String,
  body : String,
) -> String {
  let page = ThemeBase::{
    lang,
    title,
    description,
    canonical,
    site_title,
    base,
    has_blog,
    footer_note,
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
