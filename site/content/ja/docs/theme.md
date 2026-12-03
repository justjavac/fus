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

## テーマを有効にする

```yaml
theme: fus
```

名前だけを書くと `themes/<name>` に解決されます。スラッシュを含む値、または `.` や `/`
で始まる値は、サイトルートからの相対パスとして扱われます。

```yaml
theme: ../shared/themes/blog
```

ディレクトリは存在している必要があります。なければ `fus check` がエラーを出します。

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
