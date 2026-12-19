# HTTP 請求（`dashboard/http.lua`）

## 摘要

照 KOReader 慣例包裝 `socket.http`／`ssl.https`：設定逾時、收集回應、解析 JSON，永不丟出例外。

## 職責與邊界

- 負責：GET、任意方法的請求（POST／PATCH、標頭、內容）、JSON 解析。
- 不負責：判斷或開啟 Wi-Fi（[fetcher](../fetcher/spec.md) 判斷是否在線）、OAuth（[google](../google/spec.md)）。

## 依賴與前置條件

- KOReader `socket.http`、`ltn12`、`socketutil`、`rapidjson`（失敗時退回 `json`）、`logger`。
- 執行環境：只在 Kindle 上（KOReader 的 luasocket／luasec）。

## 公開介面

| 介面 | 輸出 | 失敗 |
|---|---|---|
| `M.get(url, timeout)` | 回應內容字串（只接受 200） | `nil, "HTTP <碼> <狀態>"` 或例外訊息 |
| `M.request{ method, url, headers, body, timeout }` | `狀態碼, 回應內容` | `nil, 例外訊息` |
| `M.get_json(url, timeout)` | 解析後的 table | `nil, err`（並記錄網址與錯誤） |
| `M.json_decode(s)` | table | 丟出解析錯誤（呼叫端用 pcall） |

## 行為規格

| ID | 行為 |
|---|---|
| HTTP-B01 | 每次請求設定 `socketutil:set_timeout(timeout, timeout*2)`，結束後一定 `reset_timeout()` |
| HTTP-B02 | 標頭一律帶 `User-Agent: kindle-dashboard/1.0`；有 body 時自動加 `Content-Length` |
| HTTP-B03 | 例外以 pcall 攔下，轉成 `nil, err` |
| HTTP-B04 | `get` 只把 200 視為成功；`request` 把狀態碼交給呼叫端判斷 |
| HTTP-B05 | 記錄檔不寫請求內容或回應內容（可能含 token）。`get_json` 失敗時會記錄網址，所以**只用於公開網址**；本身就是憑證的網址（工作 ics）一律用 `get`，它不記錄網址 |

## 實作設計

- 預設逾時：`get` 由呼叫端指定，`request` 20 秒。
- 測試接點：無（依賴 KOReader 網路堆疊）；由 fetcher、google、panel_fetch 的實機驗證涵蓋。
