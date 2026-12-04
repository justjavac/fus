---
title: 設定
description: fus.config.yaml のすべてのキー、既定値、そして何に効くか。
layout: doc
nav: docs
doc: configuration
---
# 設定

Fus はサイトのルートにある `fus.config.yaml` を読みます。`.yml`、`.json`、`.toml`、
`.ini` も使えます。形式は拡張子で決まります。

```yaml
site:
  title: My Fus Site
  description: Built with MoonBit
  url: https://example.com

srcDir: content
dest: _site
layouts: _layouts
includes: _includes
dataDir: _data
static: static
layout: base
permalink: /:path/
paginate: 3
plugins: [sitemap, robots]
```

既定値と違うキーだけ書けば十分です。上の例はよく使うキーをすべて明示したもので、
下の表の参照点になります。

## キー

| キー | 型 | 既定値 | 意味 |
| --- | --- | --- | --- |
| `site` | map | `{}` | テンプレートから `site` として参照するメタデータ |
| `assetBase` | string | `""` | 静的アセット URL（CSS、JS、アイコン）の接頭辞。例: `/fus` |
| `theme` | string | `fus` | テーマ名（`themes/<name>`）、パス、またはテーマなしの `none`。[テーマ](../theme/)を参照 |
| `globals` | map | `{}` | 追加のグローバル値。`globals.config` に生の設定が入る |
| `srcDir` | string | `content` | ページとデータを走査するディレクトリ |
| `dest` | string | `_site` | 出力ディレクトリ |
| `layouts` | string | `_layouts` | レイアウトのディレクトリ |
| `includes` | string | `_includes` | include のディレクトリ |
| `dataDir` | string | `_data` | データファイルのディレクトリ |
| `static` | string | `static` | そのままコピーするアセット |
| `layout` | string | `""` | `layout` を持たないページの既定レイアウト |
| `permalink` | string | `/:path/` | URL のテンプレート |
| `templateEngine` | string | `minijinja` | 既定のエンジン: `minijinja` か `liquid` |
| `paginate` | int | `0` | アーカイブページの既定の件数 |
| `pageExtensions` | array | `md, markdown, html, htm, jinja, j2, liquid` | ページとして扱う拡張子 |
| `ignore` | array | `_site`, `.git`, `.fus-cache`, `_build`, `node_modules`, `.DS_Store` | 走査時に飛ばす接頭辞 |
| `plugins` | array | `sitemap, rss, robots, jsonfeed, llms` | 実行する生成器。`[]` ですべて停止、`minify` は明示的に有効化 |
| `i18n` | map | — | 多言語サイトの言語 |

## 優先順位

1. 組み込みの既定値
2. 設定ファイル
3. コマンドラインのフラグ（`--dest`、`--config`、`--force`、`--drafts`、`--quiet`）

設定ファイル自体は必須です。存在しない、空、または解析できないときは `build`、
`check`、`serve`、`run` がエラーで終了します。中のキーにはすべて既定値があるので、
`site:` ブロックと `content/` ディレクトリがあれば完全なサイトになります。

## Permalink

`permalink` はページごとに展開されるテンプレートです。

| プレースホルダー | 置き換わる内容 |
| --- | --- |
| `:path` | 拡張子を除いたソースパス（`index` は空になる） |
| `:slug` | `slug` フィールド、なければファイル名 |
| `:collection` | ディレクトリ名 |
| `:title` | スラッグ化したタイトル |
| `:date`、`:year`、`:month`、`:day` | 日付の各部分 |

`false` か `none` を指定すると、そのページは丸ごと出力されません。ページ側の
`permalink` front matter でサイトのテンプレートを上書きできます。

## 組み込みプラグイン

`plugins` はバイナリに組み込まれた出力ライターの一覧です。Fus にサードパーティ
のプラグイン登録はなく、ビルド時にコードを読み込むこともありません。

`minify` 以外はすべて既定で動くので、`plugins` はその集合を狭めるために使います。
`plugins: []` ですべての生成器を止められます。

| 名前 | 出力 |
| --- | --- |
| `sitemap` | `sitemap.xml`。`site.url` を使う |
| `rss` / `feed` | `feed.xml`（RSS 2.0） |
| `jsonfeed` | `feed.json`（JSON Feed 1.1） |
| `robots` | `robots.txt`。`sitemap` が動き、`site.url` があるときだけ sitemap 行を足す |
| `llms` | `llms.txt`（プレーンテキストの索引）と `llms-full.txt`（生の本文） |
| `minify` | `.html` の空白を詰める。`<pre>` の中身はそのまま。すべてのページのバイトを書き換えるため明示的に有効化する |

ファイルが書かれない状況が二つあり、いずれも報告されます。サイトが同じ名前のファイルを
すでに公開している場合——`static/robots.txt` はそのまま出力され、`robots` プラグインは
スキップされます。そして `site.url` がない場合、`sitemap`、`rss`、`jsonfeed` は絶対リンクに
依存するためスキップされます。

## 言語の設定

```yaml
i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

既定の言語はサイトのルートで配信され、それ以外の言語には `/<code>` の接頭辞が付き
ます。ディレクトリ構成と、各ページが受け取るフィールドは[多言語サイト](../i18n/)を
参照してください。
