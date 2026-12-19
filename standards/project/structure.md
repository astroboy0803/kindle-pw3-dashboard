# 目錄結構與存放邊界

## 目錄結構

```
kindle-pw3-dashboard/
├── AGENTS.md                 代理與協作規則（入口）
├── README.md                 專案全貌、工具組介紹與快速開始
├── standards/                開發規範與模板
├── specs/                    模組與流程規格（SDD）
│   ├── index.md              程式檔 ↔ SHA-256 ↔ 主要規格
│   ├── <模組>/               spec.md、test-spec.md（必要時 examples.md、diagrams.md）
│   ├── workflows/<流程>/     跨模組流程的流程圖與測試規格
│   └── custom/               （選用，不在公開版）使用者自己畫面的規格
├── docs/                     使用者文件：操作手冊、裝機、授權與資料範例
│   └── data-examples.md      自動產生的各模組資料與快取範例（勿手改）
├── dependencies/             第三方元件與外部服務查證
├── kindle/
│   ├── dashboard.koplugin/   KOReader 外掛（部署到 Kindle 的正式程式）
│   │   ├── main.lua、_meta.lua
│   │   ├── dashboard/<模組>.lua   共用資料抓取、解析、快取與繪圖模組
│   │   ├── sample/           內建純文字範例畫面（app.lua、summary.lua）
│   │   ├── custom/           （使用者自行建立，不在公開版）自訂畫面 app.lua 與 custom/spec/
│   │   ├── spec/             單元測試（<模組>_spec.lua）、測試輔助與 fixtures/
│   │   └── tools/            在 Kindle 上執行的一次性工具（oauth_setup.lua）
│   ├── documents/、system/   越獄後 SSH 設定（裝機用）
├── tools/                    電腦端開發、部署、授權與檢查腳本
└── .github/workflows/        CI
```

## 存放邊界

- `kindle/dashboard.koplugin/dashboard/`：共用核心模組，一個模組一個檔案；模組名稱即 `specs/<模組>/` 的名稱。
- `kindle/dashboard.koplugin/sample/`：內建的純文字範例畫面，展示所有資料來源並作為自訂畫面的起點。
- `kindle/dashboard.koplugin/custom/`：由使用者自行建立的自訂畫面目錄（不在公開版中），入口為 `custom/app.lua`；自己的單元測試放 `custom/spec/`，`spec/run.lua` 會一併執行。
- `kindle/dashboard.koplugin/spec/`：共用模組單元測試 `<模組>_spec.lua`，不內嵌在正式程式；`spec/fixtures/` 只放**自編的合成資料**（唯一例外：公開的台灣行事曆 JSON）。部署腳本不會把 `spec/` 送上 Kindle。
- `specs/`：只放規格；不放程式、不放過程紀錄。跨模組流程放 `specs/workflows/<流程>/`；使用者自訂畫面的規格可選用放在 `specs/custom/`（不在公開版）。
- `specs/index.md`：列公開版的正式程式（外掛內共用與範例 `.lua`、`tools/*.sh`、`kindle/dashboard.koplugin/tools/*.lua`），排除測試檔、字型與使用者自己的 `custom/`。
- `docs/`：放使用者會直接參考的操作、裝機、授權文件；`docs/data-examples.md` 由 `luajit tools/data-examples.lua` 自動產生，不手動編輯。
- `tools/`：電腦端腳本；共用連線與檢查設定由本機 `config.sh` 提供（不提交，範本是 `config.example.sh`）。
- **不建立**：`HANDOFF-*.md`、工作紀錄檔、空目錄、`scripts/` 之類與 `tools/` 重複的目錄。
- **全 repo 禁止提交**：
  - 發布的行事曆 `.ics` 網址、Google 用戶端 JSON、OAuth Token、指定的日曆名稱、`rclone.conf`、Kindle IP、SSH 金鑰與 `config.sh`
  - 使用者真實的行程、待辦、對話內容與完整終端機輸出
  - Kindle 截圖（可能含真實行程與待辦）、`cache/`、下載暫存、字型檔（由 `tools/fetch-fonts.sh` 下載）
