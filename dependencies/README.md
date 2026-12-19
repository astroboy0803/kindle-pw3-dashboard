# 第三方依賴與外部服務

只列已在實機驗證過的版本與行為；未驗證的不得聲稱支援。

## 執行環境

| 元件 | 版本／來源 | 用途 | 驗證 |
|---|---|---|---|
| Kindle Paperwhite 3（第 7 代） | 韌體 5.16.2.1.1 | 硬體 | 實機 |
| WinterBreak2 | 越獄工具 | 取得 root、擋 OTA | 實機（見 [docs/device-setup.md](../docs/device-setup.md)） |
| KOReader | v2026.07.1（`kindlepw2`） | 外掛執行環境 | 實機 |
| LuaJIT | 2.1（KOReader 內附） | 語言 | 實機；本機測試可用 `luajit` |
| KOReader API | `UIManager`、`TextWidget`、`ImageWidget`（nanosvg）、`InputContainer`、`ffi/util.runInSubProcess`、`socketutil`、`rapidjson`、`Device.powerd` | 繪圖、排程、觸控、背景子行程、HTTP、JSON、休眠 | 實機 |
| Noto Sans TC Bold／Black | Google Fonts（SIL OFL） | 中文字型；由 `tools/fetch-fonts.sh` 下載，不提交 | 實機（不含 emoji，繪圖模組會略過常見表情符號） |
| rclone | `linux-arm-v7` 靜態執行檔（Google Drive 唯讀授權，存在 Kindle） | 手動書庫同步（選用） | 實機 |

## 外部服務

| 資料 | 來源 | 授權 | 抓取頻率 | 備註 |
|---|---|---|---|---|
| 天氣 | [Open-Meteo Forecast API](https://open-meteo.com/en/docs) | 免金鑰（非商業） | 每小時整點＋手動更新 | 欄位與範例見 [docs/data-examples.md](../docs/data-examples.md) 與 [specs/weather/spec.md](../specs/weather/spec.md) |
| 台灣放假日 | [ruyut/TaiwanCalendar](https://github.com/ruyut/TaiwanCalendar)（`https://cdn.jsdelivr.net/gh/ruyut/TaiwanCalendar/data/{YEAR}.json`） | 無 | 每年一次；瀏覽至缺資料年份時補抓 | 新年度資料公布前會回傳 404 |
| 待辦 | Google Tasks API（`tasklists.list`、`tasks.list`、`tasks.patch`） | OAuth scope `auth/tasks` | 每小時整點＋手動更新；完成時背景寫回 | 含子工作層級 |
| Google 日曆行程 | Google Calendar API（`calendarList.list`、`events.list`，`singleEvents=true`） | OAuth scope `auth/calendar.readonly` | 每小時整點＋手動更新 | 依 Kindle 上 `sources.json` 的 `google_calendars` 抓取（留空則抓主日曆） |
| 發布的 `.ics` 行事曆 | 任何可存取的 Outlook／iCalendar `.ics` 連結 | 網址本身即憑證，只存在 Kindle | 每小時整點＋手動更新 | 實測約 1 MB 檔案在 Kindle 下載約 6 秒；支援展開週期、例外與 `Taipei Standard Time` 等時區名稱 |
| OAuth 端點 | `oauth2.googleapis.com/token` | 電腦版應用程式用戶端＋PKCE | token 到期前自動更新 | Google 裝置流程不開放 Tasks／Calendar scope，因此透過本機 loopback＋SSH 通道授權 |
| 書庫同步（選用） | Google Drive（經 `rclone`） | `drive.readonly` | 手動觸發（選單「同步書庫」） | 只新增、不刪除；支援無 DRM 之 EPUB／PDF 等常見格式 |

## Kindle 系統介面

| 介面 | 用途 |
|---|---|
| `lipc-set-prop com.lab126.powerd preventScreenSaver 0` | 開啟看板時不封鎖實體電源鍵 |
| `lipc-set-prop com.lab126.powerd touchScreenSaverTimeout 1`（經 `Device.powerd:resetT1Timeout()`） | 每分鐘重設休眠計時，讓看板不自動休眠但電源鍵仍有效 |
| `lipc-get-prop com.lab126.powerd state` | 開發時確認裝置是否處於喚醒狀態 |
| `/dev/fb0`（8 bpp、stride 1088） | `tools/screenshot.sh` 截圖 |
