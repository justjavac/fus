# Fus — a static site generator for MoonBit

**English** | [简体中文](docs/i18n/README.zh-CN.md) | [日本語](docs/i18n/README.ja.md) | [Français](docs/i18n/README.fr.md) | [Deutsch](docs/i18n/README.de.md)

Fus is a native static site generator for [MoonBit](https://www.moonbitlang.com/).
It turns Markdown, templates and data into plain HTML with a single executable.
The build pipeline and the dev server share one code path, so what you preview is
what you publish. The name comes from the dragon shout *Fus Ro Dah* — "Unrelenting
Force".

**[fus.justjavac.com](https://fus.justjavac.com)** — installation, the full
manual, and the project site, built with Fus itself.

## Advantages

- **Fast** — single-pass builds, content-hash cache, zero writes when nothing changed.
- **Complete** — CommonMark + GFM, Jinja2 and Liquid, layouts, includes, data, collections and pagination.
- **AI-ready** — `llms.txt` / `llms-full.txt`, structured metadata and plain static output that agents can inspect.
- **Themes and i18n** — themes provide defaults that the site overrides; languages and translation tables come from the config.
- **Embeddable** — the core is a library; the CLI is a thin wrapper around it.

## Install

Requires the [MoonBit toolchain](https://www.moonbitlang.com/download/). No Node.js; Fus is one native binary.

```bash
moon install justjavac/fus
```

That builds the published package and puts `fus` on your `PATH`. To build from
source instead:

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

Put `_build/native/release/build/fus.exe` on your `PATH`, or call that path directly.

To use Fus as a library, import it in your package:

```text
// moon.pkg
import {
  "justjavac/fus/api",
}
```

## Usage

```bash
fus init my-site                       # scaffold a site
fus theme eject --root my-site         # optional: own the theme's files
fus check --root my-site               # validate before building
fus run --root my-site --port 8000     # build, serve and watch
fus build --root my-site               # output: my-site/_site/
```

A page is a Markdown file with front matter:

```markdown
---
title: Hello
layout: base
---
# Hello Fus
```

As a library:

```mbt nocheck
async fn main {
  let opts = @api.make_options("my-site", None, None, false, false, true)
  let result = @api.build_site(opts)
  println("built \{result.pages} pages")
}
```

## For agents

Fus is built to be driven headlessly: the commands an agent needs return JSON,
exit non-zero on failure and never start a server.

Start with [docs/SKILL.md](docs/SKILL.md) — the index to the CLI manual. Its
[commands](docs/references/commands.md) and
[configuration](docs/references/configuration.md) chapters are authoritative,
so do not guess flag or config key names. Skills for changing Fus itself live
under [skills/](skills/).

For a site, write the rules into its own `AGENTS.md` with
`fus agent-init --root my-site` (`fus init` does it for a new site).

A working loop:

1. Edit sources only: `content/`, `_layouts/`, `_includes/`, `_data/`,
   `static/` and `fus.config.yaml`. Never hand-edit `_site/` or `.fus-cache/`;
   use `fus clean` to reset them.
2. Validate with `fus check --root my-site --json`; it exits 1 on errors. It
   renders in memory, so pass `--no-render` for a structural-only pass.
3. Build with `fus build --root my-site --json`. `0 writes, N cached` means
   success, not that nothing ran.
4. Explain a missing page with
   `fus pages --root my-site --explain path.md --json`. The path is relative to
   `srcDir`, and the command exits 1 when no file matches.
5. Prove what a change did with `fus snapshot --root my-site base.json` before
   and `fus diff --root my-site base.json` after; `diff` exits 1 on any change.

```bash
fus check --root my-site --json        # findings; exit 1 on errors
fus pages --root my-site --json        # every scanned file and its skip reason
fus build --root my-site --json        # pages, writes, cached
fus snapshot --root my-site base.json  # hash every generated file
fus diff --root my-site base.json      # exit 1 when anything changed
```

`--json` is accepted by `check`, `build`, `pages`, `snapshot`, `diff`, `init`,
`agent-init`, `clean`, `theme eject` and `version`: one compact JSON object on
stdout, the same exit codes. Do not start `serve` or `run` just to inspect a
build.

Optionally install the manual as a skill with
`npx skills add justjavac/fus --skill fus`.

## Documentation

- [Manual](site/content/en/docs/index.md) — commands, configuration, Markdown, templates, themes, i18n, SEO / GEO, AI and performance.
- [README.mbt.md](README.mbt.md) — quick start for the MoonBit ecosystem (the `moon.mod` readme).
- [docs/SKILL.md](docs/SKILL.md) — index for agents; [AGENTS.md](AGENTS.md) — maintainer notes.

## License

[MIT](LICENSE)
