# KOReader 外掛入口（`main.lua`、`_meta.lua`）

## 摘要

把看板註冊成 KOReader 外掛：選單、啟動時自動開啟、畫面旋轉、開啟與離開看板。

## 職責與邊界

- 負責：選單項目與位置、設定（`dashboard_flip`、`dashboard_autostart`）、開啟時切橫式、離開時還原旋轉、離開確認框、啟動與回報書庫同步（同步內容見 [library](../library/spec.md)）。
- 不負責：看板內容。外掛開啟時，有 `custom/app.lua`（使用者自己的畫面，不在公開版）就載入它，否則載入範例畫面 `sample/app.lua`；兩者介面相同：`new{ on_exit_request }`、`start()`、`stop()`。

## 依賴與前置條件

- KOReader `WidgetContainer`、`ConfirmBox`、`UIManager`、`device`、`G_reader_settings`。
- 部署位置：`/mnt/us/koreader/plugins/dashboard.koplugin`（`tools/deploy.sh`）。

## 公開介面

| 介面 | 說明 |
|---|---|
| 選單「工具 → 看板」（工具選單第一項） | 開啟看板、同步書庫（Google Drive）、畫面轉 180 度、KOReader 啟動時自動開啟看板 |
| `Dashboard:open()`／`Dashboard:close()` | 開啟、離開 |
| `_meta.lua` | `fullname = "看板"` 與說明（不設已棄用的 `name` 欄位） |

## 行為規格

| ID | 行為 |
|---|---|
| PLG-B01 | 開啟時記住目前旋轉，切成順時針橫式；勾選「畫面轉 180 度」時改逆時針（PW3 沒有方向感應器） |
| PLG-B02 | 離開時還原旋轉並通知 KOReader 重新排版 |
| PLG-B03 | 長按看板 → 確認框「離開看板，回到 KOReader？」，確定才離開 |
| PLG-B04 | 勾選自動開啟，或外掛資料夾有開發用的 `autostart` 檔時，KOReader 在檔案管理員畫面啟動就開看板（打開書時不會） |
| PLG-B06 | 切換兩個選單開關時立即寫入設定檔（`G_reader_settings:flush()`），KOReader 被強制結束也不會遺失 |
| PLG-B07 | 「看板」排在「工具」選單第一項（檔案管理員與閱讀畫面都是）；使用者自訂的選單順序檔仍優先 |
| PLG-B08 | 「同步書庫」：未連網時先依 KOReader 網路設定連線；在背景執行一次同步，期間可繼續操作，再按一次只提示「同步中」；完成後跳出結果（新書書名或「沒有新書」或失敗提示），有新書時重新整理檔案瀏覽器；30 分鐘未完成視為逾時 |
| PLG-B05 | 開啟時把 `preventScreenSaver` 設為 0（清除舊版本留下的設定），讓電源鍵有效 |

## 實作設計

- 測試接點：無（需要 KOReader），以實機驗證。
