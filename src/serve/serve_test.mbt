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
async test "serve: HEAD plans carry headers but no body" {
  let root = "_build/serve-plan"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @fs.mkdir(root, recursive=true)
  @fs.write_text("\{root}/index.html", "hello")

  let get = @serve.plan_response("/", @http.Get, root)
  inspect(get.status, content="200")
  inspect(get.body.length(), content="5")
  inspect(
    get.headers.get(@http.CaseInsensitiveString("Content-Type")).unwrap_or(""),
    content="text/html; charset=utf-8",
  )

  let head = @serve.plan_response("/", @http.Head, root)
  inspect(head.status, content="200")
  inspect(head.body.is_empty(), content="true")
  inspect(
    head.headers.get(@http.CaseInsensitiveString("Content-Type")).unwrap_or(""),
    content="text/html; charset=utf-8",
  )

  let missing = @serve.plan_response("/missing", @http.Head, root)
  inspect(missing.status, content="404")
  inspect(missing.body.is_empty(), content="true")
  let missing_get = @serve.plan_response("/missing", @http.Get, root)
  inspect(missing_get.status, content="404")
  inspect(missing_get.body.is_empty(), content="false")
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
