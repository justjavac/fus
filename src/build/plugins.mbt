// Output plugins: extra files generated from the finished page set.
//
// Plugins are named in `plugins: [sitemap, rss, robots]` and run after every page
// and asset has been written. Unknown names are ignored by the pipeline and
// reported as warnings by `check`.

///|
/// Execute one built-in output plugin.
///
/// Returns the output-relative files it wrote, so the caller can record them in
/// the manifest and delete them again when the plugin is removed from the
/// configuration. Unknown names write nothing.
pub async fn run_plugin(
  plugin : StringView,
  cfg : @config.Config,
  pages : Array[Page],
  site_data : Json,
) -> Array[String] {
  let root = cfg.output_path()
  let written : Array[String] = []
  match plugin.to_owned().to_lower() {
    "sitemap" => {
      let base = str_field(site_data, "url", "")
      let buf = StringBuilder(capacity=512)
      buf.write_string(
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n",
      )
      for page in pages {
        if page.paginated {
          continue
        }
        buf.write_string(
          "<url><loc>\{@core.html_escape("\{base}\{page.url}")}</loc>",
        )
        let date = str_field(page.data, "date", "")
        if date != "" {
          buf.write_string("<lastmod>\{date}</lastmod>")
        }
        buf.write_string("</url>\n")
      }
      buf.write_string("</urlset>\n")
      @core.write_if_changed(
        @core.join_path(root, "sitemap.xml"),
        buf.to_string(),
      )
      |> ignore
      written.push("sitemap.xml")
    }
    "rss" | "feed" => {
      let base = str_field(site_data, "url", "")
      let title = str_field(site_data, "title", cfg.root)
      let buf = StringBuilder(capacity=512)
      buf.write_string(
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<rss version=\"2.0\"><channel>\n",
      )
      buf.write_string(
        "<title>\{@core.html_escape(title)}</title>\n<link>\{@core.html_escape(base)}</link>\n",
      )
      for page in pages {
        if is_listing(page) {
          continue
        }
        buf.write_string(
          "<item><title>\{@core.html_escape(str_field(page.data, "title", page.url))}</title>",
        )
        buf.write_string(
          "<link>\{@core.html_escape("\{base}\{page.url}")}</link>",
        )
        buf.write_string(
          "<description>\{@core.html_escape(str_field(page.data, "description", ""))}</description>",
        )
        buf.write_string("</item>\n")
      }
      buf.write_string("</channel></rss>\n")
      @core.write_if_changed(@core.join_path(root, "feed.xml"), buf.to_string())
      |> ignore
      written.push("feed.xml")
    }
    "llms" => {
      // A two-file, plain-text view of the site for LLM retrieval: a short
      // index (`llms.txt`) and the raw page bodies (`llms-full.txt`).
      let base = str_field(site_data, "url", "")
      let title = str_field(site_data, "title", cfg.root)
      let description = str_field(site_data, "description", "")
      let index = StringBuilder(capacity=1024)
      index.write_string("# \{title}\n\n> \{description}\n\n")
      let full = StringBuilder(capacity=4096)
      full.write_string("# \{title}\n\n> \{description}\n\n")
      index.write_string("## Documentation\n\n")
      for page in pages {
        if page.paginated || page.skip {
          continue
        }
        if str_field(page.data, "doc", "") != "" {
          llms_link(index, page, base)
        }
      }
      index.write_string("\n## Blog\n\n")
      for page in pages {
        if page.paginated || page.skip {
          continue
        }
        if str_field(page.data, "nav", "") == "blog" &&
          str_field(page.data, "doc", "") == "" {
          llms_link(index, page, base)
        }
      }
      index.write_string("\n## Pages\n\n")
      for page in pages {
        if page.paginated || page.skip {
          continue
        }
        if str_field(page.data, "doc", "") == "" &&
          str_field(page.data, "nav", "") != "blog" {
          llms_link(index, page, base)
        }
      }
      for page in pages {
        if page.paginated || page.skip {
          continue
        }
        let title = str_field(page.data, "title", page.url)
        let description = str_field(page.data, "description", "")
        full.write_string("\n## \{title}\n\nURL: \{base}\{page.url}\n\n")
        if description != "" {
          full.write_string("\{description}\n\n")
        }
        full.write_string(@core.trim(page.body))
        full.write_string("\n")
      }
      @core.write_if_changed(
        @core.join_path(root, "llms.txt"),
        index.to_string(),
      )
      |> ignore
      @core.write_if_changed(
        @core.join_path(root, "llms-full.txt"),
        full.to_string(),
      )
      |> ignore
      written.push("llms.txt")
      written.push("llms-full.txt")
    }
    "robots" => {
      let base = str_field(site_data, "url", "")
      // Only point at a sitemap this build actually writes; a dangling
      // `Sitemap:` line sends crawlers to a 404.
      let sitemap = if cfg.plugins.contains("sitemap") {
        "Sitemap: \{base}/sitemap.xml\n"
      } else {
        ""
      }
      let text = "User-agent: *\nAllow: /\n\{sitemap}"
      @core.write_if_changed(@core.join_path(root, "robots.txt"), text)
      |> ignore
      written.push("robots.txt")
    }
    "jsonfeed" => {
      let base = str_field(site_data, "url", "")
      let feed = @core.jobj([
        ("version", @core.jstr("https://jsonfeed.org/version/1.1")),
        ("title", @core.jstr(str_field(site_data, "title", cfg.root))),
        ("home_page_url", @core.jstr(base)),
        (
          "items",
          @core.jarr(
            pages
            .filter(fn(p) { !is_listing(p) })
            .map(fn(p) {
              @core.jobj([
                ("id", @core.jstr("\{base}\{p.url}")),
                ("url", @core.jstr("\{base}\{p.url}")),
                ("title", @core.jstr(str_field(p.data, "title", p.url))),
                ("summary", @core.jstr(str_field(p.data, "description", ""))),
              ])
            }),
          ),
        ),
      ])
      @core.write_if_changed(
        @core.join_path(root, "feed.json"),
        feed.stringify(indent=2),
      )
      |> ignore
      written.push("feed.json")
    }
    _ => ()
  }
  written
}

///|
/// Remove redundant whitespace from generated HTML.
///
/// Scans for `<` and copies whole runs instead of walking character by
/// character: page text is UTF-16, so per-character scanning both costs a
/// transition per character and can split a surrogate pair.
pub fn minify_html(input : StringView) -> String {
  let s = input.to_owned()
  let n = s.length()
  let result = StringBuilder(capacity=n)
  let mut i = 0
  while i < n {
    let next_tag = match find_at(s, "<", i) {
      Some(at) => at
      None => n
    }
    if next_tag > i {
      result.write_string(flatten_text(@core.slice(s, i, next_tag)))
    }
    if next_tag >= n {
      break
    }
    let end = match find_at(s, ">", next_tag + 1) {
      Some(at) => at
      None => {
        result.write_string(flatten_text(@core.slice(s, next_tag, n)))
        break
      }
    }
    let tag = @core.slice(s, next_tag, end + 1)
    let lower = tag.to_lower()
    let closing = if lower.has_prefix("<pre") {
      Some("</pre>")
    } else if lower.has_prefix("<textarea") {
      Some("</textarea>")
    } else if lower.has_prefix("<script") {
      Some("</script>")
    } else if lower.has_prefix("<style") {
      Some("</style>")
    } else {
      None
    }
    match closing {
      Some(close) =>
        match find_at(s, close, end + 1) {
          Some(close_at) => {
            // `pre`, `textarea`, `script` and `style` keep their bytes intact:
            // whitespace is significant there and `</script>` may sit inside a
            // string literal.
            result.write_string(
              @core.slice(s, next_tag, close_at + close.length()),
            )
            i = close_at + close.length()
            continue
          }
          None => ()
        }
      None => ()
    }
    result.write_string(flatten_text(tag))
    i = end + 1
  }
  @core.trim(result.to_string()) + "\n"
}

// Collapse newlines and tabs to single spaces, leaving everything else alone.

///|
fn flatten_text(text : StringView) -> String {
  text.replace_all(old="\n", new=" ").replace_all(old="\t", new=" ").to_owned()
}

// Find a substring from an index without checking boundaries.

///|
fn find_at(s : StringView, needle : StringView, from : Int32) -> Int32? {
  if from >= s.length() {
    return None
  }
  match s[from:s.length()].find(needle) {
    Some(i) => Some(from + i)
    None => None
  }
}

// Whether a page is a listing rather than an article: the home page and every
// archive are files named `index`, and a page URL always ends in `/`, so the
// source name is the only reliable signal. Feed readers want the articles.

///|
fn is_listing(page : Page) -> Bool {
  page.paginated ||
  @core.strip_ext(@core.basename(page.src)).to_lower() == "index"
}

// Append one llms.txt link, using the page description as its note.

///|
fn llms_link(buf : StringBuilder, page : Page, base : String) -> Unit {
  let title = str_field(page.data, "title", page.url)
  let description = str_field(page.data, "description", "")
  let suffix = if description == "" { "" } else { ": \{description}" }
  buf.write_string("- [\{title}](\{base}\{page.url})\{suffix}\n")
}
