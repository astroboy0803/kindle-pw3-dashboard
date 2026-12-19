# Google API 用戶端（`dashboard/google.lua`）

## 摘要

用 Kindle 上的 OAuth 憑證存取 Google Tasks 與 Google Calendar：自動更新 access token、讀清單與待辦、標記完成、讀日曆清單與事件。

## 職責與邊界

- 負責：token 更新與快取、API 請求、401 時強制更新 token 重試一次、分頁讀取（`nextPageToken`）。
- 不負責：一次性授權（[oauth_setup](../oauth_setup/spec.md)）、決定抓哪些日曆（[panel_fetch](../panel_fetch/spec.md)）、資料整理（[tasks](../tasks/spec.md)、[agenda](../agenda/spec.md)）。

## 依賴與前置條件

- `dashboard/http`（`request`、`json_decode`）、KOReader `datastorage`、`logger`、`rapidjson`。
- 執行環境：只在 Kindle 上（需要網路與憑證）；在背景子行程中呼叫。
- 憑證檔（只存在 Kindle，`settings/dashboard/`）：`google_client.json`（電腦版應用程式用戶端）、`google_token.json`。

## 公開介面

| 介面 | 輸出 | 失敗 |
|---|---|---|
| `M.is_authorized()` | `true`／`false`：兩個憑證檔都在且有 refresh token | — |
| `M.task_lists()` | `{ {id, title}, ... }`（Google 的順序） | `nil, err` |
| `M.tasks(list_id)` | 原始 tasks 項目陣列（未完成、不含隱藏，含子工作） | `nil, err` |
| `M.complete_task(list_id, task_id)` | API 回應 table | `nil, err` |
| `M.calendars()` | `{ {id, name, primary}, ... }`，`name` 優先用 `summaryOverride` | `nil, err` |
| `M.events(calendar_id, time_min, time_max)` | 原始事件陣列（`singleEvents=true`、`orderBy=startTime`、`timeZone=Asia/Taipei`） | `nil, err` |

`err` 可能是：`"not authorized"`、`"missing client"`、`"reauth"`（refresh token 被撤銷或失效）、`"token <錯誤碼>"`、`"HTTP <狀態碼>"`、`"bad json"`。

## 資料契約

- `google_token.json`：`{ refresh_token, access_token, expires_at(epoch), scope }`。
- Token 端點：`POST https://oauth2.googleapis.com/token`，`grant_type=refresh_token`。

## 行為規格

| ID | 行為 |
|---|---|
| GOO-B01 | access token 距到期超過 60 秒就沿用，不呼叫 token 端點 |
| GOO-B02 | 到期或缺少時用 refresh token 換新，寫回 `google_token.json`（先寫 .tmp 再改名），`expires_at = now + expires_in - 60` |
| GOO-B03 | token 端點回 `invalid_grant` 時回傳 `"reauth"`，畫面據此提示重新授權 |
| GOO-B04 | API 回 401 時強制更新 token 並重試一次；第二次仍失敗回傳錯誤 |
| GOO-B05 | 有 `nextPageToken` 時持續讀取直到沒有下一頁 |
| GOO-B06 | 完成待辦用 `PATCH …/tasks/{id}`，內容 `{"status":"completed"}` |
| GOO-B07 | 所有路徑參數與查詢參數經 URL 編碼（日曆 ID 含 `@`、`#`） |
| GOO-B08 | 不在記錄檔中輸出 token、用戶端密鑰或 API 回應內容；只記錄錯誤代碼 |

## 錯誤與失敗行為

- 任何網路錯誤都回傳 `nil, err`，不丟出例外；呼叫端保留舊快取。

## 實作設計

- token 在模組內快取（`token_cache`），同一個子行程內只讀檔一次。
- 測試接點：無（依賴網路與真實憑證）；以 [test-spec](test-spec.md) 的實機驗證為準。
