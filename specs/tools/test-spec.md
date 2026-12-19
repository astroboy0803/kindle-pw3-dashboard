# Mac 端開發工具 測試規格

## 驗收原則

- `spec-check.sh` 在 CI 執行必須通過；其他腳本以實際使用驗證。

## 測試範圍

- 涵蓋：TLS-B04、B05、B10（CI）；TLS-B01–B03、B06–B09（實際使用與實機）。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| TLS-T01 | 規格一致性 | TLS-B05 | repo 目前版本 | `sh tools/spec-check.sh` | 印出「全部通過」，exit 0 |
| TLS-T02 | 機敏掃描 | TLS-B04 | 在暫存檔寫入一個私人 IP 樣式 | 執行檢查 | 報告該檔與行號、exit 1；刪除後恢復通過 |
| TLS-T03 | 資料範例一致 | TLS-B10 | repo 目前版本 | `luajit tools/data-examples.lua \| diff - docs/data-examples.md` | 沒有差異 |

## 測試實作

| 案例 | 測試 |
|---|---|
| TLS-T01 | CI `.github/workflows/ci.yml` 的「規格檢查」步驟 |
| TLS-T02 | 實機驗證 TLS-M01 |
| TLS-T03 | CI `.github/workflows/ci.yml` 的「資料範例與程式一致」步驟 |

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| TLS-M01 | 同 TLS-T02（在 Mac 上） | 同 TLS-T02 |
| TLS-M02 | `deploy.sh` 後 `kor-restart.sh` | 看板以新版開啟，SSH 連線不中斷 |
| TLS-M03 | 搬走一個外掛檔後 `deploy.sh`，在 Kindle 列出外掛資料夾 | 舊檔不存在（TLS-B07；2026-12-20 已驗證） |
| TLS-M04 | 沒有 `custom/` 的外掛開啟看板 | 載入範例畫面（見 [sample](../sample/test-spec.md) SMP-M01） |
