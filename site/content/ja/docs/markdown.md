---
title: Markdown とハイライト
description: レンダラーが対応する範囲、見出しアンカーの仕組み、ハイライトされたブロックが吐く CSS クラス。
layout: doc
nav: docs
doc: markdown
---
# Markdown とハイライト

`render_markdown` は `moonbit-community/cmark`（CommonMark + GFM）を包み、見出し
アンカーとシンタックスハイライトを足します。生の HTML はそのまま通します。ページ本文は
信頼できるコンテンツだからです。

## 対応する構文

- ATX と setext の見出し。すべての見出しに `id` が付く
- フェンス付きコードブロックとインデント付きコードブロック
- 配置指定のある GFM テーブル、タスクリスト、打ち消し線
- 順序付き・順序なし・入れ子のリスト、引用、水平線、強制改行
- インラインの強調、strong、コード、リンク、画像、参照リンク

重複した見出しには数値の接尾辞が付きます。多くの静的サイトジェネレーターと同じく
`intro`、`intro-2`、`intro-3` となります。

## コードのハイライト

フェンスのタグを書くだけです。Fus がブロックをトークン化して `hl-*` クラスを出力
します。JavaScript も、インラインの色も、バイナリに焼き込まれたテーマもありません。

```moonbit
/// Build the site.
pub async fn build_site(options : BuildOptions) -> BuildResult {
  let cfg = @config.load_config(options.root, options.config, options.dest)
  println("built \{cfg.dest}")
  BuildResult::{ pages: 1 }
}
```

| クラス | トークン |
| --- | --- |
| `hl-kw` | キーワード（`fn`、`let`、`if`、`const`） |
| `hl-str` | 文字列と文字リテラル |
| `hl-num` | 数値 |
| `hl-com` | コメント |
| `hl-fn` | 関数名（`(` が続く識別子） |
| `hl-typ` | 大文字で始まる識別子、名前空間 |
| `hl-attr` | データファイルのキー、HTML 属性 |
| `hl-tag` | HTML / XML のタグ名 |
| `hl-op` | 演算子 |

対応するフェンスタグ: `moonbit`、`rust`、`javascript` / `typescript`、`python`、`go`、
`c` / `cpp`、`bash` / `sh`、`json`、`yaml` / `toml` / `ini`、`css`、そして
`html` / `xml` / `svg`。未知のタグはエスケープして span なしで出力するので、コードが
失われることはありません。

スタイルシートで一度だけクラスを定義します。

```css
pre { background: #0b0c0e; padding: 16px 18px; border-radius: 8px; }
.hl-kw { color: #ff7b72; }
.hl-str { color: #a5d6ff; }
.hl-com { color: #8b949e; font-style: italic; }
```

## テンプレートが先に走る

ページ本文は Markdown に渡る前にテンプレートエンジンで描画されます。だからループで
リスト項目やテーブル行を生成し、Markdown に本物のブロックとして解釈させられます。

{% raw %}
```jinja
{% for tag in page.tags %}
- {{ tag }}
{% endfor %}
```
{% endraw %}

## アンカーとリンク

すべての見出しに安定したスラッグが付くので、`[設定](../configuration/#plugins)` は
追加の設定なしで機能します。スラッグは小文字化され、非 ASCII 文字は残るので日本語の
見出しも読め、重複は排除されます。

## タスクとテーブル

| 機能 | 構文 | 出力 |
| --- | --- | --- |
| テーブル | `\| a \| b \|` | 配置指定付きの `<table>` |
| タスクリスト | `- [x] done` | `<input type="checkbox" checked>` |
| 打ち消し線 | `~~gone~~` | `<del>gone</del>` |
