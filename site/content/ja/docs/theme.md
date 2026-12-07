---
title: テーマ
description: レイアウト、include、データ、静的アセットをサイト間で使い回す。テーマの解決順、サイト側の上書き、テーマの書き方。
layout: doc
nav: docs
doc: theme
---
# テーマ

テーマは既定値を集めたディレクトリです。Fus はテーマを先に、サイトを次に読み込むので、
サイト側にあるものすべてが優先されます。プラグイン登録も、パッケージのインストールも、
実行時処理もありません。テーマはディスク上のファイルにすぎません。

このサイトもテーマを使っています。`themes/fus/_layouts/base.jinja` と
`themes/fus/_includes/header.jinja` はテーマから来ており、ページ本文、ドキュメントの
ナビゲーション、フッター、スタイルシートはサイト側にあります。

すぐ使える出発点は[テーマギャラリー]({{ page.base | safe }}/themes/)にあります。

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
