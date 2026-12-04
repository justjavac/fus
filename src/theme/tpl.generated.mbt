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
  out.write_string(
    "  <meta name=\"generator\" content=\"Fus\">\n  <link rel=\"stylesheet\" href=\"",
  )
  @template.write_escaped(out, @template.render_value(self.base))
  out.write_string(
    "/style.css\">\n</head>\n<body>\n  <header class=\"site-header\">\n    <a class=\"site-title\" href=\"",
  )
  @template.write_escaped(out, @template.render_value(self.base))
  out.write_string("/\">")
  @template.write_escaped(out, @template.render_value(self.site_title))
  out.write_string("</a>\n    <nav class=\"site-nav\">\n      <a href=\"")
  @template.write_escaped(out, @template.render_value(self.base))
  out.write_string("/\">Home</a>\n")
  if self.has_blog {
    out.write_string("      <a href=\"")
    @template.write_escaped(out, @template.render_value(self.base))
    out.write_string("/blog/\">Blog</a>\n")
  }
  out.write_string("    </nav>\n  </header>\n  <main class=\"site-main\">\n")
  @template.write_raw(out, @template.render_value(self.body))
  out.write_string("\n  </main>\n  <footer class=\"site-footer\">\n    <p>")
  @template.write_escaped(out, @template.render_value(self.footer_note))
  out.write_string(
    "Built with <a href=\"https://fus.justjavac.com/\">Fus</a></p>\n  </footer>\n</body>\n</html>\n",
  )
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
