# Figures

Three diagrams are drawn by [Archify](https://github.com/tt-a1i/archify) and
inlined by `fus build` through `_includes/diagram-*.jinja`:

| Source | Renders as | Used in |
| --- | --- | --- |
| `pipeline.architecture.json` | `_includes/diagram-pipeline.jinja` | “A pipeline, not a framework” |
| `rebuild.architecture.json` | `_includes/diagram-rebuild.jinja` | “From empty folder to deployed site” |
| `theme.architecture.json` | `_includes/diagram-theme.jinja` | `/docs/theme/`, “How a theme becomes a page” |
| `hero.architecture.json` | `_includes/diagram-hero.jinja` | landing hero, right of the headline |

Archify is not a build dependency. The generated includes are committed, and
nothing here runs during `fus build`; this directory only exists so the figures
can be regenerated instead of hand-edited.

The theme figure is authored at 760 px wide rather than 1120: it sits in a docs
column, which is narrower than the landing page, and a 1120 px canvas shrinks its
labels to about 10 px there. The hero figure is a 500 × 480 top-down flow (the
four input cards stacked above `fus`, `_site/` below) shown at up to 500 px in the
right half of the hero, so its 14 px labels stay near 1:1 instead of shrinking.

## Regenerating

```bash
# once, outside the repository
git clone --depth 1 https://github.com/tt-a1i/archify _build/archify

# export the geometry (the light copy is unused: colours are rewritten below)
node _build/archify/archify/bin/archify.mjs export-svg architecture \
  site/diagrams/pipeline.architecture.json _build/archify/out/fus-pipeline.svg \
  --theme both --animate-flow
node _build/archify/archify/bin/archify.mjs export-svg architecture \
  site/diagrams/rebuild.architecture.json _build/archify/out/fus-rebuild.svg \
  --theme both --animate-flow
node _build/archify/archify/bin/archify.mjs export-svg architecture \
  site/diagrams/theme.architecture.json _build/archify/out/fus-theme.svg \
  --theme both --animate-flow
node _build/archify/archify/bin/archify.mjs export-svg architecture \
  site/diagrams/hero.architecture.json _build/archify/out/fus-hero.svg \
  --theme both --animate-flow

# inline, re-colour, crop and add the moving dots
python site/diagrams/make_figures.py
```

`ARCHIFY_EXPORT` points the script at a different export directory.

## What the script changes

- **Fonts.** The export embeds ~117 KB of JetBrains Mono subsets. The site uses
  its own monospace stack, so those bytes are dropped.
- **Colours.** Every fill, stroke and glyph colour becomes a `--dg-*` custom
  property defined once in `site/static/style.css` for both themes. That is why
  one SVG works in light and dark instead of shipping two.
- **Viewer rules.** Hover, focus, legend, route and change-badge rules exist for
  the interactive artifact and are stripped here.
- **Semantics.** Nodes are `role="button"` in the viewer. Nothing is clickable
  on the page, so those attributes go; the SVG keeps a `title` and a `desc`.
- **Motion.** One `<circle>` per edge follows the edge with `animateMotion`, so
  a dot travels the pipeline. `prefers-reduced-motion` hides the dots.
- **Labels.** Archify's label positions are kept unless a label lands on its
  line: an entry in `FIGURES[...]["labels"]` moves that edge's text and mask to
  a chosen centre and baseline (the rebuild figure's `new bytes` sits above its
  horizontal run instead of on the bend).

Layout lives in `style.css` under `.diagram-wrap` / `.fus-figure`; the arrows
and node borders are hairlines so the figures match the rest of the site.
