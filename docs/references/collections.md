# Collections and pagination

Collections are derived automatically from front matter and exposed to
templates under `collections.*`.

## Built-in collections

| Name | Contents |
| --- | --- |
| `collections.all` | Every non-paginated, non-skipped page |
| `collections.<name>` | Pages with `collection: <name>` |
| `collections.tags.<slug>` | Pages with a matching tag |

Each list is sorted by `date` descending, then by title. Page summaries
in a collection include their front matter, derived page fields such as `url`,
and `date`; the raw `content` field and the shared site context (`site`, `data`,
`config`, `strings`) are not copied into them. A page that does not read
`collections` in its body or templates receives only the collection names, so
the common case never converts the whole site graph for every page.

```jinja
{% for post in collections.tags.moonbit %}
  <li><a href="{{ post.url }}">{{ post.title }}</a></li>
{% endfor %}
```

A page can opt out with `skipCollection: true`. Archive pages (`paginate` set)
are excluded from collections by default.

Collections are for reading inside a page. For a browsable URL per term, use
`taxonomies` instead: it derives `<name>/` and `<name>/<term>/` pages from the
same front matter and injects `page.taxonomies` into every page. The two are
independent — a site can group by tag in a template and also publish `/tags/`
([configuration.md](configuration.md#taxonomies)).

## Pagination

Set `paginate` on an archive page:

```markdown
---
title: Archive
layout: base
paginate: 2
collectionSrc: blog
---

# Archive

{% for post in pagination.pages %}
  <li><a href="{{ post.url }}">{{ post.title }}</a> — {{ post.date }}</li>
{% endfor %}
```

- `paginate` must be greater than zero.
- `collectionSrc` names the source collection; the default is `all`.
- Pagination only produces pages **after** the first: generated pages are
  written to `<url>/page/2/`, `<url>/page/3/`, and so on. The archive's own URL
  is written by the normal page pass.
- Generated pages are marked as paginated, so they do not feed back into
  collections.
- Every page that drives a paginated collection receives the `pagination`
  object, including the first page. On page 1, `page` is `1`, `prev` is null and
  `pages` holds the first slice.

The `pagination` object exposes:

| Field | Meaning |
| --- | --- |
| `pages` | Page summaries for the current generated page |
| `page` | Current page number, starting at 1 |
| `size` | Configured page size |
| `total` | Number of items in the source collection |
| `total_pages` | Total number of pages, including the first |
| `prev` | URL of the previous page, or null |
| `next` | URL of the next page, or null |
| `first`, `last` | Whether this is the first/last page |

## Data files as a source

Data files are available under `data.*` and can be iterated directly when a
page needs a list that is not derived from content:

```jinja
{% for item in data.nav.links %}
  <a href="{{ item.url }}">{{ item.label }}</a>
{% endfor %}
```

See [content.md](content.md) for the data directory layout and
[templates.md](templates.md) for loop syntax.
