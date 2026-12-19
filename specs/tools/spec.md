# Mac 端開發工具（`tools/`）

## 摘要

部署、重啟、截圖、下載字型與規格檢查。連線設定來自本機 `config.sh`（不提交）。

## 公開介面

| 腳本 | 用途 |
|---|---|
| `_common.sh` | 讀 `config.sh`，提供 `$SSH`、`$SCP`、`$ROOT` |
| `deploy.sh` | 字型（只在缺少時）與外掛送到 Kindle；排除各層的 `spec/`、`fonts/`、`._*`、`.DS_Store` |
| `kor-restart.sh` | 喚醒 Kindle、結束 KOReader、等舊行程結束後重新啟動 |
| `screenshot.sh [輸出檔]` | 讀 `/dev/fb0`（8 bpp、stride 1088），裁切並轉成橫式 PNG（需 `.venv` 的 Pillow） |
| `fetch-fonts.sh` | 下載 Noto Sans TC Bold、Black |
| `google-auth.sh` | 一次性授權（見 [oauth_setup](../oauth_setup/spec.md)） |
| `spec-check.sh [--update]` | 索引雜湊、test-spec 追溯、機敏掃描（[standards/sdd/standard.md](../../standards/sdd/standard.md)） |
| `data-examples.lua` | 用自編資料執行共用模組，輸出 [docs/data-examples.md](../../docs/data-examples.md) |

## 行為規格

| ID | 行為 |
|---|---|
| TLS-B01 | 所有連線設定（IP、埠、金鑰路徑）只從 `config.sh` 讀取，腳本內不寫死 |
| TLS-B02 | `kor-restart.sh` 的行程比對寫成 `[r]eader.lua`、`[k]oreader.sh`，避免比對到自己的 SSH 指令 |
| TLS-B03 | `kor-restart.sh` 等 `koreader.sh` 完全結束再啟動，避免新舊行程重疊 |
| TLS-B04 | `spec-check.sh` 掃描已追蹤與未忽略的檔案；內建樣式涵蓋私人 IP（192.168／10／172.16–31）、一般 email（排除 example.com 與 noreply）、Google token 與用戶端密鑰、私鑰與 SSH 公鑰；`config.sh` 的 `SENSITIVE_WORDS` 可追加只存在本機的關鍵字，比對不分大小寫；命中時只顯示檔名與行號，不顯示內容 |
| TLS-B05 | `spec-check.sh` 檢查索引列的雜湊、主要規格存在、正式程式沒有漏列，以及 test-spec 引用的測試名稱存在 |
| TLS-B06 | `screenshot.sh` 的輸出含真實資料，預設寫到已忽略的 `cache/` |
| TLS-B07 | `deploy.sh` 先解開到新資料夾再整個替換，repo 刪除或搬走的檔案不會殘留在 Kindle |
| TLS-B08 | `google-auth.sh` 印出授權網址，並在 macOS 用 `open`、其他系統有 `xdg-open` 時自動開啟瀏覽器 |
| TLS-B09 | `spec-check.sh` 另外讀取選用的 `specs/custom/index.md`（自己的畫面），`custom/`、`sample/` 的程式也必須列在其中一個索引；test-spec 可引用 `custom/spec/` 的測試 |
| TLS-B10 | `data-examples.lua` 的輸出與已提交的 `docs/data-examples.md` 一致（CI 檢查） |

## 實作設計

- 測試接點：`spec-check.sh` 由 CI 每次執行；其餘以日常開發使用驗證。
