-- spec/tasks_spec.lua — Google Tasks 清單項目：到期日與排序（子工作排在母工作後面）。測試資料自編。
local S = require("spec.framework")
local describe, it, eq = S.describe, S.it, S.eq
local tasks = require("dashboard/tasks")

local function ids(list)
    local out = {}
    for _, r in ipairs(list) do out[#out + 1] = (r.child and "  " or "") .. r.item.id end
    return out
end

describe("tasks.due_date", function()
    it("只取日期，不做時區換算", function()
        eq(tasks.due_date("2026-12-25T00:00:00.000Z"), "2026-12-25")
        eq(tasks.due_date(nil), nil)
        eq(tasks.due_date(123), nil)
    end)
end)

describe("tasks.sorted", function()
    it("依 position 排序，子工作緊接在母工作後面", function()
        local r = tasks.sorted{
            { id = "b", title = "B", position = "002" },
            { id = "b2", title = "B 的子工作 2", position = "002", parent = "b" },
            { id = "a", title = "A", position = "001" },
            { id = "b1", title = "B 的子工作 1", position = "001", parent = "b" },
        }
        eq(ids(r), { "a", "b", "  b1", "  b2" })
    end)
    it("略過已完成、刪除、隱藏；母工作不在時子工作當頂層", function()
        local r = tasks.sorted{
            { id = "done", position = "001", status = "completed" },
            { id = "orphan", position = "003", parent = "done" },
            { id = "del", position = "002", deleted = true },
            { id = "hid", position = "004", hidden = true },
            { id = "x", position = "005" },
        }
        eq(ids(r), { "orphan", "x" })
    end)
    it("壞資料不當掉", function()
        eq(tasks.sorted(nil), {})
        eq(tasks.sorted{ "垃圾", { title = "沒有 id" } }, {})
    end)
end)
