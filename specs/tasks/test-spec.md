# Google Tasks 項目測試規格

## 驗收原則

- 全部案例在本機 luajit 通過，不連網，任務資料一律自編（見 [examples.md](examples.md)）。

## 測試範圍

- 涵蓋：過濾、position 排序、子工作、到期日期、壞資料。
- 不涵蓋：
  - Tasks API 呼叫與完成寫回（google、panel_fetch）。
  - 畫面上的標籤與互動。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| TSK-T01 | 只取日期 | TSK-B04 | `"2026-12-25T00:00:00.000Z"`、`nil`、數字 123 | `due_date` | `"2026-12-25"`、nil、nil |
| TSK-T02 | position 與子工作 | TSK-B02、TSK-B03 | 陣列順序為 b、b2、a、b1；b1、b2 是 b 的子工作 | `sorted` | a、b、b1（child）、b2（child） |
| TSK-T03 | 過濾與孤兒子工作 | TSK-B01、TSK-B03 | 已完成的 done、其子工作 orphan、deleted 的 del、hidden 的 hid、一般的 x | `sorted` | orphan、x |
| TSK-T04 | 壞資料 | TSK-B01 | `nil`；字串與沒有 id 的項目 | `sorted` | 都是空陣列 |

TSK-B05（不修改輸入）沒有專門的測試：**未測試**。缺 position 排最前與相同 position 維持原順序，也沒有在公開測試中單獨檢查。

## 測試實作

| 案例 | 測試 |
|---|---|
| TSK-T01 | `spec/tasks_spec.lua` › `describe tasks.due_date` › `it 只取日期，不做時區換算` |
| TSK-T02 | `spec/tasks_spec.lua` › `describe tasks.sorted` › `it 依 position 排序，子工作緊接在母工作後面` |
| TSK-T03 | `spec/tasks_spec.lua` › `describe tasks.sorted` › `it 略過已完成、刪除、隱藏；母工作不在時子工作當頂層` |
| TSK-T04 | `spec/tasks_spec.lua` › `describe tasks.sorted` › `it 壞資料不當掉` |

執行：`cd kindle/dashboard.koplugin && luajit spec/run.lua tasks_spec`

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| TSK-M01 | 在 Google Tasks App 建一個自編的測試清單（含子工作、已完成的母工作、隱藏項目），部署後觸發更新，在範例畫面看待辦 | 順序與縮排和 Google Tasks App 相同，已完成與隱藏的不出現。狀態：未執行 |
