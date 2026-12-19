-- spec/ui_draw_spec.lua — 只測不需要畫面的 strip_emoji；繪圖由實機截圖驗證。
local S = require("spec.framework")
local describe, it, eq, truthy, falsy = S.describe, S.it, S.eq, S.truthy, S.falsy
require("spec.koreader_stub").install()
local D = require("dashboard/ui_draw")

describe("ui_draw.strip_emoji", function()
    it("略過字型沒有的 emoji 並整理空白", function()
        eq(D.strip_emoji("📥 收集箱 (Inbox)"), "收集箱 (Inbox)")
        eq(D.strip_emoji("測試🐣日曆"), "測試日曆")
        eq(D.strip_emoji("⭐️ 重要"), "重要")
        eq(D.strip_emoji("a👨‍👩‍👧b"), "ab")
    end)

    it("保留看板自己畫的符號與一般文字", function()
        eq(D.strip_emoji("☂ 記得帶傘"), "☂ 記得帶傘")
        eq(D.strip_emoji("⚠ 更新失敗"), "⚠ 更新失敗")
        eq(D.strip_emoji("✓"), "✓")
        eq(D.strip_emoji("↻ ◀ ▶ ▲ ▼ ‹ › 12°/16°"), "↻ ◀ ▶ ▲ ▼ ‹ › 12°/16°")
    end)

    it("nil 與空字串不出錯", function()
        eq(D.strip_emoji(nil), nil)
        eq(D.strip_emoji(""), "")
    end)
end)
