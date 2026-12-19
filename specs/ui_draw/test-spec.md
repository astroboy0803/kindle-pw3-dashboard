# 繪圖工具 測試規格

## 驗收原則

- `strip_emoji` 以單元測試驗證；其餘繪圖以實機截圖驗證。

## 測試範圍

- 涵蓋：UID-B02–B04（單元）、UID-B01（實機）。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| UID-T01 | 略過 emoji | UID-B02、UID-B04 | 含 📥 🐣 ⭐️ 與 ZWJ 家庭 emoji 的字串 | strip_emoji | emoji 移除、空白整理 |
| UID-T02 | 保留看板符號 | UID-B03 | ☂ ⚠ ✓ ↻ ◀ ▶ ▲ ▼ ‹ › ° | strip_emoji | 原樣保留 |
| UID-T03 | 空值 | — | nil、空字串 | strip_emoji | 原樣回傳 |

## 測試實作

| 案例 | 測試 |
|---|---|
| UID-T01 | `spec/ui_draw_spec.lua` › `ui_draw.strip_emoji` › `略過字型沒有的 emoji 並整理空白` |
| UID-T02 | `spec/ui_draw_spec.lua` › `ui_draw.strip_emoji` › `保留看板自己畫的符號與一般文字` |
| UID-T03 | `spec/ui_draw_spec.lua` › `ui_draw.strip_emoji` › `nil 與空字串不出錯` |

執行：`cd kindle/dashboard.koplugin && luajit spec/run.lua ui_draw`

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| UID-M01 | 截圖比對版面設計的字級 | 字級、粗細與設計值一致（UID-B01） |
| UID-M02 | 待辦清單名稱含 emoji | 畫面上沒有方框（2026-12-19 已驗證） |
