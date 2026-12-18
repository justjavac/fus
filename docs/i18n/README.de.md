# Fus — ein statischer Site-Generator für MoonBit

[English](../../README.md) | [简体中文](README.zh-CN.md) | [日本語](README.ja.md) | [Français](README.fr.md) | **Deutsch**

Fus ist ein nativer statischer Site-Generator für [MoonBit](https://www.moonbitlang.com/).
Er verwandelt Markdown, Vorlagen und Daten mit einer einzigen ausführbaren Datei
in reines HTML. Build-Pipeline und Entwicklungsserver teilen sich denselben
Codepfad — was Sie in der Vorschau sehen, ist genau das, was veröffentlicht wird.
Der Name stammt aus dem Drachenruf *Fus Ro Dah* — «unbeugsame Kraft».

**[fus.justjavac.com](https://fus.justjavac.com)** — Installation, vollständiges
Handbuch und die Projektwebsite, die mit Fus selbst gebaut wurde.

## Vorteile

- **Schnell** — Single-Pass-Builds, Cache über Inhalts-Hashes, keine Schreibvorgänge ohne Änderung.
- **Vollständig** — CommonMark + GFM, Jinja2 und Liquid, Layouts, Includes, Datendateien, Collections und Pagination.
- **KI-tauglich** — `llms.txt` / `llms-full.txt`, strukturierte Metadaten und reine statische Ausgabe, die Agents direkt lesen können.
- **Themes und i18n** — Themes liefern Vorgabewerte, die die Site überschreibt; Sprachen und Übersetzungstabellen kommen aus der Konfiguration.
- **Einbettbar** — der Kern ist eine Bibliothek, die CLI nur ein dünner Wrapper.

## Installation

Voraussetzung ist das [MoonBit-Toolchain](https://www.moonbitlang.com/download/). Node.js ist nicht nötig; Fus ist eine einzelne native Binary.

```bash
moon install justjavac/fus
```

Dieser Befehl baut das veröffentlichte Paket und legt `fus` auf den `PATH`. Zum
Bauen aus den Quellen:

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

Fügen Sie `_build/native/release/build/fus.exe` zum `PATH` hinzu oder rufen
Sie diesen Pfad direkt auf.

Um Fus als Bibliothek zu verwenden, importieren Sie es in Ihrem Paket:

```text
// moon.pkg
import {
  "justjavac/fus/api",
}
```

## Verwendung

```bash
fus init my-site                       # Site-Vorlage erzeugen
fus theme eject --root my-site         # optional: Theme-Dateien editierbar machen
fus check --root my-site               # vor dem Build validieren
fus run --root my-site --port 8000     # bauen, ausliefern und Änderungen überwachen
fus build --root my-site               # Ausgabe: my-site/_site/
```

Eine Seite ist eine Markdown-Datei mit Front Matter:

```markdown
---
title: Hello
layout: base
---
# Hello Fus
```

Als Bibliothek:

```mbt nocheck
async fn main {
  let opts = @api.make_options("my-site", None, None, false, false, true)
  let result = @api.build_site(opts)
  println("built \{result.pages} pages")
}
```

## Für Agents

Fus ist auf den Headless-Betrieb ausgelegt: Die Befehle, die ein Agent braucht,
liefern JSON, enden bei Fehlern mit einem Code ungleich 0 und starten nie einen
Server.

Beginnen Sie mit [docs/SKILL.md](../SKILL.md) — dem Index des CLI-Handbuchs.
Die Kapitel [Befehle](../references/commands.md) und
[Konfiguration](../references/configuration.md) sind maßgeblich; raten Sie nicht
an Optionsnamen oder Konfigurationsschlüsseln. Skills zum Ändern von Fus selbst
liegen unter [skills/](../../skills/).

Für eine Site schreiben Sie die Regeln mit `fus agent-init --root my-site` in
deren `AGENTS.md` (`fus init` tut das für eine neue Site).

Arbeitsablauf:

1. Nur Quellen bearbeiten: `content/`, `_layouts/`, `_includes/`, `_data/`,
   `static/` und `fus.config.yaml`. `_site/` und `.fus-cache/` niemals von Hand
   ändern; zum Zurücksetzen `fus clean` verwenden.
2. Mit `fus check --root my-site --json` prüfen; Exit 1 bei Fehlern. Die Prüfung
   rendert im Speicher, `--no-render` beschränkt sie auf die Struktur.
3. Mit `fus build --root my-site --json` bauen. `0 writes, N cached` bedeutet
   Erfolg, nicht dass nichts lief.
4. Eine fehlende Seite mit
   `fus pages --root my-site --explain path.md --json` erklären. Der Pfad ist
   relativ zu `srcDir`, und der Befehl endet mit Exit 1, wenn keine Datei passt.
5. Die Wirkung einer Änderung mit `fus snapshot --root my-site base.json` davor
   und `fus diff --root my-site base.json` danach belegen; `diff` endet bei
   jeder Abweichung mit Exit 1.

```bash
fus check --root my-site --json        # Befunde; Exit 1 bei Fehlern
fus pages --root my-site --json        # jede gescannte Datei mit Ausschlussgrund
fus build --root my-site --json        # Seiten, Schreibvorgänge, Cache
fus snapshot --root my-site base.json  # jede erzeugte Datei hashen
fus diff --root my-site base.json      # Exit 1, wenn sich etwas geändert hat
```

`--json` akzeptieren `check`, `build`, `pages`, `snapshot`, `diff`, `init`,
`agent-init`, `clean`, `theme eject` und `version`: ein kompaktes JSON-Objekt
auf stdout, dieselben Exit-Codes. Starten Sie `serve` oder `run` nicht nur, um
einen Build zu inspizieren.

Optional lässt sich das Handbuch als Skill installieren:
`npx skills add justjavac/fus --skill fus`.

## Dokumentation

- [Handbuch](../../site/content/en/docs/index.md) — Befehle, Konfiguration, Markdown, Vorlagen, Themes, i18n, SEO / GEO, KI und Performance.
- [README.mbt.md](../../README.mbt.md) — Schnellstart für das MoonBit-Ökosystem (die Readme von `moon.mod`).
- [docs/SKILL.md](../SKILL.md) — Index für Agents; [AGENTS.md](../../AGENTS.md) — Hinweise für Maintainer.

## Lizenz

[MIT](../../LICENSE)
