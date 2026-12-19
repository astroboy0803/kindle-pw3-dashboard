# 繪圖工具（`dashboard/ui_draw.lua`）

## 摘要

以版面設計的像素為單位畫文字、方框、圓角、斜紋與 SVG；處理 KOReader 字型縮放與字型缺字。

## 職責與邊界

- 負責：字型（Noto Sans TC Bold／Black，px 精準）、文字對齊與截斷、基本圖形、SVG 快取、略過 emoji。
- 不負責：版面座標（由各畫面決定，例如範例畫面 `sample/app.lua`）。

## 依賴與前置條件

- KOReader `ffi/blitbuffer`、`ui/font`、`TextWidget`、`ImageWidget`、`device.screen`。
- 字型放在 `koreader/fonts/dashboard/`（`tools/deploy.sh` 部署，不提交）。

## 公開介面

| 介面 | 說明 |
|---|---|
| `M.BLACK`、`M.WHITE`、`M.GRAY_C`、`M.GRAY_9`、`M.GRAY_5` | 顏色 |
| `M.face(weight, px)` | 取得字型；`weight` 為 `"bold"` 或 `"black"`，`px` 為實際像素 |
| `M.strip_emoji(s)` | 去掉字型沒有的 emoji 與變體選擇符、整理空白 |
| `M.text_width(text, weight, px)` | 文字寬度 |
| `M.text(bb, text, weight, px, x, y, w, h, align, color)` | 在方框內對齊繪製，超寬時加省略號 |
| `M.rect`、`M.round_rect`、`M.border`、`M.dashed_border`、`M.stripes` | 圖形 |
| `M.svg(bb, file, x, y, w, h)`、`M.free()` | SVG（快取）與釋放 |

## 行為規格

| ID | 行為 |
|---|---|
| UID-B01 | `face` 抵銷 KOReader 的 `scaleBySize`，讓 px 與版面設計一致 |
| UID-B02 | 文字繪製與量寬前先 `strip_emoji`：略過 U+1F000–1FAFF、U+2600–27BF、U+2B00–2BFF、U+FE0E／FE0F、U+200D、旗幟標籤 |
| UID-B03 | `strip_emoji` 保留看板自己用的 ☂（U+2602）、⚠（U+26A0）、✓（U+2713） |
| UID-B04 | `strip_emoji` 去掉頭尾空白並把連續空白合併成一個 |

## 實作設計

- `strip_emoji` 以 UTF-8 位元組樣式自行解碼（LuaJIT 沒有 `utf8` 函式庫）。
- 測試接點：`strip_emoji` 是純函式，可在 Mac 以替身載入模組測試。
