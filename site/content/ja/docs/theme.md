---
title: テーマ
description: レイアウト、include、データ、静的アセットをサイト間で使い回す。テーマの解決順、サイト側の上書き、テーマの書き方。
layout: doc
nav: docs
doc: theme
---
# テーマ

テーマは既定値を集めたディレクトリです。Fus はテーマを先に、サイトを次に読み込むので、
サイト側にあるものすべてが優先されます。レジストリも、パッケージのインストールも、
実行時処理もありません。テーマはディスク上のファイルにすぎません。

このサイトもテーマを使っています。`themes/fus/_layouts/base.jinja` と
`themes/fus/_includes/header.jinja` はテーマから来ており、ページ本文、ドキュメントの
ナビゲーション、フッター、スタイルシートはサイト側にあります。

すぐ使える出発点は[テーマギャラリー]({{ page.base | safe }}/themes/)にあります。

## テーマがページになるまで

<div class="diagram-wrap">
  {% include "diagram-theme.jinja" %}
</div>

<p class="figure-caption">設定の名前がディレクトリか内蔵テーマに解決され、その上にサイトが重なり、最後に <code>base</code> がスロットから文書を組み立てます。</p>

ビルドは順番に三つの問いに答えます。

**どれが効いているか。** `themes/<name>` ディレクトリがあればそれ、なければ名前が一致する内蔵テーマ、どちらでもなければテーマなし——名前を書いたのに解決できない場合は `fus check` がエラーにします。ディレクトリは常に優先されるので、内蔵テーマを複製して手を入れたサイトでも `theme: fus` はその複製を指します。

**その下に何が敷かれているか。** 解決したテーマの `extends` の連鎖を、最上位の親から現在のテーマまでたどります。子が持たないファイルも親から解決できるので、小さなテーマを共通テーマの上に重ねられます。

**どちらが勝つか。** どの層もテーマを先、サイトを後に読みます。テンプレートは名前、`_data` はキー、`static` はパス、設定はキー単位で上書きされます。サイトがテーマに負けることはありません。

描画にもう一段あります。まずページ本文を描画し、それをレイアウトの連鎖で包み（記事なら `post`、その外側が `base`）、`base` が五つのスロットを埋めます。`_data` と `static` はテンプレートではなく、最初のページを描く前にマージ・コピーが済んでいます。

## テーマの出どころ

Fus は実行ファイルにテーマを一つ内蔵しています。`base` レイアウトが文書の外枠、`post`
レイアウトが記事、そしてスタイルシート一つ。だから `fus.config.yaml` と `content/` しか
ないサイトでも、ちゃんとしたページが出てきます。

```yaml
title: わたしのサイト
srcDir: content
```

`theme` を書かなければ内蔵テーマです。`theme: fus` と書けば名前で指定できます。

ディスク上のディレクトリは、同じ名前の内蔵テーマより必ず優先されます。`themes/fus/` に
コピーを置けば、そちらが使われます。他の名前でも同じです。

```yaml
theme: ../shared/themes/blog
```

名前だけなら `themes/<name>` に解決されます。スラッシュを含む値、または `.` や `/` で
始まる値は、サイトルートからの相対パスです。ディレクトリにも内蔵テーマにも当たらない名前は
`fus check` がエラーにします。

`fus theme eject` はそのコピーを作ります。文書の骨格、記事のレイアウト、head スロット、
include のスロット 4 つ、スタイルシートが `themes/fus/` に並びます。これはリンクではなく
スナップショットです。組み込みテーマは改良され続けますが、コピーは追随しません。更新時は
空のディレクトリに eject して 2 つを diff してください。[コマンド](../commands/#theme-eject)
を参照。

`theme: none` でテーマを切ります。この場合、レイアウトを指定しないページは断片として
出力され、`fus build` も `fus check` もそれを知らせます。`<html>` で囲まれていないページは
たいてい間違いだからです。意図して生の断片が欲しいときは `layout: none` と書きます。
本文が `<!doctype` や `<html>` で始まるページは包まれないので、完全な HTML を出す
テンプレートはそのまま使えます。

## 内蔵テーマを上書きする

内蔵レイアウトはバイナリにコンパイルされています（`justjavac/template`。描画時にテンプ
レートを解析しません）。ただしブラックボックスではありません。レイアウトは名前で参照
するので、同じ名前のファイルをサイトに置けばその一つだけ置き換わります。

```text
# 外枠だけ差し替え、記事はバイナリの post のまま
_layouts/base.jinja

# スタイルシートだけ差し替え
static/style.css
```

`_layouts/base.liquid` でも構いません。拡張子がエンジンを、名前が置き換える対象を決めま
す。どの名前にも当たらないものは新しいレイアウトで、内蔵のものには影響しません。

構造そのものを変えたいときは、レイアウトをコピーして編集します。`base` と `post` の二つ
だけで、要素には固定の class が付いているので、見た目の変更で HTML を触ることはほとんど
ありません。

### 一部分だけ差し替える：スロット

`base` は五つのスロットから組み立てられ、それぞれが独立に解決されます。一箇所を変える
ために外枠全体をコピーする必要はありません。

| スロット | 既定 | 描画内容 |
| --- | --- | --- |
| `head` | 空 | `<head>` 末尾の挿入点 |
| `header` | 内蔵 | サイトタイトルとナビの入れ物 |
| `menu` | 内蔵 | ナビ項目。`blog` コレクションがあれば記事も |
| `footer` | 内蔵 | サイトの説明と Fus のクレジット |
| `pagination` | 内蔵 | ページ送りの前へ／次へ |

同じ名前のファイルを `_layouts` か `_includes` に置くとその断片だけが置き換わり、拡張子
がエンジンを決めます。

```text
_includes/head.jinja      # アクセス解析、フォント
_includes/menu.liquid     # 独自のナビ
static/style.css          # 見た目だけ変更
```

`head` は既定で何も出力しません。純粋な挿入点なので、スクリプトを足しても `base` が出す
メタデータ——タイトル、description、canonical、`hreflang`、Open Graph／Twitter、
JSON-LD——は失われません。いずれもページ自身の項目から生成されます。詳しくは
[SEO と GEO](../seo/) を参照してください。`pagination` は `pagination` オブジェクト
を持つページでだけ描画されます。一覧ページが自前でページ送りを描く場合は、front matter
の `paginationLinks: false` で既定のものを止められます。

スロットは内蔵 `base` のものです。自分で `base.jinja` を書く場合は
`{% raw %}{% include "menu.jinja" %}{% endraw %}` で断片を取り込みます。そのときスロットは関与しません。

## テンプレートで使えるもの

拡張子が `.jinja` か `.j2` なら Jinja、`.liquid` なら Liquid で描画されます。決めるのは
ファイルであって設定ではありません。`templateEngine` が Jinja のサイトでも、
`_layouts/base.liquid` は Liquid の外枠です。

| タグ | 例 |
| --- | --- |
| `if` / `elif` / `else` | `{% raw %}{% if page.date %}…{% elif page.draft %}…{% else %}…{% endif %}{% endraw %}` |
| `for` | `{% raw %}{% for post in collections.blog %}…{% endfor %}{% endraw %}` |
| `set` | `{% raw %}{% set label = site.title %}{% endraw %}` |
| `include` | `{% raw %}{% include "menu" %}{% endraw %}` |
| `extends` / `block` | `{% raw %}{% extends "base.jinja" %}{% block main %}…{% endblock %}{% endraw %}` |
| `macro` | `{% raw %}{% macro card(title) %}<h2>{{ title }}</h2>{% endmacro %}{% endraw %}` |
| `filter` | `{% raw %}{% filter upper %}text{% endfilter %}{% endraw %}` |
| `raw` | このページの例のように、中身を描画せずそのまま出します |

`for` の中では `loop.index`（1 始まり）、`loop.index0`、`loop.first`、`loop.last`、
`loop.length` が使えます。`{% raw %}{%-{% endraw %}` と `{% raw %}-%}{% endraw %}` は両側の
空白を削り、ブロックタグが単独の行にあれば空行は残りません。ループで組んだリストが
間延びしないのはそのためです。

テーマを静かに壊すのがエスケープの規則です。すべての値がエスケープされ、`/` も対象に
なります。本文では無害ですが、URL では誤りです。

{% raw %}
```jinja
{{ page.root | safe }}/style.css      {# /repo/style.css #}
{{ page.root }}/style.css             {# &#x2f;repo&#x2f;style.css —— 読み込まれない #}
```
{% endraw %}

Fus が標準に加える六つのフィルターは、どちらのエンジンでも動きます。

| フィルター | 効果 |
| --- | --- |
| `slugify` | 任意の値から URL スラッグを作る |
| `date("en")` | ISO 日付を整形する。`long`、`en`、`short`、`iso`、`time`、`rfc822`、`full`、または `YYYY-MM-DD` のパターン |
| `markdown` | 文字列を Markdown として描画し、安全として扱う |
| `url` | ソースパスをサイト絶対 URL に。`blog/index.html` は `/blog/` に |
| `truncate(n)` | 末尾の `...` を含めて `n` 文字に切る |
| `json` | JSON テキスト。`<script>` の中に安全に埋め込める |

残りはエンジン由来です。`upper`、`lower`、`title`、`trim`、`replace`、`join`、
`default`、`length`、`sort`、`map`、`select`、`tojson` など、minijinja の標準一式が
使えます。Liquid は名前が少し違い（`upper` は `upcase`、`set` は `assign`、
`loop.index` は `forloop.index`）、出力をエスケープしません。

## テンプレートに渡されるもの

| 変数 | 内容 |
| --- | --- |
| `site.*` | `site:` ブロック |
| `config.*` | 設定ドキュメント全体 |
| `data.*` | `_data` のデータ。テーマとサイトをマージした結果 |
| `page.*` | front matter に下の表の計算済み項目を重ねたもの |
| `strings.*` | そのページの言語の翻訳カタログ |
| `collections.*` | 派生したページ一覧。たとえば `collections.blog` |
| `pagination.*` | `page`、`size`、`total`、`total_pages`、`pages`、`prev`、`next`。`paginate` を設定したページのみ |
| `body`、`content` | 包まれたページ本文。信頼済み HTML として、レイアウトの中だけ |
| `page.seo` | canonical、Open Graph、JSON-LD。レイアウトの中だけ |

`page` は二つの場所で同じものではありません。ここを知らないと空のブロックを延々と
追いかけることになります。レイアウトでは `page` はコンテキスト全体なので、
`page.collections`、`page.strings`、`page.seo` のどれも解決します。ページ本文では
そのページ自身のデータ、つまり front matter と下の計算済み項目だけです。
`page.site` と `page.strings` はそのデータに含まれるので残りますが、派生した
collections、pagination、`page.seo` は入っていません。本文からは `collections.*`、
`pagination.*` で読むか、包んでいるレイアウトから渡します。

次の項目はどのページでも計算されます。front matter に書いた値（`title`、`date`、
`slug`、`collection`）が優先され、残りはビルドが埋めます。

| 項目 | 例 | 意味 |
| --- | --- | --- |
| `page.url` | `/blog/hello/` | permalink から決まるサイト相対 URL |
| `page.src` | `blog/hello.md` | `srcDir` からのソースパス |
| `page.file` | `hello.md` | ソースのファイル名 |
| `page.slug` | `hello` | ファイル名から作るスラッグ |
| `page.path` | `blog/hello` | 拡張子を除いたソースパス |
| `page.dir` | `blog` | ソースのあるディレクトリ |
| `page.lang` | `zh` | 言語コード。単一言語のサイトでは空 |
| `page.base` | `/zh` | 言語プレフィックス。既定言語では空 |
| `page.root` | `/repo` | `assetBase`。スタイルシートと画像に使う |
| `page.date` | `2026-12-01` | `date` 項目、なければファイル名の日付 |
| `page.collection` | `blog` | コレクション名。既定はディレクトリ |
| `page.category` | `blog` | `category`、なければ `collection`、なければ `posts` |
| `page.tags` | `["moonbit"]` | タグの配列 |
| `page.draft` | `false` | 下書きフラグ |
| `page.translations` | 配列 | 言語ごとの `code`、`name`、`url`、`active`、`translated` |

このうち二つは書き込みがちです。`page.base` は言語プレフィックスを持つのでページ間の
リンクに、`page.root` は `assetBase` を持つので `style.css` と画像に使います。どちらも
`| safe` が必要です（理由は上記）。

スロットは、それを取り込むレイアウトと同じコンテキストを受け取ります。だから `head`、
`header`、`menu`、`footer`、`pagination` は上の二つの表のどれでも読めます。既定で空
なのは `head` だけです。サイトが用意するまで何も出力せず、`base` 自身の `<title>`、
canonical、Open Graph、JSON-LD を押しのけることもありません。それらは `page.seo` から
来ており、レイアウトからも読めます（[SEO と GEO](../seo/)）。

## テーマに置けるもの

```text
my-site/
├── fus.config.yaml
├── themes/
│   └── fus/
│       ├── theme.yaml          # optional config defaults
│       ├── _layouts/           # base templates
│       ├── _includes/          # partials
│       ├── _data/              # shared data
│       └── static/             # shared CSS, JS, images
├── _layouts/                   # site overrides
├── _includes/
├── _data/
├── static/
└── content/
```

各層は `layouts`、`includes`、`dataDir`、`static` で設定したディレクトリ名を使うので、
名前を変えればテーマにも同じように効きます。

## 解決の順序

| 層 | テーマ | サイト |
| --- | --- | --- |
| レイアウトと include | 先に読み込まれる | 同名ファイルがテーマ版を置き換える |
| `_data` | ベースのツリー | 深くマージして重なる。サイトのキーが勝つ |
| `static/` | 先にコピーされる | 同じパスがテーマのアセットを上書きする |
| 設定 | `theme.yaml` の既定値 | `fus.config.yaml` がキー単位で勝つ |

上書きは拡張子ではなく名前で効きます。サイト側の `base.jinja` はテーマの `base.jinja`
を置き換え、同時に `base` としても使えます。テンプレートは登録前に収集されるので、
上書きは `include` や `extends` の内部でも本当にテーマのソースを置き換えます。

データのマージはキー単位です。テーマの `_data/site.yaml` が `author: Theme` と
`headline: Hello` を持ち、サイト側に `author: Me` だけがある場合、結果は
`author: Me` と `headline: Hello` になります。

テーマのファイルは、`srcDir` がサイトルートでもコンテンツ走査の対象になりません。
レイアウト、include、データファイルのどれかを変えると、次のビルドで全ページが無効に
なります。静的アセットを変えた場合はそのアセットだけが無効になります。

## テーマの設定の既定値

`theme.yaml` は `fus.config.yaml` と同じキーを受け付けます。テーマが動くために必要な
既定値——たいていはレイアウト、permalink の形、テンプレートエンジン——に使います。

```yaml
layout: base
permalink: /blog/:year/:month/:slug/
templateEngine: minijinja
```

サイト側の値が勝ちます。ページの front matter で `layout` を上書きすることもできます。

## 別のテーマを継承する

テーマはコピーせずに別のテーマの上に作れます。`theme.yaml` の `extends` を使い、鎖は
親から子へと読みます。

```yaml
# themes/acme-docs/theme.yaml
extends: base          # themes/base
```

```text
themes/base/           # レイアウト、include、データ、静的アセット
themes/acme-docs/      # base を継承し、1 つの include だけ上書き
```

子が持たないファイルは親から解決され、最も上の祖先の優先度が最も低くなります。
子の `_includes/note.jinja` は親のものを置き換え、親だけが持つレイアウトも見つかります。
`_data` は鎖に沿ってキーごとにマージされ、`static/` は親から順にコピーされます。
各 `theme.yaml` も同じ順で、サイト自身の設定より先にマージされます。

相対パスの `extends`（`..`、`./shared`）はテーマのディレクトリを基準に解決されます。
名前だけならサイトルートの `themes/<name>`、`extends: none` で鎖は終わります。循環は
最初に重複したディレクトリで止まるので、間違った依存グラフが無限に再帰することは
ありません。`fus check` も同じ鎖を読むので、親から継承したレイアウトが見つからないと
報告されることはありません。

## テーマを書く

1. コンテンツはテーマに入れない。文言は `_data/i18n/<code>.yaml` に置き、`strings.*`
   から読む。そうすれば 1 つのテーマがすべての言語に使えます。
2. 内部リンクには `page.base`（言語の接頭辞を持つ）、静的アセットには `page.root`
   （`assetBase` があればそれを持つ）を使う。`/style.css` を決め打ちすると、翻訳された
   ページやプロジェクトページの配信で壊れます。
3. `base` レイアウトを用意し、継承は短く保つ。ページ側で `layout: post` を足せば、
   テーマを変えずに済みます。
4. `_data` はコンテンツではなく設定として扱う。ナビのラベル、ソーシャルリンク、小さな
   既定値は適切です。固定の記事一覧は適切ではありません。
5. テーマはサイトの隣でバージョン管理するか、git submodule として共有する。Fus は
   ローカルのファイルを読み、ビルド時にテーマを取りに行くことはありません。

## チェックとキャッシュ

```bash
fus check --root my-site
fus build --root my-site
```

`check` は両方の層でレイアウトと include を探し、上書き後の親チェーンと include の
対象を検証し、テーマのディレクトリがなければ失敗します。増分キャッシュはテーマの
テンプレートとデータをサイト側と一緒にハッシュするので、テーマを編集してもローカルの
レイアウトを編集したのと同じように再ビルドが走ります。
