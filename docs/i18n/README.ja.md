# Fus — MoonBit 向け静的サイトジェネレーター

[English](../../README.md) | [简体中文](README.zh-CN.md) | **日本語** | [Français](README.fr.md) | [Deutsch](README.de.md)

Fus は [MoonBit](https://www.moonbitlang.com/) 向けのネイティブ静的サイトジェネレーターです。Markdown、テンプレート、データを単一の実行ファイルでプレーンな HTML に変換します。ビルドパイプラインと開発サーバーは同じコードパスを共有しているため、プレビューした内容がそのまま公開されます。名前はドラゴンの叫び *Fus Ro Dah*（「不屈の力」）に由来します。

**[fus.justjavac.com](https://fus.justjavac.com)** — インストール方法、完全なマニュアル、そして Fus 自身で構築されたプロジェクトサイトです。

## 特長

- **高速** — シングルパスビルド、コンテンツハッシュによるキャッシュ、変更がなければディスクに書き込みません。
- **高機能** — CommonMark + GFM、Jinja2 と Liquid、レイアウト、include、データファイル、コレクション、ページネーション。
- **AI 対応** — `llms.txt` / `llms-full.txt`、構造化メタデータ、エージェントが直接読めるプレーンな静的出力。
- **テーマと多言語** — テーマが既定値を提供し、サイト側で上書きできます。言語ディレクトリと翻訳表は設定から生成されます。
- **組み込み可能** — コアはライブラリで、CLI はその薄いラッパーです。

## インストール

[MoonBit ツールチェーン](https://www.moonbitlang.com/download/)が必要です。Node.js は不要で、Fus はネイティブバイナリ一つで動作します。

```bash
moon install justjavac/fus
```

このコマンドは公開済みパッケージをビルドし、`fus` を `PATH` に追加します。ソースからビルドする場合は次のようにします。

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

`_build/native/release/build/fus.exe` を `PATH` に追加するか、このパスを直接実行してください。

ライブラリとして使う場合は、`moon.pkg` に次の記述を追加します。

```text
// moon.pkg
import {
  "justjavac/fus/api",
}
```

## 使い方

```bash
fus init my-site                       # サイトのひな形を作成
fus theme eject --root my-site         # 任意：テーマのファイルを編集可能にする
fus check --root my-site               # ビルド前に検証する
fus run --root my-site --port 8000     # ビルド、配信、変更の監視
fus build --root my-site               # my-site/_site/ に出力
```

エージェントと CI 向けも同じコマンドです。JSON を返し、失敗時は非 0 で終了し、
サーバーは起動しません。

```bash
fus check --root my-site --json        # 検査結果。エラーなら終了コード 1
fus pages --root my-site --json        # 走査したファイルと除外理由
fus build --root my-site --json        # ページ、書き込み、キャッシュ
fus snapshot --root my-site base.json  # 生成物ごとのハッシュを記録
fus diff --root my-site base.json      # 差分があれば終了コード 1
```

`fus agent-init --root my-site` はこれらの規則を `AGENTS.md` に書き込みます。
`fus init` は新しいサイトで同じことをします。

ページとは、front matter を持つ Markdown ファイルです。

```markdown
---
title: Hello
layout: base
---
# Hello Fus
```

ライブラリとして呼び出す場合：

```mbt nocheck
async fn main {
  let opts = @api.make_options("my-site", None, None, false, false, true)
  let result = @api.build_site(opts)
  println("built \{result.pages} pages")
}
```

## ドキュメント

- [マニュアル](../../site/content/ja/docs/index.md) — コマンド、設定、Markdown、テンプレート、テーマ、多言語、SEO / GEO、AI、パフォーマンス。
- [README.mbt.md](../../README.mbt.md) — MoonBit エコシステム向けのクイックスタート（`moon.mod` の readme）。
- [docs/SKILL.md](../SKILL.md) — エージェント向けの索引。[AGENTS.md](../../AGENTS.md) — メンテナー向けの注意事項。

## ライセンス

[MIT](../../LICENSE)
