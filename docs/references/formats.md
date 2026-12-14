# Supported formats

What Fus reads and writes today. Anything not listed here is unsupported — the
[TODO list](roadmap.md) tracks the gaps.

## Template engines

| Engine | Status | Notes |
| --- | --- | --- |
| minijinja (Jinja2) | default | Tags, inheritance, macros and the standard filter set |
| Liquid | optional, per file | Any `.liquid` template is rendered by Liquid; `templateEngine: liquid` makes it the default |
| Vento, Nunjucks, Handlebars, Mustache, EJS, Pug, JSX | unsupported | See [roadmap.md](roadmap.md) |

The six site filters are registered on both engines; a site can add its own
with `TemplateEnv::register_filter`. Syntax, tags and filters:
[templates.md](templates.md).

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
| Paragraphs, thematic breaks, hard breaks | |
| Footnotes with numbered backlinks | |
| Shortcodes and a generated table of contents | Emoji shortcodes |
| Fenced and indented code blocks, with `hl-*` spans from the built-in tokenizer | |
| GFM tables with alignment | |
| GFM task lists | |
| Strikethrough (`~~text~~`) | |
| Emphasis, strong, code spans | |
| Links, images, reference-style links | |
| Raw HTML blocks and inline HTML | |

Heading anchors are added after rendering: `## Hello World` becomes
`<h2 id="hello-world">`, and repeats get `-2`, `-3`.

### Footnotes

A definition starts with `[^label]:` and may continue on indented lines.
References become numbered links, and the notes are collected into a
`<section class="footnotes">` after the body. Repeated references reuse the
number and the first one gets an `id` for the backlink.

```markdown
Fus is small[^size], and fast[^speed].

[^size]: One native executable.
[^speed]: Incremental builds cache unchanged pages.
```

Footnote syntax inside fenced code, inline code and `{% raw %}` blocks is left
alone, so a docs page can show the syntax verbatim.

### Shortcodes

Shortcodes are expanded before the template engine sees the body, which keeps
`{{< ... >}}` from being read as a Jinja expression. Calls outside code fences,
inline code and `{% raw %}` blocks are replaced with HTML.

| Call | Output |
| --- | --- |
| `{{< toc >}}` | A `<nav class="fus-toc">` list of headings |
| `{{< note >}}...{{< /note >}}` | An `<aside class="admonition note">`; the body is Markdown |
| `{{< warning >}}`, `{{< tip >}}` | The same, with their own class |
| `{{< figure src="a.png" alt="A" caption="Fig" >}}` | A `<figure>` with an escaped `img` and rendered caption |
| `{{< details summary="More" >}}...{{< /details >}}` | A `<details>` block |

Attributes are `key="value"` pairs; quoted values may contain spaces. Unknown
names are left in the page unchanged. Embedders can add or replace one with
`TemplateEnv::register_shortcode`; the function receives attributes and an
optional Markdown body and returns trusted HTML.

### Tables of contents

`render_markdown_with(text, shortcodes, max_level)` returns the HTML and an
array of `TocEntry` values (`level`, `id`, `text`), using the same de-duplicated
anchors as the headings. `render_toc(entries, max_level)` formats them as a
flat ordered list with `fus-toc-l2`, `fus-toc-l3`, … classes for indentation.
The `{{< toc >}}` shortcode uses the same formatter, with `max_level = 6`.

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

`_data/` accepts `yaml`, `yml`, `json`, `toml`, `ini`, `csv`, `tsv` and `md`.

| Extension | How it becomes data |
| --- | --- |
| `.yaml`, `.yml` | Parsed as YAML |
| `.json` | Parsed as JSON |
| `.toml` | Parsed as TOML |
| `.ini` | `[section]` headers become nested objects, `key = value` pairs become fields |
| `.csv` | A table: the first row is the header, each later row is one object |
| `.tsv` | Same as CSV with tabs as the delimiter |
| `.md` | Only the front matter block is read; the body is ignored |

A CSV file is a table, not a document: `_data/people.csv` becomes
`data.people`, an array of objects keyed by the header row. Fields may be
quoted (`"Ada, A."`), contain doubled quotes (`""`) or span lines; a blank
header cell is named `column1`, `column2`, … by position and a missing cell
reads as `""`. Every value stays a string — CSV carries no types, and inferring
them would turn a zip code or an ID into a number.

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
| `.xml` | `sitemap`, `rss` generators |
| `.txt` | `robots` generator |
| `.json` | `jsonfeed`, `search` generators |
| anything else | Verbatim copy of a static asset |

`minify` rewrites generated `.html` before it is written, and shrinks copied
`.css`/`.js` ([generators.md](generators.md)).

## Extension points

Every table above is the output of a registry, not a hard-coded list:

| Registry | Owns | Adding an entry |
| --- | --- | --- |
| `FormatRegistry` | YAML/JSON/TOML/INI/CSV/TSV parsers used by config, `_data` and front matter | `register("kdl", parse_kdl)` |
| `ContentRegistry` | the page pipeline (Markdown, HTML) and the default `pageExtensions` | `register(ContentFormat::new("adoc", ["adoc"], render_adoc))` |
| `TemplateEnv` | the engines, site filters and shortcodes | `register(TemplateEngine::custom(...))`, `register_shortcode("name", fn)` |

`build_site` uses `builtin()` for all three; `build_site_with` takes your values.
[extending.md](extending.md) has worked examples.

## See also

- [Content and front matter](content.md) — directories, fields, permalinks
- [Templates](templates.md) — engines, tags, filters
- [Extending Fus](extending.md) — add a format or an engine
- [Roadmap](roadmap.md) — what is planned and which modules could be reused
