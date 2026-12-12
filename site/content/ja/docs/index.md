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
moon install justjavac/fus
```

公開済みのパッケージを取得してバイナリをビルドし、`fus` を `PATH`（`~/.moon/bin`）に
置きます。ソースからビルドする場合:

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

実行ファイルは `_build/native/release/build/fus.exe` にできます。`PATH` の通った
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

`init` はそのまま動くサイトを書き出します。レイアウトのスロット 1 つ、include、
データファイル、ページネーション付きの Markdown ページです。文書の骨格、スタイルシート、
SEO タグは内蔵テーマが提供します。`run` は一度ビルドし、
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

i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

`site` はテンプレートから `site` として、`_data` のファイルは `data` として、生の設定は
`config` として参照できます。組み込み生成器が `sitemap.xml`、`robots.txt`、
`llms.txt`、`llms-full.txt` をページと一緒に書き出し、`generate` でどれでも切れます。
すべてのキーは[設定](configuration/)を参照してください。

## 4. スロットと include を足す

内蔵テーマはすでに `base` で各ページを包んでいます。`<html>`、canonical・Open Graph・
JSON-LD を書いた `<head>`、ヘッダー、フッター、ページネーションのリンク、スタイルシート
まで揃っています。置き換えるのではなく足すのが基本で、`_layouts/head.jinja` が
`<head>` にタグを足すスロットです。

{% raw %}
```jinja
{% if data.site.author %}<meta name="author" content="{{ data.site.author }}">
{% endif %}
<link rel="alternate" type="application/rss+xml" href="{{ page.root | safe }}/feed.xml">
```
{% endraw %}

`{% raw %}{{ body }}{% endraw %}` はレイアウトで使える描画済みのページ、`page` は front matter と
`page.url`、`page.lang`、`page.langs`、`page.strings`、`page.root` などの導出値です。
ページネーションのあるページでは最上位に `pagination` オブジェクトもあります。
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

`_layouts/base.jinja` を書くと `<head>` を含む外側全体を置き換えます。そこまでの制御が
要るときは `fus theme eject` のコピーから始めてください。`page.seo` を読むので、
canonical、Open Graph、JSON-LD はそのまま動きます。[テーマ](theme/)を参照。

## 5. データを足す

`_data/` のファイルは `data.<path>` になります。YAML、JSON、TOML、INI、CSV、TSV の
どれでも動き、入れ子のフォルダは入れ子のオブジェクトになります。

```yaml
# _data/nav/links.yaml
home: Home
docs: Docs
```

CSV は表として扱います。先頭行が列名、以降の行が 1 レコードです。
`_data/people.csv` は `data.people` になり、各要素が `name`、`role` などを持ちます。

```csv
name,role
Ada,engineer
Bob,writer
```

{% raw %}
```jinja
<ul>
{% for person in data.people %}
  <li>{{ person.name }} — {{ person.role }}</li>
{% endfor %}
</ul>
```
{% endraw %}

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
# Built 7 pages, 1 paginated, 2 assets in 3 ms (0 writes, 10 cached)
```

`_site/` を静的ホスティングにアップロードすれば公開です。GitHub Actions のジョブは
これだけで足ります。

```yaml
- run: moon build --target native --release
- run: _build/native/release/build/fus.exe check --root .
- run: _build/native/release/build/fus.exe build --root .
- uses: actions/upload-artifact@v4
  with:
    path: _site
```

## プロジェクトの構成

| パス | 役割 |
| --- | --- |
| `fus.config.yaml` | サイトのメタデータ、ディレクトリ、permalink、生成器、言語 |
| `content/` | ページ: Markdown、HTML、Jinja、Liquid |
| `_layouts/` | レイアウト。ファイル名で指定する |
| `_includes/` | `{% raw %}{% include "name" %}{% endraw %}` で使う部品 |
| `_data/` | YAML / JSON / TOML / INI / CSV / TSV。`data.*` として参照する |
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
