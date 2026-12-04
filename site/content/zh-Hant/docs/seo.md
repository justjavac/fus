---
title: SEO 與 GEO
description: Fus 為搜尋引擎與生成式引擎輸出什麼，以及如何設定 canonical URL、結構化資料、sitemap、robots 與 llms.txt。
layout: doc
nav: docs
doc: seo
---
# SEO 與 GEO

Fus 不在執行時期才把探索性資訊掛上網站。轉譯你頁面的同一次建置，也順手寫出爬蟲與檢索
工具要看的介資料。

## 建置會輸出什麼

| 產物 | 來源 | 用途 |
| --- | --- | --- |
| `canonical` 連結 | `site.url` + `page.url` | 每個頁面一個標準 URL |
| `hreflang` 連結 | `page.langs` | 語言替代版本 |
| Open Graph / Twitter 標籤 | `page.title`、`page.description`、`site.title` | 連結預覽 |
| JSON-LD 區塊 | 頁面 front matter 與類型 | 給搜尋與 GEO 的結構化資料 |
| `sitemap.xml` | `sitemap` 外掛 | 可爬取的 URL 清單，含 `lastmod` |
| `robots.txt` | `robots` 外掛 | 爬取政策與 sitemap 位置 |
| `llms.txt`、`llms-full.txt` | `llms` 外掛 | 適合 LLM 的索引與原始正文 |

前四列由主題寫進 `<head>`，不是建置管線：內建主題輸出 `title`、`description`、
`canonical`、每個真實譯文一則 `hreflang`（外加 `x-default`）、Open Graph 與 Twitter
標籤，以及一個 JSON-LD 區塊——資料全部來自 `page.*` 與 `site.*`，所以沒有任何版面的
網站也能取得。一旦替換 `base`，整個 `<head>` 就由你負責。

替換版面不必重寫這些規則。建置只解析一次，並以 `page.seo` 交給版面——`title`、
`description`、`canonical`、`og_type`、`og_title`、`og_locale`、`json_ld` 與
`alternates`——所以自訂的 `base.jinja`（包括 `fus theme eject` 產生的副本）輸出的是
同一份標籤。空字串表示「取不到」：沒設定 `site.url` 時，`canonical` 與 `json_ld`
都是空的。

在 `fus.config.yaml` 中啟用檔案產物：

```yaml
site:
  title: My Site
  description: A clear description of the whole site
  url: https://example.com

plugins: [sitemap, robots, llms]
```

`site.url` 必須是實際部署的來源。它會成為 canonical URL、hreflang 連結、sitemap 項目
與 `llms.txt` 的前綴。

### 改寫生成器輸出

三個外掛都接受整份覆蓋：在 `_includes` 放一個同名樣板即可，副檔名決定引擎。

| 外掛 | 樣板名 | 產物 |
| --- | --- | --- |
| `sitemap` | `sitemap` | `sitemap.xml` |
| `rss` / `feed` | `rss` | `feed.xml` |
| `robots` | `robots` | `robots.txt` |
| `llms` | `llms`、`llms-full` | `llms.txt`、`llms-full.txt` |

樣板拿到 `site`、`base` 與 `pages`：每個頁面有 `url`、`link`（絕對位址）、`title`、
`date`、`description`，`llms-full` 的項目還帶 `body`（原始 Markdown）。XML 裡寫
`{{ page.link | safe }}`——樣板按 HTML 轉義，會把 `/` 寫成 `&#x2f;`。

```jinja
{# _includes/sitemap.jinja #}
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
{% for page in pages %}  <url><loc>{{ page.link | safe }}</loc></url>
{% endfor %}</urlset>
```

`fus check` 會提示「樣板存在但外掛沒啟用」——否則那份檔案看起來像是沒生效。

## 頁面層級的輸入

每個頁面都該有自己的 `description`。它會用在 meta 標籤、Open Graph、JSON-LD 與
`llms.txt`，一句話做四件事。

```yaml
---
title: Deploy a Fus site
description: Build _site with one command and upload plain files to any static host.
doc: deploy
---
```

文章的日期也會進入 JSON-LD 的 `datePublished`：

```yaml
---
title: Introducing Fus
description: Why a native build tool changes the workflow.
date: 2026-12-01
---
```

## 結構化資料

內建主題依頁面形狀挑類型，只寫一個區塊：語言根頁面是 `WebSite`，帶 `date` 的頁面是
`BlogPosting`，分頁清單是 `CollectionPage`，其餘是 `WebPage`。一篇文章大致輸出：

```json
{"@context":"https://schema.org","@type":"BlogPosting","name":"Introducing Fus","description":"Why a native build tool changes the workflow.","url":"https://example.com/blog/introducing-fus/","inLanguage":"en","headline":"Introducing Fus","datePublished":"2026-12-01"}
```

`name` 是頁面標題（不是 `標題 · 網站` 的文件標題），`url` 是 canonical 位址，
`datePublished` 只出現在帶日期的頁面。`<`、`>`、`&` 會寫成 `\u003c`、`\u003e`、
`\u0026`，所以標題裡即使有 `</script>` 也無法提前結束這個區塊；其餘內容保持原樣。

官方網站替換了 `base`，額外輸出 `TechArticle`、`AboutPage`、作者與發佈者。那是主題
程式碼，不是 Fus 的功能：換掉外殼，這個區塊也跟著換。

## GEO：被引用，而不只是被索引

生成式引擎找的是可擷取、可標註來源的文字。具體來說：

- **發佈 `llms.txt`。** `llms` 外掛會寫出一份簡短索引，分成 Documentation、Blog 與
  Pages，每項附一行說明。`llms-full.txt` 則包含原始 Markdown 正文，供更深度的檢索。
- **用真正的標題。** 一頁一個主題，`<h1>` 之後接 `<h2>` / `<h3>`。Fus 會自動加上標題
  ID，所以每個段落都能被連結。
- **別把內容藏在 JavaScript 裡。** 爬蟲與代理讀的是建置產生的 HTML。只在用戶端出現的
  文字它們看不到。
- **保持一致。** canonical + hreflang + sitemap + 平行的翻譯，會告訴模型哪個 URL 才是
  權威版本。
- **保留日期與作者。** `datePublished` 與 JSON-LD 裡的作者有助於文章被正確歸屬。
- **讓索引被發現。** 官方網站從頁尾以及每頁的 `<link rel="alternate">` 連結
  `llms.txt`。

## 發佈前檢查清單

```bash
fus check --root .
fus build --root .
grep -c '<loc>' _site/sitemap.xml
head -20 _site/llms.txt
```

然後打開一個轉譯後的頁面確認：一個 canonical、每個語言一個 `hreflang`、非空的
description，以及合法的 JSON-LD 區塊。能讓這些維持在位的代理工作流，請見
[AI 原生](../ai/)。
