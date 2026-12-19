# 開發規範

| 文件 | 內容 |
|---|---|
| [project/structure.md](project/structure.md) | 目錄結構與存放邊界：`dashboard/`、`sample/`、`custom/`、`specs/custom/`、`docs/data-examples.md` 的歸屬與禁放項目 |
| [sdd/standard.md](sdd/standard.md) | 規格驅動開發流程（SDD＋BDD＋TDD）、規格與索引的維護方式 |
| [sdd/templates/spec.md](sdd/templates/spec.md) | 模組規格模板 |
| [sdd/templates/test-spec.md](sdd/templates/test-spec.md) | 測試規格模板 |

常用指令（在 repo 根目錄）：

```sh
(cd kindle/dashboard.koplugin && luajit spec/run.lua)   # 全部單元測試（含 custom/spec/）
luajit tools/data-examples.lua > docs/data-examples.md  # 重新產生模組資料範例
sh tools/spec-check.sh                                  # 索引雜湊、案例追溯、機敏掃描
```
