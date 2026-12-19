# 背景子行程（`dashboard/background.lua`）

## 摘要

用 KOReader 的 `ffi/util.runInSubProcess` 在子行程執行抓取，UI 行程每秒輪詢，子行程結束後回呼。慢速 HTTPS 不會讓畫面卡住。

## 職責與邊界

- 負責：同一時間只跑一個子行程、輪詢結束、逾時終止、取消。
- 不負責：抓什麼（由畫面傳入函式，例如範例畫面 `sample/app.lua`）；子行程與 UI 之間**只透過快取檔溝通**，不傳回值。

## 依賴與前置條件

- KOReader `ui/uimanager`、`ffi/util`、`logger`。執行環境：只在 Kindle 上。

## 公開介面

| 介面 | 說明 |
|---|---|
| `M.run(func, on_done)` | 啟動子行程執行 `func`；已有子行程在跑時回傳 `false`。結束時呼叫 `on_done(true)`，逾時被終止時 `on_done(false)` |
| `M.busy()` | 是否有子行程在跑 |
| `M.cancel()` | 終止子行程並停止輪詢（關閉看板時） |

## 行為規格

| ID | 行為 |
|---|---|
| BG-B01 | 同時只允許一個子行程；重複要求回傳 `false`，不排隊 |
| BG-B02 | 每秒檢查一次子行程是否結束 |
| BG-B03 | 超過 180 秒未結束就終止，並呼叫 `on_done(false)` |
| BG-B04 | 子行程內的錯誤以 pcall 攔下並記錄，不影響 UI 行程 |
| BG-B05 | 無法 fork 時記錄並回傳 `false`（呼叫端保留待寫回的完成動作，下次再試） |

## 實作設計

- 測試接點：無（需要 fork 與 UIManager），以實機驗證。
