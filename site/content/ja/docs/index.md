---
title: はじめに
description: Fus をインストールし、サイトの雛形を作り、設定して、コンテンツを書き、チェックして公開する——最初の一連の流れを最後まで。
layout: doc
nav: docs
doc: start
---
# はじめに

Fus はネイティブな MoonBit 製の静的サイトジェネレーターです。実行ファイル 1 つが
ディレクトリを走査し、Markdown とテンプレートを描画し、アセットをコピーして、変わった
ファイルだけを書き出します。このページでは、空のフォルダから公開までを通して説明します。

## 必要なもの

- [MoonBit ツールチェーン](https://www.moonbitlang.com/download/)——Fus はネイティブ
  ターゲットのみを対象にします。
- ターミナル。Node.js もパッケージマネージャーも不要です。

## 1. インストール

```bash
moon install justjavac/fus/fus
```

公開済みのパッケージを取得してバイナリをビルドし、`fus` を `PATH`（`~/.moon/bin`）に
置きます。ソースからビルドする場合:

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

実行ファイルは `_build/native/release/build/fus/fus.exe` にできます。`PATH` の通った
場所にコピーしてください。以下の例はコマンド名が `fus` である前提です。

```bash
fus --version
fus help
```

## 2. サイトの雛形を作る

```bash
fus init my-site
cd my-site
fus run --port 8000
```

`init` はそのまま動くサイトを書き出します。Jinja レイアウト、include、データファイル、
ページネーション付きの Markdown ページ、スタイルシートです。`run` は一度ビルドし、
出力ディレクトリを配信して、変更を監視します。

```text
Built 5 pages, 1 paginated, 1 assets in 2 ms (7 writes, 0 cached)
Serving my-site/_site at http://127.0.0.1:8000
[fus] rebuilt 5 pages in 1 ms
```

`http://127.0.0.1:8000/` を開き、`content/` の下を何か編集して再読み込みしてみて
ください。

## 3. サイトを設定する

`fus.config.yaml` を編集します。完全な出発点はこちらです。

```yaml
site:
  title: My Site
  description: Notes about MoonBit and static sites
  url: https://example.com

srcDir: content
dest: _site
layouts: _layouts
includes: _includes
dataDir: _data
static: static
layout: base
permalink: /:path/
plugins: [sitemap, robots, llms]

i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

`site` はテンプレートから `site` として、`_data` のファイルは `data` として、生の設定は
`config` として参照できます。`plugins` は `sitemap.xml`、`robots.txt`、`llms.txt`、
`llms-full.txt` をページと一緒に書き出します。すべてのキーは[設定](configuration/)を
参照してください。

## 4. レイアウトと include を足す

`_layouts/base.jinja` がすべてのページを包みます。`{{ body }}` が描画済みのページ、
`page` が front matter と `page.url`、`page.lang`、`page.langs`、`page.strings` などの
導出値、そして最上位に `pagination` オブジェクトがあります。

{% raw %}
```jinja
<!doctype html>
<html lang="{{ page.lang or 'en' }}">
<head>
  <meta charset="utf-8">
  <title>{{ page.title }} · {{ site.title }}</title>
  <link rel="stylesheet" href="/style.css">
</head>
<body>
  {% include "header.jinja" %}
  <main>{{ body }}</main>
</body>
</html>
```
{% endraw %}

`_includes/header.jinja` は `page.langs` から言語切り替えを描けます。

{% raw %}
```jinja
<nav>
{% for item in page.langs %}
  <a href="{{ item.url }}"{% if item.active %} aria-current="true"{% endif %}>{{ item.name }}</a>
{% endfor %}
</nav>
```
{% endraw %}

## 5. データを足す

`_data/` のファイルは `data.<path>` になります。YAML、JSON、TOML、INI のどれでも動き、
入れ子のフォルダは入れ子のオブジェクトになります。

```yaml
# _data/nav/links.yaml
home: Home
docs: Docs
```

{% raw %}
```jinja
<a href="/">{{ data.nav.links.home }}</a>
```
{% endraw %}

## 6. ページを書く

ページは `content/` にあるファイルです。front matter がメタデータを設定し、本文は拡張子
に応じて Markdown、Jinja、Liquid になります。

```markdown
---
title: Hello Fus
description: My first page
date: 2026-12-01
tags: [moonbit, ssg]
---
## Hello

Fus turns this into HTML, adds an `id` to the heading and highlights code blocks.
```

多言語サイトでは、同じパスを各言語のフォルダに置きます。`content/en/about.md` が
`/about/`、`content/zh/about.md` が `/zh/about/` になります。URL、翻訳の対応表、
コレクション、`page.langs` は自動で導出されます。

ページはコレクションと 1 ページあたりの件数を宣言して、アーカイブを生成できます。

```yaml
---
title: Blog
collectionSrc: blog
paginate: 5
---
```

{% raw %}
```jinja
{% for post in pagination.pages %}
  <a href="{{ post.url }}">{{ post.title }}</a>
{% endfor %}
```
{% endraw %}

## 7. チェック、ビルド、公開

`check` は `build` と同じスキャナーを使うので、公開前に設定、レイアウト、include、
permalink の壊れを捕まえます。エラーがあれば終了コード `1` を返します。

```bash
fus check --root my-site
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 18 ms (10 writes, 0 cached)
fus build --root my-site
# Built 7 pages, 1 paginated, 0 assets in 3 ms (0 writes, 10 cached)
```

`_site/` を静的ホスティングにアップロードすれば公開です。GitHub Actions のジョブは
これだけで足ります。

```yaml
- run: moon build --target native --release
- run: _build/native/release/build/fus/fus.exe check --root .
- run: _build/native/release/build/fus/fus.exe build --root .
- uses: actions/upload-artifact@v4
  with:
    path: _site
```

## プロジェクトの構成

| パス | 役割 |
| --- | --- |
| `fus.config.yaml` | サイトのメタデータ、ディレクトリ、permalink、プラグイン、言語 |
| `content/` | ページ: Markdown、HTML、Jinja、Liquid |
| `_layouts/` | レイアウト。ファイル名で指定する |
| `_includes/` | `{% raw %}{% include "name" %}{% endraw %}` で使う部品 |
| `_data/` | YAML / JSON / TOML / INI。`data.*` として参照する |
| `static/` | 出力ルートにそのままコピーされるファイル |
| `_site/` | 生成物——手で編集しない |
| `.fus-cache/` | 増分ビルドのキャッシュ |

## 次に読む

- [AI ネイティブ](ai/)——なぜ Fus がエージェントに向くのか、どんなプロンプトが効くのか。
- [コマンド](commands/)——すべてのコマンドとフラグ。
- [設定](configuration/)——キーの一覧。
- [Markdown とハイライト](markdown/)——レンダラーの対応範囲と CSS クラス。
- [多言語サイト](i18n/)——1 回のビルドで複数言語。
- [SEO と GEO](seo/)——メタデータ、構造化データ、`llms.txt`。
- [パフォーマンス](performance/)——ビルド時間と実行時の数字。
