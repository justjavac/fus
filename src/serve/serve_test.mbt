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
