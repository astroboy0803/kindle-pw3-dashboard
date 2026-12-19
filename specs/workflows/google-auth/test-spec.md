# Google OAuth 授權流程 測試規格

## 驗收原則

- 授權必須由帳號擁有者本人於 Mac 瀏覽器互動完成，代理不得代為登入或操作授權同意頁；以 **Mac＋Kindle 實機驗證** 為主。
- 憑證保護硬性要求：
  - `google_client.json` 與 `google_token.json` 僅存放於 Kindle `koreader/settings/dashboard/`，檔案權限皆為 `600`。
  - 終端機輸出、日誌與 Mac 本機硬碟皆不得出現 `refresh_token`、`access_token` 或 `client_secret`。
  - 流程結束後 Kindle `/tmp/oauth_setup.lua` 必須已自動刪除，且 repo 內不得新增任何憑證檔。

## 測試範圍

- 涵蓋：透過 `tools/google-auth.sh` 傳送 Desktop 用戶端 JSON、建立 SSH 埠轉發通道、執行 Kindle 上 `oauth_setup.lua`、PKCE 與 `state` 驗證、由 Kindle 直接換取並原子寫入 `google_token.json`、異常處理（缺參數、誤用 Web 用戶端、使用者拒絕授權、10 分鐘逾時）、抓取端驗證授權生效與撤銷。
- 不涵蓋：Google Cloud 控制台建立專案之第三方網頁介面測試（屬人工前置步驟，詳見 `docs/google-auth.md`）。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| WF-AUTH-T01 | 正常完成 OAuth 授權 | 端對端授權與 Token 落盤 | 使用者已備妥「電腦版應用程式」用戶端 JSON，Kindle 已開啟 SSH 連線且可連網 | 執行 `tools/google-auth.sh <用戶端 JSON>` 並在 Mac 瀏覽器登入同意權限 | 瀏覽器顯示「授權完成」；Kindle 建立權限 `600` 之 `google_client.json` 與 `google_token.json`；終端機僅顯示授權範圍且無任何機敏字串；`/tmp/oauth_setup.lua` 已刪除 |
| WF-AUTH-T02 | 未傳入有效用戶端檔案 | 參數檢查 | 執行腳本未給參數或路徑不存在 | 執行 `tools/google-auth.sh`（無效路徑） | 腳本立即印出用法並以非零結束碼退出，不建立 SSH 連線 |
| WF-AUTH-T03 | 誤用 Web 類型用戶端 JSON | 用戶端類型檢查 | 用戶端 JSON 頂層鍵為 `web` 而非 `installed` | 執行授權流程 | `oauth_setup.lua` 拒絕執行並提示改建 Desktop 用戶端，不建立 `google_token.json` |
| WF-AUTH-T04 | 使用者於授權頁按取消 | 拒絕授權處理 | 瀏覽器已開啟 Google 授權頁面 | 使用者點擊取消／拒絕存取 | 瀏覽器顯示「授權未完成」，Kindle 程式以非零結束碼退出並清除 `/tmp/oauth_setup.lua`，不寫入 `google_token.json` |
| WF-AUTH-T05 | 異常回呼或 state 不符 | CSRF 防護 | `oauth_setup.lua` 正在監聽埠 53690 | 瀏覽器請求其他路徑或攜帶錯誤 `state` | 回傳 HTTP 404「這不是授權回應」並繼續等待合法回呼，不接受未驗證的 `code` |
| WF-AUTH-T06 | 授權完成後抓得到資料 | 抓取端整合生效 | Kindle 已寫入有效 `google_token.json` 與 `google_client.json` | 觸發一次背景抓取（例如在範例畫面點一下或重新開啟看板） | `google.is_authorized()` 回傳 `true`；`tasks.json` 與 `events.json` 的個人行程更新，`panel_status.json` 不再標示 Google 未授權 |

## 測試實作

本流程仰賴 Mac SSH 通道、真實瀏覽器 OAuth 同意畫面與 Kindle 上 `oauth_setup.lua` 執行環境，無本機自動化單元測試檔；全部驗收以實機驗證案例執行。

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| WF-AUTH-M01 | 1. 確認 Kindle 已開啟 SSH 且連網，並於 Mac 備妥剛下載的 Desktop 用戶端 JSON。<br>2. 在 Mac 終端機執行 `tools/google-auth.sh <用戶端 JSON 路徑>`。<br>3. 於自動開啟的瀏覽器分頁完成本人登入與權限勾選（Tasks 讀寫、Calendar 唯讀）。 | 1. 瀏覽器顯示「✅ 授權完成，可以關掉這個分頁。」。<br>2. Mac 終端機只印出 `OK scopes: ...`，完全沒有印出 `client_secret`、`access_token` 或 `refresh_token`。<br>3. 檢查 Kindle `settings/dashboard/`：`google_client.json` 與 `google_token.json` 皆存在且權限為 `600`。<br>4. 檢查 Kindle `/tmp/oauth_setup.lua` 已被刪除。 |
| WF-AUTH-M02 | 1. 完成 WF-AUTH-M01 後，在 Kindle 觸發一次抓取。<br>2. 用 SSH 查看 `panel_status.json` 與 `tasks.json`、`events.json` 的修改時間（不要把內容帶離 Kindle）。 | 1. Google 狀態不是未授權，兩個快取檔在剛才更新。<br>2. 範例畫面列出待辦與今天的個人行程。<br>3. Mac 專案目錄執行 `git status` 與 `sh tools/spec-check.sh` 皆無新增或外洩憑證檔。 |
| WF-AUTH-M03 | 1. 於 Mac 執行 `tools/google-auth.sh /nonexistent.json`。<br>2. 另以測試用偽造 `{"web":{"client_id":"x","client_secret":"y"}}` JSON 執行一次（測試前先備份既有正式檔）。 | 1. 缺檔時立即印出 `usage` 並以非零結束碼結束。<br>2. Web 類型 JSON 於 Kindle 端被 `oauth_setup.lua` 拒絕並提示改建 Desktop 用戶端，未覆寫正式 token。 |
| WF-AUTH-M04 | 1. 啟動 `tools/google-auth.sh <測試用戶端 JSON>`。<br>2. 瀏覽器開啟後點擊「取消」拒絕授權。 | 瀏覽器顯示「授權未完成」，終端機報錯退出，Kindle `/tmp/oauth_setup.lua` 自動清理，未產生新的 `google_token.json`。 |
| WF-AUTH-M05 | 1. 啟動授權流程使 `oauth_setup.lua` 進入等待狀態。<br>2. 在 Mac 瀏覽器對本機轉發埠 53690 送出不含合法 `state` 的請求。<br>3. 之後再由原授權分頁完成同意（或靜置達 10 分鐘觀察逾時）。 | 1. 錯誤 `state` 請求收到 HTTP 404「這不是授權回應」，流程不被劫持也不中止。<br>2. 若靜置超過 10 分鐘未完成，Kindle 端印出逾時錯誤並結束清理暫存檔。 |
| WF-AUTH-M06 | 1. 於 Google 帳號權限管理頁撤銷看板存取權（或刪除 Kindle 上 `google_token.json`）。<br>2. 在 Kindle 觸發一次抓取。 | 1. 刪除 token 後：`google.is_authorized()` 為 `false`，`panel_status.json` 標示 Google 未授權，不當機。<br>2. 僅撤銷遠端權限時：換發 access token 收到 `invalid_grant` 回傳 `reauth`，`panel_status.json` 記錄錯誤，`crash.log` 記錄需重新授權。 |
