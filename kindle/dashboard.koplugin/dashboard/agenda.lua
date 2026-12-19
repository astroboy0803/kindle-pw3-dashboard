-- dashboard/agenda.lua
-- 行程實例：Google Calendar events.list 轉換、時間小工具、依日期篩選。純邏輯，不 require KOReader。
--
-- 輸入的「行程實例」格式（與 ics.expand／ics.day 相同）：
--   { date="2026-12-19"|nil, start="14:00"|nil, finish="15:00"|nil, all_day=bool, title="...", cancelled=bool|nil }
--   * date 為 nil 時視為「已經是要顯示那天的行程」（例如 ics.day 的結果）。
--   * finish < start（例如 "23:30"–"00:00"）或 "24:00" 視為到當天 24:00 結束（ics.lua／normalize 的跨日第一天都給 "24:00"）。
--   * finish 缺少或等於 start（零長度）時視為 start + 60 分鐘（與 ics.lua 預設相同）。
-- Google Calendar 的 events.list 項目先用 M.normalize() 轉成同格式。
local util = require("dashboard/util")

local M = {}

M.NO_TITLE = "（無標題）"

--------------------------------------------------------------------------
-- 時間小工具
--------------------------------------------------------------------------
local function hm_to_min(s)
    if type(s) ~= "string" then return nil end
    local h, m = s:match("^(%d%d?):(%d%d)")
    if not h then return nil end
    return tonumber(h) * 60 + tonumber(m)
end
M.hm_to_min = hm_to_min

local function min_to_hm(n)
    return string.format("%02d:%02d", math.floor(n / 60), n % 60)
end

-- 一筆行程在當天的 [開始, 結束) 分鐘；全天回傳 nil
local function span(it)
    if it.all_day then return nil end
    local s = hm_to_min(it.start)
    if not s then return nil end
    local f = hm_to_min(it.finish)
    if f == nil or f == s then
        f = math.min(s + 60, 1440) -- 沒有結束時間或零長度：當 1 小時
    elseif f < s or f > 1440 then
        f = 1440 -- 例如 "23:30"–"00:00"：到當天 24:00
    end
    return s, f
end
M.span = span

--------------------------------------------------------------------------
-- 篩選與排序
--------------------------------------------------------------------------
local function for_date(items, date)
    local out = {}
    if type(items) ~= "table" then return out end
    for i, it in ipairs(items) do
        if type(it) == "table" and not it.cancelled and (it.date == nil or it.date == date) then
            out[#out + 1] = { src = it, idx = i }
        end
    end
    return out
end

--- 某天要顯示的列（未分頁）。is_today 時去掉已結束、標記進行中。
M.for_date = for_date

--------------------------------------------------------------------------
-- Google Calendar events.list → 行程實例
--------------------------------------------------------------------------
-- "2026-12-19T14:00:00+08:00" / "...Z" / "...-05:00" / 有小數秒 → 台北時間的「絕對分鐘數」（日序×1440＋分）
local function parse_datetime(s)
    if type(s) ~= "string" then return nil end
    local y, mo, d, h, mi = s:match("^(%d%d%d%d)-(%d%d)-(%d%d)T(%d%d):(%d%d)")
    if not y then return nil end
    local rest = s:sub(17)
    local off
    if rest:match("Z$") then
        off = 0
    else
        local sign, oh, om = rest:match("([+-])(%d%d):?(%d%d)$")
        if sign then
            off = tonumber(oh) * 60 + tonumber(om)
            if sign == "-" then off = -off end
        else
            off = 480 -- 沒有時區：當作台北時間
        end
    end
    local days = util.days_from_civil(tonumber(y), tonumber(mo), tonumber(d))
    return days * 1440 + tonumber(h) * 60 + tonumber(mi) - off + 480
end
M._parse_datetime = parse_datetime

local function parse_date(s)
    if type(s) ~= "string" then return nil end
    local y, m, d = s:match("^(%d%d%d%d)-(%d%d)-(%d%d)")
    if not y then return nil end
    return util.days_from_civil(tonumber(y), tonumber(m), tonumber(d))
end

local function day_str(n)
    return util.ymd(util.civil_from_days(n))
end

--- Google Calendar API events.list 的 items（可以是多個日曆合併）→ 行程實例陣列（依日期、全天、開始時間排序）。
--- from_date／to_date（選用，"YYYY-MM-DD"，含頭含尾）限制輸出的日期範圍。
--- * start.dateTime（任何時區位移）→ 換成台北時間；start.date → 全天（end.date 不含）。
--- * 跨日的有時間事件：第一天 start=開始、finish="24:00"；中間的日子全天；最後一天若在 00:00 結束就不列，
---   否則也列為全天（與 ics.lua 的「其後的天視為全天」一致）。
--- * status="cancelled" → cancelled=true（agenda.view 會略過）。
--- * 兩個日曆都有同一場會議（iCalUID 相同、同一天同時間）只留一筆。
function M.normalize(api_items, from_date, to_date)
    local out, seen = {}, {}
    if type(api_items) ~= "table" then return out end
    local function add(inst, key)
        if from_date and inst.date < from_date then return end
        if to_date and inst.date > to_date then return end
        if key then
            local k = key .. "|" .. inst.date .. "|" .. tostring(inst.start)
            if seen[k] then return end
            seen[k] = true
        end
        out[#out + 1] = inst
    end
    for _, ev in ipairs(api_items) do
        if type(ev) == "table" and type(ev.start) == "table" then
            local title = (type(ev.summary) == "string" and ev.summary ~= "") and ev.summary or M.NO_TITLE
            local cancelled = ev.status == "cancelled" or nil
            local key = type(ev.iCalUID) == "string" and ev.iCalUID or nil
            local cal = type(ev._calendar) == "string" and ev._calendar or nil
            local e = type(ev["end"]) == "table" and ev["end"] or {}
            local s = parse_datetime(ev.start.dateTime)
            if s then
                local f = parse_datetime(e.dateTime) or (s + 60)
                if f < s then f = s end
                local d0, d1 = math.floor(s / 1440), math.floor(f / 1440)
                if f % 1440 == 0 and d1 > d0 then d1 = d1 - 1 end -- 在午夜結束：最後一天不列
                for d = d0, d1 do
                    local inst
                    if d == d0 then
                        local fin = (d1 > d0) and "24:00" or min_to_hm(f % 1440)
                        if f == s then fin = min_to_hm(math.min(s % 1440 + 60, 1440)) end
                        if fin == "00:00" then fin = "24:00" end
                        inst = { date = day_str(d), start = min_to_hm(s % 1440), finish = fin, all_day = false }
                    else
                        inst = { date = day_str(d), all_day = true }
                    end
                    inst.title, inst.cancelled, inst.calendar = title, cancelled, cal
                    add(inst, key)
                end
            else
                local sd = parse_date(ev.start.date)
                if sd then
                    local ed = parse_date(e.date) or (sd + 1)
                    if ed <= sd then ed = sd + 1 end
                    for d = sd, ed - 1 do
                        add({ date = day_str(d), all_day = true, title = title, cancelled = cancelled, calendar = cal }, key)
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.date ~= b.date then return a.date < b.date end
        if a.all_day ~= b.all_day then return a.all_day end
        return (a.start or "") < (b.start or "")
    end)
    return out
end

M.min_to_hm = min_to_hm

return M
