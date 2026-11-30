// Fus CLI: the only executable, native backend only.

///|
async fn main {
  match dispatch(@env.args()) {
    Done => ()
    Fail => @env.exit(1)
    Serve(_, opts, port) => @serve.serve_site(opts, port) |> ignore
  }
}
