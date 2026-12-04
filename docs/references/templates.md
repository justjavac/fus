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

Fus adds six site-specific filters:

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

Liquid does not escape output; values are inserted verbatim.

## Context variables

| Variable | Available in | Contents |
| --- | --- | --- |
| `site.*` | everywhere | The `site:` configuration block |
| `config.*` | everywhere | The whole configuration document |
| `data.*` | everywhere | Parsed `_data` files |
| `page.*` | everywhere | Current page data, `url`, `src`, `slug`, `date`, `tags` |
| `collections.*` | everywhere | Derived page lists, e.g. `collections.blog` |
| `pagination.*` | pages with `paginate` | `page`, `size`, `total`, `total_pages`, `pages`, `prev`, `next` |
| `body`, `content` | layouts | The wrapped page as trusted HTML |
