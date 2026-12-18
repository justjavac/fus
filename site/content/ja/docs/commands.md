---
title: コマンド
description: build、run、serve、check、init、clean、help、version とそれぞれのオプション。
layout: doc
nav: docs
doc: commands
---
# コマンド

実行ファイルは 1 つ、コマンド表も 1 つ。`build` が既定なので、引数なしの `fus` は
カレントディレクトリのサイトをビルドします。

| コマンド | 何をするか |
| --- | --- |
| `build` | ページを描画し、アセットをコピーし、変わったものだけ書き出す |
| `run` | ビルドしてから配信と監視——プレビューへの最短経路 |
| `serve` | `run` と同じ流れ。スクリプト向けの名前 |
| `check` | 設定、レイアウト、include、リンク、テンプレートを検証する。メモリ上で描画し、ファイルは書かない |
| `pages` | スキャンされたページ、URL、スキップ理由を一覧する |
| `snapshot [FILE]` | 生成物のハッシュを記録して後で比較する |
| `diff [BASELINE]` | スナップショットと比較し、差分があれば終了コード 1 |
| `init [DIR]` | 動くサンプルサイトの雛形を作る |
| `agent-init` | `AGENTS.md` の管理ブロックを挿入・更新する |
| `theme eject [DIR]` | 内蔵テーマを編集できるファイルとして書き出す |
| `clean` | 出力ディレクトリと増分キャッシュを削除する |
| `help [CMD]` | コマンド一覧、または 1 つのコマンドの使い方 |
| `version` | バージョンを表示する。`--json` は `{ command, ok, version }` を出力する |

## オプション

| オプション | 既定値 | 対象 | 意味 |
| --- | --- | --- | --- |
| `--root DIR` | `.` | すべて | サイトのルート |
| `--dest DIR` | 設定の `dest` | build、run、serve、check、clean | 出力ディレクトリの上書き |
| `--config FILE` | `fus.config.yaml` | build、run、serve、check、clean | 設定ファイルの上書き |
| `--port N` | `8000` | run、serve | HTTP の待ち受けポート |
| `--explain PATH` | オフ | pages | 全件ではなく、`srcDir` からの相対パス 1 つを説明する |
| `--json` | オフ | build、check、version、clean、init、agent-init、pages、snapshot、diff、theme eject | stdout に 1 行の JSON を出す |
| `--force` | オフ | build、run、serve、init | 増分キャッシュを無視する。`init` では既存サイトを上書きする |
| `--drafts` | オフ | build、run、serve、check | `draft: true` のページを含める |
| `--no-render` | オフ | check | メモリ上の描画を省略し、構造検査だけを行う |
| `--cache`、`--output` | 両方削除 | clean | 片側だけ削除する。`--cache` は出力を残し、`--output` はキャッシュを残す |
| `-q`、`--quiet` | オフ | build | ビルドの要約を出さない |

## build

```bash
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (10 writes, 0 cached)
fus build --root my-site --json
# {"command":"build","ok":true,"pages":7,"generated":1,"assets":2,"writes":0,"cached":10,"elapsed_ms":3,"warnings":[],"template_errors":[]}
```

各ページは front matter、本文、レイアウト、共有データツリーに対してハッシュされます。
ハッシュが変わったページだけが描画・書き出しの対象なので、触っていないサイトの再ビルド
はマニフェストの読み込み以外に I/O を行いません。

`assets` はサイトが持つべきファイル数（サイトの `static/`、テーマの静的ファイル、
組み込みスタイルシート）なので、キャッシュ済みの再ビルドでも変わりません。
今回何をしたかは `writes` を見ます。`check --json` も同じ数を返します。

`FUS_DEBUG=1` は各段階を所要時間付きで出力します。「ビルドが遅い」から
「どのコードを見るか」へ最短で行くためのラベルです。

```text
config loaded → loading layouts → loading data → computing cache →
rendering pages → pagination → assets → alternate outputs → generators →
removing stale outputs → writing manifest
```

## run と serve

```bash
fus run --root my-site --port 8000
```

`run` は一度ビルドし、出力ディレクトリで HTTP サーバーを起動して、サイトのルートを
監視します。イベントのまとまりは、まず何をするかを判定してから動きます。

```text
[fus] rebuilt 7 pages in 2 ms
[fus] copied 1 asset(s); no rebuild needed
```

出力に届かない変更——エディタのスワップファイル、`.git` の索引、`node_modules`——では
何もしません。静的ファイルの変更はそのファイルだけを出力パスへコピーします。
`assetHash` か `imageDimensions` が有効なら、ページがファイル名や固有サイズを参照する
ため通常のビルドに戻ります。それ以外の変更は増分キャッシュのビルドです。

監視役は設定上の出力ディレクトリ、`.fus-cache`、`_build`、`node_modules`、`.git`、
`.hg`、`.svn` を無視します。コンテンツスキャナがどのパスを飛ばすかは、別の `ignore`
オプションで制御します。

| リクエスト | 返すファイル |
| --- | --- |
| `/` | `_site/index.html` |
| `/docs/` | `_site/docs/index.html` |
| `/style.<hash>.css` | `_site/style.<hash>.css` |
| 不明 | `404 Not Found` |

`serve` は同じ実装です。すでに `serve` と書いてあるスクリプトのために名前だけ用意して
います。

## check

```bash
fus check --root my-site
# warning: content/blog/wip.md: draft, excluded unless --drafts is passed
# Checked 7 pages, 2 assets: 0 errors, 1 warnings
fus check --root my-site --json
# {"command":"check","ok":true,"errors":0,"warnings":1,"pages":7,"assets":2,"issues":[{"level":"warning","message":"..."}]}
```

`check` はビルドと同じスキャナを共有するので、permalink と ignore の規則が実際の
ビルドからずれることはありません。Markdown と HTML の内部リンク切れも検出し、
コード例と外部 URL は無視します。エラーがあれば終了コード 1 を返すため、そのまま
CI の関門として使えます。

コンパイルに失敗したテンプレートは例外を出しません。エンジンは
`<!-- template error -->` というコメントをページに書き込み、ビルドは警告だけを出して
そのまま出力します。そこで `check` はさらに、サイトをメモリ上で 1 回描画します。
同じデータ、同じコレクション、同じエンジンを使い、書き込みだけを行いません。
書き出されるものは何もなく、`_site` も `.fus-cache` も作られず、削除もされません。
この描画のため `check` の所要時間はキャッシュなしのビルドと同程度になります。`--no-render` を付ければ
構造検査だけの速いモードになります。

## エージェント向けコマンド

`pages`、`snapshot`、`diff` は開発サーバーを起動せずにビルドを検査します。
3 つとも `--json` に対応し、`pages --explain PATH` は 1 つのファイルが採用・除外された
設定の根拠も返します。

```bash
fus pages --root my-site --json
fus pages --root my-site --explain drafts/wip.md --json
fus snapshot --root my-site base.json
fus diff --root my-site base.json --json
```

スナップショットは生成物ごとのハッシュと、HTML の `title`、`canonical`、
`hreflang`、`json_ld`、`template_error` を記録します。パスはカレントディレクトリ
基準です。`diff` は追加・削除・変更があれば終了コード 1 を返すので、エージェントと
CI の両方が変更の結果を証明できます。`--json` ではハッシュ付きの 3 つの配列、
なしでは差分のあったファイルごとに 1 行と、現在の出力を新しい基準として受け入れる
`snapshot` コマンドを出力します。

`--explain` のパスは `srcDir` からの相対です（`drafts/wip.md` であり、
`content/drafts/wip.md` ではありません）。どのファイルにも一致しない場合は
空のリストではなく終了コード 1 を返します。「ファイルが存在しない」と
「除外されたファイルがない」は別の答えだからです。

`fus agent-init --root my-site` はこれらの規則を `AGENTS.md` の管理ブロックに
書き込みます。`fus init` も新しいサイトに同じブロックを入れます。`BEGIN`/`END`
の外側にある文章は変更しません。

## init

```bash
fus init my-site
```

ディレクトリ、設定、`AGENTS.md`、レイアウトのスロット 1 つ（`_layouts/head.jinja`）、include、
データファイル、Markdown ページ 5 つを作ります。サイトは内蔵テーマで描画されるため、
最初から文書の骨格、スタイルシート、SEO タグが揃います。このスロットは、骨格全体を
置き換えずに一部だけ足す方法を示します。既存のサイトは `--force` を渡さない限り保持され、
`--force` を渡した場合も内容が違うファイルだけが書き換えられます。

## theme eject

```bash
fus theme eject            # themes/fus に書き出す
fus theme eject my-theme   # my-theme に書き出す
```

バイナリに組み込まれたテーマを `DIR`（既定は `themes/fus`）に書き出します：
`_layouts/base.jinja`、`post.jinja`、`head.jinja`、include のスロット 4 つ、
`static/style.css`、`README.md`。これはリンクではなくコピーです。Fus は組み込み
テーマを改良し続けますが、このファイル群は追随しません。更新時は空のディレクトリに
eject して `diff -r` で比べてください。`DIR` が空でない場合はそのまま残し、`--force`
を付けたときだけ上書きします。

## clean

```bash
fus clean                 # 出力 + キャッシュ
fus clean --output        # キャッシュは残す
fus clean --cache         # 出力は残す
```

コンテンツのソースには一切触れません。`dest` がサイトルートやソースディレクトリを指す場合は拒否されます。

## 終了コード

成功で `0`、コマンドが失敗したとき、または `check` がエラーを見つけたときは `1`。
`fus help` に存在しないコマンドを渡した場合も失敗です。スクリプト内の打ち間違いが
成功に見えないようにするためです。
