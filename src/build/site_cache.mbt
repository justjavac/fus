// Cache-key construction: the two signatures, per-page keys and the summary
// of fields other pages can render.

// The cache key of a page: its merged context (front matter included), its raw
// body, the shared hash and the layout it uses.

// `config.force` is a build flag, not site content: normalise it out of cache
// keys so a forced build writes a manifest the next ordinary build can reuse.
// Only the `force` key of an object that *is* the config is removed — a user's
// own front matter field named `force` must still take part in the key.

///|
fn strip_config_force(value : Json, is_config : Bool) -> Json {
  match value {
    Json::Object(map) => {
      let out : Map[String, Json] = Map([])
      for key, item in map {
        if is_config && key == "force" {
          continue
        }
        out.set(key, strip_config_force(item, key == "config"))
      }
      Json::object(out)
    }
    Json::Array(items) =>
      Json::array(items.map(fn(item) { strip_config_force(item, false) }))
    _ => value
  }
}

///|
fn cache_stringify(value : Json) -> String {
  strip_config_force(value, false).stringify()
}

///|
fn cache_stringify_config(value : Json) -> String {
  strip_config_force(value, true).stringify()
}

// The subset of a page's data that other pages can render: collection and
// navigation summaries, dates, titles and URLs. Everything else (the shared
// site graph and the body) is either in `shared_hash` or in the page's own
// hash. Keeping this list explicit is what preserves correctness while letting
// a prose-only edit stay incremental.
//

///|
fn page_summary(data : Json) -> Json {
  let keys = [
    "title", "date", "url", "src", "slug", "path", "dir", "lang", "base", "root",
    "collection", "category", "tags", "permalink", "draft", "order", "weight", "nav",
    "doc", "description",
  ]
  let out : Map[String, Json] = Map([])
  for key in keys {
    let value = @core.get(data, key)
    if value != Json::null() {
      out.set(key, value)
    }
  }
  Json::object(out)
}

///|
fn page_hash_of(page : Page) -> String {
  @core.hash(
    "\{cache_stringify(page.data)}\{page.body}\{str_field(page.data, "layout", "")}",
  )
}

// Both template engines render a compile/render failure as an HTML comment so
// one bad template cannot abort the whole build. Detect that marker before the
// output is written so the build can report it instead of shipping it silently.
//

///|
fn has_template_error(output : String) -> Bool {
  output.contains("<!-- template error") || output.contains("<!-- liquid error")
}
