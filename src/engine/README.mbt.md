# engine

Template engines behind one registry.

Import as `justjavac/fus/engine`.

- `TemplateEnv` holds every layout and include as source, plus the engines that
  render them: `new`, `with_engine`, `register`, `add`, `engine_names`,
  `register_filter`, `filter_names`, `register_shortcode`, `shortcodes`.
- `TemplateEngine::custom(name, exts, add_template, render_str, render_named)`
  adds a backend without changing the build pipeline.
- `engine_kind(name)` maps the `templateEngine` setting to the default engine
  (`MiniJinja`, or `Liquid`).
- `render_source`, `render_template` and `render_layout` are the three call sites
  the build uses. `safe_html` marks already-rendered HTML as trusted so it is not
  escaped a second time.

Jinja is the default and `.liquid` files use Liquid automatically. The six site
filters in `filters.mbt` (`slugify`, `date`, `markdown`, `url`, `truncate`,
`json`) and any filter added with `register_filter` work in both engines.
Liquid 0.2.0 has no filter hook, so `liquid_filters.mbt` rewrites filtered
pipelines into context placeholders before rendering.

The environment also holds a `ShortcodeRegistry`. Page bodies are expanded
with it before templating, so `{{< ... >}}` shortcodes cannot be mistaken for
template expressions; `register_shortcode` adds or replaces one.
