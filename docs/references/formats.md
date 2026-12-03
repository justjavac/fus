# Supported formats

What Fus reads and writes today. Anything not listed here is unsupported — the
[TODO list](roadmap.md) tracks the gaps.

## Template engines

| Engine | Status | Notes |
| --- | --- | --- |
| minijinja (Jinja2) | default | Tags, inheritance, macros and the standard filter set |
| Liquid | optional, per file | Any `.liquid` template is rendered by Liquid; `templateEngine: liquid` makes it the default |
| Vento, Nunjucks, Handlebars, Mustache, EJS, Pug, JSX | unsupported | See [roadmap.md](roadmap.md) |

Syntax, tags and filters: [templates.md](templates.md).

## Page formats

| Extension | Pipeline |
| --- | --- |
| `.md`, `.markdown` | Template engine, then Markdown → HTML, then layouts |
| `.html`, `.htm` | Template engine, then layouts |
| `.jinja`, `.j2` | Same as `.html`, rendered by minijinja |
| `.liquid` | Same, rendered by Liquid |

This table is what `ContentRegistry::builtin()` registers, and those extensions
are also the default `pageExtensions`
([configuration.md](configuration.md)). Override the list with
`pageExtensions`, or register a format to change how an extension is rendered
([extending.md](extending.md)). Every other file under the source root is copied
verbatim to the output.

## Markdown

`moonbit-community/cmark` renders CommonMark plus GFM. Output is not sanitised:
raw HTML in a page passes through.

| Supported | Not supported by the renderer |
| --- | --- |
| ATX and Setext headings, with `id` anchors | |
| Paragraphs, thematic breaks, hard breaks | Footnotes |
| Fenced and indented code blocks, with `hl-*` spans from the built-in tokenizer | Tables of contents |
| Block quotes, nested ordered/unordered lists | Emoji shortcodes |
| GFM tables with alignment | |
| GFM task lists | |
| Strikethrough (`~~text~~`) | |
| Emphasis, strong, code spans | |
| Links, images, reference-style links | |
| Raw HTML blocks and inline HTML | |

Heading anchors are added after rendering: `## Hello World` becomes
`<h2 id="hello-world">`, and repeats get `-2`, `-3`.

### Highlighted languages

Fences with a known tag get `hl-*` spans from the built-in tokenizer; any other
tag is escaped and left plain, so no fence can break a page.

| Group | Tags |
| --- | --- |
| MoonBit | `moonbit`, `mbt` |
| Rust | `rust`, `rs` |
| JavaScript | `javascript`, `js`, `typescript`, `ts`, `jsx`, `tsx` |
| Python | `python`, `py` |
| Go | `go`, `golang` |
| C family | `c`, `h`, `cpp`, `c++`, `cc` |
| Shell | `bash`, `sh`, `shell`, `zsh`, `console` |
| Data | `json`, `yaml`, `yml`, `toml`, `ini` |
| Other | `css`, `diff` |
| Markup | `html`, `htm`, `xml`, `svg`, `vue`, `svelte` |

Colours come from the stylesheet; Fus only emits class names.

## Front matter

| Delimiter | Format | Status |
| --- | --- | --- |
| `---` | YAML | supported |
| `;;;` | JSON | supported |
| `+++` | TOML | supported |
| — | INI | no delimiter form; INI is data-file and config only |

Fields are free-form: anything in the block becomes page data. Fus reads
`title`, `layout`, `date`, `tags`, `description`, `draft`, `collection`,
`category`, `slug`, `paginate`, `collectionSrc`, `permalink` and passes the rest
through untouched ([content.md](content.md)).

### YAML

Backed by `moonbit-community/yaml`, a YAML 1.2 implementation: nested maps,
sequences, inline collections, quoted and plain scalars, comments, block scalars
and anchors/aliases. Multi-document streams are accepted; the first document is
used.

## Data files

`_data/` accepts `yaml`, `yml`, `json`, `toml`, `ini` and `md`.

| Extension | How it becomes data |
| --- | --- |
| `.yaml`, `.yml` | Parsed as YAML |
| `.json` | Parsed as JSON |
| `.toml` | Parsed as TOML |
| `.ini` | `[section]` headers become nested objects, `key = value` pairs become fields |
| `.md` | Only the front matter block is read; the body is ignored |

Nested directories become nested paths (`_data/blog/authors.yaml` is available as
`data.blog.authors`). Data is reachable under `data.*` only; it is not mixed
into the top-level context, so `data.site` and `site` are different things.

In INI files, values are typed by shape: `true`/`false` become booleans,
unquoted numbers become numbers, `'…'` and `"…"` stay strings.

## Configuration

The first existing file of this list is used:

1. `fus.config.yaml`
2. `fus.config.yml`
3. `fus.config.json`
4. `fus.config.toml`
5. `fus.config.ini`

`--config` accepts any of them; the format follows the extension. `fus init`
writes YAML.

## Static assets

`static/` is copied to the output root unchanged. Non-page files inside the
content tree are copied too, keeping their relative path. The configuration file
is never copied. No hashing, no bundling, no image processing.

## Output formats

| File | Produced by |
| --- | --- |
| `.html` | Pages, layouts, pagination |
| `.xml` | `sitemap`, `rss` plugins |
| `.txt` | `robots` plugin |
| `.json` | `jsonfeed` plugin |
| anything else | Verbatim copy of a static asset |

`minify` rewrites generated `.html` only, before it is written
([plugins.md](plugins.md)).

## Extension points

Every table above is the output of a registry, not a hard-coded list:

| Registry | Owns | Adding an entry |
| --- | --- | --- |
| `FormatRegistry` | YAML/JSON/TOML/INI parsers used by config, `_data` and front matter | `register("csv", parse_csv)` |
| `ContentRegistry` | the page pipeline (Markdown, HTML) and the default `pageExtensions` | `register(ContentFormat::new("adoc", ["adoc"], render_adoc))` |
| `TemplateEnv` | the engines and the extensions that select them | `register(TemplateEngine::custom(...))` |

`build_site` uses `builtin()` for all three; `build_site_with` takes your values.
[extending.md](extending.md) has worked examples.

## See also

- [Content and front matter](content.md) — directories, fields, permalinks
- [Templates](templates.md) — engines, tags, filters
- [Extending Fus](extending.md) — add a format or an engine
- [Roadmap](roadmap.md) — what is planned and which modules could be reused
