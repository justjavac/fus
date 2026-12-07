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
async test "serve: HTTP GET and HEAD agree on status and headers" {
  let root = "_build/serve-http"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @fs.mkdir(root, recursive=true)
  @fs.write_text("\{root}/index.html", "hello")

  let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  let base = "http://\{server.local_addr().to_string()}"
  @async.with_task_group(async fn(group) {
    group.spawn_bg(
      async fn() {
        server.run_forever(
          async fn(request, conn) {
            let plan = @serve.plan_response(request.path, request.meth, root)
            conn.send_response(
              plan.status,
              plan.reason,
              extra_headers=plan.headers,
            )
            if !plan.body.is_empty() {
              conn.write(plan.body)
            }
          },
          allow_failure=true,
        )
      },
      no_wait=true,
      allow_failure=true,
    )

    let client = @http.Client()
    let (get_response, get_body) = client.get("\{base}/")
    inspect(get_response.code, content="200")
    inspect(get_body.binary().length(), content="5")
    inspect(
      get_response.headers
      .get(@http.CaseInsensitiveString("Content-Type"))
      .unwrap_or(""),
      content="text/html; charset=utf-8",
    )

    let (head_response, head_body) = client.request_binary(
      @http.Head,
      "\{base}/",
      b"",
    )
    inspect(head_response.code, content="200")
    inspect(head_body.binary().length(), content="0")
    inspect(
      head_response.headers
      .get(@http.CaseInsensitiveString("Content-Type"))
      .unwrap_or(""),
      content="text/html; charset=utf-8",
    )

    let (missing_response, missing_body) = client.request_binary(
      @http.Head,
      "\{base}/missing",
      b"",
    )
    inspect(missing_response.code, content="404")
    inspect(missing_body.binary().length(), content="0")
    client.close()
  })
}

///|
async test "serve: version_of hashes the manifest and survives unreadable paths" {
  let root = "_build/serve-version"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @fs.mkdir(root, recursive=true)
  let manifest = "\{root}/manifest.json"
  @fs.write_text(manifest, "{\"pages\":1}")
  let first = @serve.version_of(manifest)
  inspect(first.is_empty(), content="false")
  @fs.write_text(manifest, "{\"pages\":2}")
  inspect(@serve.version_of(manifest) != first, content="true")
  // The cache directory itself, and a missing file, are not valid manifests.
  inspect(@serve.version_of(root), content="0")
  inspect(@serve.version_of("\{root}/missing.json"), content="0")
}

///|
test "serve: the version endpoint is uncached and HEAD has no body" {
  match
    @serve.plan_live_reload(
      "\{@serve.live_reload_path}?from=test",
      @http.Get,
      "v42",
    ) {
    Some(plan) => {
      inspect(plan.status, content="200")
      inspect(@utf8.decode(plan.body), content="v42")
      inspect(
        plan.headers
        .get(@http.CaseInsensitiveString("Cache-Control"))
        .unwrap_or(""),
        content="no-store",
      )
    }
    None => inspect("no version plan", content="version plan")
  }
  match @serve.plan_live_reload(@serve.live_reload_path, @http.Head, "v42") {
    Some(plan) => inspect(plan.body.is_empty(), content="true")
    None => inspect("no version plan", content="version plan")
  }
  match @serve.plan_live_reload("/", @http.Get, "v42") {
    Some(_) => inspect("unexpected version plan", content="no plan")
    None => inspect("no plan", content="no plan")
  }
}

///|
async test "serve: the reload script is injected into HTML, once, before body close" {
  let root = "_build/serve-live-plan"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @fs.mkdir(root, recursive=true)
  @fs.write_text("\{root}/index.html", "<html><body>hello</body></html>")
  @fs.write_text("\{root}/app.css", "body{}")

  let html = @serve.plan_response("/", @http.Get, root)
  let injected = @serve.inject_live_reload(html)
  let text = @utf8.decode(injected.body)
  inspect(text.contains("fus-live-reload"), content="true")
  inspect(text.contains("</script></body>"), content="true")
  let twice = @serve.inject_live_reload(injected)
  inspect(twice.body.length(), content="\{injected.body.length()}")

  let css = @serve.plan_response("/app.css", @http.Get, root)
  let untouched = @serve.inject_live_reload(css)
  inspect(untouched.body.length(), content="\{css.body.length()}")
}

///|
async test "serve: live reload works over HTTP" {
  let root = "_build/serve-live-http"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @fs.mkdir(root, recursive=true)
  @fs.write_text("\{root}/index.html", "<html><body>hello</body></html>")

  let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
  let base = "http://\{server.local_addr().to_string()}"
  @async.with_task_group(async fn(group) {
    group.spawn_bg(
      async fn() {
        server.run_forever(
          async fn(request, conn) {
            let version = "v1"
            let plan = match
              @serve.plan_live_reload(request.path, request.meth, version) {
              Some(live) => live
              None =>
                @serve.inject_live_reload(
                  @serve.plan_response(request.path, request.meth, root),
                )
            }
            conn.send_response(
              plan.status,
              plan.reason,
              extra_headers=plan.headers,
            )
            if !plan.body.is_empty() {
              conn.write(plan.body)
            }
          },
          allow_failure=true,
        )
      },
      no_wait=true,
      allow_failure=true,
    )

    let client = @http.Client()
    let (page, page_body) = client.get("\{base}/")
    inspect(page.code, content="200")
    let html = @utf8.decode(page_body.binary())
    inspect(html.contains("fus-live-reload"), content="true")
    inspect(html.contains("/__fus/version"), content="true")

    let (version, version_body) = client.get("\{base}/__fus/version")
    inspect(version.code, content="200")
    inspect(@utf8.decode(version_body.binary()), content="v1")
    inspect(
      version.headers
      .get(@http.CaseInsensitiveString("Cache-Control"))
      .unwrap_or(""),
      content="no-store",
    )
    client.close()
  })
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
