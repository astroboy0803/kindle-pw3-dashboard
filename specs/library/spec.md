# 書庫同步（`dashboard/library.lua`）

## 摘要

把 Google Drive 指定資料夾的電子書單向複製到 Kindle（rclone `copy`），只增不刪，由使用者手動觸發（新增書的頻率低，排程大多白跑，而且放書後最多要等一小時，所以不排程）。

## 職責與邊界

- 負責：同步設定（預設值與 Kindle 上的覆寫）、組出背景執行的 shell 指令、解讀 rclone 紀錄、結果訊息文字。
- 不負責：選單、連網、輪詢與通知（[plugin](../plugin/spec.md) PLG-B08）；rclone 安裝與 Drive 授權（[docs/manual.md](../../docs/manual.md)，由使用者本人授權）。

## 依賴與前置條件

- Kindle 上已安裝 rclone，且已有唯讀（`drive.readonly`）的 Drive 遠端設定；設定檔與 token 只存在 Kindle。
- 只同步無 DRM 的檔案（台灣著作權法第 80 條之 2 禁止規避防盜拷措施，本專案不協助移除 DRM）。

## 公開介面

| 介面 | 說明 |
|---|---|
| `config(override)` | 預設值疊上 `settings/dashboard/library.json` 的 `rclone`、`config`、`source`、`dest`（只採非空字串） |
| `quote(s)` | POSIX 單引號 |
| `command(cfg, log, done)` | 背景執行 `rclone copy` 的指令，紀錄寫到 `log`，結束碼寫到 `done` |
| `parse(log, code)` | → `{ ok, copied = {檔名} }` |
| `message(result)` | 給使用者看的結果文字 |

## 行為規格

| ID | 行為 |
|---|---|
| LIB-B01 | 預設來源 `gdrive:Kindle 書庫`、目的地 `/mnt/us/documents/Kindle 書庫`；覆寫只接受已知欄位的非空字串 |
| LIB-B02 | 一律用 `copy`，不用 `sync`：Drive 刪掉的書不會從 Kindle 刪除 |
| LIB-B03 | 只複製 epub、pdf、mobi、azw3、cbz、cbr、txt、fb2、djvu（不分大小寫） |
| LIB-B04 | 指令在背景執行、路徑一律單引號；完成時把結束碼寫入 `done` 檔 |
| LIB-B05 | 由紀錄中的「Copied (…)」行數出下載的檔案（只留檔名）；結束碼 0 才算成功 |
| LIB-B06 | 訊息：沒有新書 →「書庫已是最新，沒有新書」；有新書 → 本數與最多 5 個書名；失敗 → 提示確認 Wi-Fi，並附上已下載本數 |

## 實作設計

- 純函式，可在 Mac 以 luajit 測試；實際下載以實機驗證（PLG-M07–M10）。
