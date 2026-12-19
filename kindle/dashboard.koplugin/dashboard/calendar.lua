-- dashboard/calendar.lua
-- 月曆格與台灣假日資料。純邏輯。
--
-- 假日資料：ruyut/TaiwanCalendar 年度 JSON（陣列，每筆 {date="20261225", week="五", isHoliday=true, description="行憲紀念日"}）。
-- leaves（個人休假，選用）：{ ["2026-12-24"]="特休", ... } 或 { {date="2026-12-24", label="特休"}, ... }（date 也可寫 "20261224"）。
local util = require("dashboard/util")

local M = {}

--------------------------------------------------------------------------
-- 解析
--------------------------------------------------------------------------
local function norm_date(s)
    if type(s) ~= "string" then return nil end
    local y, m, d = s:match("^(%d%d%d%d)-?(%d%d)-?(%d%d)$")
    if not y then return nil end
    return y .. "-" .. m .. "-" .. d
end

--- ruyut/TaiwanCalendar 陣列 → { ["2026-12-25"]={holiday=true, name="行憲紀念日"}, ... }
--- name 只在 description 非空時存在。每一天都會有一筆（含上班日 holiday=false，用來判斷補班）。
--- 格式不符的項目略過；整體不是陣列時回傳空表＋錯誤字串。
function M.parse_tw(arr)
    local out = {}
    if type(arr) ~= "table" then return out, "calendar: not an array" end
    for _, item in ipairs(arr) do
        if type(item) == "table" then
            local key = norm_date(item.date)
            if key then
                local desc = item.description
                if type(desc) ~= "string" or desc == "" then desc = nil end
                out[key] = { holiday = item.isHoliday == true, name = desc }
            end
        end
    end
    return out
end

--- 合併多個年度的 parse_tw 結果
function M.merge(...)
    local out = {}
    for i = 1, select("#", ...) do
        local t = select(i, ...)
        if type(t) == "table" then
            for k, v in pairs(t) do out[k] = v end
        end
    end
    return out
end

--- holidays 裡是否有某一年的資料
function M.has_year(holidays, year)
    if type(holidays) ~= "table" then return false end
    local prefix = string.format("%04d-", year)
    -- 先試 1/1 與 12/31（常見情況），再全掃
    if holidays[prefix .. "01-01"] or holidays[prefix .. "12-31"] then return true end
    for k in pairs(holidays) do
        if k:sub(1, 5) == prefix then return true end
    end
    return false
end

local function norm_leaves(leaves)
    local out = {}
    if type(leaves) ~= "table" then return out end
    for k, v in pairs(leaves) do
        if type(k) == "string" then
            local key = norm_date(k)
            if key then out[key] = type(v) == "string" and v or "休假" end
        elseif type(v) == "table" then
            local key = norm_date(v.date)
            if key then out[key] = type(v.label) == "string" and v.label or "休假" end
        end
    end
    return out
end

local function today_key(today)
    if today == nil then return nil end
    if type(today) == "string" then return norm_date(today) end
    return util.today_str(today)
end

--------------------------------------------------------------------------
-- 月曆格
--------------------------------------------------------------------------
-- 單日的分類（不含個人休假）→ kind, makeup
local function base_kind(year, month, d, holidays)
    local wd = util.weekday(year, month, d)
    local weekend = (wd == 0 or wd == 6)
    local h = holidays[util.ymd(year, month, d)]
    if h then
        if h.holiday and (not weekend or h.name) then return "national", false end
        if h.holiday then return "weekend", false end
        if weekend then return "workday", true end -- 補班
        return "workday", false
    end
    if weekend then return "weekend", false end
    return "workday", false
end
M.base_kind = base_kind

--- 6×7 格（週日起算）。grid[row][col]，每格：
---   { day=19|nil, date="2026-12-19"|nil, kind="weekend"|"national"|"leave"|"workday"|nil, today=bool, makeup=bool, name=字串|nil, leave=字串|nil }
--- kind 判定順序：國定假日 > 週末（放假）> 個人休假 > 上班日。
---   國定＝isHoliday 且非週末，或週末但 description 非空（例如週日的光復節）。
---   補班＝週末且 isHoliday=false（kind="workday", makeup=true；若當天請假則 kind="leave"）。
---   沒有該年假日資料時，只依星期判斷週末。
--- today：os.date("*t") table、epoch 秒，或 "2026-12-19"。
function M.month_grid(year, month, today, holidays, leaves)
    holidays = type(holidays) == "table" and holidays or {}
    local lv = norm_leaves(leaves)
    local tkey = today_key(today)
    local first_wd = util.weekday(year, month, 1)
    local ndays = util.days_in_month(year, month)

    local grid = {}
    for r = 1, 6 do
        grid[r] = {}
        for c = 1, 7 do
            grid[r][c] = { day = nil, kind = nil, today = false, makeup = false }
        end
    end

    for d = 1, ndays do
        local idx = first_wd + d - 1 -- 0-based
        local r, c = math.floor(idx / 7) + 1, idx % 7 + 1
        local key = util.ymd(year, month, d)
        local h = holidays[key]
        local leave = lv[key]
        local kind, makeup = base_kind(year, month, d, holidays)
        if leave and kind == "workday" then kind = "leave" end

        grid[r][c] = {
            day = d, date = key, kind = kind, today = (key == tkey), makeup = makeup,
            name = h and h.name or nil, leave = leave,
        }
    end
    return grid
end

M.norm_leaves = norm_leaves

--------------------------------------------------------------------------
-- 需要的假日年度
--------------------------------------------------------------------------
--- {2026}；12 月時 {2026, 2027}
function M.years_needed(now)
    local t = util.to_tm(now)
    if t.month == 12 then return { t.year, t.year + 1 } end
    return { t.year }
end

return M
