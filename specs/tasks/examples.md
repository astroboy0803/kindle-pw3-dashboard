# Google Tasks 項目範例

以下資料全部自編，格式同 Google Tasks API `tasks.list` 的 `items`（只列用到的欄位）。輸出已用目前的 `dashboard/tasks.lua` 實際執行確認。

## 範例 1：子工作與已完成的母工作

輸入：

| id | title | status | parent | position | 其他 |
|---|---|---|---|---|---|
| p1 | 準備旅行 | needsAction | — | …0100 | |
| p2 | 整理書桌 | completed | — | …0200 | |
| c2 | 丟掉舊文件 | needsAction | p2 | …0000 | |
| c1b | 訂住宿 | needsAction | p1 | …0002 | |
| c1a | 買車票 | needsAction | p1 | …0001 | |
| p3 | 繳電費 | needsAction | — | …0300 | `due="2026-12-20T00:00:00.000Z"` |
| h1 | 隱藏的 | needsAction | — | …0050 | `hidden=true` |

`tasks.sorted(items)` 的結果（`item.id`、`child`）：

| 順序 | id | child | 說明 |
|---|---|---|---|
| 1 | c2 | false | 母工作 p2 已完成，c2 當頂層；position 最小 |
| 2 | p1 | false | |
| 3 | c1a | true | 子工作依自己的 position 排在 p1 後面 |
| 4 | c1b | true | |
| 5 | p3 | false | |

p2（已完成）與 h1（隱藏）不出現。

## 範例 2：到期日

| `due` | `tasks.due_date(due)` |
|---|---|
| `"2026-12-20T00:00:00.000Z"` | `"2026-12-20"` |
| `"2026-12-31T16:00:00.000Z"` | `"2026-12-31"`（只取前 10 字元，不換算成台北的 1/1） |
| `nil` | `nil` |
| `20261220`（數字） | `nil` |
