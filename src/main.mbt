// Fus CLI: the only executable, native backend only. The command table lives in
// `justjavac/fus/cli`, so embedders can drive the same dispatch as the binary.

///|
async fn main {
  match @cli.dispatch(@env.args()) {
    Done => ()
    Fail => @env.exit(1)
    Serve(_, opts, port) => @serve.serve_site(opts, port) |> ignore
  }
}
