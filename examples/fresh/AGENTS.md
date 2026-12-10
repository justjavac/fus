<!-- BEGIN FUS AGENTS: managed by fus agent-init. Do not edit inside this block. -->

## Fus and AI agents

- Verify with the CLI, never with a running server:
  - `fus check --root . --json` — machine-readable findings; exit 1 on errors
  - `fus build --root . --json` — page/asset counts, writes and cached files
  - `fus pages --root . --json` — every source file, its URL and skip reason
  - `fus pages --root . --explain content/path.md --json` — why one path was skipped
- Compare output before and after a change with `fus snapshot --root . base.json`
  and `fus diff --root . base.json` (exit 1 when anything differs).
- Do not start `fus serve` or `fus run` just to inspect a build.
- Never hand-edit `_site/`, `.fus-cache/` or generated files. Edit sources under
  `content/`, `_layouts/`, `_includes/`, `_data/`, `static/` and `fus.config.yaml`.
- User skill: `npx skills add justjavac/fus --skill fus` (optional).
<!-- END FUS AGENTS -->