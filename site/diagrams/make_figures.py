#!/usr/bin/env python3
"""Turn Archify SVG exports into inline, theme-aware figures for the site.

Run from the repository root:

    python site/diagrams/make_figures.py

The inputs are exported from https://github.com/tt-a1i/archify (this repository
keeps a checkout under _build/archify; any clone works):

    archify export-svg architecture site/diagrams/pipeline.architecture.json \
        <out>/fus-pipeline.svg --theme both --animate-flow

Exports are read from $ARCHIFY_EXPORT, which defaults to _build/archify/out.
For every figure the script:

  * drops the embedded JetBrains Mono subsets (~117 KB) and the viewer rules
    that only matter inside the interactive artifact;
  * rewrites every colour to a `--dg-*` custom property so one copy follows the
    site's light and dark palette;
  * removes the viewer's button semantics from the nodes (nothing is clickable
    here);
  * adds a travelling dot per edge, which is what makes the figures move.
"""

import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
ARCHIFY = Path(
    os.environ.get("ARCHIFY_EXPORT", ROOT.parents[1] / "_build" / "archify" / "out")
)
INCLUDES = ROOT.parent / "_includes"

# Type -> custom property for the small glyph in a node's corner.
SIGIL = {
    "frontend": "var(--dg-blue)",
    "backend": "var(--dg-green)",
    "database": "var(--dg-violet)",
    "cloud": "var(--dg-amber)",
    "security": "var(--dg-red)",
    "messagebus": "var(--dg-amber)",
    "external": "var(--dg-muted)",
}

FIGURES = [
    {
        "name": "fus-pipeline",
        "out": "diagram-pipeline.jinja",
        "crop": ("0 92 1120 372", "1120", "372"),
        "title": "The Fus build pipeline",
        "desc": (
            "Eight stages, one package each: config, templates, data, scan, "
            "collections, render, assets and generators. The first row loads "
            "configuration, templates and data, then scans pages; the second row "
            "turns pages into collections, renders them, copies assets and runs "
            "the built-in generators."
        ),
        # Edge id -> the moment its dot starts, in seconds.
        "begin": {
            "config-templates": "0s",
            "templates-data": "0.28s",
            "data-scan": "0.56s",
            "scan-collections": "0.84s",
            "collections-render": "1.26s",
            "render-assets": "1.54s",
            "assets-generators": "1.82s",
        },
    },
    {
        "name": "fus-rebuild",
        "out": "diagram-rebuild.jinja",
        "crop": None,
        "title": "What a second build does",
        "desc": (
            "A page and its inputs are hashed and compared with the previous "
            "build's manifest. When the bytes match the page is skipped; when "
            "they do not, the file is written."
        ),
        "begin": {
            "inputs-compare": "0s",
            "manifest-compare": "0.3s",
            "compare-skip": "0.66s",
            "compare-write": "0.66s",
        },
        # Archify centres "new bytes" on the bend, where the label's mask
        # covers the vertical segment. Move it above the horizontal run,
        # mirroring "same bytes". Edge id -> (centre x, text baseline y).
        "labels": {
            "compare-write": (664, 159),
        },
    },
    {
        "name": "fus-theme",
        "out": "diagram-theme.jinja",
        "crop": ("0 88 760 328", "760", "328"),
        "title": "How a theme becomes a page",
        "desc": (
            "The configuration names a theme. Fus resolves it to a directory on "
            "disk, or to the theme compiled into the binary when no directory "
            "exists, and follows the theme's extends chain. The resolved layers "
            "are then read theme first and site second, so a file in the site "
            "replaces the one it names. The base layout assembles the document "
            "shell from its five slots, the page body is wrapped through its "
            "layout chain, and the build writes the HTML and the stylesheet to "
            "the output directory."
        ),
        "begin": {
            "config-resolve": "0s",
            "resolve-theme": "0.3s",
            "theme-layers": "0.6s",
            "layers-shell": "1.02s",
            "shell-output": "1.3s",
        },
    },
    {
        "name": "fus-hero",
        "out": "diagram-hero.jinja",
        "crop": None,
        "title": "What Fus does",
        "desc": (
            "Fus takes page content, template engines and data files and turns "
            "them into a static site with one native binary: content formats "
            "such as Markdown and HTML, engines such as Jinja2 and Liquid, and "
            "data formats such as YAML, TOML and JSON feed fus, which writes "
            "the HTML, CSS, sitemap and llms.txt files into _site/. The last "
            "card is an ellipsis for pluggable formats and engines."
        ),
        "begin": {
            "content-fus": "0s",
            "engines-fus": "0.14s",
            "data-fus": "0.28s",
            "more-fus": "0.42s",
            "fus-site": "0.74s",
        },
    },
]

# Viewer-only rules: hovering, focusing, legends, reach tracing, route picking,
# change badges, drilldowns and the other two presets. None of that exists once
# the figure is inlined, and every line of it is bytes the page has to ship.
DROP = (
    "[data-focus",
    "[data-reach",
    "[data-lens",
    "[data-legend",
    "[data-relationship",
    "[data-intent",
    "[data-route",
    "[data-change",
    "[data-detail",
    "[data-emphasis",
    ":hover",
    "drilldown",
    "brand-mark",
    'data-preset="blueprint"',
    'data-preset="editorial"',
    "data-node-ui",
    "c-activation-review",
    "c-lane",
    "[data-theme",
)


def drop_font_faces(css: str) -> str:
    out, i = [], 0
    while True:
        j = css.find("@font-face", i)
        if j < 0:
            out.append(css[i:])
            break
        out.append(css[i:j])
        k = css.find("{", j)
        depth, m = 0, k
        while m < len(css):
            if css[m] == "{":
                depth += 1
            elif css[m] == "}":
                depth -= 1
                if depth == 0:
                    break
            m += 1
        i = m + 1
    text = "".join(out)
    return re.sub(r"/\*[^*]*\*+(?:[^/*][^*]*\*+)*/", "", text)


def keep_rules(css: str) -> str:
    rules = re.split(r"(?<=\})", css)
    return "".join(r for r in rules if r.strip() and not any(k in r for k in DROP))


def rule(css: str, selector: str, body: str) -> str:
    pattern = re.compile(r"(" + re.escape(selector) + r"\s*\{)[^}]*(\})")
    return pattern.sub(lambda m: m.group(1) + "\n  " + body + "\n" + m.group(2), css, count=1)


def recolour(css: str) -> str:
    for kind in SIGIL:
        css = rule(css, f".c-{kind}", "fill: var(--dg-node);\n  stroke: var(--dg-border);")
        css = rule(css, f".s-{kind}", f"color: {SIGIL[kind]};")
        css = rule(css, f".t-{kind}", "fill: var(--dg-muted);")

    css = rule(css, ".c-mask", "fill: var(--dg-bg);\n  stroke: none;")
    css = rule(css, ".c-grid", "stroke: none;\n  fill: none;")
    css = rule(css, ".t-primary", "fill: var(--dg-text);")
    css = rule(css, ".t-muted", "fill: var(--dg-muted);")
    css = rule(css, ".t-dim", "fill: var(--dg-faint);")

    for edge in ("default", "emphasis", "security"):
        css = rule(css, f".a-{edge}", "stroke: var(--dg-line);\n  fill: none;")
        css = rule(css, f".m-{edge}", "fill: var(--dg-line);")
        css = rule(css, f".t-edge-{edge}", "fill: var(--dg-faint);")
    css = rule(
        css,
        ".a-dashed",
        "stroke: var(--dg-line);\n  fill: none;\n  stroke-dasharray: 4,4;",
    )
    css = rule(css, ".m-dashed", "fill: var(--dg-line);")
    css = rule(css, ".t-edge-dashed", "fill: var(--dg-faint);")

    # The page's monospace stack, not the bundled one.
    css = re.sub(r"svg \{[^}]*font-family[^}]*\}", "", css)
    return "svg { font-family: var(--font-mono); }\n" + css


def move_label(svg: str, edge_id: str, cx: float, baseline: float) -> str:
    """Centre one edge label's mask and text on `cx` with `baseline`."""
    pattern = re.compile(
        r'(<g\b[^>]*\bdata-edge-id="' + re.escape(edge_id) + r'"[^>]*>\s*'
        r'<rect\b[^>]*\bx=")([^"]+)("[^>]*\by=")([^"]+)("[^>]*\bwidth=")([^"]+)'
        r'([^>]*/>\s*<text\b[^>]*\bx=")([^"]+)("[^>]*\by=")([^"]+)(")'
    )

    def repl(match: re.Match[str]) -> str:
        width = float(match.group(6))
        x = cx - width / 2
        y = baseline - 10
        return (
            match.group(1)
            + f"{x:.1f}"
            + match.group(3)
            + f"{y:g}"
            + match.group(5)
            + match.group(6)
            + match.group(7)
            + f"{cx:g}"
            + match.group(9)
            + f"{baseline:g}"
            + match.group(11)
        )

    result, count = pattern.subn(repl, svg, count=1)
    if count == 0:
        raise SystemExit(f"label group for edge {edge_id} missing")
    return result


def build(figure: dict) -> None:
    svg = (ARCHIFY / f"{figure['name']}-dark.svg").read_text(encoding="utf-8")

    styles = re.findall(r"<style[^>]*>(.*?)</style>", svg, re.S)
    css = keep_rules(drop_font_faces(styles[0]))
    css = recolour(css.replace("<![CDATA[", "").replace("]]>", ""))

    svg = re.sub(r"<style[^>]*>.*?</style>", "", svg, count=2, flags=re.S)

    # Crop the export's generous padding, if the figure needs it.
    if figure["crop"]:
        view_box, width, height = figure["crop"]
        svg = re.sub(r'viewBox="[^"]*"', f'viewBox="{view_box}"', svg, count=1)
        svg = re.sub(r'width="[^"]*" height="[^"]*"', f'width="{width}" height="{height}"', svg, count=1)

    # Root element: no baked theme, no viewer behaviour, and it should scale.
    svg = svg.replace(
        'data-theme="dark"',
        'class="fus-figure" preserveAspectRatio="xMidYMid meet"',
        1,
    )
    svg = svg.replace(' data-archify-bake="static"', "")
    svg = svg.replace('<?xml version="1.0" encoding="UTF-8"?>\n', "")
    svg = re.sub(r' data-quality-profile="[^"]*"', "", svg)
    svg = re.sub(r' data-reader-[a-z-]+="[^"]*"', "", svg)

    # The background belongs to the page, and the label masks must hide what is
    # behind them, so both use the page background.
    svg = re.sub(
        r'(<rect class="archify-bake-background"[^>]*fill=")[^"]*(")',
        lambda m: m.group(1) + "var(--dg-bg)" + m.group(2),
        svg,
    )
    svg = re.sub(r'stroke="#(?:0f172a|020617)"', 'stroke="var(--dg-bg)"', svg)

    # A sentence for assistive tech instead of the generic export description.
    svg = re.sub(
        r'<title id="archify-diagram-title">.*?</title>',
        f'<title id="archify-diagram-title">{figure["title"]}</title>',
        svg,
        flags=re.S,
    )
    svg = re.sub(
        r'<desc id="archify-diagram-description">.*?</desc>',
        f'<desc id="archify-diagram-description">{figure["desc"]}</desc>',
        svg,
        flags=re.S,
    )

    # Nodes are not buttons on a marketing page.
    for attr in (
        ' tabindex="0"',
        ' role="button"',
        ' aria-pressed="false"',
        ' data-node-context="Architecture component"',
    ):
        svg = svg.replace(attr, "")
    # "Focus templates, ..." only described the viewer's click behaviour.
    svg = re.sub(r' aria-label="Focus [^"]*"', "", svg)

    # A few labels need to sit clear of the line they describe.
    for edge_id, (cx, baseline) in figure.get("labels", {}).items():
        svg = move_label(svg, edge_id, cx, baseline)

    # One travelling dot per edge: the pipeline reads as a flow, not a picture.
    for edge_id, begin in figure["begin"].items():
        match = re.search(
            r'<path\b[^>]*data-edge-id="' + re.escape(edge_id) + r'"[^>]*>',
            svg,
        )
        if not match:
            raise SystemExit(f"{figure['name']}: edge {edge_id} missing")
        d = re.search(r'\sd="([^"]+)"', match.group(0)).group(1)
        dot = (
            f'<circle class="dg-dot" r="3.2" cx="0" cy="0" aria-hidden="true" '
            f'visibility="hidden">'
            f'<set attributeName="visibility" to="visible" begin="{begin}"/>'
            f'<animateMotion dur="2.8s" begin="{begin}" repeatCount="indefinite" '
            f'path="{d}"/></circle>'
        )
        svg = svg[: match.end()] + dot + svg[match.end() :]

    style = "<style>" + "".join(line.strip() + "\n" for line in css.splitlines() if line.strip()) + "</style>"
    idx = svg.find(">", svg.find("<svg"))
    svg = svg[: idx + 1] + style + svg[idx + 1 :]

    header = (
        "<!-- Generated by Archify (https://github.com/tt-a1i/archify) from\n"
        "     site/diagrams/make_figures.py, then re-coloured for this site.\n"
        "     Regenerating beats hand-editing: the paths are not meant to be read. -->\n"
    )
    svg = header + svg
    svg = re.sub(r"\n\s*\n+", "\n", svg)

    out = INCLUDES / figure["out"]
    # Fixed newlines: the SVG is assembled from `\n` fragments, and Windows
    # would otherwise write CRLF into a file git stores as LF.
    with out.open("w", encoding="utf-8", newline="\n") as handle:
        handle.write(svg)
    print(f"wrote {out.name} ({len(svg.encode('utf-8'))} bytes)")


def main() -> None:
    for figure in FIGURES:
        build(figure)


if __name__ == "__main__":
    main()
