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
generate:
  search: true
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
| `ignore` | array | `_site`, `.git`, `.fus-cache`, `_build`, `node_modules`, `.DS_Store`, `AGENTS.md` | 走査時に飛ばす接頭辞 |
| `generate` | bool または map | `sitemap, rss, jsonfeed, robots, llms` | 組み込み生成器のスイッチ。キーで個別に on/off、`false` ですべて停止 |
| `taxonomies` | array | `[]` | タグとして扱う front matter のフィールド。用語ページと索引ページを生成する |
| `assetHash` | bool | `false` | CSS/JS を `name.<hash>.ext` に改名し、参照も書き換える |
| `bundles` | array | `[]` | `static/` の CSS/JS を順に連結して 1 つの出力にする。下記参照 |
| `imageDimensions` | bool | `false` | 画像ヘッダーから幅と高さを読み、ローカルの `<img>` に付ける |
| `alternateOutputs` | array | `[]` | ページの隣に書き出す別表現: `md`、`txt` |
| `docsVersions` | array | `[]` | `docs/` 配下のバージョンディレクトリ。切り替え UI 用 |
| `docsLatest` | string | `""` | 切り替え UI が最新として示すバージョン。既定は一覧の最後 |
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

## 組み込み生成器

生成器はバイナリに組み込まれた出力ライターで、集合は閉じています。サードパーティの
登録も、ビルド時にコードを読み込むこともありません。

`generate` には生成器ごとにスイッチが並びます。書かないキーは既定値のままなので、
`generate: { search: true }` は標準の集合に検索索引を足し、`generate: false` はすべて
止めます。`search` と `minify` が既定で off なのは、前者が全ページの本文をもう一部、
後者が全ページと、コピーされるスタイルシート・スクリプトのバイトを書き換えるためです。`feed` は今も `rss` の別名として使えます。

| 名前 | 出力 |
| --- | --- |
| `sitemap` | `sitemap.xml`。`site.url` を使う |
| `rss` / `feed` | `feed.xml`（RSS 2.0） |
| `jsonfeed` | `feed.json`（JSON Feed 1.1） |
| `robots` | `robots.txt`。`sitemap` が動き、`site.url` があるときだけ sitemap 行を足す |
| `llms` | `llms.txt`（プレーンテキストの索引）と `llms-full.txt`（生の本文） |
| `search` | `search.json`。ページごとに `url`、`title`、`description`、`lang`、`tags`、`body` |
| `minify` | `.html` の空白を詰める。`<pre>` の中身はそのまま。コピーされる `.css`/`.js` も縮める。すべてのページとアセットのバイトを書き換えるため明示的に有効化する |

ファイルが書かれない状況が二つあり、いずれも報告されます。サイトが同じ名前のファイルを
すでに公開している場合——`static/robots.txt` はそのまま出力され、`robots` 生成器は
スキップされます。そして `site.url` がない場合、`sitemap`、`rss`、`jsonfeed` は絶対リンクに
依存するためスキップされます。

### 0.1 からの移行

0.1 のサイトはリストで生成器を選んでいました。`plugins: [sitemap, robots]` は今もビルドでき、
意味も「列挙した名前だけ」のままですが、`fus build` と `fus check` の両方が非推奨の警告を
出します。スイッチのブロックは既定の集合を上書きするもので、列挙ではありません。同じ集合は、
リストになかったものを off にして書きます。

```yaml
generate:
  rss: false
  jsonfeed: false
  minify: false
```

## タクソノミー

`taxonomies` はタグとして扱う front matter のフィールドを指定します。`fus build` は
そのフィールドを持つページから、名前ごとにページを導出します。

| 出力 | 由来 |
| --- | --- |
| `/<name>/` | すべての用語の索引。件数付き |
| `/<name>/<term>/` | ひとつの用語に属するページ |
| `/<lang>/<name>/…` | 上と同じものを言語接頭辞付きで |

```yaml
taxonomies: [tags, categories]
```

```yaml
---
title: ビルドキャッシュ
tags: [moonbit, build]
---
```

値は単一の文字列でもリストでもかまいません。表示ラベルは元の表記を保ち、URL には
slug を使います（`MoonBit 0.6` → `/tags/moonbit-0-6/`）。生成されたページは他の点では
普通のページです。サイトのレイアウトを使い、ページ数に数えられ、他のページと同じく
キャッシュされます。各ページには `page.taxonomies`（分類名 → そのページが持つ用語）も
渡ります。

```jinja
{% for term in page.taxonomies.tags %}
  <a href="{{ page.base | safe }}{{ term.url | safe }}">{{ term.label }}</a>
{% endfor %}
```

既定は `[]` なので、設定しない限り何も生成されません。

## アセットのフィンガープリント

```yaml
assetHash: true
```

有効にすると、`static/` 配下の `.css` と `.js` は `name.<hash>.ext` として書き出され
（hash は内容ハッシュの先頭 8 文字）、レンダリングされた HTML 中の `/<パス>` 参照も
新しい名前に書き換わります。長いキャッシュヘッダーが安全になります。ファイルが変われば
名前が変わり、変わらなければ URL も変わりません。

それ以外の種類はそのままコピーされます。名前自体に意味があるもの（`favicon.ico`、
`CNAME`）や、ビルドからは見えないローダーが解決するものが多いためです。すべての出力
パスが変わるので、既定は無効です。

## バンドル

```yaml
bundles:
  - output: app.css
    files: [reset.css, theme.css]
    minify: true
  - output: app.js
    files: [nav.js, app.js]
```

`output` は出力ディレクトリからのパス、`files` は `static/`（テーマの `static/` や
コンテンツルートの非ページファイルも可）からのパスで、書いた順に連結されます。元の
ファイルもそのまま出力されるので、ページが個別のファイルを参照し続けても構いません。
バンドルを使うにはページの参照を `/app.css` に変えます。

`minify` は `minify` 生成器が有効かどうかを既定値にします。各パーツを連結前に圧縮する
ので、JavaScript の改行はファイル間の境界として残ります。`assetHash` が有効なら、
バンドルも他のアセットと同じくフィンガープリント付きに改名され、リンクも追随します。

次の場合はバンドルを拒否します（`check` はエラー、`build` は警告を出してスキップ）：
入力ファイルが存在しない、出力がサイトの既存のファイルを上書きする、JavaScript の
入力が `import`/`export` を使っている（モジュールは連結できない）。

CSS 内の相対 `url(...)` と `@import` は出力ディレクトリに合わせて書き換えられるので、
`css/` のスタイルシートをルートや `assets/` の下にバンドルできます。
`url(../img/bg.png?v=1)` は `url(img/bg.png?v=1)` または `url(../img/bg.png?v=1)`
になります。クエリ・フラグメントと引用符の種類は保たれ、ルート相対、プロトコル、
`data:`、`#fragment` の URL はそのままです。

## 画像の寸法

```yaml
imageDimensions: true
```

ローカルの `<img>` に、画像ヘッダーから読んだ `width` と `height` が付きます。読み込み前
に領域が確保されるので、ページが跳ねません。PNG、JPEG、GIF、WebP、BMP に対応し、
コーデックは使いません。ビルドは単一のネイティブバイナリのままで、画像のデコードも
行いません。リモート URL（`https://…`）、`data:`、見つからないファイルはそのままです。

## 別表現の出力

```yaml
alternateOutputs: [md, txt]
```

ページの HTML の隣に、プレーンテキストや Markdown の複製が書き出されます。
`/blog/post/` は `/blog/post.md` と `/blog/post.txt` も公開します。複製は書かれた
ままのソースなので、LLM や `curl` はテーマの外枠ではなく本文を得られます。`md` と
`txt` だけが有効で、それ以外は無視されます。

各ページはリンクを公開するので、レイアウトに「ソースを見る」を置けます。

```jinja
{% for alt in page.alternates %}
  <a href="{{ page.root | safe }}{{ alt.url | safe }}">{{ alt.format }}</a>
{% endfor %}
```

生成されたページとページネーションのページは対象外です。用語ページには複製する
ソースがありません。

## ドキュメントのバージョン

```yaml
docsVersions: [v1, v2]
docsLatest: v2
```

ドキュメントツリーは `content/docs/<version>/…` に複数のリリースを並べられます。
バージョンのディレクトリはディスク上と同じく URL の一部になります。
`content/docs/v2/guide.md` は `/docs/v2/guide/` になります。

各ドキュメントページには切り替え用のフィールドが付きます。

| フィールド | 値 |
| --- | --- |
| `page.version` | このページのバージョン（`v2`） |
| `page.versionPath` | バージョンの下のパス（`guide`） |
| `page.latest` | 最新バージョンかどうか |
| `page.versions` | すべてのバージョン。`code`、`url`、`active` を含む |

```jinja
{% for v in page.versions %}
  <a href="{{ page.root | safe }}{{ v.url | safe }}"
     {% if v.active %}aria-current="true"{% endif %}>{{ v.code }}</a>
{% endfor %}
```

`docsLatest` の既定は `docsVersions` の最後の要素です。`docs/` の外にあるページや、
一覧にないディレクトリの下のページにはバージョンのフィールドが付きません。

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
