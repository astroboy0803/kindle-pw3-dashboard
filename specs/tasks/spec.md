# Google Tasks 項目（`dashboard/tasks.lua`）

## 摘要

整理 Google Tasks 一個清單的項目：去掉已完成、刪除與隱藏的工作，依 Google 的 position 排序並讓子工作接在母工作後面；另外提供只取日期的到期日。本模組不含任何顯示邏輯。

## 職責與邊界

- 負責：
  - 過濾已完成、刪除、隱藏與格式不對的項目。
  - 依 position 排序，子工作緊接在母工作後面。
  - 從 `due` 取出到期日期。
- 不負責：
  - Tasks API 呼叫、完成寫回、OAuth（[google](../google/spec.md)、[panel_fetch](../panel_fetch/spec.md)）。
  - 到期標籤文字、分頁、點選完成的互動，由使用這份資料的畫面自行決定。

## 使用情境

- 畫面取得某個清單的 `items`（[panel_fetch](../panel_fetch/spec.md) 存進快取的 tasks.list 結果）後，呼叫 `tasks.sorted(items)` 得到要顯示的順序，再用 `tasks.due_date(item.due)` 取到期日期，自行決定標籤與版面。
- 範例：[examples.md](examples.md)。

## 依賴與前置條件

- 外部服務：Google Tasks API tasks.list（見 [dependencies/README.md](../../dependencies/README.md)），授權見 [docs/google-auth.md](../../docs/google-auth.md)。
- 依賴：[util](../util/spec.md)。
- 執行環境：純 Lua。

## 公開介面

| 介面 | 輸入 | 輸出 | 失敗 |
|---|---|---|---|
| `M.sorted(api_items)` | tasks.list 的 `items` | `{ { item = 原始項目, child = bool }, ... }` | 非 table 回空陣列；壞項目略過 |
| `M.due_date(due)` | `due` 字串 | `"YYYY-MM-DD"` 或 `nil` | 非字串回 `nil` |
| `M.NO_TITLE` | — | `"（無標題）"`，給畫面在標題空白時使用 | — |

## 資料契約

**輸入**（Google Tasks 的 task 資源，只用到這些欄位）：

```lua
{ id = "t1", title = "繳電費", status = "needsAction"|"completed", due = "2026-12-20T00:00:00.000Z"|nil,
  position = "00000000000000000002", parent = "t0"|nil, deleted = bool|nil, hidden = bool|nil }
```

**輸出**：`sorted` 的每一筆是 `{ item = 原始項目（不修改）, child = 是否為子工作 }`。

## 行為規格

| ID | 行為 |
|---|---|
| TSK-B01 | `sorted` 不輸出 `status="completed"`、`deleted`、`hidden` 及沒有字串 `id` 的項目；輸入不是 table 時回空陣列，不 throw。 |
| TSK-B02 | 頂層工作依 `position` 字串排序（與 Google Tasks App 相同），不是依陣列順序或到期日；缺 position 的排最前，相同時維持原順序。 |
| TSK-B03 | 子工作緊接在母工作後、依自己的 position 排序，`child=true`；母工作不在輸出中（已完成或隱藏）時，子工作當頂層排序。 |
| TSK-B04 | `due_date` 只取 `due` 開頭的 `YYYY-MM-DD`，不做時區換算（Google Tasks 的 due 只有日期有意義，時間固定存成 UTC 00:00）；不是字串時回 `nil`。 |
| TSK-B05 | `sorted` 回傳原始項目的參照，不修改輸入。 |

## 錯誤與失敗行為

- 壞資料略過，不 throw。

## 待釐清

- **排序依據**：目前依 Google position，與官方 App 一致；若畫面想依到期日排序，需由畫面自行排序。

## 實作設計

- 實作位置：[kindle/dashboard.koplugin/dashboard/tasks.lua](../../kindle/dashboard.koplugin/dashboard/tasks.lua)
- 執行環境：純 Lua。
- 測試接點：純函式，直接以自編項目呼叫。
