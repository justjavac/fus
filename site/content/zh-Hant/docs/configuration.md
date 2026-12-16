---
title: 設定
description: fus.config.yaml 的每個鍵、預設值，以及它影響什麼。
layout: doc
nav: docs
doc: configuration
---
# 設定

Fus 從網站根目錄讀取 `fus.config.yaml`。也接受 `.yml`、`.json`、`.toml` 與 `.ini`；
格式由副檔名決定。

```yaml
site:
  title: My Fus Site
  description: Built with MoonBit
  url: https://example.com

srcDir: content
dest: _site
layouts: _layouts
includes: _includes
dataDir: _data
static: static
layout: base
permalink: /:path/
paginate: 3
generate:
  search: true
```

只有與預設值不同的鍵才需要寫出來。上面這段把常見的鍵全部列出，好讓下方的表格有個對照。

## 鍵

| 鍵 | 型別 | 預設值 | 說明 |
| --- | --- | --- | --- |
| `site` | map | `{}` | 以 `site` 之名提供給樣板的中介資料 |
| `assetBase` | string | `""` | 靜態資源 URL（CSS、JS、圖示）的前綴，例如 `/fus` |
| `theme` | string | `fus` | 主題名稱（`themes/<name>`）、路徑，或 `none` 表示不用主題；見[主題](../theme/) |
| `globals` | map | `{}` | 額外的全域值；`globals.config` 存放原始設定 |
| `srcDir` | string | `content` | 掃描頁面與資料的目錄 |
| `dest` | string | `_site` | 輸出目錄 |
| `layouts` | string | `_layouts` | 版面目錄 |
| `includes` | string | `_includes` | Include 目錄 |
| `dataDir` | string | `_data` | 資料檔目錄 |
| `static` | string | `static` | 原樣複製的資源 |
| `layout` | string | `""` | 沒有 `layout` 的頁面所用的預設版面 |
| `permalink` | string | `/:path/` | URL 範本 |
| `templateEngine` | string | `minijinja` | 預設樣板引擎：`minijinja` 或 `liquid` |
| `paginate` | int | `0` | 彙整頁的預設每頁筆數 |
| `pageExtensions` | array | `md, markdown, html, htm, jinja, j2, liquid` | 視為頁面的副檔名 |
| `ignore` | array | `_site`, `.git`, `.fus-cache`, `_build`, `node_modules`, `.DS_Store`, `AGENTS.md` | 掃描時跳過的前綴 |
| `generate` | bool 或 map | `sitemap, rss, jsonfeed, robots, llms` | 內建產生器的開關：一個鍵開或關一個，`false` 全部關閉 |
| `taxonomies` | array | `[]` | 當作標籤使用的 front matter 欄位，會產生詞條頁與索引頁 |
| `assetHash` | bool | `false` | 把 CSS/JS 改名為 `name.<hash>.ext` 並改寫引用 |
| `bundles` | array | `[]` | 把 `static/` 下的 CSS/JS 依序合併成一個輸出；見下文 |
| `imageDimensions` | bool | `false` | 從圖片標頭讀出寬高，寫到本機 `<img>` 上 |
| `alternateOutputs` | array | `[]` | 在頁面旁額外寫出的表示：`md`、`txt` |
| `docsVersions` | array | `[]` | `docs/` 下的版本文件目錄，供版本切換器使用 |
| `docsLatest` | string | `""` | 切換器標示為目前的版本；預設取清單最後一項 |
| `i18n` | map | — | 多語言網站的語言 |

## 優先順序

1. 內建預設值
2. 設定檔
3. 命令列參數（`--dest`、`--config`、`--force`、`--drafts`、`--quiet`）

設定檔本身是必需的：缺少、為空或無法解析時，`build`、`check`、`serve`、`run`
都會報錯結束。檔案裡每個鍵都有預設值，所以一個 `site:` 區塊加一個 `content/` 目錄就是完整網站。

## Permalink

`permalink` 是逐頁展開的範本：

| 佔位符 | 替換為 |
| --- | --- |
| `:path` | 去掉副檔名的來源路徑（`index` 會變成空字串） |
| `:slug` | `slug` 欄位，或檔名 |
| `:collection` | 目錄名稱 |
| `:title` | 轉成 slug 的標題 |
| `:date`、`:year`、`:month`、`:day` | 日期各部分 |

值為 `false` 或 `none` 時整頁略過。頁面可以用自己的 `permalink` front matter 覆寫網站
範本。

## 內建產生器

產生器是編譯進執行檔的輸出寫出器，集合是封閉的：沒有第三方市集，也不會在建置時載入程式碼。

`generate` 裡每個產生器一個開關；沒寫的鍵保留預設值，所以 `generate: { search: true }` 是在標準集合上追加搜尋索引，`generate: false` 則全部關閉。`search` 與 `minify` 預設關閉：前者會為每頁再寫一份正文，後者會改寫每個頁面以及每份被複製的樣式表與腳本的位元組。`feed` 仍可作為 `rss` 的另一個名字。

| 名稱 | 產物 |
| --- | --- |
| `sitemap` | `sitemap.xml`，使用 `site.url` |
| `rss` / `feed` | `feed.xml`（RSS 2.0） |
| `jsonfeed` | `feed.json`（JSON Feed 1.1） |
| `robots` | `robots.txt`；`sitemap` 有執行且設定了 `site.url` 時才會加上 sitemap 那一行 |
| `llms` | `llms.txt`（純文字索引）與 `llms-full.txt`（原始頁面正文） |
| `search` | `search.json`，每個頁面一筆：`url`、`title`、`description`、`lang`、`tags`、`body` |
| `minify` | 壓縮 `.html` 的空白，保留 `<pre>` 內容不動，並壓縮複製過去的 `.css`/`.js`；需要明確啟用，因為它會改寫每個頁面與資源的位元組 |

有兩種情況不會寫出檔案，而且都會提示：站台自己已經發布同名檔案——`static/robots.txt` 會原樣輸出，`robots` 產生器被略過；以及缺少 `site.url` 時，`sitemap`、`rss`、`jsonfeed` 會被略過，因為它們依賴絕對連結。

### 從 0.1 升級

0.1 的站台用列表挑選產生器。`plugins: [sitemap, robots]` 仍能建置，語意仍是「恰好這些名稱」，
但 `fus build` 與 `fus check` 現在都會提示已棄用。開關區塊是對預設集合的覆寫，不是列舉，
所以同樣的集合要寫成關掉列表裡沒有的那些：

```yaml
generate:
  rss: false
  jsonfeed: false
  minify: false
```

## 分類法

`taxonomies` 指定哪些 front matter 欄位當作標籤使用。`fus build` 會為每個名稱，
從帶有該欄位的頁面衍生出頁面：

| 產物 | 來源 |
| --- | --- |
| `/<name>/` | 全部詞條的索引，附筆數 |
| `/<name>/<term>/` | 歸入某個詞條的所有頁面 |
| `/<lang>/<name>/…` | 同上兩項，加上語言前綴 |

```yaml
taxonomies: [tags, categories]
```

```yaml
---
title: 建置快取
tags: [moonbit, build]
---
```

值可以是單一字串或清單；顯示標籤保留原始寫法，URL 使用 slug
（`MoonBit 0.6` → `/tags/moonbit-0-6/`）。衍生的頁面在其他方面都是普通頁面：
使用站台版面、計入頁面總數、和其他頁面一樣走快取。每個頁面還會取得
`page.taxonomies`，即「分類名稱 → 該頁帶的詞條」：

```jinja
{% for term in page.taxonomies.tags %}
  <a href="{{ page.base | safe }}{{ term.url | safe }}">{{ term.label }}</a>
{% endfor %}
```

預設是 `[]`，也就是沒有設定就不會產生任何東西。

## 資源指紋

```yaml
assetHash: true
```

開啟後，`static/` 下的每個 `.css`、`.js` 會寫成 `name.<hash>.ext`
（hash 取內容雜湊的前 8 個字元），同時渲染結果中所有 `/<路徑>` 引用會改寫成新名稱。
這樣長快取標頭才安全：檔案變了名稱就跟著變，檔案沒變 URL 就不變。

其他類型原樣複製——它們的名稱通常本身有意義（`favicon.ico`、`CNAME`），
或者由建置看不到的載入器解析。預設關閉，因為它會改變每個輸出路徑。

## 合併資源

```yaml
bundles:
  - output: app.css
    files: [reset.css, theme.css]
    minify: true
  - output: app.js
    files: [nav.js, app.js]
```

`output` 是輸出目錄下的路徑；`files` 是 `static/` 下的路徑（也可以是主題的
`static/` 或內容目錄下的非頁面檔案），依列出的順序串接。來源檔仍會原樣輸出，頁面
可以繼續引用其中一個；要使用合併結果，把頁面指向 `/app.css`。

`minify` 預設跟隨 `minify` 產生器是否開啟。每一段先壓縮再串接，所以 JavaScript 的
換行仍是檔案之間的邊界。開啟 `assetHash` 時，合併產物像其他資源一樣帶指紋改名，頁面
裡的連結也會跟著改。

以下情況會拒絕該 bundle（`check` 報 error，`build` 給警告並跳過）：輸入檔不存在；
輸出路徑會覆蓋站台已發佈的檔案；JavaScript 輸入使用了 `import`/`export`（模組無法
串接）。

CSS 裡的相對 `url(...)` 與 `@import` 會依輸出目錄改寫，所以 `css/` 下的樣式表可以
合併到根目錄或 `assets/` 下：`url(../img/bg.png?v=1)` 會變成 `url(img/bg.png?v=1)`
或 `url(../img/bg.png?v=1)`。查詢字串、片段與引號風格保留；根相對、協定、`data:` 和
`#fragment` 引用保持原樣。

## 圖片尺寸

```yaml
imageDimensions: true
```

本機 `<img>` 會從圖片標頭讀出 `width` 與 `height` 寫到標籤上，讓瀏覽器在下載前
就保留空間，避免頁面跳動。支援 PNG、JPEG、GIF、WebP、BMP；不引入編解碼函式庫，
建置仍是單一原生產物，也不會解碼圖片。遠端位址（`https://…`）、`data:`
開頭以及建置找不到的檔案維持原樣。

## 附加輸出

```yaml
alternateOutputs: [md, txt]
```

頁面會在 HTML 旁多寫一份純文字和／或 Markdown 副本：`/blog/post/` 同時發布
`/blog/post.md` 與 `/blog/post.txt`。副本就是頁面來源檔本身，所以 LLM 或
`curl` 拿到的是正文而不是主題外殼。只接受 `md` 與 `txt`，其他值會被忽略。

每個頁面會提供這些連結，版面裡可以放一個「檢視原始碼」：

```jinja
{% for alt in page.alternates %}
  <a href="{{ page.root | safe }}{{ alt.url | safe }}">{{ alt.format }}</a>
{% endfor %}
```

衍生頁與分頁頁會被跳過：詞條頁沒有可複製的來源檔。

## 文件版本

```yaml
docsVersions: [v1, v2]
docsLatest: v2
```

文件樹可以在 `content/docs/<version>/…` 下並排放置多個版本，版本目錄就是 URL 的
一部分，與磁碟一致：`content/docs/v2/guide.md` 輸出為 `/docs/v2/guide/`。

每個文件頁面隨後帶著切換所需的欄位：

| 欄位 | 值 |
| --- | --- |
| `page.version` | 該頁所屬版本（`v2`） |
| `page.versionPath` | 版本目錄下的路徑（`guide`） |
| `page.latest` | 是否為最新版本 |
| `page.versions` | 全部版本，含 `code`、`url`、`active` |

```jinja
{% for v in page.versions %}
  <a href="{{ page.root | safe }}{{ v.url | safe }}"
     {% if v.active %}aria-current="true"{% endif %}>{{ v.code }}</a>
{% endfor %}
```

`docsLatest` 預設取 `docsVersions` 的最後一項。不在 `docs/` 下的頁面，
或位於不在清單中的目錄下，不會得到版本欄位。

## 語言設定

```yaml
i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

預設語言提供在網站根目錄；其他語言各有 `/<code>` 前綴。目錄結構與每個頁面會收到的
欄位，請見[多語言網站](../i18n/)。
