# 規格驅動開發（SDD＋BDD＋TDD）

## 一、流程

1. **確認需求**：先與使用者確認需求與邊界後才視為定案；尚未確認的項目列為「待釐清」。
2. **SDD 先改規格**：修改程式前先查 [specs/index.md](../../specs/index.md) 找到主要規格，先更新 `spec.md` 的行為（行為 ID）；若為自訂畫面，可選用將規格放在 `specs/custom/`。
3. **BDD 寫案例**：在 `test-spec.md` 用 Given／When／Then 描述案例，涵蓋成功、邊界、失敗、狀態轉換與禁止的副作用（例如不得連網、不得寫入 repo）。
4. **TDD 逐案實作**：Red（先寫會失敗的測試）→ 最小實作 → Green → Refactor → 重跑全部測試（含 `sample/` 與 `custom/spec/`），完成一案再做下一案。
5. **純內部重構**不必改規格或刻意 Red，但前後都要跑完整回歸測試。
6. **需要 KOReader 或實機的行為**（畫面、觸控、休眠、網路）：在 `test-spec.md` 標為「實機驗證」，寫明操作步驟與預期畫面，回報時與單元測試分開。
7. **更新資料範例與索引**：若共用模組回傳格式或快取欄位有變動，執行 `luajit tools/data-examples.lua > docs/data-examples.md` 同步 [docs/data-examples.md](../../docs/data-examples.md)；核對規格與測試後再更新 `specs/index.md` 的 SHA-256，最後執行 `sh tools/spec-check.sh`。

## 二、spec.md 必備章節

依 [模板](templates/spec.md) 的順序，不適用的章節可省略：

- 摘要、職責與邊界、使用情境、依賴與前置條件
- 公開介面（函式簽名、輸入、輸出、失敗時回傳什麼）
- 資料契約（快取檔、設定檔、API 回應的欄位）
- 行為規格：每條行為一個 ID，格式 `<模組縮寫>-B<編號>`，例如 `ICS-B03`
- 錯誤與失敗行為
- 實作設計（實作位置、執行環境：純 Lua／需要 KOReader／只在 Kindle 上；測試接點）

## 三、test-spec.md 必備章節

依 [模板](templates/test-spec.md)：

- 驗收原則、測試範圍（含不測的部分與原因）
- 案例表：案例 ID（`<模組縮寫>-T<編號>`）、標題、對應行為 ID、Given／When／Then
- 測試實作：每個案例對應**可唯一定位**的測試檔與測試名稱（`spec/<模組>_spec.lua` › `describe 名稱` › `it 名稱`），一案可對多個測試
- 實機驗證案例：操作步驟與預期結果

`tools/spec-check.sh` 會檢查 test-spec 引用的測試名稱確實存在於測試檔中。

## 四、specs/index.md 格式與 SHA-256

- 只保留標題、用途、規範連結、雜湊計算指令與三欄表格：`程式檔案路徑 | SHA-256 | 主要規格`，每檔一列。
- 雜湊用 `shasum -a 256 <檔案>`（Linux 用 `sha256sum`），記錄完整的 64 位十六進位值。
- **禁止只批次刷新雜湊**：雜湊不符代表程式改了，必須先確認規格與測試是否需要同步，再更新該列。歸屬不明的程式標示「待釐清：說明」。
- `sh tools/spec-check.sh --update` 只在核對完成後使用，它會印出被更新的列供檢查。

## 五、回報

完成時回報：改了哪些規格（行為 ID）、新增或修改哪些測試案例（案例 ID）、單元測試通過／失敗數、實機驗證結果與尚未驗證的部分。
