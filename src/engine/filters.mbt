// Site filters shared by both template engines.
//
// A filter is a pure `(Array[Json]) -> Json` function. The first argument is
// the piped value; the rest are filter arguments. Keeping the logic here means
// Jinja and Liquid produce the same text for `slugify`, `date`, `markdown`,
// `url`, `truncate` and `json`, and a site can add its own filter through
// `TemplateEnv::register_filter`.

///|
/// A site filter: the piped value followed by its arguments.
pub type FilterFn = (Array[Json]) -> Json

// The built-in filter table.

///|
pub fn builtin_filters() -> Map[String, FilterFn] {
  let filters : Map[String, FilterFn] = Map([])
  filters.set("slugify", fn(args) {
    @core.jstr(@core.slugify(arg_text(args, 0, "")))
  })
  filters.set("date", fn(args) {
    @core.jstr(
      @core.format_date(arg_text(args, 0, ""), arg_text(args, 1, "long")),
    )
  })
  filters.set("markdown", fn(args) {
    @core.jstr(@markdown.render_markdown(arg_text(args, 0, "")))
  })
  filters.set("url", fn(args) {
    @core.jstr(@core.to_url(arg_text(args, 0, "")))
  })
  filters.set("truncate", fn(args) {
    let text = arg_text(args, 0, "")
    let limit = match args.get(1) {
      Some(value) => @core.as_int(value)
      None => 100
    }
    if limit > 3 && text.length() > limit {
      @core.jstr("\{@core.slice(text, 0, limit - 3)}...")
    } else {
      @core.jstr(text)
    }
  })
  filters.set("json", fn(args) {
    let value = match args.get(0) {
      Some(item) => item
      None => @json.Json::null()
    }
    // Keep the JSON value intact while preventing `</script>` from ending the
    // host tag; JavaScript decodes the escapes when the script runs.
    let text = @json.Json::stringify(value)
      .replace_all(old="<", new="\\u003c")
      .replace_all(old=">", new="\\u003e")
      .replace_all(old="&", new="\\u0026")
    @core.jstr(text)
  })
  filters
}

// Read the n-th argument as text, with a fallback for missing values.

///|
fn arg_text(args : Array[Json], index : Int32, fallback : String) -> String {
  match args.get(index) {
    Some(value) => @core.as_str(value)
    None => fallback
  }
}

// Register one filter on a MiniJinja environment. The bridge converts
// MiniJinja values to Json, calls the shared filter, and converts the result
// back. `markdown` and `json` are trusted HTML; everything else is escaped.

///|
pub fn register_jinja_filter(
  jinja : @minijinja.Environment,
  name : String,
  filters : Map[String, FilterFn],
) -> Unit {
  jinja.add_filter(name, fn(
    _state : @minijinja.State,
    values : Array[@minijinja.Value],
  ) -> @minijinja.Value {
    let args : Array[Json] = []
    for value in values {
      let text = value.to_json_string() catch { _ => "null" }
      args.push(@json.parse(text) catch { _ => @json.Json::null() })
    }
    let result = match filters.get(name) {
      Some(filter) => filter(args)
      None => @json.Json::null()
    }
    if name == "markdown" || name == "json" {
      @minijinja.Value::from_safe_string(@core.as_str(result))
    } else {
      @minijinja.Value::from_json(result)
    }
  })
}
