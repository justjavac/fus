// Taxonomy pages: tags, categories and any other list-valued front matter
// field a site names in `taxonomies`.

///|
priv struct TermBucket {
  label : String
  items : Array[Json]
}

///|
/// Generated taxonomy pages plus the per-page term links injected into templates.
priv struct TaxonomyOutput {
  pages : Array[Page]
  links : Map[String, Json]
}

// A taxonomy value can be written as a string or a list. Keep the original
// spelling for the visible label and slug it separately for the URL.

///|
fn taxonomy_values(value : Json) -> Array[String] {
  let result : Array[String] = []
  match value {
    Json::String(s) => {
      let text = @core.trim(s)
      if text != "" {
        result.push(text)
      }
    }
    Json::Array(items) =>
      for item in items {
        let text = @core.trim(@core.display(item))
        if text != "" {
          result.push(text)
        }
      }
    _ => ()
  }
  result
}

///|
fn taxonomy_title(name : StringView) -> String {
  let text = name.to_owned()
  if text == "" {
    return "Taxonomy"
  }
  "\{@core.slice(text, 0, 1).to_upper()}\{@core.slice(text, 1, text.length())}"
}

///|
fn term_url(
  cfg : @config.Config,
  lang : String,
  name : String,
  slug : String,
) -> String {
  "\{cfg.lang_prefix(lang)}/\{name}/\{slug}/"
}

///|
fn index_url(cfg : @config.Config, lang : String, name : String) -> String {
  "\{cfg.lang_prefix(lang)}/\{name}/"
}

// Build a page with the same derived fields `load_page` gives a source page.
// The body is a small template so a site can override the shell and style the
// list like any other page.

///|
fn taxonomy_page(
  cfg : @config.Config,
  base_ctx : Json,
  lang : String,
  name : String,
  slug : String,
  url : String,
  title : String,
  description : String,
  body : String,
  extra : Array[(String, Json)],
) -> Page {
  let path = if slug == "" { name } else { "\{name}/\{slug}" }
  let fields : Array[(String, Json)] = [
    ("title", @core.jstr(title)),
    ("description", @core.jstr(description)),
    ("layout", @core.jstr("")),
    ("nav", @core.jstr("taxonomy")),
    ("skipCollection", @core.jbool(true)),
    ("taxonomy", @core.jstr(name)),
    ("path", @core.jstr(path)),
    ("url", @core.jstr(url)),
    ("slug", @core.jstr(if slug == "" { name } else { slug })),
    ("lang", @core.jstr(lang)),
    ("base", @core.jstr(cfg.lang_prefix(lang))),
    ("root", @core.jstr(cfg.base_path)),
    ("src", @core.jstr("_taxonomy/\{path}/index.md")),
    ("file", @core.jstr("index.md")),
    ("dir", @core.jstr(path)),
  ]
  for entry in extra {
    fields.push(entry)
  }
  let mut data = @core.merge(base_ctx, @core.jobj(fields))
  data = @core.set(
    data,
    "strings",
    @i18n.catalog(@core.get(base_ctx, "data"), lang, cfg.default_lang),
  )
  Page::{
    src: "_taxonomy/\{path}/index.md",
    dest: url_to_dest(url),
    url,
    data,
    body,
    html: "",
    output: "",
    paginated: false,
    generated: true,
    skip: false,
  }
}

///|
/// Derive taxonomy pages from the page set and attach term links to each page.
fn build_taxonomies(
  pages : Array[Page],
  cfg : @config.Config,
  base_ctx : Json,
) -> TaxonomyOutput {
  let buckets : Map[String, TermBucket] = Map([])
  let by_page : Map[String, Json] = Map([])
  for page in pages {
    if page.generated || page.paginated || page.skip {
      continue
    }
    let lang = str_field(page.data, "lang", "")
    let links : Map[String, Array[Json]] = Map([])
    let seen : Map[String, Bool] = Map([])
    for name in cfg.taxonomies {
      for value in taxonomy_values(@core.get(page.data, name)) {
        let slug = @core.slugify(value)
        if slug == "" {
          continue
        }
        let seen_key = "\{name}|\{slug}"
        if seen.contains(seen_key) {
          continue
        }
        seen.set(seen_key, true)
        let key = "\{lang}|\{name}|\{slug}"
        let item = collection_item(page.data)
        match buckets.get(key) {
          Some(bucket) => bucket.items.push(item)
          None => buckets.set(key, TermBucket::{ label: value, items: [item], })
        }
        let link = @core.jobj([
          ("name", @core.jstr(name)),
          ("term", @core.jstr(value)),
          ("label", @core.jstr(value)),
          ("slug", @core.jstr(slug)),
          ("url", @core.jstr(term_url(cfg, lang, name, slug))),
        ])
        match links.get(name) {
          Some(list) => list.push(link)
          None => links.set(name, [link])
        }
      }
    }
    if !links.is_empty() {
      let fields : Array[(String, Json)] = []
      for name, list in links {
        list.sort_by(fn(a, b) {
          @core.compare_lex(
            str_field(a, "label", ""),
            str_field(b, "label", ""),
          )
        })
        fields.push((name, @core.jarr(list)))
      }
      by_page.set(page.src, @core.jobj(fields))
    }
  }
  let generated : Array[Page] = []
  // Group terms into the index page for each taxonomy and language.
  let indexes : Map[String, Array[Json]] = Map([])
  for key, bucket in buckets {
    let (lang_part, rest) = match @core.split_once(key, '|') {
      Some(pair) => pair
      None => continue
    }
    let (name_part, slug_part) = match @core.split_once(rest, '|') {
      Some(pair) => pair
      None => continue
    }
    let lang = lang_part
    let name = name_part
    let slug = slug_part
    sort_pages(bucket.items)
    let url = term_url(cfg, lang, name, slug)
    let title = "\{taxonomy_title(name)}: \{bucket.label}"
    let body = "<h1>{{ page.title }}</h1>\n<ul class=\"taxonomy-list\">\n{% for item in page.items %}<li><a href=\"{{ page.base | safe }}{{ item.url | safe }}\">{{ item.title }}</a>{% if item.description %}: {{ item.description }}{% endif %}</li>\n{% endfor %}</ul>\n"
    generated.push(
      taxonomy_page(
        cfg,
        base_ctx,
        lang,
        name,
        slug,
        url,
        title,
        "Pages filed under \{bucket.label}.",
        body,
        [("items", @core.jarr(bucket.items)), ("view", @core.jstr("term"))],
      ),
    )
    let index_key = "\{lang}|\{name}"
    let entry = @core.jobj([
      ("name", @core.jstr(name)),
      ("term", @core.jstr(bucket.label)),
      ("label", @core.jstr(bucket.label)),
      ("slug", @core.jstr(slug)),
      ("url", @core.jstr(url)),
      ("count", @core.jnum(bucket.items.length().to_double())),
    ])
    match indexes.get(index_key) {
      Some(list) => list.push(entry)
      None => indexes.set(index_key, [entry])
    }
  }
  for key, terms in indexes {
    let (lang_part, name_part) = match @core.split_once(key, '|') {
      Some(pair) => pair
      None => continue
    }
    let lang = lang_part
    let name = name_part
    terms.sort_by(fn(a, b) {
      @core.compare_lex(str_field(a, "label", ""), str_field(b, "label", ""))
    })
    let url = index_url(cfg, lang, name)
    let title = taxonomy_title(name)
    let body = "<h1>{{ page.title }}</h1>\n<ul class=\"taxonomy-list\">\n{% for term in page.terms %}<li><a href=\"{{ page.base | safe }}{{ term.url | safe }}\">{{ term.label }}</a> ({{ term.count }})</li>\n{% endfor %}</ul>\n"
    generated.push(
      taxonomy_page(
        cfg,
        base_ctx,
        lang,
        name,
        "",
        url,
        title,
        "All \{name}.",
        body,
        [("terms", @core.jarr(terms)), ("view", @core.jstr("index"))],
      ),
    )
  }
  TaxonomyOutput::{ pages: generated, links: by_page, }
}
