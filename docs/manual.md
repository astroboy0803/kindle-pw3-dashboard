# 操作手冊

本手冊說明外掛選單、內建純文字範例畫面（`sample/`）的操作、閱讀輔助設定、安全檢核與開發者部署流程。若你在 `custom/app.lua` 實作了自己的畫面，互動方式以你自己的實作為準。

## 選單與範例畫面操作

在 KOReader 主選單開啟「**工具 → 看板**」：

| 選單項目 | 功能 |
|---|---|
| 開啟看板 | 開啟看板畫面（若有 `custom/app.lua` 則載入自訂畫面，否則載入 `sample/app.lua` 範例畫面） |
| 同步書庫（Google Drive） | 背景執行 `rclone` 把 Google Drive「Kindle 書庫」中的無 DRM 電子書同步到 Kindle（只增不刪，下載期間可繼續看書） |
| 畫面轉 180 度 | 切換橫放方向（PW3 無方向感應器，設定會立即寫檔） |
| KOReader 啟動時自動開啟看板 | 勾選後，每次啟動 KOReader 且未開啟書籍時自動進入看板 |

內建範例畫面（`sample/`）操作：

| 想做的事 | 怎麼做 |
|---|---|
| 立刻更新資料 | 點一下畫面任一處（背景子行程抓取天氣、假日、行程與待辦，完成後自動重畫） |
| 回到 KOReader 看書 | 長按畫面任一處 → 「離開看板，回到 KOReader？」選離開 |
| 關螢幕／休眠 | 按實體電源鍵；再按一次喚醒，會自動全頁重畫回到看板 |

範例畫面自動更新頻率：開啟後約 2 秒抓一次資料、時鐘每分鐘更新、整點 `:00` 自動重抓並全頁刷新清殘影。看板開著時 Kindle 不會自動休眠。

## 看書：查字典、翻譯與書庫同步

| 想做的事 | 怎麼做 |
|---|---|
| 查單字 | 長按英文單字 → 使用離線英漢字典（例如將 ECDICT 轉為台灣繁體後安裝） |
| 翻譯一段 | 長按後拖曳選取多個字 → 使用 KOReader 的 Google 翻譯（需要連網，選取的文字會送到 Google） |
| 調整多字長按動作 | KOReader 選單「設定 → 長按文字 → 選取多個字後的動作」可切換「翻譯」或「顯示選單」 |
| 同步新書 | 將無 DRM 的 EPUB／PDF／MOBI／AZW3／CBZ／TXT 放入 Google Drive 的「Kindle 書庫」資料夾，再按「工具 → 看板 → 同步書庫（Google Drive）」；書籍會存放在 Kindle 的 `documents/Kindle 書庫/`（只增不刪） |

離線字典安裝參考：下載 [ECDICT](https://github.com/skywind3000/ECDICT)（MIT）的 StarDict 版，在電腦上用 OpenCC `s2twp` 轉換解釋文字（詞條不變並重建索引），將轉換後的字典資料夾放到 Kindle 的 `koreader/data/dict/<名稱>/` 後重啟 KOReader。

## 安全檢核

- 授權與私人設定檔只存在 Kindle 的 `koreader/settings/dashboard/`：`google_client.json`、`google_token.json`、`sources.json`（含發布的 `.ics` 連結與日曆名稱），以及書庫同步用的 `/mnt/us/rclone/rclone.conf`。**不要複製到電腦、上傳到 repo 或傳給別人。**
- Kindle 的使用者儲存區為 FAT 檔案系統，無法設定權限隔離；接上 USB 時電腦可直接讀取上述檔案，請只接自己信任的電腦。
- Kindle 遺失、送人或不再使用時：
  1. 到 <https://myaccount.google.com/connections> 移除看板與 rclone 的存取權，或刪除 Google Cloud 上建立的 OAuth 用戶端。
  2. 若有使用發布的 `.ics` 行事曆連結，請至原行事曆服務取消發布或重設連結。
  3. 刪除 Kindle 上的 `koreader/settings/dashboard/` 與 `/mnt/us/rclone/`。
- 提交任何修改到 repo 前，請執行 `sh tools/spec-check.sh` 掃描機敏樣式。

## 故障排除

| 狀況 | 原因與處理 |
|---|---|
| 範例畫面未顯示待辦或 Google 行程 | 尚未完成 Google 授權，或授權已被撤銷：請照 [google-auth.md](google-auth.md) 重新授權 |
| 授權 7 天後失效 | Google Cloud「目標對象」停在「測試中」，請改為「正式版」後重新授權 |
| 發布的 `.ics` 行程未載入 | 確認 Kindle 上 `sources.json` 已填入有效的 `ics_url`，或檢查原行事曆服務是否已重設連結；詳細錯誤可查 `koreader/crash.log` 中 `dashboard` 開頭的訊息 |
| 天氣未更新 | 通常是 Wi-Fi 斷線或休眠後尚未重連；確認連網後點一下畫面手動重抓 |
| 找不到 rclone 無法同步書庫 | 尚未在 Kindle 安裝 `rclone`，請參考 [device-setup.md](device-setup.md#6-rclonegoogle-drive-唯讀) |
| 畫面有殘影 | 整點會全頁刷新；可按電源鍵休眠再喚醒或重新開啟看板觸發全頁重畫 |
| 文字出現方框 | 字型不含該字元（例如 emoji），繪圖模組會略過常見 emoji；其他缺字請確認字型是否已透過 `tools/fetch-fonts.sh` 部署 |

## 開發者：部署與截圖

需要 repo 根目錄的 `config.sh`（從 `config.example.sh` 複製，填 Kindle IP 與 SSH 金鑰；不提交）。

```sh
sh tools/fetch-fonts.sh          # 第一次：下載字型
sh tools/deploy.sh               # 送外掛與字型到 Kindle
sh tools/kor-restart.sh          # 重啟 KOReader（部署後一定要重啟）
sh tools/screenshot.sh out.png   # 截圖（可能含真實行程與待辦，不要提交）
```

- 錯誤紀錄：Kindle 上的 `/mnt/us/koreader/crash.log`。
- `kor-restart.sh` 使用 `[r]eader.lua` 樣式比對行程，避免誤砍 SSH 指令本身。
- `kor-restart.sh` 屬於強制結束，KOReader 尚未寫入磁碟的全域設定可能會遺失。若要修改 `settings.reader.lua` 或保留剛改好的 KOReader 設定，建議先按電源鍵休眠再喚醒（休眠時 KOReader 會存檔），停止 KOReader 後再操作。
- 單元測試：`cd kindle/dashboard.koplugin && luajit spec/run.lua`（會一併執行 `custom/spec/`）；規格與機敏檢查：`sh tools/spec-check.sh`。
