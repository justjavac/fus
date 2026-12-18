# Fus — un générateur de sites statiques pour MoonBit

[English](../../README.md) | [简体中文](README.zh-CN.md) | [日本語](README.ja.md) | **Français** | [Deutsch](README.de.md)

Fus est un générateur de sites statiques natif pour [MoonBit](https://www.moonbitlang.com/).
Il transforme Markdown, modèles et données en HTML simple avec un seul exécutable.
Le pipeline de construction et le serveur de développement partagent le même chemin
de code : ce que vous prévisualisez est exactement ce que vous publiez. Le nom vient
du cri du dragon *Fus Ro Dah* — « force inébranlable ».

**[fus.justjavac.com](https://fus.justjavac.com)** — installation, manuel complet
et site du projet, lui-même construit avec Fus.

## Pour les agents

Si vous êtes un agent travaillant sur un site Fus, cette section est le contrat :
chaque commande dont vous avez besoin est non interactive, renvoie du JSON et ne
démarre jamais de serveur.

**Installer et lire d'abord.** Un seul binaire natif, sans Node.js :

```bash
moon install justjavac/fus
```

Depuis un dépôt cloné, préfixez chaque commande ci-dessous par `moon run src --`
au lieu de `fus`.

- Lisez [docs/SKILL.md](../SKILL.md) — l'index du manuel de la CLI. Ses chapitres
  [commandes](../references/commands.md) et
  [configuration](../references/configuration.md) font foi : ne devinez pas les
  noms d'options ou de clés de configuration. Une option inconnue sort avec le
  code 1 ; une clé de configuration inconnue est ignorée silencieusement.
- En option, installez le manuel comme compétence :
  `npx skills add justjavac/fus --skill fus`.
- Les compétences pour modifier Fus lui-même (pas pour construire un site) se
  trouvent dans [skills/](../../skills/).

**Écrire les règles dans le site.** `fus agent-init --root my-site` insère ou
actualise le bloc géré entre `<!-- BEGIN FUS AGENTS -->` et
`<!-- END FUS AGENTS -->` dans le `AGENTS.md` du site, sans toucher au texte hors
des marqueurs, et refuse un fichier qui n'en contient qu'un seul. `fus init` fait
la même chose pour un nouveau site.

**Boucle de travail.**

1. **Inspecter les entrées.** `fus pages --root my-site --explain path.md --json`
   indique si un fichier source est scanné et, sinon, pourquoi. Le chemin est
   relatif à `srcDir`, et la commande sort avec le code 1 si aucun fichier ne
   correspond.
2. **Modifier uniquement les sources** — `content/`, `_layouts/`, `_includes/`,
   `_data/`, `static/` et `fus.config.yaml`. N'éditez jamais `_site/` ni
   `.fus-cache/` à la main ; utilisez `fus clean` pour les réinitialiser (il
   refuse un `dest` qui pointe vers la racine du site ou un dossier source).
3. **Valider.** `fus check --root my-site --json` sort avec le code 1 en cas
   d'erreur et n'écrit rien. Il rend le site en mémoire ; ajoutez `--no-render`
   pour un contrôle structurel seul, qui ne détecte pas les erreurs de modèle.
4. **Construire.** `fus build --root my-site --json` rapporte les compteurs et
   les écritures. `0 writes, N cached` signifie un succès, pas que rien n'a
   tourné. `check` est le vrai garde-fou pour les modèles : `build` ne signale
   les erreurs de modèle que pour les pages rendues dans cette exécution.
5. **Prouver le changement.** `fus snapshot --root my-site base.json` avant et
   `fus diff --root my-site base.json` après ; `diff` sort avec le code 1 si un
   fichier a été ajouté, supprimé ou modifié. Les chemins de snapshot sont
   relatifs au répertoire courant, pas à la racine du site, et `diff` sans
   fichier lit `.fus-snapshot.json`.

Ne démarrez pas `fus serve` ou `fus run` juste pour inspecter une construction :
ils bloquent sur un serveur ; `pages`, `check` et `build` répondent sans serveur.

**Contrat JSON.** `--json` est accepté par `check`, `build`, `pages`,
`snapshot`, `diff`, `init`, `agent-init`, `clean`, `theme eject` et `version`.
Chaque commande imprime un seul objet JSON compact sur stdout et conserve les
mêmes codes de sortie qu'avec ou sans `--json`. Les échecs partagent une forme :
`{"command":"pages","ok":false,"error":"..."}`. Les avertissements ne font jamais
échouer une commande.

```json
{"command":"check","ok":true,"errors":0,"warnings":0,"pages":5,"assets":1,"issues":[]}
{"command":"build","ok":true,"pages":5,"generated":1,"assets":1,"writes":0,"cached":7,"elapsed_ms":8,"warnings":[],"template_errors":[]}
```

| Commande | Répond à | Champs JSON en plus de `command` et `ok` | Code 1 quand |
| --- | --- | --- | --- |
| `check` | Le site est-il valide ? | `errors`, `warnings`, `pages`, `assets`, `issues` (`{level, message}`) | il y a au moins une erreur |
| `pages` | Chaque fichier est-il scanné, et sinon pourquoi ? | `root`, `count`, `pages` (`src`, `path`, `dest`, `url`, `lang`, `collection`, `page`, `skip`, `reason`, `reasons`) ; avec `--explain` : `explain`, `found`, `config` | `--explain` ne correspond à aucun fichier |
| `build` | Qu'a fait la construction ? | `pages`, `generated`, `assets`, `writes`, `cached`, `elapsed_ms`, `warnings`, `template_errors` | la configuration est absente, vide ou illisible |
| `snapshot` | Quelle est la sortie actuelle ? | imprimé : `root`, `dest`, `count`, `files` (`path`, `hash`, `meta` avec `title`, `canonical`, `hreflang`, `json_ld`, `template_error` pour le HTML) ; écrit dans un fichier : `path`, `count` | aucune sortie n'existe encore (lancez `build`) |
| `diff` | Qu'a changé depuis la base ? | `baseline`, `added`, `removed`, `changed` (`path`, `before`, `after`) | un fichier a été ajouté, supprimé ou modifié |

`init` et `theme eject` sortent avec le code 1 lorsqu'ils conservent une cible
existante sans `--force` ; `clean` sort avec le code 1 lorsqu'il refuse un `dest`
dangereux ; `version` sort toujours avec le code 0.

**Sources et fichiers générés.** Modifiez `content/`, `_layouts/`, `_includes/`,
`_data/`, `static/` et `fus.config.yaml`. Considérez `_site/`, `.fus-cache/` et
le bloc géré de `AGENTS.md` comme appartenant à Fus : `fus clean` supprime les
deux premiers, `fus agent-init` actualise le bloc.

## Atouts

- **Rapide** — constructions en une seule passe, cache basé sur le hachage du contenu, aucune écriture disque quand rien n'a changé.
- **Complet** — CommonMark + GFM, Jinja2 et Liquid, layouts, includes, fichiers de données, collections et pagination.
- **Prêt pour l'IA** — chaque commande a une forme `--json`, `fus agent-init` écrit les règles du site dans `AGENTS.md`, et la sortie inclut `llms.txt` / `llms-full.txt`.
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
