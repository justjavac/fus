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
plugins: [sitemap, robots]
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
| `ignore` | array | `_site`, `.git`, `.fus-cache`, `_build`, `node_modules`, `.DS_Store` | 掃描時跳過的前綴 |
| `plugins` | array | `sitemap, rss, robots, jsonfeed, llms` | 要執行的產生器；`[]` 全部關閉，`minify` 需明確啟用 |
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

## 內建外掛

`plugins` 列出編譯進執行檔的輸出產生器。Fus 沒有第三方外掛市集，也不會在建置時載入程式碼。

除了 `minify` 之外全部預設執行，`plugins` 用來收窄這個集合；`plugins: []` 代表全部關閉。

| 名稱 | 產物 |
| --- | --- |
| `sitemap` | `sitemap.xml`，使用 `site.url` |
| `rss` / `feed` | `feed.xml`（RSS 2.0） |
| `jsonfeed` | `feed.json`（JSON Feed 1.1） |
| `robots` | `robots.txt`；`sitemap` 有執行且設定了 `site.url` 時才會加上 sitemap 那一行 |
| `llms` | `llms.txt`（純文字索引）與 `llms-full.txt`（原始頁面正文） |
| `minify` | 壓縮 `.html` 的空白，保留 `<pre>` 內容不動；需要明確啟用，因為它會改寫每個頁面的位元組 |

有兩種情況不會寫出檔案，而且都會提示：站台自己已經發布同名檔案——`static/robots.txt` 會原樣輸出，`robots` 外掛被略過；以及缺少 `site.url` 時，`sitemap`、`rss`、`jsonfeed` 會被略過，因為它們依賴絕對連結。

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
