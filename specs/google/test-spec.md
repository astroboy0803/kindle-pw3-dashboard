# Google API 用戶端 測試規格

## 驗收原則

- 依賴真實 Google 帳號與網路，**不寫自動化測試**（測試資料不得取自使用者帳號）。以實機驗證為準，結果只在對話回報，不記錄真實清單或行程內容。

## 測試範圍

- 涵蓋：token 更新、讀清單與待辦、讀日曆與事件、完成寫回、撤銷後的錯誤。
- 不涵蓋：授權流程本身（見 [oauth_setup](../oauth_setup/test-spec.md)）。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| GOO-T01 | 未授權 | — | Kindle 上沒有 token 檔 | 整點抓取 | `is_authorized()` 為 false，`panel_status.json` 記 `google = "not_authorized"`，不算更新失敗 |

## 測試實作

| 案例 | 測試 |
|---|---|
| GOO-T01 | 實機驗證 GOO-M01 |

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| GOO-M01 | 授權前開啟看板 | `panel_status.json` 記 `google = "not_authorized"`，沒有錯誤 |
| GOO-M02 | 授權後更新一次 | `tasks.json` 含所有清單；`panel_status.json` 的 `errors` 為空 |
| GOO-M03 | 等 access token 過期（> 1 小時）後整點抓取 | 正常更新，`google_token.json` 的 `expires_at` 往後延 |
| GOO-M04 | 在 Kindle 完成一則測試待辦 | Google Tasks 網頁上該待辦變為已完成（GOO-B06；2026-12-19 使用者實測通過） |
| GOO-M05 | 在 Google 帳號移除此應用程式存取權後觸發更新 | `panel_status.json` 記錄錯誤，`crash.log` 出現 `reauth`，舊資料保留 |
