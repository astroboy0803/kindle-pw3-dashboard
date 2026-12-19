# Google 授權（Tasks 讀寫、日曆唯讀）

看板要讀寫 Google Tasks、讀取指定日曆的行程，需要一組自己的 OAuth 用戶端。
**這些步驟由帳號擁有者本人操作**；用戶端憑證與授權 token 只放在 Kindle 上，不進 repo。

## 為什麼不用「在 Kindle 上輸入代碼」那種登入
Google 的「電視與輸入受限裝置」流程不開放 Tasks 與 Calendar 權限，所以改用「電腦版應用程式」用戶端：
授權網頁在電腦的瀏覽器開，Google 把結果導回 `http://127.0.0.1:<port>`，這個 port 經 SSH 通道直接連到 Kindle，
由 Kindle 自己換取並保存 token（token 不經過電腦的硬碟）。

## 一、建立用戶端（只做一次，約 10 分鐘）

1. 開 <https://console.cloud.google.com/>，用要同步的 Google 帳號登入。**已經有 Google Cloud 專案也可以沿用**：跳過第 2 步、切到該專案，確認 Tasks API 與 Calendar API 已啟用、發布狀態為正式版，並另外建一個專用的「電腦版應用程式」用戶端（不要共用其他程式的用戶端，日後才能單獨撤銷）。
2. 上方專案選單 →「新增專案」，名稱可自訂（例如 `kindle-dashboard`）→ 建立，並切換到這個專案。
3. 「API 和服務」→「程式庫」，搜尋並**啟用**：
   - Google Tasks API
   - Google Calendar API
4. 「Google Auth Platform」（舊名「OAuth 同意畫面」）→ 開始設定：
   - 應用程式名稱：可自訂（例如 `Kindle 看板`）；使用者支援電子郵件：自己的信箱
   - 目標對象：**外部**
   - 聯絡資訊：自己的信箱 → 同意政策 → 建立
5. 「目標對象」頁 → 發布狀態按「**發布應用程式**」（改成「正式版」）。
   - 停在「測試中」的話，授權 **7 天就會失效**，看板會斷線。
   - 正式版不必送 Google 審查（只有自己用），授權時會看到「Google 尚未驗證這個應用程式」，按「進階」→「前往（你的應用程式名稱）（不安全）」即可。
6. 「用戶端」→「建立用戶端」：
   - 應用程式類型：**電腦版應用程式**（Desktop app）
   - 名稱：可自訂（例如 `kindle`）
   - 建立後按「**下載 JSON**」，檔名類似 `client_secret_xxxx.json`，存在「下載」資料夾即可。

## 二、在 Kindle 上授權

```sh
sh tools/google-auth.sh ~/Downloads/client_secret_xxxx.json
```

腳本會：
1. 把用戶端 JSON 複製到 Kindle `koreader/settings/dashboard/google_client.json`（電腦上那份可以自己刪掉，或收在安全的地方）。
2. 開一條 SSH 通道，在 Kindle 上啟動一次性的授權接收程式。
3. 在瀏覽器開啟 Google 授權頁（`google-auth.sh` 僅在 macOS 驗證過自動開啟瀏覽器；Linux 請手動複製終端機印出的網址到瀏覽器開啟）：勾選「查看及編輯你的工作」、「查看你的日曆」→ 繼續。
4. 看到「授權完成」即可關掉分頁；token 存在 Kindle `koreader/settings/dashboard/google_token.json`（權限 600）。

## 撤銷
- <https://myaccount.google.com/permissions> → 找到你建立的應用程式名稱 → 移除存取權。
- 刪除 Kindle 上的 `google_token.json`、`google_client.json`。
- 不再使用時，可在 Cloud Console 刪除整個專案。
