// Site filters are shared by both engines, and a site can register its own.
// Liquid 0.2.0 has no custom-filter hook, so these tests also guard the
// source-rewrite path that makes filters work there.

///|
test "engine: built-in filters work in Liquid" {
  let env = @lib.TemplateEnv::new()
  let ctx = @lib.jobj([
    ("name", @lib.jstr("Hello World")),
    ("data", @lib.jobj([("a", @lib.jnum(1))])),
  ])
  inspect(
    @lib.render_source_of("{{ name | slugify }}", "page.liquid", ctx, env),
    content="hello-world",
  )
  inspect(
    @lib.render_source_of(
      "{{ name | slugify | upcase }}", "page.liquid", ctx, env,
    ),
    content="HELLO-WORLD",
  )
  inspect(
    @lib.render_source_of("{{ name | truncate: 5 }}", "page.liquid", ctx, env),
    content="He...",
  )
  inspect(
    @lib.render_source_of("{{ data | json }}", "page.liquid", ctx, env),
    content="{\"a\":1}",
  )
  let markdown = @lib.render_source_of(
    "{{ '**bold**' | markdown }}", "page.liquid", ctx, env,
  )
  assert_true(markdown.contains("<strong>bold</strong>"))
}

///|
test "engine: register_filter adds a filter to both engines" {
  let env = @lib.TemplateEnv::new()
  @lib.register_filter(env, "shout", fn(args) {
    @lib.jstr(@lib.as_str(args[0]).to_upper())
  })
  let ctx = @lib.jobj([
    ("name", @lib.jstr("Hello World")),
    ("data", @lib.jobj([("a", @lib.jnum(1))])),
  ])
  inspect(
    @lib.render_source("{{ name | shout }}", ctx, env),
    content="HELLO WORLD",
  )
  inspect(
    @lib.render_source_of("{{ name | shout }}", "page.liquid", ctx, env),
    content="HELLO WORLD",
  )
}

///|
test "engine: filter_names lists built-ins and additions" {
  let env = @lib.TemplateEnv::new()
  @lib.register_filter(env, "shout", fn(args) { args[0] })
  inspect(
    @lib.TemplateEnv::filter_names(env).join(","),
    content="date,json,markdown,shout,slugify,truncate,url",
  )
}
