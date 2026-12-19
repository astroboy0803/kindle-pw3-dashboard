-- dashboard/tasks.lua
-- Google Tasks 清單項目：到期日、依 position 排序（子工作排在母工作後面）。純邏輯，不 require KOReader。
--
-- 輸入：Google Tasks API tasks.list 的 items（一個清單），例如
--   { id="abc", title="領取包裹", status="needsAction"|"completed", due="2026-12-19T00:00:00.000Z",
--     position="00000000000000000001", parent="父任務 id"|nil, deleted=bool, hidden=bool }
local util = require("dashboard/util")

local M = {}

M.NO_TITLE = "（無標題）"

--------------------------------------------------------------------------
-- 到期日
--------------------------------------------------------------------------
--- Google 的 due 只有日期有意義（存成 UTC 00:00），直接取前 10 字，不做時區換算。
local function due_date(due)
    if type(due) ~= "string" then return nil end
    local d = due:match("^(%d%d%d%d%-%d%d%-%d%d)")
    return d
end
M.due_date = due_date

--------------------------------------------------------------------------
-- 排序：依 Google 的 position（與 Google Tasks App 相同）
--------------------------------------------------------------------------
-- 頂層任務依 position；子任務緊接在父任務後面、依自己的 position；
-- 父任務不在清單裡（已完成或被隱藏）的子任務，當成頂層任務排序。
local function by_position(a, b)
    local pa, pb = a.position or "", b.position or ""
    if pa ~= pb then return pa < pb end
    return a._idx < b._idx
end

local function active_items(api_items)
    local out = {}
    if type(api_items) ~= "table" then return out end
    for i, it in ipairs(api_items) do
        if type(it) == "table" and type(it.id) == "string"
            and it.status ~= "completed" and not it.deleted and not it.hidden then
            out[#out + 1] = { src = it, id = it.id, position = type(it.position) == "string" and it.position or nil,
                              parent = type(it.parent) == "string" and it.parent or nil, _idx = i }
        end
    end
    return out
end

function M.sorted(api_items)
    local act = active_items(api_items)
    local present = {}
    for _, w in ipairs(act) do present[w.id] = true end
    local top, children = {}, {}
    for _, w in ipairs(act) do
        if w.parent and present[w.parent] then
            children[w.parent] = children[w.parent] or {}
            table.insert(children[w.parent], w)
        else
            top[#top + 1] = w
        end
    end
    table.sort(top, by_position)
    local out = {}
    for _, w in ipairs(top) do
        out[#out + 1] = { item = w.src, child = false }
        local ch = children[w.id]
        if ch then
            table.sort(ch, by_position)
            for _, c in ipairs(ch) do out[#out + 1] = { item = c.src, child = true } end
        end
    end
    return out
end

return M
