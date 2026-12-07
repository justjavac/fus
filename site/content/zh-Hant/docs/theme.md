---
title: 主題
description: 在多個網站之間重用版面、include、資料與靜態資源。主題怎麼解析、網站檔案如何覆寫，以及怎麼寫一個主題。
layout: doc
nav: docs
doc: theme
---
# 主題

主題就是一個裝著預設值的目錄。Fus 先載入主題、再載入你的網站，所以網站裡有的東西一律
優先。沒有外掛市集、沒有安裝步驟、也沒有執行時期：主題就是磁碟上的檔案。

本站就用了主題。`themes/fus/_layouts/base.jinja` 與 `themes/fus/_includes/header.jinja`
來自主題；頁面內容、文件導覽、頁尾與樣式表則放在網站裡。

現成的起點請見[主題展示]({{ page.base | safe }}/themes/)。

## 主題從哪裡來

Fus 在執行檔裡內建一個主題：`base` 版面負責文件外殼，`post` 版面用來包文章，另有一份樣式表。
所以只有 `fus.config.yaml` 和 `content/` 的網站也能產出完整頁面：

```yaml
title: 我的網站
srcDir: content
```

不寫 `theme` 就用內建主題；`theme: fus` 是明確指名。

磁碟上的目錄一律優先於同名的內建主題：把副本放進 `themes/fus/`，建置就用它。其他名字也一樣：

```yaml
theme: ../shared/themes/blog
```

只寫名稱會解析成 `themes/<name>`；含有斜線，或以 `.`、`/` 開頭的值，會當成相對於網站根
目錄的路徑。既不是目錄、也不符合內建主題的名稱，`fus check` 會報錯。

`fus theme eject` 幫你產生這份副本：文件骨架、文章版面、head 槽位、四個 include 槽位與
樣式表會落到 `themes/fus/`。它是快照而不是連結——編譯版主題會持續改進，副本不會——所以
升級時把它 eject 到空目錄，再 diff 兩份。見[指令](../commands/#theme-eject)。

`theme: none` 關掉主題。此時頁面沒有指定版面就只輸出片段，`fus build` 與 `fus check` 都會
提醒——沒有 `<html>` 包住通常是失誤。真的想要裸片段時寫 `layout: none`；正文本身以
`<!doctype` 或 `<html>` 開頭的頁面不會再被包一層，自己輸出整份 HTML 的樣板不受影響。

## 覆蓋內建主題

內建版面是編譯進二進位檔的（`justjavac/template`，渲染時不解析樣板），但並沒有因此變成
黑盒：版面以名稱定址，站台放一個同名檔案就只換掉那一個。

```text
# 只換外殼，文章版面繼續用二進位檔裡的 post
_layouts/base.jinja

# 只換樣式表
static/style.css
```

`_layouts/base.liquid` 也可以——副檔名決定引擎，名稱決定它頂替誰。對不上任何名稱的就是
新版面，不影響內建的那兩個。

要連結構一起改，就複製內建版面再改：只有 base 與 post 兩個檔案，元素都帶固定 class，
改樣式通常不用動 HTML。

### 只換一塊：槽位

`base` 由五個槽位組成，每個槽位獨立解析，所以改一個位置不用複製整份外殼：

| 槽位 | 預設 | 渲染內容 |
| --- | --- | --- |
| `head` | 空 | `<head>` 末尾的注入點 |
| `header` | 內建 | 站台標題與導覽容器 |
| `menu` | 內建 | 導覽項目：首頁，有 `blog` 集合時加文章 |
| `footer` | 內建 | 站台描述與 Fus 署名 |
| `pagination` | 內建 | 分頁列表的上一頁／下一頁 |

放一個同名檔案到 `_layouts` 或 `_includes` 就替換該片段，副檔名決定引擎：

```text
_includes/head.jinja      # 統計腳本、字型
_includes/menu.liquid     # 換成自己的導覽
static/style.css          # 只改樣式
```

`head` 預設什麼都不輸出，是純注入點：往裡加腳本不會帶走 `base` 自己輸出的中繼資料——
標題、description、canonical、`hreflang`、Open Graph／Twitter 與 JSON-LD，全部由頁面
自身欄位產生。詳見 [SEO 與 GEO](../seo/)。`pagination` 只在帶 `pagination` 物件的頁面上渲染；
列表頁自己畫了翻頁時，用 front matter 的 `paginationLinks: false` 關掉預設那份。

槽位只屬於內建的 `base`。自己寫了一份 `base.jinja`，就在裡面用
`{% raw %}{% include "menu.jinja" %}{% endraw %}` 引入片段——那時槽位不再參與。

## 主題可以包含什麼

```text
my-site/
├── fus.config.yaml
├── themes/
│   └── fus/
│       ├── theme.yaml          # optional config defaults
│       ├── _layouts/           # base templates
│       ├── _includes/          # partials
│       ├── _data/              # shared data
│       └── static/             # shared CSS, JS, images
├── _layouts/                   # site overrides
├── _includes/
├── _data/
├── static/
└── content/
```

每一層都使用 `layouts`、`includes`、`dataDir`、`static` 設定中的目錄名，所以改目錄名
對主題一樣生效。

## 解析順序

| 層 | 主題 | 網站 |
| --- | --- | --- |
| 版面與 include | 先載入 | 同名檔案取代主題版本 |
| `_data` | 基礎資料樹 | 深度合併疊上去；網站的鍵優先 |
| `static/` | 先複製 | 相同路徑覆寫主題資源 |
| 設定 | `theme.yaml` 的預設值 | `fus.config.yaml` 逐鍵優先 |

覆寫是依名字而不是副檔名：網站裡的 `base.jinja` 取代主題裡的 `base.jinja`，同時也以
`base` 之名可用。樣板會在註冊前先收集，所以覆寫在 `include` 與 `extends` 內部也真的
會取代主題來源。

資料是逐鍵合併。如果主題的 `_data/site.yaml` 有 `author: Theme` 與 `headline: Hello`，
而你的網站只有 `author: Me`，結果會是 `author: Me` 加 `headline: Hello`。

主題檔案不會被內容掃描器納入，即使 `srcDir` 就是網站根目錄。任何版面、include 或資料檔
變更都會讓下次建置的所有頁面失效；靜態資源變更只會讓那個資源失效。

## 主題的設定預設值

`theme.yaml` 接受與 `fus.config.yaml` 相同的鍵。用它提供主題運作所需的預設值——通常是
版面、permalink 形狀與樣板引擎：

```yaml
layout: base
permalink: /blog/:year/:month/:slug/
templateEngine: minijinja
```

網站的值優先。你仍然可以在頁面的 front matter 裡覆寫 `layout`。

## 繼承另一個主題

主題可以建立在另一個主題之上，不必複製一份。`theme.yaml` 支援 `extends`，鏈依「父主題在前、子主題在後」讀取：

```yaml
# themes/acme-docs/theme.yaml
extends: base          # themes/base
```

```text
themes/base/           # 版面、include、資料、靜態資源
themes/acme-docs/      # 繼承 base，只覆寫一個 include
```

子主題沒有提供的檔案仍然從父主題解析，最上層的祖先優先順序最低：子主題的
`_includes/note.jinja` 會取代父主題的，而只有父主題才有的版面照樣找得到。
`_data` 沿鏈逐鍵合併，`static/` 先複製父主題，每個 `theme.yaml` 也依同樣順序
合併在網站自己的設定之前。

相對路徑的 `extends`（`..`、`./shared`）相對主題目錄解析；只寫名稱代表網站根下的
`themes/<name>`，`extends: none` 表示到此為止。出現環時會在第一個重複的目錄停下，
所以寫錯的相依圖不會無限遞迴；`fus check` 讀的是同一條鏈，從父主題繼承來的版面
不會被回報成缺少。

## 撰寫主題

1. 別把內容放進主題。文字屬於 `_data/i18n/<code>.yaml`，透過 `strings.*` 讀取，這樣
   一個主題就能服務所有語言。
2. 內部連結用 `page.base`（它帶著語言前綴），靜態資源用 `page.root`（它帶著
   `assetBase`，如果有的話）。寫死 `/style.css` 會讓翻譯頁面與專案頁部署失效。
3. 提供一個 `base` 版面，並讓繼承鏈保持簡短。頁面可以自己加 `layout: post`，不必動
   主題。
4. 把 `_data` 當設定而不是內容：導覽標籤、社群連結、小型預設值都合適；寫死的文章清單
   則不合適。
5. 把主題跟網站一起納入版本控制，或以 git submodule 分享。Fus 只讀本機檔案，從不在
   建置時去抓主題。

## 檢查與快取

```bash
fus check --root my-site
fus build --root my-site
```

`check` 會在兩層裡找版面與 include，在覆寫之後驗證父層鏈與 include 目標，並在主題目錄
不存在時失敗。增量快取會把主題的樣板與資料和網站的一起取雜湊，所以改主題和改本機版面
一樣會觸發重建。
