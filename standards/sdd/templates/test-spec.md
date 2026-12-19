# <模組名稱> 測試規格

## 驗收原則

- 例如：全部案例在本機 luajit 通過；不連網；fixture 為自編資料。

## 測試範圍

- 涵蓋：……
- 不涵蓋：……（原因、改由哪裡驗證）

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| XXX-T01 | …… | XXX-B01 | …… | …… | …… |

## 測試實作

| 案例 | 測試（`spec/<模組>_spec.lua` › describe › it） |
|---|---|
| XXX-T01 | `spec/xxx_spec.lua` › `describe 名稱` › `it 名稱` |

執行：`cd kindle/dashboard.koplugin && luajit spec/run.lua <模組>`

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| XXX-M01 | …… | …… |
