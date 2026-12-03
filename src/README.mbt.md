# justjavac/fus

The facade package: one import re-exports every subpackage.

```mbt nocheck
///|
// moon.pkg
import {
  "justjavac/fus",
}
```

```mbt nocheck
///|
async fn main {
  let opts = @fus.make_options("my-site", None, None, false, false, true)
  let result = @fus.build_site(opts)
  println("built \{result.pages} pages")
}
```

`@fus.*` covers `core`, `formats`, `markdown`, `i18n`, `highlight`, `engine`,
`content`, `config`, `build`, `check` and `cli`. Hosts that need one layer only
can import that subpackage directly.

To swap the extension points, pass registries to `build_site_with`:

```mbt nocheck
///|
let result = @fus.build_site_with(
  opts,
  @fus.FormatRegistry::builtin(),
  @fus.ContentRegistry::builtin(),
  None,
)
```

Fus targets the native backend only; a module that depends on it must declare
`supported_targets = "native"` in its `moon.pkg`.
