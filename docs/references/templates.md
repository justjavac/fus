# Templates

Fus renders templates with **minijinja** (Jinja2 syntax) by default and can
render any `.liquid` file with **Liquid**. Both engines see the same context.

## Choosing the engine

| File | Engine |
| --- | --- |
| `.jinja`, `.j2` | `minijinja` |
| `.liquid` | `liquid` |
| page bodies with any other extension | `templateEngine` |

The extension of the file always wins, for layouts, includes, page bodies and
generator templates alike. `templateEngine: liquid` makes Liquid the default for
page bodies whose extension no engine owns (`.md`, `.html`) and for
extensionless include names. A single site can mix both, page by page.

## Output

```jinja
{{ page.title }}                {# escaped #}
{{ body }}                      {# trusted HTML, injected by layouts #}
{{ page.title | safe }}         {# mark trusted #}
{{ site.title | upper }}
```

Every Jinja expression is HTML-escaped unless marked safe. `body` and `content`
are already safe: the engine injects the wrapped page as trusted markup.

Escaping also turns `/` into `&#x2f;`. That is harmless in text and wrong in a
URL, so a path assembled in a template — `{{ page.root | safe }}/style.css`,
`{{ post.url | safe }}` — must be marked safe.

## Tags

| Tag | Example |
| --- | --- |
| `if` / `elif` / `else` | `{% if page.date %}...{% elif page.draft %}...{% else %}...{% endif %}` |
| `for` | `{% for post in collections.blog %}...{% endfor %}` |
| `set` | `{% set greeting = "Hello" %}` |
| `include` | `{% include "hello" %}` |
| `extends` / `block` | `{% extends "base.jinja" %}{% block main %}...{% endblock %}` |
| `macro` | `{% macro card(title) %}<h2>{{ title }}</h2>{% endmacro %}` |
| `filter` | `{% filter upper %}text{% endfilter %}` |

Inside a `for`, `loop.index` (1-based), `loop.index0`, `loop.first`,
`loop.last` and `loop.length` are available. Whitespace control uses the
standard Jinja forms: `{%- ... -%}` and `{{- ... -}}`.

Block tags on their own line leave no blank line behind (`trim_blocks` and
`lstrip_blocks` are on), which keeps generated Markdown lists tight.

## Expressions

- Paths: `site.title`, `data.site.author`, `page.tags[0]`
- Literals: strings, numbers, `true`, `false`, `none`
- Operators: `==`, `!=`, `<`, `<=`, `>`, `>=`, `and`, `or`, `not`, `in`, `+`, `-`, `*`, `/`, `%`
- Conditionals: `{{ "yes" if page.date else "no" }}`
- Filters chain: `{{ page.title | trim | lower | slugify }}`

Missing variables render as empty instead of failing the page (the environment
uses lenient undefined handling).

## Filters

Jinja filters come from minijinja, which implements the standard set: `upper`,
`lower`, `title`, `capitalize`, `trim`, `replace`, `length`, `join`, `default`,
`first`, `last`, `reverse`, `sort`, `unique`, `map`, `select`, `sum`, `round`,
`abs`, `int`, `float`, `string`, `tojson`, `urlencode`, `indent`, `slice`,
`batch`, `escape`, `safe` and more.

Fus adds six site-specific filters. They work in both Jinja and Liquid; Liquid
uses `:` for filter arguments (`{{ d | date: "long" }}`).

| Filter | Effect |
| --- | --- |
| `slugify` | URL slug from any value |
| `date("en")` | Format an ISO date; styles in the table below |
| `markdown` | Render a string as Markdown and mark it safe |
| `url` | Source path → site-absolute URL: `blog/index.html` becomes `/blog/`, `images/logo.png` stays `/images/logo.png`, `blog` becomes `/blog/` |
| `truncate(n)` | Cut to `n` characters **including** the trailing `...`; default `100` |
| `json` | JSON text, safe to embed in a script block |

`date` styles:

| Style | `2026-12-01` becomes |
| --- | --- |
| `long` (default), `zh` | `2026年12月1日` |
| `en` | `Dec 1, 2026` |
| `short`, `iso` | `2026-12-01` |
| `YY` | `26` |
| `MMM` | `Dec` |
| `time` | `00:00:00` |
| `rfc822` | `01 Dec 2026` |
| `full` | `2026-12-01 00:00:00` |
| anything else | Pattern substitution of `YYYY`, `MM`, `DD`, `HH`, `mm`, `SS` |

## Layouts

A layout is a template in `layouts`. A page selects one with `layout: post`,
and a layout may name its own parent:

```jinja
---
layout: base
---
<article>
  <h1>{{ page.title }}</h1>
  {{ body }}
</article>
```

This forms the chain `post -> base`, with `{{ body }}` marking where the inner
content goes. Front matter inside a layout is data for the chain, never output.
`layout` in the configuration supplies the default.

## Includes and data

`{% include "hello" %}` reads `_includes/hello.jinja` (or `hello.html`,
`hello.liquid`) and renders it with the current context. Data files are read from
`dataDir` and exposed under `data.*`; configuration metadata is under `site.*`
and `config.*` ([content.md](content.md), [configuration.md](configuration.md)).

## Liquid files

Liquid uses the same `{{ }}` and `{% %}` delimiters with different tag names and
filters. Only the differences matter in practice:

| Concept | Jinja | Liquid |
| --- | --- | --- |
| Filter argument | `{{ d \| date("long") }}` | `{{ d \| date: "long" }}` |
| Uppercase | `upper` | `upcase` |
| Loop variable | `loop.index` | `forloop.index` |
| Assignment | `{% set x = 1 %}` | `{% assign x = 1 %}` |
| Include | `{% include "x" %}` | `{% include "x" %}` |
| Default value | `{{ x \| default(y) }}` | `{{ x \| default: y }}` |
| Site filters | `{{ d \| date("long") }}` | `{{ d \| date: "long" }}` |

Liquid does not escape output; values are inserted verbatim.

## Context variables

| Variable | Available in | Contents |
| --- | --- | --- |
| `site.*` | everywhere | The `site:` configuration block |
| `config.*` | everywhere | The whole configuration document |
| `data.*` | everywhere | Parsed `_data` files |
| `page.*` | everywhere | Front matter merged with the derived fields below |
| `strings.*` | everywhere | Translation catalogue, the flat form of `page.strings` |
| `collections.*` | everywhere | Derived page lists, e.g. `collections.blog` |
| `pagination.*` | pages with `paginate` | `page`, `size`, `total`, `total_pages`, `pages`, `prev`, `next` |
| `page.seo` | layouts | Canonical URL, Open Graph values and JSON-LD resolved by the build |
| `body`, `content` | layouts | The wrapped page as trusted HTML |

`page` is not the same object in a layout and in a page body. A layout is
rendered with the whole context as `page`, so `page.collections`, `page.strings`
and `page.seo` resolve there. A page body is rendered before the shell, with
`page` bound to its own data: front matter, the derived fields below, `site` and
`strings`. The derived collections, `pagination` and `page.seo` are added to the
context afterwards, so a body reads them as `collections.*` and `pagination.*`,
or from the layout that wraps it.

A slot (`head`, `header`, `menu`, `footer`, `pagination`) is rendered with the
same context as the layout that includes it.

## Page fields

Front matter is merged into `page`, and the build fills in the fields below. A
value you write wins when the field has a front-matter source — `date`, `slug`,
`collection`, `category` — while `url`, `src`, `file`, `path`, `dir`, `lang`,
`base` and `root` are always computed from the site layout.

| Field | Example | Meaning |
| --- | --- | --- |
| `page.url` | `/blog/hello/` | Site-relative URL, derived from the permalink |
| `page.src` | `blog/hello.md` | Source path relative to `srcDir` |
| `page.file` | `hello.md` | Source file name |
| `page.slug` | `hello` | Slug of the file name, or the `slug` field |
| `page.path` | `blog/hello` | Source path without extension |
| `page.dir` | `blog` | Directory holding the source |
| `page.lang` | `zh` | Language code; empty on a single-language site |
| `page.base` | `/zh` | Language prefix; empty for the default language |
| `page.root` | `/repo` | `assetBase`, for stylesheets and images |
| `page.date` | `2026-12-01` | The `date` field, else a date in the file name |
| `page.collection` | `blog` | Collection name, defaulting to the directory |
| `page.category` | `blog` | `category`, else `collection`, else `posts` |
| `page.tags` | `["moonbit"]` | Tag array |
| `page.draft` | `false` | Draft flag |
| `page.strings` | `{nav: {home: 首页}}` | Translation catalogue for `page.lang` |
| `page.langs`, `page.translations` | array | Translations of this page; see [i18n.md](i18n.md) |

Two of them are easy to hard-code by accident:

- `page.base` carries the language prefix — use it for links to other pages.
- `page.root` carries `assetBase` — use it for `style.css` and images, so a site
  deployed under a sub-path still resolves them.

Both need `| safe`: escaping turns every `/` into `&#x2f;`, so
`{{ page.root | safe }}/style.css` is correct and `{{ page.root }}/style.css`
writes a path no browser resolves ([Output](#output)).

## Metadata in layouts

The built-in `base` writes canonical, `hreflang`, Open Graph and JSON-LD from
`page.seo`. A layout sees the same object, so a replacement shell — including
one written by `fus theme eject` — reuses the rules instead of reimplementing
them:

```jinja
<title>{{ page.seo.title }}</title>
<link rel="canonical" href="{{ page.seo.canonical | safe }}">
{% for alternate in page.seo.alternates %}
<link rel="alternate" hreflang="{{ alternate.code }}" href="{{ alternate.url | safe }}">
{% endfor %}
<script type="application/ld+json">{{ page.seo.json_ld | safe }}</script>
```

| Field | Contents |
| --- | --- |
| `title` | `page.title · site.title`, else the site title, else `Home` |
| `description` | `page.description`, or empty |
| `canonical` | `site.url` + `page.url`; empty when `site.url` is unset |
| `site_title` | `site.title`, or `Home` |
| `og_type` | `article` on a dated page that is not the home page, else `website` |
| `og_title` | Page title, else the site title |
| `og_locale` | `en_US`, `zh_CN`, `zh_TW`, `ja_JP`, `ko_KR`; other codes stay as written |
| `json_ld` | One JSON-LD document, or empty without `site.url` |
| `alternates` | `[{code, url}]` for real translations plus `x-default`; empty without `site.url` or with only one language |

`page.seo` belongs to layouts. A page body is rendered before the shell, so
`page.seo` is not set there — read `page.*` and `site.*` instead. Empty values
are `""` rather than missing, so `{% if page.seo.canonical %}` is the test for
"this site has an absolute URL". `json_ld` is a string, not an object: print it
with `| safe` inside `<script type="application/ld+json">`, exactly once.

`fus theme eject` writes a `base.jinja` that reads exactly these fields, so a
copy renders the same `<head>` as the compiled shell. See
[configuration.md](configuration.md#themes) for how a shell is chosen, and
[generators.md](generators.md) for `sitemap`, `robots` and `llms`.
