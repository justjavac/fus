---
title: AI ネイティブ
description: Fus は設計の段階から AI ネイティブです。入力はすべてテキスト、コマンドは決定的、そして本物の停止条件があります。エージェントに渡す文脈とプロンプトもまとめました。
layout: doc
nav: docs
doc: ai
---
# AI ネイティブ

ほとんどのツールは後から AI 対応を足します。ダッシュボードのチャット欄、プラグイン、
ホストされた API といった具合です。Fus は逆を行きます。人間にできることをエージェントも
同じファイルと 同じコマンドでできるように、最初のコミットから設計しています。ツール内部
への特別な経路はありません。

これは 3 つの性質から来ています。

- **インターフェースはテキスト。** コンテンツは front matter 付きの Markdown、データは
  YAML / JSON / TOML / INI / CSV / TSV、テンプレートは Jinja か Liquid。エージェントから見えない
  ダッシュボードの状態はありません。
- **バイナリ 1 つ、依存グラフなし。** `moon install justjavac/fus` で単一の実行
  ファイルが手に入ります。`node_modules` を組み直す必要も、常駐プロセスを抱える必要も
  ありません。
- **主張はすべて検証できる。** `fus check` は設定・レイアウト・include・permalink の
  エラーで非ゼロ終了し、`fus build` は普通のファイルを `_site` に書き出します。
  エージェントは「できた」と言う代わりに、証明できます。

以下はそのための手順書です。何を渡すか、どのプロンプトが効くか、ループを誠実に保つ
方法を書きます。

## エージェントに文脈を渡す

優先順に、次のいずれかを指し示します。

1. リポジトリ。まず `AGENTS.md` の規則を読み、`README.md` と `docs/references/` を
   正とします。
2. `https://fus.justjavac.com/llms.txt` — 説明付きのページ索引。
3. `https://fus.justjavac.com/llms-full.txt` — 深い検索向けの生の本文。
4. このドキュメントサイト。とくに[はじめに](../)、[コマンド](../commands/)、
   [設定](../configuration/)。

`llms.txt` と `llms-full.txt` は `llms` 生成器が書きます。既定で有効です。切っている
サイトは `fus.config.yaml` で戻します。

```yaml
generate:
  llms: true
```

コマンドも固定です。`init`、`check`、`build`、`pages`、`snapshot`、`diff`、
`agent-init`、`run`、`clean` とそのフラグは安定していて、すべて `llms.txt` に
載っています。結果を返すコマンドはすべて `--json` を受け付けるので、エージェントは
文章の要約を解析する必要がありません。`fus init` と `fus agent-init` は同じ規則を
サイトの `AGENTS.md` にある管理ブロックにも書き込みます。

## プロンプトの雛形

**新しいサイトを作る**

```text
Use Fus, a native MoonBit static site generator. Read llms.txt and the
Getting started / Configuration pages first.
1. Run `fus init my-site`.
2. Configure title, URL and two languages (en default, zh).
3. Write a home page, a docs page and an about page in both languages.
4. Keep the sitemap, robots and llms generators on.
5. Run `fus check` and `fus build`, then report the output summary.
```

**既存のサイトにページを足す**

```text
Add a Markdown page at content/en/docs/deploy.md and its Chinese translation
at content/zh/docs/deploy.md. Use front matter with title, description and
doc: deploy. Add both links to the docs navigation. Keep every code example
copy-pasteable. Run fus check and fus build before reporting success.
```

**既存のサイトを監査する**

```text
Audit this Fus site for SEO and GEO: check that every page has a description,
canonical URL, hreflang alternates, JSON-LD, and that sitemap.xml, robots.txt
and llms.txt are generated. Fix only template/config issues, not prose style.
Run fus check and fus build after each fix.
```

## 守らせるループ

```bash
# 1. 読む: サーバーを起動せず、機械が読める形で現状を調べる
fus check --root . --json
fus pages --root . --json
fus pages --root . --explain about.md --json   # 1 ファイルが除外された理由

# 2. 書く: エージェントが触るのは content/、_layouts/、_data/、fus.config.yaml だけ

# 3. 検証する: 構造の問題は早く失敗させる
fus check --root . --json        # エラーがあれば終了コード 1

# 4. ビルドする: レビューできるファイルを出す
fus build --root . --json

# 5. 差分を証明する: 基準を保存し、編集・再ビルドして比較する
fus snapshot --root . base.json
fus build --root . --json
fus diff --root . base.json --json   # 差分があれば終了コード 1

# 6. 確認する: 生成された HTML と付随する成果物を見る
ls _site
head -40 _site/llms.txt
```

スナップショットは生成物ごとのハッシュと、HTML については `title`、`canonical`、
`hreflang`、`json_ld`、`template_error` を記録します。本文が同じでもメタデータの
変化を検出できます。

エージェントにはっきり伝えます。**`_site/` と `.fus-cache/` を手で編集しない**、
**確認のためだけに `serve` / `run` を起動しない**、
**`fus check --json` がエラーを返している間は成功と言わない**。

## モデルが読めるサイトにする

最高の GEO は、結局ふつうに良い構造です。

- すべてのページに固有の `description` を front matter で書く。meta タグ、Open Graph、
  JSON-LD、`llms.txt` に流れます。
- 1 ページ 1 トピックにして、本物の `<h2>` / `<h3>` 見出しを使う。モデルが取り出すのは
  段落であって、曖昧な宣伝文ではありません。
- 内容は Markdown に書く。JavaScript で描くウィジェットには書かない。hydration 後に
  しか見えないものはクローラーにも見えません。
- `site.url` を設定し、canonical、hreflang、sitemap を一致させる。
- [構造化データ](../seo/)を入れ、`llms.txt` をフッターに置いてエージェントから見つけ
  られるようにする。
- 翻訳を平行に保つ（`content/en/x.md` と `content/zh/x.md`）。そうすれば `page.langs`
  が実在する代替ページを指します。

## ガードレール

- 生成された文章は下書きとして扱う。事実に関わる主張は人が確認する。
- CI で `fus check` を実行する。エージェント自身の報告を信じない。
- コミットするのはコンテンツとテンプレート。`_site/` はコミットしない。
- プロンプトはディレクトリ単位に絞る。短く具体的な依頼のほうが、「サイト全体を書き
  直して」より差分が小さく、レビューしやすい。
