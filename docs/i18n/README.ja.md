# Fus — MoonBit 向け静的サイトジェネレーター

[English](../../README.md) | [简体中文](README.zh-CN.md) | **日本語** | [Français](README.fr.md) | [Deutsch](README.de.md)

Fus は [MoonBit](https://www.moonbitlang.com/) 向けのネイティブ静的サイトジェネレーターです。Markdown、テンプレート、データを単一の実行ファイルでプレーンな HTML に変換します。ビルドパイプラインと開発サーバーは同じコードパスを共有しているため、プレビューした内容がそのまま公開されます。名前はドラゴンの叫び *Fus Ro Dah*（「不屈の力」）に由来します。

**[fus.justjavac.com](https://fus.justjavac.com)** — インストール方法、完全なマニュアル、そして Fus 自身で構築されたプロジェクトサイトです。

## エージェント向けガイド

Fus サイトを扱うエージェントにとって、このセクションが契約です。必要なコマンドはすべて非対話で、JSON を返し、サーバーを起動しません。

**インストールと最初に読むもの。** Node.js 不要のネイティブバイナリ一つ：

```bash
moon install justjavac/fus
```

チェックアウトから実行する場合は、下の `fus` を `moon run src --` に置き換えてください。

- まず [docs/SKILL.md](../SKILL.md) を読んでください。CLI マニュアルの索引で、[コマンド](../references/commands.md)と[設定](../references/configuration.md)の章が正典です。オプション名や設定キーを推測しないでください。不明なオプションは終了コード 1 になり、不明な設定キーは黙って無視されます。
- 任意：`npx skills add justjavac/fus --skill fus` でマニュアルをスキルとしてインストールできます。
- Fus 自体を変更するためのスキルは [skills/](../../skills/) にあります。

**サイトにルールを書き込む。** `fus agent-init --root my-site` は、サイトの `AGENTS.md` にある `<!-- BEGIN FUS AGENTS -->` と `<!-- END FUS AGENTS -->` の間の管理ブロックを挿入または更新します。マーカー外のテキストはそのまま残し、片方のマーカーしかないファイルは拒否します。`fus init` は新しいサイトで同じことをします。

**作業ループ。**

1. **入力を確認。** `fus pages --root my-site --explain path.md --json` は、そのソースファイルが走査されるか、されない場合はその理由を返します。パスは `srcDir` からの相対で、一致するファイルがなければ終了コード 1 です。
2. **ソースだけを編集** — `content/`、`_layouts/`、`_includes/`、`_data/`、`static/`、`fus.config.yaml`。`_site/` と `.fus-cache/` は手で編集せず、リセットには `fus clean` を使います（`dest` がサイトルートやソースディレクトリを指す場合は拒否します）。
3. **検証。** `fus check --root my-site --json` はエラーがあれば終了コード 1 で、何も書き込みません。サイトをメモリ上でレンダリングするので、構造チェックだけなら `--no-render` を付けます（テンプレートエラーは検出できません）。
4. **ビルド。** `fus build --root my-site --json` は件数と書き込みを報告します。`0 writes, N cached` は成功の意味で、何も実行されなかったわけではありません。信頼できるテンプレートのゲートは `check` です。`build` はその実行でレンダリングしたページのテンプレートエラーだけを報告します。
5. **変更を証明。** 変更前に `fus snapshot --root my-site base.json`、変更後に `fus diff --root my-site base.json` を実行します。ファイルの追加・削除・変更があれば `diff` は終了コード 1 です。スナップショットのパスはサイトルートではなく現在のディレクトリ基準で、ファイルを渡さない `diff` は `.fus-snapshot.json` を読みます。

ビルド結果を調べるために `fus serve` や `fus run` を起動しないでください。サーバーでブロックします。`pages`、`check`、`build` はサーバーなしで答えます。

**JSON 契約。** `check`、`build`、`pages`、`snapshot`、`diff`、`init`、`agent-init`、`clean`、`theme eject`、`version` が `--json` を受け付けます。stdout に単一のコンパクトな JSON オブジェクトを出し、終了コードは `--json` なしと同じです。失敗は `{"command":"pages","ok":false,"error":"..."}` の形に統一されています。警告でコマンドが失敗することはありません。

```json
{"command":"check","ok":true,"errors":0,"warnings":0,"pages":5,"assets":1,"issues":[]}
{"command":"build","ok":true,"pages":5,"generated":1,"assets":1,"writes":0,"cached":7,"elapsed_ms":8,"warnings":[],"template_errors":[]}
```

| コマンド | 答える問い | `command` と `ok` 以外の JSON フィールド | 終了コード 1 になる条件 |
| --- | --- | --- | --- |
| `check` | サイトは有効か？ | `errors`、`warnings`、`pages`、`assets`、`issues`（`{level, message}`） | エラーが一つでもある |
| `pages` | 各ファイルは走査されたか？されない理由は？ | `root`、`count`、`pages`（`src`、`path`、`dest`、`url`、`lang`、`collection`、`page`、`skip`、`reason`、`reasons`）。`--explain` 時は `explain`、`found`、`config` も | `--explain` に一致するファイルがない |
| `build` | ビルドは何をしたか？ | `pages`、`generated`、`assets`、`writes`、`cached`、`elapsed_ms`、`warnings`、`template_errors` | 設定が欠落、空、または解析不能 |
| `snapshot` | 現在の出力は何か？ | 表示時：`root`、`dest`、`count`、`files`（`path`、`hash`、HTML の `meta` に `title`、`canonical`、`hreflang`、`json_ld`、`template_error`）。ファイル書き出し時：`path`、`count` | 出力がまだない（先に `build`） |
| `diff` | ベースラインから何が変わったか？ | `baseline`、`added`、`removed`、`changed`（`path`、`before`、`after`） | 追加・削除・変更が一つでもある |

`init` と `theme eject` は `--force` なしで既存の対象を残すとき終了コード 1、`clean` は危険な `dest` を拒否するとき終了コード 1、`version` は常に終了コード 0 です。

**ソースと生成物。** 編集するのは `content/`、`_layouts/`、`_includes/`、`_data/`、`static/`、`fus.config.yaml` です。`_site/`、`.fus-cache/`、`AGENTS.md` の管理ブロックは Fus の所有物として扱ってください。`fus clean` が前の二つを削除し、`fus agent-init` が管理ブロックを更新します。

## 特長

- **高速** — シングルパスビルド、コンテンツハッシュによるキャッシュ、変更がなければディスクに書き込みません。
- **高機能** — CommonMark + GFM、Jinja2 と Liquid、レイアウト、include、データファイル、コレクション、ページネーション。
- **AI 対応** — すべてのコマンドに `--json` 形式があり、`fus agent-init` がサイトのルールを `AGENTS.md` に書き込み、出力には `llms.txt` / `llms-full.txt` が付きます。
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
