// Integration tests for multi-language sites.

///|
async fn i18n_site(name : String) -> String {
  let root = "_build/i18n-\{name}"
  @tests.reset_dir(root)
  for dir in ["_data/i18n", "content/en/blog", "content/zh/blog"] {
    @lib.ensure_dir("\{root}/\{dir}") |> ignore
  }
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Bilingual\nsrcDir: content\ni18n:\n  default: en\n  languages: [en, zh]\n",
  )
  @tests.write_file(
    "\{root}/_data/i18n/en.yaml",
    "nav:\n  home: Home\n  docs: Docs\n",
  )
  @tests.write_file("\{root}/_data/i18n/zh.yaml", "nav:\n  home: 首页\n")
  @tests.write_file(
    "\{root}/content/en/index.md",
    "---\ntitle: Home\n---\nlang=[{{ page.lang }}] nav=[{{ strings.nav.home }}] docs=[{{ strings.nav.docs }}]\n{% for p in collections.blog %}<{{ p.title }}>{% endfor %}\n{% for l in page.langs %}{{ l.code }}:{{ l.url }} {% endfor %}\n",
  )
  @tests.write_file(
    "\{root}/content/zh/index.md",
    "---\ntitle: 首页\n---\nlang=[{{ page.lang }}] nav=[{{ strings.nav.home }}] docs=[{{ strings.nav.docs }}]\n{% for p in collections.blog %}<{{ p.title }}>{% endfor %}\n",
  )
  @tests.write_file(
    "\{root}/content/en/blog/first.md",
    "---\ntitle: First\ncollection: blog\ndate: 2026-12-01\n---\nbody\n",
  )
  @tests.write_file(
    "\{root}/content/zh/blog/first.md",
    "---\ntitle: 第一篇\ncollection: blog\ndate: 2026-12-01\n---\nbody\n",
  )
  root
}

///|
async test "i18n: config parses the language list" {
  let root = i18n_site("config")
  let cfg = @tests.within(90, async fn() {
    @lib.load_config(root, None, None, false)
  })
  inspect(cfg.is_multilingual(), content="true")
  inspect(cfg.default_lang, content="en")
  inspect(cfg.languages.length(), content="2")
  inspect(cfg.lang_name("zh"), content="中文")
  inspect(cfg.lang_prefix("zh"), content="/zh")
  inspect(cfg.lang_prefix("en"), content="")
}

///|
async test "i18n: pages get a language, a URL prefix and fallback strings" {
  let root = i18n_site("pages")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="4")
  let zh = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/zh/index.html")
  })
  inspect(zh.contains("lang=[zh]"), content="true")
  inspect(zh.contains("nav=[首页]"), content="true")
  // `nav.docs` is absent from zh.yaml and falls back to English.
  inspect(zh.contains("docs=[Docs]"), content="true")
  let en = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(en.contains("lang=[en]"), content="true")
  inspect(en.contains("nav=[Home]"), content="true")
}

///|
async test "i18n: collections are filtered per language" {
  let root = i18n_site("collections")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let en = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  let zh = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/zh/index.html")
  })
  inspect(en.contains("<First>"), content="true")
  inspect(en.contains("第一篇"), content="false")
  inspect(zh.contains("第一篇"), content="true")
  inspect(zh.contains("First"), content="false")
}

///|
async test "i18n: page.langs links every language of the same page" {
  let root = i18n_site("langs")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let en = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(en.contains("en:/"), content="true")
  inspect(en.contains("zh:/zh/"), content="true")
}

///|
async test "i18n: asset URLs ignore the language prefix" {
  let root = "_build/i18n-assets"
  @tests.reset_dir(root)
  @lib.ensure_dir("\{root}/_layouts") |> ignore
  @lib.ensure_dir("\{root}/content/zh") |> ignore
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Assets\nassetBase: /fus/\nsrcDir: content\nlayout: base\ni18n:\n  default: en\n  languages: [en, zh]\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<link rel=\"stylesheet\" href=\"{{ page.root | safe }}/style.css\"><a href=\"{{ page.base | safe }}/docs/\">docs</a>{{ body }}",
  )
  @tests.write_file(
    "\{root}/content/zh/index.md",
    "---\ntitle: 首页\n---\nbody\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let zh = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/zh/index.html")
  })
  // Stylesheets live at the site root; links keep the language prefix.
  inspect(zh.contains("href=\"/fus/style.css\""), content="true")
  inspect(zh.contains("href=\"/zh/docs/\""), content="true")
}

///|
test "i18n: built-in display names cover script variants" {
  // Sites that only list `languages` still get readable switcher labels.
  inspect(@lib.display_name("zh-Hant"), content="繁體中文")
  inspect(@lib.display_name("zh-Hans"), content="简体中文")
  inspect(@lib.display_name("zh"), content="中文")
  inspect(@lib.display_name("ja"), content="日本語")
  inspect(@lib.display_name("xx"), content="XX")
}
