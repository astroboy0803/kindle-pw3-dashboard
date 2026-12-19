# 一次性 Google 授權（`kindle/dashboard.koplugin/tools/oauth_setup.lua`、`tools/google-auth.sh`）

## 摘要

由使用者本人完成 Google 授權：Mac 執行 `tools/google-auth.sh`，在 Kindle 上跑 `oauth_setup.lua`（loopback＋PKCE），瀏覽器經 SSH 通道把授權碼送回 Kindle，token 只存在 Kindle。

## 職責與邊界

- 負責：把用戶端 JSON 傳到 Kindle、產生授權網址、接收回呼、驗證 state、交換 token、存檔。
- 不負責：Google Cloud 後台設定（使用者依 [docs/google-auth.md](../../docs/google-auth.md) 自己完成）、token 日後更新（[google](../google/spec.md)）。

## 依賴與前置條件

- Kindle：KOReader 的 `luajit`、`ssl.https`、`socket`、`rapidjson`、`ffi/sha2`。
- Mac：`config.sh` 的 SSH 設定、`open`（開瀏覽器）。
- Google：電腦版應用程式用戶端；同意畫面為「正式版」（否則 refresh token 7 天失效）。

## 公開介面

- `sh tools/google-auth.sh <client_secret_*.json>`：唯一入口。輸出只有進度訊息與最後的 `OK scopes: …`。

## 行為規格

| ID | 行為 |
|---|---|
| OAU-B01 | 只接受 `installed`（電腦版應用程式）用戶端；其他類型直接結束並說明 |
| OAU-B02 | 用戶端 JSON 經 SSH 標準輸入寫到 Kindle 的 `settings/dashboard/google_client.json`，Mac 端不另存副本 |
| OAU-B03 | 使用 PKCE（S256）與隨機 state；回呼的 state 不符時回應「這不是授權回應。」並繼續等待 |
| OAU-B04 | 只在 Kindle 的 127.0.0.1:53690 監聽，經 `ssh -L` 由 Mac 瀏覽器連入；最多等 600 秒 |
| OAU-B05 | 請求 scope：`auth/tasks`、`auth/calendar.readonly` |
| OAU-B06 | token 寫入 Kindle 的 `settings/dashboard/google_token.json`；終端機只印出取得的 scope，不印 token、授權碼或密鑰 |
| OAU-B07 | 結束後刪除 Kindle 上的暫存腳本 `/tmp/oauth_setup.lua` |

## 錯誤與失敗行為

- 逾時、使用者拒絕或交換失敗時以 `ERROR:` 開頭說明並結束，不留下不完整的 token 檔。

## 實作設計

- 測試接點：無（需要使用者本人同意）；2026-12-19 以假用戶端做過乾跑（授權網址正確、偽造 state 被拒），並由使用者完成正式授權。
