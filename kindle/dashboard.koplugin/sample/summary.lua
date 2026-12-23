--[[ sample/summary.lua — turns the cached data into plain text lines for the sample screen.
Pure logic (no KOReader), so it is easy to test and to copy into your own screen.

input = {
  now = epoch seconds,
  cities = settings.load_cities(),                 -- { {key, name, ...}, {...} }
  wx = fetcher.load_cache().wx,                    -- { c1 = weather.parse() result, c2 = ... }
  last_success = epoch | nil,                      -- last successful weather fetch
  events = store.load("events"),                   -- { work = ics instances, personal = Google items }
  tasks = store.load("tasks"),                     -- { lists = {{id,title}}, items = { [id] = Google items } }
  sources = settings.load_sources(),               -- titles of the two event sources
}
output = { clock, date, weather = {lines}, events = {lines}, tasks = {{text, child}}, footer }
]]
local util = require("dashboard/util")
local weather = require("dashboard/weather")
local agenda = require("dashboard/agenda")
local tasks = require("dashboard/tasks")

local M = {}

M.MAX_EVENTS = 8
M.MAX_TASKS = 8
local WEEKDAY = { "日", "一", "二", "三", "四", "五", "六" }

local function temp(n) return n and string.format("%d°", n) or "--°" end

function M.weather_line(city, parsed, today)
    if not parsed then return city.name .. "　尚未取得天氣" end
    local day = weather.find_day(parsed, today)
    local s = string.format("%s　%s %s", city.name, weather.desc(parsed.code), temp(parsed.temp))
    if parsed.feels ~= nil then s = s .. string.format("（體感 %s）", temp(parsed.feels)) end
    if day then
        s = s .. string.format("　今天 %s／%s", temp(day.lo), temp(day.hi))
        if day.pop then s = s .. string.format("　降雨 %d%%", day.pop) end
    end
    return s
end

local function event_line(it, source_title)
    local when = it.all_day and "全天" or ((it.start or "") .. "–" .. ((it.finish == "24:00") and "24:00" or (it.finish or "")))
    return string.format("%s　%s（%s）", when, it.title or "", source_title)
end

function M.event_lines(events, sources, today)
    events = type(events) == "table" and events or {}
    local all = {}
    local function add(list, title)
        for _, w in ipairs(agenda.for_date(list or {}, today)) do
            if not w.src.cancelled then all[#all + 1] = { it = w.src, title = title } end
        end
    end
    add(events.work, sources.ics_title)
    add(agenda.normalize(events.personal), sources.google_title)
    table.sort(all, function(a, b)
        if a.it.all_day ~= b.it.all_day then return a.it.all_day == true end
        return (a.it.start or "") < (b.it.start or "")
    end)
    local out = {}
    for i, e in ipairs(all) do
        if i > M.MAX_EVENTS then out[#out + 1] = string.format("…還有 %d 筆", #all - M.MAX_EVENTS) break end
        out[#out + 1] = event_line(e.it, e.title)
    end
    if #out == 0 then out[1] = "今天沒有行程" end
    return out
end

function M.task_lines(cache)
    local out = {}
    local list = cache and cache.lists and cache.lists[1]
    if not list then return { { text = "尚未取得待辦（需要 Google 授權）", child = false } } end
    local rows = tasks.sorted(cache.items and cache.items[list.id])
    for i, r in ipairs(rows) do
        if i > M.MAX_TASKS then
            out[#out + 1] = { text = string.format("…還有 %d 項", #rows - M.MAX_TASKS), child = false }
            break
        end
        local text = r.item.title or tasks.NO_TITLE
        local due = tasks.due_date(r.item.due)
        if due then text = text .. "（" .. tonumber(due:sub(6, 7)) .. "/" .. tonumber(due:sub(9, 10)) .. "）" end
        out[#out + 1] = { text = text, child = r.child }
    end
    if #out == 0 then out[1] = { text = "沒有待辦", child = false } end
    return out, list.title
end

function M.build(input)
    local t = os.date("*t", input.now)
    local today = util.ymd(t.year, t.month, t.day)
    local wx = input.wx or {}
    local lines = {}
    for i, c in ipairs(input.cities or {}) do lines[i] = M.weather_line(c, wx[c.key], today) end
    local task_rows, list_title = M.task_lines(input.tasks)
    return {
        clock = string.format("%02d:%02d", t.hour, t.min),
        date = string.format("%d月%d日 週%s", t.month, t.day, WEEKDAY[t.wday]),
        weather = lines,
        events = M.event_lines(input.events, input.sources or { ics_title = "工作", google_title = "個人" }, today),
        tasks = task_rows,
        tasks_title = list_title and ("待辦：" .. list_title) or "待辦",
        footer = (input.last_success and ("更新 " .. os.date("%H:%M", input.last_success)) or "尚未更新")
            .. "　・　點一下立即更新　・　長按離開",
    }
end

return M
