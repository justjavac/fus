# justjavac/fus/api

The facade package: one import re-exports every subpackage. The module root
(`justjavac/fus`) is the executable, so this is the package a host imports.

```mbt nocheck
///|
// moon.pkg
import {
  "justjavac/fus/api",
}
```

```mbt nocheck
///|
async fn main {
  let opts = @api.make_options("my-site", None, None, false, false, true)
  let result = @api.build_site(opts)
  println("built \{result.pages} pages")
}
```

`@api.*` covers `core`, `formats`, `markdown`, `i18n`, `highlight`, `engine`,
`content`, `config`, `build`, `check` and `cli`. Hosts that need one layer only
can import that subpackage directly.

To swap the extension points, pass registries to `build_site_with`:

```mbt nocheck
///|
let result = @api.build_site_with(
  opts,
  @api.FormatRegistry::builtin(),
  @api.ContentRegistry::builtin(),
  None,
)
```

Fus targets the native backend only; a module that depends on it must declare
`supported_targets = "native"` in its `moon.pkg`.
