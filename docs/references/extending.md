# Extending Fus

Three registries decide how a site is built. Each one is a value you construct,
fill and hand to `build_site_with`; none of them requires editing the pipeline.

| Registry | Answers | Type |
| --- | --- | --- |
| `FormatRegistry` | how a config, `_data` or front matter document is parsed | `justjavac/fus/formats` |
| `ContentRegistry` | how a templated page body becomes HTML | `justjavac/fus/content` |
| `TemplateEnv` | how `{{ }}` / `{% %}` is rendered | `justjavac/fus/engine` |

Dependency order is `core → formats → markdown → engine → content → config →
build`. A new format may depend on `core`; a new engine may depend on `core`,
`formats` and `markdown`; neither may depend on `build` or `config`.

## Adding a data format

A parser is any `(StringView) -> Json`. Register it for the extension that
selects it, and it becomes available for configuration files, `_data` files and
front matter at once, because all three go through `FormatRegistry::parse`.

```moonbit
let formats = @fus.FormatRegistry::builtin()

formats.register("kv", fn(text : StringView) -> Json {
  let entries : Array[(String, Json)] = []
  for line in @fus.lines(text) {
    match @fus.split_once(line, '=') {
      Some((key, value)) => entries.push((@fus.trim(key), @fus.jstr(@fus.trim(value))))
      None => ()
    }
  }
  @fus.jobj(entries)
})

// An alias points at an existing extension instead of a second parser.
formats.register_alias("properties", "kv")
```

With that registration:

- `fus.config.kv` is a valid configuration file.
- `_data/nav.kv` lands at `data.nav`.
- `--- kv ---` is *not* a front matter delimiter; the three delimiters are fixed
  (`---` YAML, `;;;` JSON, `+++` TOML), but each one resolves through the
  registry, so re-registering `yaml` changes how `---` blocks are read.

Rules:

- `register` lowercases the extension and replaces an existing parser for it.
- Unknown extensions use the fallback (`yaml` in `builtin`, configurable with
  `set_fallback`). A parser that throws yields `{}` rather than aborting a build.
- `extensions()` lists what is registered, sorted.

## Adding a page format

A page format turns an already-templated body into HTML. Register the extensions
it owns and the default `pageExtensions` picks them up automatically, because
`load_config` asks the registry for its extension list.

```moonbit
let contents = @fus.ContentRegistry::builtin()

contents.register(@fus.ContentFormat::new("upper", ["txt"], fn(body : StringView) -> String {
  body.to_upper().to_owned()
}))
```

Now `content/notes.txt` is a page: it is rendered as a template first, then
uppercased. `.md` still goes through cmark because Markdown is registered first
and later registrations only win for the extensions they declare.

A format that needs its own parsing but still wants Markdown can call
`@fus.render_markdown` inside `render`; a format that emits non-HTML (CSV, JSON)
belongs in `static/` or in a generator template, since the pipeline assumes
`.html` output for pages.

## Adding a template engine

`TemplateEngine::custom` takes a name, the extensions it owns and three
callbacks:

```moonbit
let env = @fus.TemplateEnv::new()

env.register(@fus.TemplateEngine::custom(
  "plain",
  ["plain"],
  // called once for every layout and include, so `include`/`extends` resolve
  fn(name : String, source : String) -> Unit { () },
  // page bodies
  fn(source : String, ctx : Json) -> String { render_plain(source, ctx) },
  // layouts; `body` is the wrapped HTML, which must be inserted trusted
  fn(name : String, source : String, ctx : Json, body : String?) -> String {
    render_plain(source, ctx)
  },
))
```

Selection rules:

- A template's extension wins: `.liquid` → Liquid, `.jinja` / `.j2` → Jinja.
- Anything else (extensionless includes, page bodies) uses the environment's
  default engine, set by `templateEngine: minijinja | liquid` in config.
- Later registrations win for a shared extension.
- `env.add(name, source)` feeds every registered engine, so a file can be
  reached by `include "name"`, `include "name.plain"` and `layout: name`.

## Adding a site filter

A filter is a pure function from the piped value plus its arguments to a Json
value. Register it on `TemplateEnv` and it becomes available to both built-in
engines:

```moonbit
let env = @fus.TemplateEnv::new()

@fus.register_filter(env, "shout", fn(args) {
  @fus.jstr(@fus.as_str(args[0]).to_upper())
})
```

In Jinja: `{{ page.title | shout }}`. In Liquid: `{{ page.title | shout }}`.
The built-in filters (`slugify`, `date`, `markdown`, `url`, `truncate`,
`json`) are registered the same way, so both engines share their output.
Custom filters are HTML-escaped by Jinja; Liquid never escapes output.

## Adding a shortcode

A shortcode is called from a page body as `{{< name key="value" >}}`, optionally
with a Markdown body between `{{< name >}}` and `{{< /name >}}`. Calls are
expanded before templating, outside code fences, inline code and `{% raw %}`
blocks. The function receives the attributes and the body, and returns HTML:

```moonbit
let env = @fus.TemplateEnv::new()

@fus.register_shortcode(env, "version", fn(_attrs, _body) {
  @fus.safe_html("<span class=\"version\">0.2.0</span>")
})
```

Registering an existing name replaces the built-in. Unknown shortcodes are left
in the source, so a typo is visible instead of silently disappearing. The
built-ins are `toc`, `note`, `warning`, `tip`, `figure` and `details`.

For a one-off render outside a site build, pass a `ShortcodeRegistry` to
`@fus.render_markdown_with` instead of registering on an environment.

## Wiring a custom build

`build_site` uses the built-in registries. `build_site_with` takes yours:

```moonbit
let formats = @fus.FormatRegistry::builtin()
formats.register("kv", parse_kv)

let contents = @fus.ContentRegistry::builtin()
contents.register(@fus.ContentFormat::new("upper", ["txt"], upper))

let env = @fus.TemplateEnv::with_engine(@fus.engine_kind("minijinja"))
env.register(my_engine)

let result = @fus.build_site_with(
  @fus.make_options("my-site", None, None, false, false, false),
  formats,
  contents,
  Some(env),
)
```

Passing `None` for the environment creates one from `templateEngine` in the
configuration. `check_site_with(options, formats, contents)` accepts the same registries, so
validation parses configuration, front matter and page extensions exactly like a
build.

## Limits

- The bundled Liquid engine (`moonbit-community/liquid`) has no native
  custom-filter hook. Site filters are applied by rewriting the template into
  placeholders before rendering; `{% raw %}` blocks are left untouched. Very
  large Liquid templates pay one extra compile per filtered expression.
- A generator is a switch under `generate` and a branch in
  `src/build/generate.mbt`. The set is closed: there is no extension API and no
  code is loaded at build time.
- `ContentFormat.render` has no access to the page context; if a format needs
  front matter, read it from the body or precompute it in a template.
