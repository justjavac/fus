# Fus — ein statischer Site-Generator für MoonBit

[English](../../README.md) | [简体中文](README.zh-CN.md) | [日本語](README.ja.md) | [Français](README.fr.md) | **Deutsch**

Fus ist ein nativer statischer Site-Generator für [MoonBit](https://www.moonbitlang.com/).
Er verwandelt Markdown, Vorlagen und Daten mit einer einzigen ausführbaren Datei
in reines HTML. Build-Pipeline und Entwicklungsserver teilen sich denselben
Codepfad — was Sie in der Vorschau sehen, ist genau das, was veröffentlicht wird.
Der Name stammt aus dem Drachenruf *Fus Ro Dah* — «unbeugsame Kraft».

**[fus.justjavac.com](https://fus.justjavac.com)** — Installation, vollständiges
Handbuch und die Projektwebsite, die mit Fus selbst gebaut wurde.

## Für Agents

Wenn Sie ein Agent sind, der an einer Fus-Site arbeitet, ist dieser Abschnitt der
Vertrag: Jeder Befehl, den Sie brauchen, ist nicht interaktiv, liefert JSON und
startet nie einen Server.

**Installieren und zuerst lesen.** Eine einzelne native Binary, kein Node.js:

```bash
moon install justjavac/fus
```

Aus einem Checkout heraus setzen Sie vor jeden Befehl unten `moon run src --`
statt `fus`.

- Lesen Sie [docs/SKILL.md](../SKILL.md) — den Index des CLI-Handbuchs. Die
  Kapitel [Befehle](../references/commands.md) und
  [Konfiguration](../references/configuration.md) sind maßgeblich: Raten Sie
  nicht an Optionsnamen oder Konfigurationsschlüsseln. Unbekannte Optionen enden
  mit Exit 1; unbekannte Konfigurationsschlüssel werden still ignoriert.
- Optional das Handbuch als Skill installieren:
  `npx skills add justjavac/fus --skill fus`.
- Skills zum Ändern von Fus selbst (nicht zum Bauen einer Site) liegen unter
  [skills/](../../skills/).

**Die Regeln in die Site schreiben.** `fus agent-init --root my-site` fügt den
verwalteten Block zwischen `<!-- BEGIN FUS AGENTS -->` und
`<!-- END FUS AGENTS -->` in die `AGENTS.md` der Site ein oder aktualisiert ihn,
lässt Text außerhalb der Markierungen unverändert und lehnt eine Datei mit nur
einer Markierung ab. `fus init` tut dasselbe für eine neue Site.

**Arbeitsablauf.**

1. **Eingaben prüfen.** `fus pages --root my-site --explain path.md --json`
   beantwortet, ob eine Quelldatei gescannt wird und wenn nicht, warum. Der Pfad
   ist relativ zu `srcDir`, und der Befehl endet mit Exit 1, wenn keine Datei
   passt.
2. **Nur Quellen bearbeiten** — `content/`, `_layouts/`, `_includes/`, `_data/`,
   `static/` und `fus.config.yaml`. `_site/` und `.fus-cache/` niemals von Hand
   ändern; zum Zurücksetzen `fus clean` verwenden (es lehnt ein `dest` ab, das
   auf die Site-Wurzel oder ein Quellverzeichnis zeigt).
3. **Prüfen.** `fus check --root my-site --json` endet bei Fehlern mit Exit 1
   und schreibt nichts. Es rendert die Site im Speicher; `--no-render`
   beschränkt die Prüfung auf die Struktur und erkennt keine Template-Fehler.
4. **Bauen.** `fus build --root my-site --json` meldet Zähler und
   Schreibvorgänge. `0 writes, N cached` bedeutet Erfolg, nicht dass nichts lief.
   `check` ist das verlässliche Template-Gate: `build` meldet Template-Fehler
   nur für Seiten, die in diesem Lauf gerendert wurden.
5. **Die Änderung belegen.** `fus snapshot --root my-site base.json` davor und
   `fus diff --root my-site base.json` danach; `diff` endet mit Exit 1, wenn eine
   Datei hinzugefügt, entfernt oder geändert wurde. Snapshot-Pfade sind relativ
   zum aktuellen Verzeichnis, nicht zur Site-Wurzel, und `diff` ohne Datei liest
   `.fus-snapshot.json`.

Starten Sie `fus serve` oder `fus run` nicht nur, um einen Build zu inspizieren:
Sie blockieren auf einem Server; `pages`, `check` und `build` antworten ohne.

**JSON-Vertrag.** `--json` akzeptieren `check`, `build`, `pages`, `snapshot`,
`diff`, `init`, `agent-init`, `clean`, `theme eject` und `version`. Jeder Befehl
gibt ein einzelnes kompaktes JSON-Objekt auf stdout aus und behält dieselben
Exit-Codes wie ohne `--json`. Fehler haben eine gemeinsame Form:
`{"command":"pages","ok":false,"error":"..."}`. Warnungen lassen einen Befehl
nie fehlschlagen.

```json
{"command":"check","ok":true,"errors":0,"warnings":0,"pages":5,"assets":1,"issues":[]}
{"command":"build","ok":true,"pages":5,"generated":1,"assets":1,"writes":0,"cached":7,"elapsed_ms":8,"warnings":[],"template_errors":[]}
```

| Befehl | Beantwortet | JSON-Felder neben `command` und `ok` | Exit 1 wenn |
| --- | --- | --- | --- |
| `check` | Ist die Site gültig? | `errors`, `warnings`, `pages`, `assets`, `issues` (`{level, message}`) | irgendein Fehler |
| `pages` | Wird jede Datei gescannt, und wenn nicht, warum? | `root`, `count`, `pages` (`src`, `path`, `dest`, `url`, `lang`, `collection`, `page`, `skip`, `reason`, `reasons`); mit `--explain`: `explain`, `found`, `config` | `--explain` passt auf keine Datei |
| `build` | Was hat der Build getan? | `pages`, `generated`, `assets`, `writes`, `cached`, `elapsed_ms`, `warnings`, `template_errors` | die Konfiguration fehlt, leer oder unlesbar ist |
| `snapshot` | Wie sieht die aktuelle Ausgabe aus? | ausgegeben: `root`, `dest`, `count`, `files` (`path`, `hash`, `meta` mit `title`, `canonical`, `hreflang`, `json_ld`, `template_error` für HTML); in Datei geschrieben: `path`, `count` | es noch keine Ausgabe gibt (zuerst `build`) |
| `diff` | Was hat sich seit der Basis geändert? | `baseline`, `added`, `removed`, `changed` (`path`, `before`, `after`) | etwas hinzugefügt, entfernt oder geändert wurde |

`init` und `theme eject` enden mit Exit 1, wenn sie ein bestehendes Ziel ohne
`--force` behalten; `clean` endet mit Exit 1, wenn es ein gefährliches `dest`
ablehnt; `version` endet immer mit Exit 0.

**Quellen und Erzeugtes.** Bearbeiten Sie `content/`, `_layouts/`, `_includes/`,
`_data/`, `static/` und `fus.config.yaml`. Behandeln Sie `_site/`,
`.fus-cache/` und den verwalteten Block in `AGENTS.md` als Eigentum von Fus:
`fus clean` entfernt die ersten beiden, `fus agent-init` aktualisiert den Block.

## Vorteile

- **Schnell** — Single-Pass-Builds, Cache über Inhalts-Hashes, keine Schreibvorgänge ohne Änderung.
- **Vollständig** — CommonMark + GFM, Jinja2 und Liquid, Layouts, Includes, Datendateien, Collections und Pagination.
- **KI-tauglich** — jeder Befehl hat eine `--json`-Form, `fus agent-init` schreibt die Site-Regeln in `AGENTS.md`, und die Ausgabe enthält `llms.txt` / `llms-full.txt`.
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

## Dokumentation

- [Handbuch](../../site/content/en/docs/index.md) — Befehle, Konfiguration, Markdown, Vorlagen, Themes, i18n, SEO / GEO, KI und Performance.
- [README.mbt.md](../../README.mbt.md) — Schnellstart für das MoonBit-Ökosystem (die Readme von `moon.mod`).
- [docs/SKILL.md](../SKILL.md) — Index für Agents; [AGENTS.md](../../AGENTS.md) — Hinweise für Maintainer.

## Lizenz

[MIT](../../LICENSE)
