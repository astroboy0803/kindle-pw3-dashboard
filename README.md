# kindle-pw3-dashboard

給 Kindle Paperwhite 3 + KOReader 使用的電子紙看板工具組：提供在 Kindle 本機抓取資料的模組、部署與 OAuth 授權工具，以及一個純文字範例畫面（`sample/`），讓你直接**設計自己的看板畫面**，同時照樣能用 KOReader 看書。

不需要另外架伺服器：這是一個 KOReader 外掛，在 Kindle 上透過背景子行程自己抓資料、寫入本機快取，再由畫面讀取繪製。

## 可以抓哪些資料

各模組回傳的資料結構與快取格式，詳見自動產生的 [docs/data-examples.md](docs/data-examples.md)。

- 🌤 **天氣（Open-Meteo）**：1～2 個城市的目前天氣、三天預報與 72 小時逐時降雨機率，免 API 金鑰（`dashboard/weather.lua`、`dashboard/fetcher.lua`）
- 🗓 **台灣國定假日與補班日**：依年份抓取公開的台灣辦公日曆並產出 6×7 月曆格資料（`dashboard/calendar.lua`）
- ✅ **Google Tasks 待辦**：讀取清單與未完成待辦（含子工作層級與到期狀態），支援寫回完成（`dashboard/google.lua`、`dashboard/tasks.lua`）
- 📅 **Google 日曆**：讀取指定日曆的行程並展開跨日與重複事件（`dashboard/google.lua`、`dashboard/agenda.lua`）
- 📆 **發布的 `.ics` 行事曆**：解析並展開 Outlook／iCalendar `.ics` 連結中的週期、例外與取消事件（`dashboard/ics.lua`）
- 📚 **Google Drive 書庫同步**：透過 Kindle 上的 `rclone` 手動把 Drive 資料夾裡的無 DRM 電子書同步到 Kindle，只新增、不刪除（`dashboard/library.lua`）
- 🖥️ **內建純文字範例畫面（`sample/`）**：單頁橫向顯示時鐘、天氣、今日行程與待辦，用來確認各資料來源正常運作，也可當成自訂畫面的起點

## 設計自己的畫面

本專案將「資料抓取／快取」與「畫面呈現」分開，你可以直接用自己的版面取代範例畫面：

1. 在 `kindle/dashboard.koplugin/custom/app.lua` 放自己的畫面模組（`custom/` 不包含在公開 repo 中）。
2. `main.lua` 開啟看板時，若偵測到 `custom/app.lua` 就會載入它；不存在時則使用內建的 `sample/app.lua`。
3. 建議從複製 `kindle/dashboard.koplugin/sample/` 到 `custom/` 開始改寫，介面須提供：
   - `App:new{ on_exit_request = function() ... end }`
   - `App:start()`（建立並顯示畫面、排程更新與觸控）
   - `App:stop()`（取消排程、終止背景抓取並關閉畫面）
4. **讀取資料**：背景抓取模組（`dashboard/fetcher.lua`、`dashboard/panel_fetch.lua`）會把資料寫進 Kindle 的 `koreader/settings/dashboard/` 快取 JSON，你的畫面直接透過 `dashboard/store.lua` 或 `fetcher.load_cache()` 讀取。各快取檔結構見 [docs/data-examples.md](docs/data-examples.md) 的「快取檔」一節。
5. **撰寫測試**：自己畫面的純邏輯測試可放在 `kindle/dashboard.koplugin/custom/spec/`，執行 `spec/run.lua` 時會一併跑完；若有對應規格，可選用放在 `specs/custom/`。

## 需要準備

| 項目 | 說明 |
|---|---|
| Kindle Paperwhite 3（第 7 代） | 只在這個型號測試過；其他型號**未測試**，解析度與觸控可能不同 |
| 越獄 | 作者驗證過韌體 5.16.2.1.1 搭配 WinterBreak2（依你的韌體版本選擇適合的方法） |
| KOReader | 開源閱讀器，看板以它的外掛形式執行 |
| 一台 Mac 或 Linux 電腦 | 用來部署外掛與執行 Google 授權；需要 `sh`、`ssh`、`curl`、`tar`（`tools/google-auth.sh` 只在 macOS 驗證過） |
| Google 帳號（選用） | 若需要同步 Google Tasks 或 Google 日曆，需自行建立一組免費的 OAuth 用戶端 |
| Wi-Fi | Kindle 需要連網才能更新天氣、假日、待辦與行程 |

> ⚠️ 越獄有風險，可能讓裝置失去保固或在操作失誤時無法開機。請先讀懂社群官方說明再動手，風險由你自行承擔。

## 安裝教學

### 1. 越獄並安裝 KOReader

本專案**不提供**完整越獄教學，請照社群官方說明操作（作者驗證過的組合見 [docs/device-setup.md](docs/device-setup.md)）：

- 越獄：[kindlemodding.org](https://kindlemodding.org/)（可用 Jailbreak Wizard 依型號與韌體選方法）
- 安裝 KOReader：[KOReader 的 Kindle 安裝說明](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices)

完成後，請先確認 Kindle 能正常開啟 KOReader，再繼續下一步。

### 2. 開啟 SSH

部署與授權都透過 SSH 連到 Kindle。

1. 在電腦上產生一組專用金鑰（私鑰只留在自己電腦，不要放進任何 repo）：
   ```sh
   ssh-keygen -t ed25519 -f ~/.ssh/<kindle_key>
   ```
2. 把公鑰（`<kindle_key>.pub` 的內容）放到 Kindle 的 `koreader/settings/SSH/authorized_keys`（用 USB 接電腦複製即可）。
3. 讓 Kindle 開機時自動啟動只允許金鑰登入的 dropbear SSH（port 2222），並開放防火牆。詳細步驟與復原方式見 [docs/device-setup.md](docs/device-setup.md#5-ssh)。
4. 測試連線：
   ```sh
   ssh -i ~/.ssh/<kindle_key> -p 2222 root@<KINDLE_IP>
   ```

小提醒：Kindle 的防火牆會擋 ping，**ping 不通不代表離線**；Kindle 用 USB 接電腦或螢幕休眠時，SSH 會中斷。建議在路由器幫 Kindle 設定固定 IP（DHCP 保留）。

### 3. 建立本機設定

```sh
git clone https://github.com/<你的帳號>/kindle-pw3-dashboard.git
cd kindle-pw3-dashboard
cp config.example.sh config.sh
```

編輯 `config.sh`，填入 Kindle 的 IP、SSH 金鑰路徑，以及（選填）不希望意外提交到 repo 的敏感詞：

```sh
KINDLE_IP="<KINDLE_IP>"
KINDLE_SSH_PORT=2222
KINDLE_SSH_KEY="$HOME/.ssh/<kindle_key>"
SENSITIVE_WORDS=""
```

`config.sh` 已列在 `.gitignore`，只會留在你自己的電腦上。

### 4. 下載字型並部署

```sh
sh tools/fetch-fonts.sh   # 第一次：下載 Noto Sans TC 字型
sh tools/deploy.sh        # 把外掛與字型送到 Kindle
sh tools/kor-restart.sh   # 重新啟動 KOReader（部署後一定要重啟）
```

### 5. Google 授權（選用，由你本人在瀏覽器同意）

若需要讀取 Google Tasks 或 Google 日曆，請在 Google Cloud 建立一組自己的 OAuth 用戶端：

1. 到 [Google Cloud Console](https://console.cloud.google.com/) 建立專案，啟用 **Google Tasks API** 與 **Google Calendar API**。
2. 在「Google Auth Platform」設定同意畫面（目標對象選「外部」），並把發布狀態改成「**正式版**」。停在「測試中」的話，授權 **7 天後就會失效**。
3. 建立用戶端，類型選「**電腦版應用程式**」（Desktop app），下載 JSON 檔。
4. 執行：
   ```sh
   sh tools/google-auth.sh ~/Downloads/client_secret_xxxx.json
   ```
   腳本會把用戶端檔案送到 Kindle 並建立 SSH 通道。腳本會印出授權網址並嘗試自動開啟瀏覽器（macOS 用 `open`、Linux 用 `xdg-open`；Linux 尚未實機驗證，沒有自動開啟時請手動複製網址）。**請你本人登入並按同意**，看到「授權完成」即可關掉分頁。

授權結果（token）由 Kindle 自己向 Google 換取並保存，不會存在電腦上。因為只有你自己使用，不需要送 Google 審查；授權時若看到「Google 尚未驗證這個應用程式」，按「進階」→「前往（你的應用程式名稱）」即可。完整步驟見 [docs/google-auth.md](docs/google-auth.md)。

### 6. 設定行程來源與城市

用 SSH 或 USB 在 Kindle 的 `koreader/settings/dashboard/` 放入設定檔（格式與驗證規則見 [specs/settings/spec.md](specs/settings/spec.md)）。

**`sources.json`**：行程來源與顯示標題

```json
{
  "ics_url": "<發布的 .ics 網址>",
  "ics_title": "工作",
  "google_calendars": ["<日曆名稱>"],
  "google_title": "個人"
}
```

- `ics_url`：任何可公開存取的 `.ics` 行事曆連結（例如從 Outlook「設定 → 行事曆 → 共用行事曆 → 發布行事曆」取得）。**這個網址本身就是憑證**，任何人拿到都能查看行程。
- `google_calendars`：要讀取的 Google 日曆名稱，可列多個；留空時讀取主日曆。
- `ics_title`、`google_title`：來源顯示名稱（預設「工作」與「個人」，最多 8 個字）。
- 不需要的來源可以省略。

**`cities.json`**：天氣城市的名稱與經緯度（1～2 個，依顯示順序）

```json
[
  { "name": "台北", "lat": 25.0330, "lon": 121.5654 }
]
```

未放置此檔時預設只有台北（台北 101 的座標）；城市名稱最多 4 個字，要第二個城市就在陣列再加一筆。修改設定檔後重新開啟看板即可生效。

### 7. 開啟看板

在 KOReader 主選單「工具 → 看板」：

- 「開啟看板」：立即開啟（預設使用 `sample/` 純文字範例畫面）
- 「同步書庫（Google Drive）」：手動同步無 DRM 電子書
- 「畫面轉 180 度」：PW3 沒有方向感應器，想把 Kindle 倒過來放時使用
- 勾選「**KOReader 啟動時自動開啟看板**」：之後開啟 KOReader 就直接進入看板

### （選用）Google Drive 書庫同步

在 Kindle 上安裝 [rclone](https://rclone.org/) 並以唯讀權限授權 Google Drive（步驟見 [docs/device-setup.md](docs/device-setup.md#6-rclonegoogle-drive-唯讀)），把無 DRM 的電子書放進 Drive 的「Kindle 書庫」資料夾，再按選單「工具 → 看板 → 同步書庫（Google Drive）」。同步只新增、不刪除。

## 範例畫面日常使用

| 想做的事 | 怎麼做 |
|---|---|
| 立刻更新資料 | 點畫面任一處 |
| 回到 KOReader 看書 | 長按畫面任一處 → 確認離開 |
| 休眠／喚醒 | 按電源鍵；喚醒後自動全頁重畫回到看板 |

自動更新頻率：時鐘每分鐘；天氣、假日、待辦與行程每小時整點。看板開著時 Kindle 不會自動休眠。完整操作與故障排除見 [docs/manual.md](docs/manual.md)。

## 安全提醒

- **授權檔只存在 Kindle**：`koreader/settings/dashboard/` 裡的 `google_client.json`、`google_token.json`、`sources.json`（含行事曆網址與日曆名稱），以及書庫同步用的 `rclone.conf`。不要複製到電腦、上傳到 repo 或傳給別人。
- **Kindle 的使用者儲存區是 FAT 檔案系統，無法透過權限隔離**：任何能登入 Kindle 的人都讀得到這些檔案。
- **用 USB 接電腦時，電腦可以直接讀到上述檔案**。只接自己信任的電腦。
- **Kindle 遺失、送人或出售時**：
  1. 到 [Google 帳戶的第三方存取權](https://myaccount.google.com/connections) 移除看板（與 rclone）的存取權，或直接在 Google Cloud Console 刪除這組用戶端。
  2. 若有使用發布的 `.ics` 行事曆連結，請至原行事曆服務取消發布或重設連結，讓舊網址失效。
  3. 刪除 Kindle 上的 `koreader/settings/dashboard/` 與 rclone 設定。
- 發 Pull Request 前請執行 `sh tools/spec-check.sh`，它會掃描常見的機敏資料樣式。

## 開發者

### 目錄結構

```
kindle-pw3-dashboard/
├── kindle/
│   ├── dashboard.koplugin/   KOReader 外掛（部署到 Kindle 的程式）
│   │   ├── main.lua、_meta.lua
│   │   ├── dashboard/<模組>.lua   共用資料抓取、解析、快取與繪圖模組
│   │   ├── sample/           內建純文字範例畫面（app.lua、summary.lua）
│   │   ├── custom/           （選用，自行建立）你自己的畫面與測試，不在公開 repo
│   │   ├── spec/             單元測試與自編測試資料
│   │   └── tools/            在 Kindle 上執行的授權工具（oauth_setup.lua）
│   ├── documents/、system/   SSH 開機設定（裝機用）
├── specs/                    模組與流程規格（SDD）
├── standards/                開發規範與規格模板
├── docs/                     使用者文件、資料範例、裝機與授權說明
├── dependencies/             第三方元件與外部服務查證
├── tools/                    電腦端部署、授權、資料範例與檢查腳本
└── .github/workflows/        CI
```

### 規格驅動開發（SDD）

本專案採用規格驅動開發（SDD），規格用 Given／When／Then（BDD）描述，並先寫測試再寫程式（TDD）。流程與模板見 [standards/](standards/README.md)。

- 每個模組在 `specs/<模組>/` 有 `spec.md`（行為規格，ID 如 `ICS-B01`）與 `test-spec.md`（測試案例，ID 如 `ICS-T01`，並對應到實際測試）。
- [specs/index.md](specs/index.md) 列出每個程式檔的 SHA-256 與主要規格；程式改了，規格也要一起檢查。
- `tools/spec-check.sh` 會檢查三件事：索引雜湊是否一致、test-spec 引用的測試是否真的存在、已追蹤檔案是否含機敏資料。

### 測試

需要 [LuaJIT](https://luajit.org/) 2.1 與 Python 3：

```sh
(cd kindle/dashboard.koplugin && luajit spec/run.lua)        # 全部單元測試（含 custom/spec/）
(cd kindle/dashboard.koplugin && luajit spec/run.lua ics)    # 只跑檔名含 ics 的測試
sh tools/spec-check.sh                                        # 規格與機敏檢查
sh tools/spec-check.sh --update                               # 核對規格後更新索引雜湊
```

本機測試只驗證純邏輯；畫面、觸控、休眠與網路行為以 Kindle 實機為準。部署後截圖：`sh tools/screenshot.sh out.png`（截圖會含你的真實行程與待辦，**不要提交**）。

### CI

GitHub Actions（[.github/workflows/ci.yml](.github/workflows/ci.yml)）在每次 push 與 Pull Request 時於 Ubuntu 安裝 LuaJIT，執行全部單元測試、`tools/spec-check.sh`，並確認 `docs/data-examples.md` 與 `tools/data-examples.lua` 的輸出一致。

### 貢獻

- 測試資料一律自編，不要使用真實的行程、待辦或行事曆內容。
- 不要提交 `config.sh`、任何 token 或用戶端 JSON、Kindle 截圖或字型檔（字型由 `tools/fetch-fonts.sh` 下載）。

## 限制

- 介面文字與國定假日資料以**台灣**為主（繁體中文、台灣放假日資料）。
- 天氣最多 **兩個城市**（`cities.json`），預設只有台北。
- 範例畫面與截圖腳本針對 PW3 的 **1448×1072 橫向**驗證；其他解析度未測試。
- 只在 Kindle Paperwhite 3 實機驗證過，其他型號未測試。
- 台灣放假日資料來自社群維護的公開資料，新年度資料公布前不會標示該年假日。

## 授權

本專案以 [GNU Affero General Public License v3.0](LICENSE)（AGPL-3.0）授權。

### 第三方元件與資料

| 元件／服務 | 用途 | 授權 |
|---|---|---|
| [KOReader](https://github.com/koreader/koreader) | 外掛執行環境 | AGPL-3.0 |
| [Noto Sans TC](https://fonts.google.com/noto/specimen/Noto+Sans+TC) | 中文字型（安裝時下載，不包含在 repo） | SIL Open Font License 1.1 |
| [Open-Meteo](https://open-meteo.com/) | 天氣預報 API | 資料以 CC BY 4.0 提供，非商業使用免金鑰 |
| [ruyut/TaiwanCalendar](https://github.com/ruyut/TaiwanCalendar) | 台灣國定假日與補班日資料 | 見該專案說明 |
| [rclone](https://rclone.org/) | Google Drive 書庫同步（選用，需另外安裝） | MIT |
| [ECDICT](https://github.com/skywind3000/ECDICT) | 英漢字典（選用，自行下載安裝，見 [docs/manual.md](docs/manual.md)） | MIT |

天氣資料來源：[Weather data by Open-Meteo.com](https://open-meteo.com/)。
