// Per-page template context: collections, pagination and language switchers.

// Build the template context of one page: front matter stays available as flat
// keys, and the same values are nested under `page` so bodies and layouts can
// use one spelling. Page 1 of the page's own pagination is added when the page
// drives a paginated collection.

///|
fn page_context(
  page : Page,
  collections : Json,
  cfg : @config.Config,
  index : Map[String, Map[String, String]],
  taxonomy : Map[String, Json],
  use_collections : Bool,
) -> Json {
  let lang = str_field(page.data, "lang", "")
  let page_size = @core.as_int(@core.get(page.data, "paginate"))
  let scoped = if use_collections || page_size > 0 {
    filter_collection(collections, lang)
  } else {
    collection_names(collections)
  }
  let ctx = @core.set(page.data, "collections", scoped)
  let ctx = @core.set(ctx, "page", page.data)
  if page_size <= 0 {
    return attach_alternates(
      attach_taxonomy_links(attach_languages(ctx, cfg, index), page, taxonomy),
      page,
      cfg,
    )
  }
  let list = @core.as_array(
    @core.get(scoped, str_field(page.data, "collectionSrc", "all")),
  )
  let total_pages = (list.length() + page_size - 1) / page_size
  let first : Array[Json] = []
  for i = 0; i < list.length().min(page_size); i = i + 1 {
    first.push(list[i])
  }
  let ctx = @core.set(
    ctx,
    "pagination",
    make_pagination(first, 1, page_size, list.length(), page.url, total_pages),
  )
  attach_alternates(
    attach_taxonomy_links(attach_languages(ctx, cfg, index), page, taxonomy),
    page,
    cfg,
  )
}

// Expose the taxonomy terms of a page both as `taxonomies` and under `page`.
// A page with no tags is left untouched, so templates can check one key
// without paying for an empty object everywhere.

///|
fn attach_taxonomy_links(
  ctx : Json,
  page : Page,
  taxonomy : Map[String, Json],
) -> Json {
  match taxonomy.get(page.src) {
    Some(links) => {
      let page_data = @core.set(@core.get(ctx, "page"), "taxonomies", links)
      let ctx = @core.set(ctx, "taxonomies", links)
      @core.set(ctx, "page", page_data)
    }
    None => ctx
  }
}

// Expose the alternate representations this build writes, so a theme can add
// `<link rel="alternate">` without knowing the config key.

///|
fn attach_alternates(ctx : Json, page : Page, cfg : @config.Config) -> Json {
  if cfg.alternate_outputs.is_empty() {
    return ctx
  }
  let list : Array[Json] = []
  for format in cfg.alternate_outputs {
    list.push(
      @core.jobj([
        ("format", @core.jstr(format)),
        ("url", @core.jstr(alternate_url(page.url, format))),
      ]),
    )
  }
  let page_data = @core.set(
    @core.get(ctx, "page"),
    "alternates",
    @core.jarr(list),
  )
  let ctx = @core.set(ctx, "alternates", @core.jarr(list))
  @core.set(ctx, "page", page_data)
}

// Keep only the collection names, each represented by a one-item placeholder
// list. `build_collections` only creates a key for a non-empty collection, and
// the compiled theme checks `page.collections.blog` for non-emptiness to show
// the Blog link; it never reads the item. Templates that iterate are detected
// by `uses_collections` and receive the full lists instead.

///|
fn collection_names(collections : Json) -> Json {
  let out : Map[String, Json] = Map([])
  match collections {
    Json::Object(map) =>
      for key, _value in map {
        out.set(key, Json::array([Json::object(Map([]))]))
      }
    _ => ()
  }
  Json::object(out)
}

// Whether a template *reads* the `collections` variable, as opposed to merely
// mentioning the word in prose, a code fence or a template comment. A false
// positive costs a deep conversion (slower); a false negative ships wrong HTML,
// so the scan deliberately errs toward "yes" whenever the token looks like a
// variable reference.
//

///|
fn is_ident_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') ||
  c == '_'
}

///|
fn is_var_end(c : Char) -> Bool {
  match c {
    '.' | '[' | '|' | ' ' | '}' | '%' | '\n' => true
    _ => false
  }
}

///|
fn reads_collections(text : StringView) -> Bool {
  let s = text.to_owned()
  let len = s.length()
  let mut i = 0
  let mut in_fence = false
  let mut in_comment = false
  while i < len {
    if in_fence {
      if @core.slice(s, i, (i + 3).min(len)) == "```" {
        in_fence = false
        i += 3
      } else {
        i += 1
      }
      continue
    }
    if in_comment {
      if @core.slice(s, i, (i + 2).min(len)) == "#}" {
        in_comment = false
        i += 2
      } else {
        i += 1
      }
      continue
    }
    if @core.slice(s, i, (i + 3).min(len)) == "```" {
      in_fence = true
      i += 3
      continue
    }
    if @core.slice(s, i, (i + 2).min(len)) == "{#" {
      in_comment = true
      i += 2
      continue
    }
    if @core.slice(s, i, (i + 11).min(len)) == "collections" {
      let end = i + 11
      // Word boundaries avoid `mycollections` and `collections_extra`. The
      // right side accepts what follows a variable in Jinja/Liquid; when in
      // doubt we accept, since a false positive only costs a deep conversion.
      let left_ok = i == 0 || !is_ident_char(@core.char_at(s, i - 1))
      let right_ok = end >= len || is_var_end(@core.char_at(s, end))
      if left_ok && right_ok {
        return true
      }
    }
    i += 1
  }
  false
}

// Only templates that actually read `collections` need the derived page lists.
// The compiled built-in theme does not iterate them, so the common case avoids
// converting the whole collection graph for every rendered page. An archive
// page always needs the full lists to build its pagination slice.

///|
fn uses_collections(pages : Array[Page], env : @engine.TemplateEnv) -> Bool {
  for page in pages {
    if reads_collections(page.body) {
      return true
    }
  }
  for _name, source in env.sources {
    if reads_collections(source) {
      return true
    }
  }
  false
}

// Map a page path (without the language prefix) to the URL of every language
// that has a page at that path, so a switcher can link to real translations.

///|
fn build_lang_index(pages : Array[Page]) -> Map[String, Map[String, String]] {
  let index : Map[String, Map[String, String]] = Map([])
  for page in pages {
    let lang = str_field(page.data, "lang", "")
    if lang == "" {
      continue
    }
    let path = str_field(page.data, "path", "")
    let entry = match index.get(path) {
      Some(existing) => existing
      None => {
        let created : Map[String, String] = Map([])
        index.set(path, created)
        created
      }
    }
    entry.set(lang, page.url)
  }
  index
}

// Expose `page.langs` and `page.translations`: one entry per configured
// language, with `active` marking the current one and `url` pointing at the
// translation, or at that language's home page when the page is not translated.

///|
fn attach_languages(
  ctx : Json,
  cfg : @config.Config,
  index : Map[String, Map[String, String]],
) -> Json {
  if !cfg.is_multilingual() {
    return ctx
  }
  let page_data = @core.get(ctx, "page")
  let path = str_field(page_data, "path", "")
  let lang = str_field(page_data, "lang", "")
  let siblings = index.get(path)
  let list : Array[Json] = []
  for item in cfg.languages {
    let url = match siblings {
      Some(translations) =>
        match translations.get(item.code) {
          Some(found) => found
          None => ""
        }
      None => ""
    }
    let target = if url != "" { url } else { "\{cfg.lang_prefix(item.code)}/" }
    list.push(
      @core.jobj([
        ("code", @core.jstr(item.code)),
        ("name", @core.jstr(item.name)),
        ("url", @core.jstr(target)),
        ("active", @core.jbool(item.code == lang)),
        // `url` falls back to the language's home page, so a switcher never
        // 404s. An `hreflang` link is a different claim — that the two URLs are
        // the same page — so the built-in theme needs to tell the two cases
        // apart. `default` names the language `x-default` points at.
        ("translated", @core.jbool(url != "")),
        ("default", @core.jbool(item.code == cfg.default_lang)),
      ]),
    )
  }
  let page = @core.set(page_data, "langs", @core.jarr(list))
  let page = @core.set(page, "translations", @core.jarr(list))
  // Layouts receive the whole context as `page`, page bodies receive the page
  // data as `page`; expose the switcher in both shapes.
  let ctx = @core.set(ctx, "langs", @core.jarr(list))
  let ctx = @core.set(ctx, "translations", @core.jarr(list))
  @core.set(ctx, "page", page)
}
