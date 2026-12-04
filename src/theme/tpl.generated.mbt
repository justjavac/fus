// Generated using `template_codegen`, DON'T EDIT IT

///|
/// Generated render implementation for templates/base.mtpl.
pub impl @template.Render for ThemeBase with fn render(self) {
  let out = StringBuilder()
  out.write_string("<!doctype html>\n<html lang=\"")
  @template.write_escaped(out, @template.render_value(self.lang))
  out.write_string(
    "\">\n<head>\n  <meta charset=\"utf-8\">\n  <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n  <title>",
  )
  @template.write_escaped(out, @template.render_value(self.title))
  out.write_string("</title>\n")
  if self.description != "" {
    out.write_string("  <meta name=\"description\" content=\"")
    @template.write_escaped(out, @template.render_value(self.description))
    out.write_string("\">\n")
  }
  if self.canonical != "" {
    out.write_string("  <link rel=\"canonical\" href=\"")
    @template.write_escaped(out, @template.render_value(self.canonical))
    out.write_string("\">\n")
  }
  for alternate in self.alternates {
    out.write_string("  <link rel=\"alternate\" hreflang=\"")
    @template.write_escaped(out, @template.render_value(alternate.code))
    out.write_string("\" href=\"")
    @template.write_escaped(out, @template.render_value(alternate.url))
    out.write_string("\">\n")
  }
  out.write_string("  <meta property=\"og:type\" content=\"")
  @template.write_escaped(out, @template.render_value(self.og_type))
  out.write_string("\">\n  <meta property=\"og:site_name\" content=\"")
  @template.write_escaped(out, @template.render_value(self.site_title))
  out.write_string("\">\n  <meta property=\"og:title\" content=\"")
  @template.write_escaped(out, @template.render_value(self.og_title))
  out.write_string("\">\n")
  if self.description != "" {
    out.write_string("  <meta property=\"og:description\" content=\"")
    @template.write_escaped(out, @template.render_value(self.description))
    out.write_string("\">\n")
  }
  if self.canonical != "" {
    out.write_string("  <meta property=\"og:url\" content=\"")
    @template.write_escaped(out, @template.render_value(self.canonical))
    out.write_string("\">\n")
  }
  out.write_string("  <meta property=\"og:locale\" content=\"")
  @template.write_escaped(out, @template.render_value(self.og_locale))
  out.write_string("\">\n  <meta name=\"twitter:card\" content=\"summary\">\n")
  if self.json_ld != "" {
    out.write_string("  <script type=\"application/ld+json\">")
    @template.write_raw(out, @template.render_value(self.json_ld))
    out.write_string("</script>\n")
  }
  out.write_string(
    "  <meta name=\"generator\" content=\"Fus\">\n  <link rel=\"stylesheet\" href=\"",
  )
  @template.write_escaped(out, @template.render_value(self.root))
  out.write_string("/style.css\">\n")
  if self.has_head {
    @template.write_raw(out, @template.render_value(self.head))
    out.write_string("\n")
  }
  out.write_string("</head>\n<body>\n")
  @template.write_raw(out, @template.render_value(self.header))
  out.write_string("\n  <main class=\"site-main\">\n")
  @template.write_raw(out, @template.render_value(self.body))
  out.write_string("\n")
  if self.has_pagination {
    @template.write_raw(out, @template.render_value(self.pagination))
    out.write_string("\n")
  }
  out.write_string("  </main>\n")
  @template.write_raw(out, @template.render_value(self.footer))
  out.write_string("\n</body>\n</html>\n")
  out.to_string()
}

///|
/// Generated render implementation for templates/post.mtpl.
pub impl @template.Render for ThemePost with fn render(self) {
  let out = StringBuilder()
  out.write_string("<article class=\"post\">\n  <h1>")
  @template.write_escaped(out, @template.render_value(self.title))
  out.write_string("</h1>\n")
  if self.date != "" {
    out.write_string("  <p class=\"post-meta\"><time datetime=\"")
    @template.write_escaped(out, @template.render_value(self.date))
    out.write_string("\">")
    @template.write_escaped(out, @template.render_value(self.date_text))
    out.write_string("</time></p>\n")
  }
  @template.write_raw(out, @template.render_value(self.body))
  out.write_string("\n</article>\n")
  out.to_string()
}

///|
/// Generated render implementation for templates/header.mtpl.
pub impl @template.Render for ThemeHeader with fn render(self) {
  let out = StringBuilder()
  out.write_string(
    "  <header class=\"site-header\">\n    <a class=\"site-title\" href=\"",
  )
  @template.write_escaped(out, @template.render_value(self.root))
  @template.write_escaped(out, @template.render_value(self.base))
  out.write_string("/\">")
  @template.write_escaped(out, @template.render_value(self.site_title))
  out.write_string("</a>\n    <nav class=\"site-nav\">\n")
  @template.write_raw(out, @template.render_value(self.menu))
  out.write_string("\n    </nav>\n  </header>\n")
  out.to_string()
}

///|
/// Generated render implementation for templates/menu.mtpl.
pub impl @template.Render for ThemeMenu with fn render(self) {
  let out = StringBuilder()
  out.write_string("      <a href=\"")
  @template.write_escaped(out, @template.render_value(self.root))
  @template.write_escaped(out, @template.render_value(self.base))
  out.write_string("/\">Home</a>\n")
  if self.has_blog {
    out.write_string("      <a href=\"")
    @template.write_escaped(out, @template.render_value(self.root))
    @template.write_escaped(out, @template.render_value(self.base))
    out.write_string("/blog/\">Blog</a>\n")
  }
  out.write_string("\n")
  out.to_string()
}

///|
/// Generated render implementation for templates/footer.mtpl.
pub impl @template.Render for ThemeFooter with fn render(self) {
  let out = StringBuilder()
  out.write_string("  <footer class=\"site-footer\">\n    <p>")
  @template.write_escaped(out, @template.render_value(self.footer_note))
  out.write_string(
    "Built with <a href=\"https://fus.justjavac.com/\">Fus</a></p>\n  </footer>\n",
  )
  out.to_string()
}

///|
/// Generated render implementation for templates/pagination.mtpl.
pub impl @template.Render for ThemePagination with fn render(self) {
  let out = StringBuilder()
  out.write_string("  <nav class=\"pagination\">\n")
  if self.has_prev {
    out.write_string("    <a class=\"pagination-prev\" rel=\"prev\" href=\"")
    @template.write_escaped(out, @template.render_value(self.root))
    @template.write_escaped(out, @template.render_value(self.prev))
    out.write_string("\">Previous</a>\n")
  }
  if self.has_next {
    out.write_string("    <a class=\"pagination-next\" rel=\"next\" href=\"")
    @template.write_escaped(out, @template.render_value(self.root))
    @template.write_escaped(out, @template.render_value(self.next))
    out.write_string("\">Next</a>\n")
  }
  out.write_string("  </nav>\n")
  out.to_string()
}
