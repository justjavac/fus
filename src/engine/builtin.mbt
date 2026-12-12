// The two built-in engines. Each constructor returns a `TemplateEngine` value
// that owns its own compiler state, so registering one does not require touching
// `TemplateEnv` itself.

// Jinja2 via `bobzhang/minijinja`.
//
// Auto-escaping is unconditional, including partials whose name has no
// extension, which is why the callback ignores the template name. Missing
// variables render as empty (and missing nested keys chain to empty) so a typo
// in one layout does not fail a whole page,
// and standard trim/lstrip keeps `{% for %}` blocks from leaving blank lines in
// Markdown.

///|
fn jinja_engine(
  filters : Map[String, FilterFn],
  hooks : Array[(String) -> Unit],
) -> TemplateEngine {
  let jinja = @minijinja.Environment::new()
  jinja.set_auto_escape_callback(fn(_name) { @minijinja.Html })
  jinja.set_undefined_behavior(@minijinja.Chainable)
  jinja.set_trim_blocks(true)
  jinja.set_lstrip_blocks(true)
  for name, _ in filters {
    register_jinja_filter(jinja, name, filters)
  }
  hooks.push(fn(name : String) { register_jinja_filter(jinja, name, filters) })
  let add_template = fn(name : String, source : String) -> Unit {
    jinja.add_template(name, source) catch {
      _ => ()
    }
  }
  let render_str = fn(source : String, ctx : Json) -> String {
    let data = @minijinja.Value::from_json(ctx)
    jinja.render_str(source, data) catch {
      e => "<!-- template error: \{e.to_string()} -->"
    }
  }
  let render_named = fn(
    name : String,
    source : String,
    ctx : Json,
    body : String?,
  ) -> String {
    // Layouts may carry their own front matter (the layout chain); it is data
    // for the caller, never output.
    let (_front, template) = @formats.split_front_matter(source)
    let mut data = @minijinja.Value::from_json(ctx)
    match body {
      Some(html) => {
        let extra = @minijinja.Value::from_pairs([
          ("body", @minijinja.Value::from_safe_string(html)),
          ("content", @minijinja.Value::from_safe_string(html)),
        ])
        data = @minijinja.merge_maps([data, extra])
      }
      None => ()
    }
    jinja.render_named_str(name, template, data) catch {
      e => "<!-- template error in \{name}: \{e.to_string()} -->"
    }
  }
  TemplateEngine::{
    name: "jinja",
    exts: ["jinja", "j2"],
    add_template,
    render_str,
    render_named,
  }
}

// Liquid via `moonbit-community/liquid`. It keeps its own table of registered
// templates because Liquid resolves `{% include %}` through the render context.

///|
fn liquid_engine(filters : Map[String, FilterFn]) -> TemplateEngine {
  let templates : Map[String, String] = Map([])
  // Layouts, includes and generator templates are rendered once per page, so
  // the same source compiles once per build instead of once per page. A page
  // body is unique, so `render_str` gets a fresh cache and nothing is kept
  // alive for the length of the build.
  let named_cache = LiquidCache::new()
  let add_template = fn(name : String, source : String) -> Unit {
    templates.set(name, source)
  }
  let render_str = fn(source : String, ctx : Json) -> String {
    render_liquid(source, ctx, templates, None, filters, LiquidCache::new())
  }
  let render_named = fn(
    _name : String,
    source : String,
    ctx : Json,
    body : String?,
  ) -> String {
    let (_front, template) = @formats.split_front_matter(source)
    render_liquid(template, ctx, templates, body, filters, named_cache)
  }
  TemplateEngine::{
    name: "liquid",
    exts: ["liquid"],
    add_template,
    render_str,
    render_named,
  }
}
