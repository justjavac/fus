// Regression tests for request-path validation.

///|
test "serve: safe_request_path allows normal paths" {
  inspect(@serve.safe_request_path(""), content="true")
  inspect(@serve.safe_request_path("themes/"), content="true")
  inspect(@serve.safe_request_path("docs/theme/index.html"), content="true")
}

///|
test "serve: safe_request_path rejects traversal and encoded separators" {
  inspect(@serve.safe_request_path("../secret"), content="false")
  inspect(@serve.safe_request_path("%2e%2e/secret"), content="false")
  inspect(@serve.safe_request_path("..\\secret"), content="false")
  inspect(@serve.safe_request_path("//etc/passwd"), content="false")
  inspect(@serve.safe_request_path("/themes/"), content="false")
  inspect(@serve.safe_request_path("C:/Windows/win.ini"), content="false")
}

///|
test "serve: content_type covers pages, assets and unknown files" {
  inspect(@serve.content_type("index.html"), content="text/html; charset=utf-8")
  inspect(
    @serve.content_type("theme/style.css"),
    content="text/css; charset=utf-8",
  )
  inspect(
    @serve.content_type("app.JS"),
    content="text/javascript; charset=utf-8",
  )
  inspect(@serve.content_type("logo.svg"), content="image/svg+xml")
  inspect(@serve.content_type("font.woff2"), content="font/woff2")
  inspect(
    @serve.content_type("archive.bin"),
    content="application/octet-stream",
  )
}
