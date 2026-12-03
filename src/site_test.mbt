// Unit tests for the pure stages of the pipeline.

///|
test "yaml: nested maps, lists and inline values" {
  let data = @fus.parse_yaml(
    "title: Hello\ntags: [moonbit, ssg]\ncount: 3\nsite:\n  name: Fus\n  url: https://example.com\nposts:\n  - title: First\n    date: 2026-12-01\n  - title: Second\n    date: 2026-11-01\n",
  )
  inspect(@fus.as_str(@fus.get(data, "title")), content="Hello")
  inspect(@fus.as_array(@fus.get(data, "tags")).length(), content="2")
  inspect(@fus.as_int(@fus.get(data, "count")), content="3")
  inspect(@fus.as_str(@fus.get_path(data, "site.name")), content="Fus")
  inspect(@fus.as_array(@fus.get(data, "posts")).length(), content="2")
  inspect(
    @fus.as_str(@fus.get(@fus.as_array(@fus.get(data, "posts"))[0], "title")),
    content="First",
  )
}

///|
test "yaml: front matter splitting" {
  let (meta, body) = @fus.split_front_matter(
    "---\ntitle: Test\ndraft: true\n---\n# Hi\n",
  )
  inspect(@fus.as_str(@fus.get(meta, "title")), content="Test")
  inspect(@fus.truthy(@fus.get(meta, "draft")), content="true")
  inspect(@fus.trim(body), content="# Hi")
}

///|
test "markdown: common blocks and inline markup" {
  let html = @fus.render_markdown(
    "# Title\n\nA **bold** and _italic_ [link](https://example.com).\n\n- one\n- two\n\n```rust\nfn main() {}\n```\n",
  )
  inspect(html.has_prefix("<h1 id=\"title\">Title</h1>"), content="true")
  inspect(html.contains("<strong>bold</strong>"), content="true")
  inspect(html.contains("<em>italic</em>"), content="true")
  inspect(html.contains("href=\"https://example.com\""), content="true")
  inspect(html.contains("<li>one</li>"), content="true")
  inspect(html.contains("language-rust"), content="true")
}

///|
test "markdown: raw html passes through, ampersands are escaped" {
  let html = @fus.render_markdown("Hello <script>alert(1)</script> & friends")
  // Output is not sanitised: this is why the docs tell authors to trust the
  // Markdown they ship.
  inspect(html.contains("<script>"), content="true")
  inspect(html.contains("&amp;"), content="true")
}

///|
test "template: conditionals, loops and filters" {
  let env = @fus.TemplateEnv::new()
  env.add("hello", "<b>{{ name | upper }}</b>")
  let ctx = @fus.jobj([
    ("title", @fus.jstr("Post")),
    ("show", @fus.jbool(true)),
    ("items", @fus.jarr([@fus.jstr("a"), @fus.jstr("b")])),
    ("name", @fus.jstr("fus")),
  ])
  let tpl = "{% if show %}Yes {{ title | lower }}{% else %}No{% endif %}:" +
    "{% for item in items %}{{ loop.index }}={{ item }};{% endfor %}:" +
    "{% include \"hello\" %}"
  let out = @fus.render_source(tpl, ctx, env)
  inspect(out, content="Yes post:1=a;2=b;:<b>FUS</b>")
}

///|
test "template: autoescaping and safe filter" {
  let ctx = @fus.jobj([("html", @fus.jstr("<b>hi</b>"))])
  let out = @fus.render_source(
    "{{ html }}|{{ html | safe }}",
    ctx,
    @fus.TemplateEnv::new(),
  )
  // minijinja also escapes `/`, which is valid HTML but not what a human writes.
  inspect(out, content="&lt;b&gt;hi&lt;&#x2f;b&gt;|<b>hi</b>")
}

///|
test "paths and permalinks" {
  inspect(@fus.to_url("blog/index.html"), content="/blog/")
  // A bare index file is the root page, not a file called `index.html`.
  inspect(@fus.to_url("index.html"), content="/")
  inspect(@fus.to_url("./index.htm"), content="/")
  // An asset keeps its extension and must not gain a trailing slash.
  inspect(@fus.to_url("images/logo.png"), content="/images/logo.png")
  inspect(@fus.to_url("blog"), content="/blog/")
  inspect(@fus.to_url("/blog/"), content="/blog/")
  inspect(@fus.extname("a/b.CSS"), content=".css")
  inspect(@fus.slugify("Hello, MoonBit 2026!"), content="hello-moonbit-2026")
  inspect(@fus.hash("abc").length(), content="16")
}

///|
test "front matter: toml and json delimiters" {
  let (toml, body) = @fus.split_front_matter(
    "+++\ntitle = \"T\"\nweight = 3\n+++\nbody\n",
  )
  inspect(@fus.as_str(@fus.get(toml, "title")), content="T")
  inspect(@fus.as_int(@fus.get(toml, "weight")), content="3")
  inspect(@fus.trim(body), content="body")
  let (json, _) = @fus.split_front_matter(
    ";;;\n{\"title\": \"J\"}\n;;;\nbody\n",
  )
  inspect(@fus.as_str(@fus.get(json, "title")), content="J")
}

///|
test "data: ini and toml parsing" {
  let ini = @fus.parse_format(
    "[site]\ntitle = Fus\nport = 8000\nflag = true\n", "ini",
  )
  inspect(@fus.as_str(@fus.get_path(ini, "site.title")), content="Fus")
  inspect(@fus.as_int(@fus.get_path(ini, "site.port")), content="8000")
  inspect(@fus.as_bool(@fus.get_path(ini, "site.flag")), content="true")
  let toml = @fus.parse_format(
    "title = \"T\"\n[site]\nurl = \"https://x\"\n", "toml",
  )
  inspect(@fus.as_str(@fus.get(toml, "title")), content="T")
  inspect(@fus.as_str(@fus.get_path(toml, "site.url")), content="https://x")
}

///|
test "markdown: tables, strikethrough and heading anchors" {
  let html = @fus.render_markdown(
    "## Hello World\n\n| a | b |\n| --- | --- |\n| 1 | 2 |\n\n~~gone~~\n",
  )
  inspect(html.contains("<h2 id=\"hello-world\">"), content="true")
  inspect(html.contains("<table>"), content="true")
  inspect(html.contains("<del>gone</del>"), content="true")
}

///|
test "markdown: heading anchors decode every entity" {
  // `String::replace` rewrites only the first match, so a heading with two
  // entities used to keep the second one and slugify to `a-b-amp-c`.
  let html = @fus.render_markdown("## a & b & c\n")
  inspect(html.contains("<h2 id=\"a-b-c\">"), content="true")
}

///|
test "filters: json escapes every angle bracket" {
  let ctx = @fus.jobj([
    ("items", @fus.jarr([@fus.jstr("</script>"), @fus.jstr("</script>")])),
  ])
  let out = @fus.render_source(
    "{{ items | json }}",
    ctx,
    @fus.TemplateEnv::new(),
  )
  inspect(out.contains("</script>"), content="false")
  inspect(out.contains("\\u003c/script\\u003e"), content="true")
}

///|
test "dates: a custom pattern replaces repeated tokens" {
  inspect(
    @fus.format_date("2026-12-03", "YYYY/YYYY MM/MM"),
    content="2026/2026 12/12",
  )
}

///|
test "scalar: numeric separators are dropped everywhere" {
  inspect(@fus.display(@fus.scalar("1_000_000")), content="1000000")
}

///|
test "template: layouts strip their front matter" {
  let env = @fus.TemplateEnv::new()
  env.add("base", "---\nlayout: parent\n---\n<main>{{ body }}</main>")
  let out = @fus.render_layout("base", @fus.jobj([]), "<p>x</p>", env)
  inspect(out, content="<main><p>x</p></main>")
}

///|
test "template: liquid engine takes over .liquid files" {
  let env = @fus.TemplateEnv::new()
  env.add(
    "card.liquid", "<h1>{{ title }}</h1>{% for tag in tags %}<i>{{ tag }}</i>{% endfor %}",
  )
  let ctx = @fus.jobj([
    ("title", @fus.jstr("T")),
    ("tags", @fus.jarr([@fus.jstr("a"), @fus.jstr("b")])),
  ])
  let out = @fus.render_template("card.liquid", ctx, env)
  inspect(out, content="<h1>T</h1><i>a</i><i>b</i>")
}

///|
test "template: jinja inheritance and macros" {
  let env = @fus.TemplateEnv::new()
  env.add(
    "base.jinja", "<html><body>{% block main %}{% endblock %}</body></html>",
  )
  env.add(
    "child.jinja", "{% extends \"base.jinja\" %}{% block main %}{{ name | upper }}{% endblock %}",
  )
  let out = @fus.render_template(
    "child.jinja",
    @fus.jobj([("name", @fus.jstr("fus"))]),
    env,
  )
  inspect(out, content="<html><body>FUS</body></html>")
}

///|
test "formats: registering a custom data format" {
  let formats = @fus.FormatRegistry::builtin()
  formats.register("kv", fn(text : StringView) -> Json {
    let entries : Array[(String, Json)] = []
    for line in @fus.lines(text) {
      match @fus.split_once(line, '=') {
        Some((key, value)) =>
          entries.push((@fus.trim(key), @fus.jstr(@fus.trim(value))))
        None => ()
      }
    }
    @fus.jobj(entries)
  })
  let parsed = formats.parse("title=Fus\nport=8000\n", "kv")
  inspect(@fus.as_str(@fus.get(parsed, "title")), content="Fus")
  inspect(@fus.as_int(@fus.get(parsed, "port")), content="8000")
  inspect(formats.supports("kv"), content="true")
  // Unknown extensions still fall back to YAML.
  inspect(
    @fus.as_str(@fus.get(formats.parse("x: 1", "nope"), "x")),
    content="1",
  )
}

///|
test "content: registering a custom page format" {
  let contents = @fus.ContentRegistry::builtin()
  contents.register(
    @fus.ContentFormat::new("upper", ["txt"], fn(html : StringView) -> String {
      html.to_upper().to_owned()
    }),
  )
  let env = @fus.TemplateEnv::new()
  let ctx = @fus.jobj([("name", @fus.jstr("fus"))])
  inspect(
    @fus.render_body("hello {{ name }}", "a.txt", ctx, env, contents),
    content="HELLO FUS",
  )
  // Markdown still goes through cmark, not the new format.
  inspect(
    @fus.render_body("# Title", "a.md", ctx, env, contents).has_prefix(
      "<h1 id=\"title\">",
    ),
    content="true",
  )
}

///|
test "engine: registering a custom engine" {
  let env = @fus.TemplateEnv::new()
  env.register(
    @fus.TemplateEngine::custom(
      "plain",
      ["plain"],
      fn(_name : String, _source : String) -> Unit { () },
      fn(source : String, _ctx : Json) -> String { source.to_upper() },
      fn(
        _name : String,
        source : String,
        _ctx : Json,
        _body : String?,
      ) -> String {
        source.to_upper()
      },
    ),
  )
  env.add("page.plain", "hi there")
  inspect(
    @fus.render_template("page.plain", @fus.jobj([]), env),
    content="HI THERE",
  )
  // `.jinja` files still use the built-in engine.
  inspect(@fus.render_source("{{ 1 + 1 }}", @fus.jobj([]), env), content="2")
}

///|
test "content: registry drives the default page extensions" {
  let exts = @fus.ContentRegistry::builtin().extensions()
  inspect(exts.contains("md"), content="true")
  inspect(exts.contains("jinja"), content="true")
  inspect(exts.contains("liquid"), content="true")
}
