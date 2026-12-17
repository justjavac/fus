# check

Read-only validation. It walks the same pages as a build but writes nothing.

Import as `justjavac/fus/check`.

`check_site(options)` returns a `CheckReport` with `errors`, `warnings`, `pages`,
`assets` and `issues`; `check_site_with(options, formats, contents)` validates
custom registries too. `CheckReport::is_ok()` is what the CLI turns into an exit
code.

It reports: unparsable config, missing source or theme directories, missing and
cyclic layouts, missing includes, unknown generator names, drafts skipped without
`--drafts`, unclosed front matter, empty permalinks, colliding output paths,
broken internal links and missing titles (a warning). With `render` on (the
default) it also runs the build pipeline in memory with every write disabled,
so template compile/render failures are errors per source file; `render: false`
or `--no-render` keeps the structural pass. Warnings never fail a build; errors
do.
