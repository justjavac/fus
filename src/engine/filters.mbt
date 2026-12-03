// Site filters registered on the Jinja environment.
//
// These are the pieces a site needs beyond the Jinja standard library: slugs,
// dates, Markdown-in-a-field, site URLs, truncation and JSON for `<script>`.

// Register every site filter, ignoring a name clash with a built-in.

///|
fn register_builtin_filters(jinja : @minijinja.Environment) -> Unit {
  jinja.add_filter("slugify", filter_slugify)
  jinja.add_filter("date", filter_date)
  jinja.add_filter("markdown", filter_markdown)
  jinja.add_filter("url", filter_url)
  jinja.add_filter("truncate", filter_truncate)
  jinja.add_filter("json", filter_json)
}

// URL slug from any value.

///|
fn filter_slugify(
  state : @minijinja.State,
  args : Array[@minijinja.Value],
) -> @minijinja.Value raise @minijinja.TemplateError {
  let input = @minijinja.Args::new(state, args)
  @minijinja.Value::from_string(@core.slugify(input.str()))
}

// Format an ISO date; the optional argument is `long`, `short` or a pattern.

///|
fn filter_date(
  state : @minijinja.State,
  args : Array[@minijinja.Value],
) -> @minijinja.Value raise @minijinja.TemplateError {
  let input = @minijinja.Args::new(state, args)
  let value = input.str()
  let style = match input.opt_str() {
    Some(s) => s
    None => "long"
  }
  @minijinja.Value::from_string(@core.format_date(value, style))
}

// Render a string as Markdown and mark the result safe.

///|
fn filter_markdown(
  state : @minijinja.State,
  args : Array[@minijinja.Value],
) -> @minijinja.Value raise @minijinja.TemplateError {
  let input = @minijinja.Args::new(state, args)
  @minijinja.Value::from_safe_string(@markdown.render_markdown(input.str()))
}

// Turn a file path into a site URL.

///|
fn filter_url(
  state : @minijinja.State,
  args : Array[@minijinja.Value],
) -> @minijinja.Value raise @minijinja.TemplateError {
  let input = @minijinja.Args::new(state, args)
  @minijinja.Value::from_string(@core.to_url(input.str()))
}

// Shorten a string to `n` characters with an ellipsis.

///|
fn filter_truncate(
  state : @minijinja.State,
  args : Array[@minijinja.Value],
) -> @minijinja.Value raise @minijinja.TemplateError {
  let input = @minijinja.Args::new(state, args)
  let text = input.str()
  let limit = match input.opt_i32() {
    Some(n) => n
    None => 100
  }
  if limit > 3 && text.length() > limit {
    @minijinja.Value::from_string("\{@core.slice(text, 0, limit - 3)}...")
  } else {
    @minijinja.Value::from_string(text)
  }
}

// Serialise any value to JSON text, safe for embedding in a `<script>` block.

///|
fn filter_json(
  state : @minijinja.State,
  args : Array[@minijinja.Value],
) -> @minijinja.Value raise @minijinja.TemplateError {
  let input = @minijinja.Args::new(state, args)
  let value = input.value()
  let text = value.to_json_string() catch { _ => "null" }
  // Keep the JSON value intact while preventing `</script>` from ending the
  // host tag; escapes are decoded by JavaScript when the script runs.
  let escaped = text
    .replace_all(old="<", new="\\u003c")
    .replace_all(old=">", new="\\u003e")
    .replace_all(old="&", new="\\u0026")
  @minijinja.Value::from_safe_string(escaped)
}
