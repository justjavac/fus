// Layout resolution and the recursive layout chain renderer.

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
