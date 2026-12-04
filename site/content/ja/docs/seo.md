---
title: SEO と GEO
description: Fus が検索エンジンと生成エンジンに向けて何を出すのか、canonical URL、構造化データ、sitemap、robots、llms.txt をどう設定するか。
layout: doc
nav: docs
doc: seo
---
# SEO と GEO

Fus は発見可能性を実行時に後付けしません。ページを描画するその同じビルドが、クローラー
や検索ツールが見るメタデータも書き出します。

## ビルドが出すもの

| 出力 | 元 | 用途 |
| --- | --- | --- |
| `canonical` リンク | `site.url` + `page.url` | ページごとに 1 つの正規 URL |
| `hreflang` リンク | `page.langs` | 言語ごとの代替版 |
| Open Graph / Twitter タグ | `page.title`、`page.description`、`site.title` | リンクのプレビュー |
| JSON-LD ブロック | ページの front matter と種類 | 検索と GEO のための構造化データ |
| `sitemap.xml` | `sitemap` プラグイン | `lastmod` 付きのクロール可能な URL 一覧 |
| `robots.txt` | `robots` プラグイン | クロール方針と sitemap の場所 |
| `llms.txt`、`llms-full.txt` | `llms` プラグイン | LLM 向けの索引と生の本文 |

最初の 4 行はパイプラインではなくテーマが `<head>` に書きます。内蔵テーマは `title`、
`description`、`canonical`、実際に翻訳がある場合の `hreflang`（`x-default` を含む）、
Open Graph と Twitter のタグ、そして JSON-LD ブロックを出力します。値はすべて
`page.*` と `site.*` から作るので、独自レイアウトのないサイトでもそのまま入ります。
`base` を置き換えた時点で `<head>` はすべて自分の責任です。

置き換えた `base` で同じ規則を書き直す必要はありません。ビルドが一度だけ解決し、
`page.seo` としてレイアウトに渡します——`title`、`description`、`canonical`、
`og_type`、`og_title`、`og_locale`、`json_ld`、`alternates`。`fus theme eject` が
書く `base.jinja` も同じタグを出力します。空文字は「利用できない」の意味で、
`site.url` がないと `canonical` と `json_ld` は空になります。

ファイル出力は `fus.config.yaml` で有効にします。

```yaml
site:
  title: My Site
  description: A clear description of the whole site
  url: https://example.com

plugins: [sitemap, robots, llms]
```

`site.url` は実際に配信しているオリジンである必要があります。canonical URL、hreflang
リンク、sitemap の項目、`llms.txt` の接頭辞になります。

### ジェネレーターの出力を書き換える

各プラグインにはテンプレート名があります。`_includes` に同じ名前のファイルを置くと出力
ファイル全体が置き換わり、拡張子がエンジンを決めます。

| プラグイン | テンプレート | 出力 |
| --- | --- | --- |
| `sitemap` | `sitemap` | `sitemap.xml` |
| `rss` / `feed` | `rss` | `feed.xml` |
| `robots` | `robots` | `robots.txt` |
| `llms` | `llms`、`llms-full` | `llms.txt`、`llms-full.txt` |

テンプレートは `site`、`base`、`pages` を受け取ります。各ページは `url`、`link`（絶対
URL）、`title`、`date`、`description` を持ち、`llms-full` の項目には `body`（生の
Markdown）が加わります。XML では `{{ page.link | safe }}` と書いてください。テンプレー
トは HTML 用にエスケープされ、`/` が `&#x2f;` になるためです。

```jinja
{# _includes/sitemap.jinja #}
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
{% for page in pages %}  <url><loc>{{ page.link | safe }}</loc></url>
{% endfor %}</urlset>
```

テンプレートがあるのにプラグインが有効でない場合、`fus check` が警告します。黙っていると
「効いていない」ように見えるためです。

## ページ側の入力

すべてのページが自分の `description` を持つべきです。meta タグ、Open Graph、JSON-LD、
`llms.txt` で使われるので、1 文が 4 つの仕事をします。

```yaml
---
title: Deploy a Fus site
description: Build _site with one command and upload plain files to any static host.
doc: deploy
---
```

記事の日付は JSON-LD の `datePublished` にも入ります。

```yaml
---
title: Introducing Fus
description: Why a native build tool changes the workflow.
date: 2026-12-01
---
```

## 構造化データ

内蔵テーマはページの形から種類を選び、ブロックを 1 つだけ書きます。言語のルートは
`WebSite`、`date` のあるページは `BlogPosting`、ページ送りの一覧は `CollectionPage`、
それ以外は `WebPage` です。記事はおおよそ次のようになります。

```json
{"@context":"https://schema.org","@type":"BlogPosting","name":"Introducing Fus","description":"Why a native build tool changes the workflow.","url":"https://example.com/blog/introducing-fus/","inLanguage":"en","headline":"Introducing Fus","datePublished":"2026-12-01"}
```

`name` はページのタイトル（`タイトル · サイト` の文書タイトルではありません）、`url` は
canonical URL、`datePublished` は日付のあるページだけに入ります。`<`、`>`、`&` は
`\u003c`、`\u003e`、`\u0026` として書かれるため、
タイトルに `</script>` が入っていてもブロックを閉じることはできません。それ以外の値は
そのままです。

公式サイトは `base` を置き換え、`TechArticle`、`AboutPage`、著者、発行者を追加して
います。それはテーマのコードであり Fus の機能ではありません。シェルを置き換えれば、
このブロックも一緒に置き換わります。

## GEO: 索引されるだけでなく引用される

生成エンジンは抽出できて出典を示せる文章を探します。具体的には:

- **`llms.txt` を公開する。** `llms` プラグインが Documentation、Blog、Pages に分けた
  短い索引を、1 行の説明付きで書きます。`llms-full.txt` には生の Markdown 本文が入り、
  より深い検索に使えます。
- **本物の見出しを使う。** 1 ページ 1 トピック、`<h1>` の後に `<h2>` / `<h3>`。Fus は
  見出し ID を自動で付けるので、各節はリンクできます。
- **コンテンツを JavaScript に隠さない。** クローラーもエージェントも、ビルドが生成した
  HTML を読みます。クライアント側でしか出ない文字は見えません。
- **一貫させる。** canonical + hreflang + sitemap + 平行な翻訳が、どの URL が正規なのか
  をモデルに伝えます。
- **日付と著者を残す。** `datePublished` と JSON-LD の著者は、記事の帰属に役立ちます。
- **索引を見つけられるようにする。** 公式サイトはフッターと各ページの
  `<link rel="alternate">` から `llms.txt` を指しています。

## 公開前のチェックリスト

```bash
fus check --root .
fus build --root .
grep -c '<loc>' _site/sitemap.xml
head -20 _site/llms.txt
```

そのうえで描画されたページを 1 つ開いて確認します。canonical が 1 つ、言語ごとに
`hreflang` が 1 つ、空でない description、妥当な JSON-LD ブロック。これらを保ち続ける
エージェントの流れは [AI ネイティブ](../ai/) を参照してください。
