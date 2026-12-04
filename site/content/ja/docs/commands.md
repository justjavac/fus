---
title: コマンド
description: build、run、serve、check、init、clean、help、version とそれぞれのオプション。
layout: doc
nav: docs
doc: commands
---
# コマンド

実行ファイル 1 つ、コマンドは 8 つ。`build` が既定なので、引数なしの `fus` はカレント
ディレクトリのサイトをビルドします。

| コマンド | 何をするか |
| --- | --- |
| `build` | ページを描画し、アセットをコピーし、変わったものだけ書き出す |
| `run` | ビルドしてから配信と監視——プレビューへの最短経路 |
| `serve` | `run` と同じ流れ。スクリプト向けの名前 |
| `check` | 設定、レイアウト、include、permalink、下書きを検証する。出力は書かない |
| `init [DIR]` | 動くサンプルサイトの雛形を作る |
| `clean` | 出力ディレクトリと増分キャッシュを削除する |
| `theme eject [DIR]` | 内蔵テーマを `DIR`（既定は `themes/fus`）に書き出す |
| `help [CMD]` | コマンド一覧、または 1 つのコマンドの使い方 |
| `version` | バージョンを表示する |

## オプション

| オプション | 既定値 | 対象 | 意味 |
| --- | --- | --- | --- |
| `--root DIR` | `.` | すべて | サイトのルート |
| `--dest DIR` | 設定の `dest` | build、run、serve、check、clean | 出力ディレクトリの上書き |
| `--config FILE` | `fus.config.yaml` | build、run、serve、check、clean | 設定ファイルの上書き |
| `--port N` | `8000` | run、serve | HTTP の待ち受けポート |
| `--force` | オフ | build、run、serve | 増分キャッシュを無視する |
| `--drafts` | オフ | build、run、serve、check | `draft: true` のページを含める |
| `-q`、`--quiet` | オフ | build | ビルドの要約を出さない |

## build

```bash
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (10 writes, 0 cached)
```

各ページは front matter、本文、レイアウト、共有データツリーに対してハッシュされます。
ハッシュが変わったページだけが描画・書き出しの対象なので、触っていないサイトの再ビルド
はマニフェストの読み込み以外に I/O を行いません。

## run と serve

```bash
fus run --root my-site --port 8000
```

`run` は一度ビルドし、出力ディレクトリで HTTP サーバーを起動して、サイトのルートを
監視します。変更があれば増分ビルドが走ります。

```text
[fus] rebuilt 7 pages in 2 ms
```

監視役は設定上の出力ディレクトリ、`.fus-cache`、`_build` を無視するので、生成物が
ビルドループを起こすことはありません。サイトルート直下の他のディレクトリはコンテンツと
同じように監視されます。コンテンツスキャナがどのパスを飛ばすかは、別の `ignore`
オプションで制御します。

| リクエスト | 返すファイル |
| --- | --- |
| `/` | `_site/index.html` |
| `/docs/` | `_site/docs/index.html` |
| `/style.css` | `_site/style.css` |
| 不明 | `404 Not Found` |

`serve` は同じ実装です。すでに `serve` と書いてあるスクリプトのために名前だけ用意して
います。

## check

```bash
fus check --root my-site
# warning: content/blog/wip.md: draft, excluded unless --drafts is passed
# Checked 7 pages, 2 assets: 0 errors, 1 warnings
```

`check` はビルドと同じスキャナを共有するので、permalink と ignore の規則が実際の
ビルドからずれることはありません。エラーがあれば終了コード 1 を返すため、そのまま
CI の関門として使えます。

## init

```bash
fus init my-site
```

ディレクトリ、設定、レイアウト 2 つ、include、データファイル、Markdown ページ 5 つ、
スタイルシートを作ります。既存のファイルは内容が違うときだけ書き換えるので、`init` は
何度実行しても安全です。

## theme eject

```bash
fus theme eject                  # -> themes/fus/
fus theme eject themes/mine
fus theme eject --force          # 編集済みのファイルも上書きする
```

```text
themes/fus/
├── _layouts/base.jinja
├── _layouts/post.jinja
└── static/style.css
```

ファイルは `layouts` と `static` の指す場所に置かれます。ディスク上のテーマは内蔵テーマより
優先されるので、設定を変えなくても次のビルドからこのコピーが使われます。既にあるファイルは
`--force` を付けない限り残ります。

## clean

```bash
fus clean                 # 出力 + キャッシュ
fus clean --output        # キャッシュは残す
fus clean --cache         # 出力は残す
```

コンテンツのソースには一切触れません。

## 終了コード

成功で `0`、コマンドが失敗したとき、または `check` がエラーを見つけたときは `1`。
