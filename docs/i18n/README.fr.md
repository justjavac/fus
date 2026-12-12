# Fus — un générateur de sites statiques pour MoonBit

[English](../../README.md) | [简体中文](README.zh-CN.md) | [日本語](README.ja.md) | **Français** | [Deutsch](README.de.md)

Fus est un générateur de sites statiques natif pour [MoonBit](https://www.moonbitlang.com/).
Il transforme Markdown, modèles et données en HTML simple avec un seul exécutable.
Le pipeline de construction et le serveur de développement partagent le même chemin
de code : ce que vous prévisualisez est exactement ce que vous publiez. Le nom vient
du cri du dragon *Fus Ro Dah* — « force inébranlable ».

**[fus.justjavac.com](https://fus.justjavac.com)** — installation, manuel complet
et site du projet, lui-même construit avec Fus.

## Atouts

- **Rapide** — constructions en une seule passe, cache basé sur le hachage du contenu, aucune écriture disque quand rien n'a changé.
- **Complet** — CommonMark + GFM, Jinja2 et Liquid, layouts, includes, fichiers de données, collections et pagination.
- **Prêt pour l'IA** — `llms.txt` / `llms-full.txt`, métadonnées structurées et sortie statique simple que les agents peuvent lire directement.
- **Thèmes et i18n** — les thèmes fournissent des valeurs par défaut que le site surcharge ; langues et tables de traduction proviennent de la configuration.
- **Intégrable** — le cœur est une bibliothèque ; la CLI n'en est qu'une fine enveloppe.

## Installation

Nécessite la [chaîne d'outils MoonBit](https://www.moonbitlang.com/download/). Aucun Node.js : Fus est un simple binaire natif.

```bash
moon install justjavac/fus
```

Cette commande compile le paquet publié et place `fus` dans votre `PATH`. Pour
compiler depuis les sources :

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

Ajoutez `_build/native/release/build/fus.exe` à votre `PATH`, ou appelez
directement ce chemin.

Pour utiliser Fus comme bibliothèque, importez-le dans votre paquet :

```text
// moon.pkg
import {
  "justjavac/fus/api",
}
```

## Utilisation

```bash
fus init my-site                       # créer un site de départ
fus theme eject --root my-site         # facultatif : rendre les fichiers du thème modifiables
fus check --root my-site               # valider avant la construction
fus run --root my-site --port 8000     # construire, servir et surveiller les changements
fus build --root my-site               # sortie : my-site/_site/
```

Pour les agents et la CI, les mêmes commandes renvoient du JSON, échouent avec un
code non nul et ne démarrent jamais de serveur :

```bash
fus check --root my-site --json        # diagnostics ; code 1 en cas d'erreur
fus pages --root my-site --json        # chaque fichier scanné et sa raison d'exclusion
fus build --root my-site --json        # pages, écritures, cache
fus snapshot --root my-site base.json  # hache chaque fichier généré
fus diff --root my-site base.json      # code 1 si quelque chose a changé
```

`fus agent-init --root my-site` écrit ces règles dans `AGENTS.md` ; `fus init` le
fait pour un nouveau site.

Une page est un fichier Markdown avec un front matter :

```markdown
---
title: Hello
layout: base
---
# Hello Fus
```

En tant que bibliothèque :

```mbt nocheck
async fn main {
  let opts = @api.make_options("my-site", None, None, false, false, true)
  let result = @api.build_site(opts)
  println("built \{result.pages} pages")
}
```

## Documentation

- [Manuel](../../site/content/en/docs/index.md) — commandes, configuration, Markdown, modèles, thèmes, i18n, SEO / GEO, IA et performance.
- [README.mbt.md](../../README.mbt.md) — démarrage rapide pour l'écosystème MoonBit (le readme de `moon.mod`).
- [docs/SKILL.md](../SKILL.md) — index pour les agents ; [AGENTS.md](../../AGENTS.md) — notes pour les mainteneurs.

## Licence

[MIT](../../LICENSE)
