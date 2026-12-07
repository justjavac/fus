---
title: Markdown 與高亮
description: 轉譯器支援什麼、標題錨點怎麼運作，以及高亮區塊會輸出哪些 CSS 類別。
layout: doc
nav: docs
doc: markdown
---
# Markdown 與高亮

`render_markdown` 包住 `moonbit-community/cmark`（CommonMark + GFM），再加上標題錨點
與語法高亮。原始 HTML 會原樣通過，因為頁面本文被視為可信內容。

## 支援的語法

- ATX 與 setext 標題，每個標題都會加上 `id`
- 圍籬式與縮排式程式碼區塊
- 支援對齊的 GFM 表格、任務清單、刪除線
- 有序、無序與巢狀清單，引用區塊、分隔線、強制換行
- 行內強調、粗體、程式碼、連結、圖片、參考式連結

重複的標題會加上數字後綴，與多數靜態網站產生器一致：`intro`、`intro-2`、`intro-3`。

## 腳註、短代碼與目錄

腳註用 `[^label]` 引用，定義放在獨立一行。Fus 依照首次出現的順序編號，加入返回連結，
並把註釋集中放在本文末尾：

```markdown
Fus 很小[^size]，也很快[^speed]。

[^size]: 只有一個原生執行檔。
[^speed]: 增量組建會快取未變動的頁面。
```

短代碼會在模板引擎之前展開，因此它的定界符不會被誤讀為模板運算式。內建短代碼
有 `toc`、`note`、`warning`、`tip`、`figure` 與 `details`：

{% raw %}
```text
{{< toc >}}
{{< note >}}這裡可以是 **Markdown** 本文。{{< /note >}}
{{< figure src="logo.png" alt="Logo" caption="網站標誌" >}}
```
{% endraw %}

`toc` 短代碼會依頁面標題產生導覽清單，連結與標題錨點使用相同的 id。嵌入者可以用
`TemplateEnv::register_shortcode` 註冊更多短代碼。圍籬程式碼、行內程式碼與 raw
區塊中的內容會原樣保留，所以本頁才能展示這些語法本身。

## 程式碼高亮

只要寫上 fence 標籤。Fus 會把區塊切成 token 並輸出 `hl-*` 類別——沒有 JavaScript、
沒有行內顏色、也沒有把主題寫死進執行檔。

```moonbit
/// Build the site.
pub async fn build_site(options : BuildOptions) -> BuildResult {
  let cfg = @config.load_config(options.root, options.config, options.dest)
  println("built \{cfg.dest}")
  BuildResult::{ pages: 1 }
}
```

| 類別 | Token |
| --- | --- |
| `hl-kw` | 關鍵字（`fn`、`let`、`if`、`const`） |
| `hl-str` | 字串與字元字面值 |
| `hl-num` | 數字 |
| `hl-com` | 註解 |
| `hl-fn` | 函式名稱（後面接 `(` 的識別字） |
| `hl-typ` | 大寫開頭的識別字、命名空間 |
| `hl-attr` | 資料檔的鍵、HTML 屬性 |
| `hl-tag` | HTML / XML 標籤名稱 |
| `hl-op` | 運算子 |

支援的 fence 標籤：`moonbit`、`rust`、`javascript` / `typescript`、`python`、`go`、
`c` / `cpp`、`bash` / `sh`、`json`、`yaml` / `toml` / `ini`、`css`，以及
`html` / `xml` / `svg`。未知的標籤會被轉義並輸出（不含 span），所以程式碼不會遺失。

在樣式表裡為這些類別定義一次樣式：

```css
pre { background: #0b0c0e; padding: 16px 18px; border-radius: 8px; }
.hl-kw { color: #ff7b72; }
.hl-str { color: #a5d6ff; }
.hl-com { color: #8b949e; font-style: italic; }
```

## 樣板先跑

頁面本文會先經過樣板引擎，才交給 Markdown，所以迴圈可以產生清單項目或表格列，再讓
Markdown 解析成真正的區塊：

{% raw %}
```jinja
{% for tag in page.tags %}
- {{ tag }}
{% endfor %}
```
{% endraw %}

## 錨點與連結

每個標題都會得到穩定的 slug，所以 `[設定](../configuration/#plugins)` 不必額外設定就能
運作。Slug 會轉小寫，保留非 ASCII 字元（中日文標題因此仍可讀），並去除重複。

## 任務與表格

| 功能 | 語法 | 輸出 |
| --- | --- | --- |
| 表格 | `\| a \| b \|` | 帶對齊的 `<table>` |
| 任務清單 | `- [x] done` | `<input type="checkbox" checked>` |
| 刪除線 | `~~gone~~` | `<del>gone</del>` |
