// Live reload for `fus serve`. The script is injected into HTML responses in
// memory only: generated files stay clean, and a production build never sees
// it. The browser polls a version endpoint backed by the build manifest, so a
// rebuild is detected without a WebSocket or a long-lived connection.

///|
/// The dev-only endpoint that reports the current build version.
pub let live_reload_path : String = "/__fus/version"

///|
/// The inline script injected into HTML pages served by `fus serve`.
pub fn live_reload_script() -> String {
  "<script id=\"fus-live-reload\">(function(){var v=null;function tick(){fetch('\{live_reload_path}',{cache:'no-store'}).then(function(r){return r.text()}).then(function(n){if(v===null){v=n}else if(n!==v){location.reload()}}).catch(function(){})}setInterval(tick,800);tick()})();</script>"
}

///|
/// The plan for the version endpoint, or `None` for an ordinary request.
pub fn plan_live_reload(
  path : String,
  meth : @http.RequestMethod,
  version : StringView,
) -> ResponsePlan? {
  let path_only = match path.find("?") {
    Some(i) => @core.slice(path, 0, i)
    None => path
  }
  if path_only != live_reload_path {
    return None
  }
  Some(ResponsePlan::{
    status: 200,
    reason: "OK",
    headers: Map([
      (@http.CaseInsensitiveString("Content-Type"), "text/plain; charset=utf-8"),
      (@http.CaseInsensitiveString("Cache-Control"), "no-store"),
    ]),
    body: if meth == @http.Head {
      Bytes::make(0, b'\x00')
    } else {
      @utf8.encode(version)
    },
  })
}

///|
/// Add the reload script before `</body>` in an HTML response. Other content
/// types, HEAD plans and pages that already carry the script are untouched.
pub fn inject_live_reload(plan : ResponsePlan) -> ResponsePlan {
  if plan.body.is_empty() {
    return plan
  }
  let is_html = match
    plan.headers.get(@http.CaseInsensitiveString("Content-Type")) {
    Some(value) => value.contains("text/html")
    None => false
  }
  if !is_html {
    return plan
  }
  let html = @utf8.decode(plan.body) catch { _ => return plan }
  if html.contains("fus-live-reload") {
    return plan
  }
  let script = live_reload_script()
  let with_script = match @core.rfind(html, "</body>") {
    Some(at) =>
      "\{@core.slice(html, 0, at)}\{script}\{@core.slice(html, at, html.length())}"
    None => "\{html}\{script}"
  }
  ResponsePlan::{
    status: plan.status,
    reason: plan.reason,
    headers: plan.headers,
    body: @utf8.encode(with_script),
  }
}

///|
/// Hash the build manifest so a rebuild changes the version even when the
/// browser has cached an older page.
pub async fn version_of(path : StringView) -> String {
  if !@fs.exists(path) {
    return "0"
  }
  let bytes = @fs.read_binary(path) catch { _ => return "0" }
  let text = @utf8.decode(bytes) catch { _ => "" }
  @core.hash(text)
}
