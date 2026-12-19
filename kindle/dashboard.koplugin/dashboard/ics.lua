-- dashboard/ics.lua
-- 發布的 .ics 行事曆（例如 Outlook／Exchange）→ 行程實例。純邏輯，不 require KOReader、不用 os.time()。
-- 規格：specs/ics/spec.md
--
-- 時間表示：台北「本地分鐘數」＝ 日序（util.days_from_civil）× 1440 ＋ 當天分鐘。秒捨去。
--   * DTSTART;TZID=Taipei Standard Time:20261219T100000 → 台北時間
--   * ...T020000Z（UTC）→ +8 小時
--   * DTSTART;VALUE=DATE:20261219 → 全天（DTEND 為「不含」的隔天）
--   * 沒有 TZID 也沒有 Z（floating）→ 當台北時間
--   * TZID 是 UTC／GMT 類 → UTC；其他不認得的 TZID → 當 UTC+8，記一筆警告（台灣不用日光節約）
--
-- M.parse(text) → events, warnings | nil, err
--   event = { uid, title, start, finish, all_day, rrule, exdates = {分鐘...}, recurrence_id, status, cancelled }
-- M.expand(events, from_date, to_date) → instances, warnings（日期含頭含尾）
--   instance = { date="2026-12-19", start="10:00"|nil, finish="11:00"|"24:00"|nil, all_day=bool, title, cancelled=bool, uid }
--   格式與 agenda.view 的輸入相同，可直接餵入。跨日事件：第一天 start–"24:00"，之後的日子全天。
-- M.day(instances, date) → 那天的實例（全天在前、依開始時間），去掉 cancelled
local util = require("dashboard/util")

local M = {}

local DAY = 1440
M.MAX_PERIODS = 20000 -- 單一 RRULE 最多走幾個週期（防呆）
M.NO_TITLE = "（無標題）"

local TAIPEI_TZ = { ["taipei standard time"] = true, ["asia/taipei"] = true }
local UTC_TZ = {
    ["utc"] = true, ["gmt"] = true, ["etc/utc"] = true, ["etc/gmt"] = true,
    ["coordinated universal time"] = true, ["greenwich standard time"] = true,
}

--------------------------------------------------------------------------
-- 小工具
--------------------------------------------------------------------------
local ESC = { n = "\n", N = "\n", [","] = ",", [";"] = ";", ["\\"] = "\\" }
local function unescape(s)
    return (s:gsub("\\(.)", function(c) return ESC[c] or ("\\" .. c) end))
end
M._unescape = unescape

local function day_of(n) return math.floor(n / DAY) end
local function date_str(d) return util.ymd(util.civil_from_days(d)) end
local function hm(n)
    n = n % DAY
    return string.format("%02d:%02d", math.floor(n / 60), n % 60)
end
local function date_to_day(s)
    return util.days_from_civil(tonumber(s:sub(1, 4)), tonumber(s:sub(6, 7)), tonumber(s:sub(9, 10)))
end

-- "20261219T100000" / "20261219T020000Z" / "20261219" → 分鐘, is_date_only
-- tz_off：沒有 Z 時，這個時間相對 UTC 的位移分鐘（台北 = 480）
local function stamp(v, tz_off)
    v = v:match("^%s*(.-)%s*$")
    local y, m, d, h, mi = v:match("^(%d%d%d%d)(%d%d)(%d%d)T(%d%d)(%d%d)")
    if y then
        local n = util.days_from_civil(tonumber(y), tonumber(m), tonumber(d)) * DAY + tonumber(h) * 60 + tonumber(mi)
        if v:sub(-1) == "Z" then return n + 480, false end
        return n - (tz_off or 480) + 480, false
    end
    y, m, d = v:match("^(%d%d%d%d)(%d%d)(%d%d)$")
    if y then
        return util.days_from_civil(tonumber(y), tonumber(m), tonumber(d)) * DAY, true
    end
    return nil
end
M._stamp = stamp

-- RFC 5545 DURATION → 分鐘（PnW、PnDTnHnM；秒捨去）
local function duration(v)
    if type(v) ~= "string" or not v:match("^[+-]?P") then return nil end
    local sign = v:sub(1, 1) == "-" and -1 or 1
    local w = v:match("P(%d+)W")
    if w then return sign * tonumber(w) * 7 * DAY end
    local d = tonumber(v:match("P(%d+)D")) or 0
    local t = v:match("T(.*)$") or ""
    local h = tonumber(t:match("(%d+)H")) or 0
    local mi = tonumber(t:match("(%d+)M")) or 0
    return sign * (d * DAY + h * 60 + mi)
end
M._duration = duration

--------------------------------------------------------------------------
-- 解析
--------------------------------------------------------------------------
-- "DTSTART;TZID=Taipei Standard Time:20261219T100000" → "DTSTART", { TZID = "Taipei Standard Time" }, "20261219T100000"
-- 參數值可以加雙引號（引號內的 : 不會被當成分隔）
local function split_prop(line)
    local in_q, colon = false, nil
    for i = 1, #line do
        local c = line:byte(i)
        if c == 34 then in_q = not in_q
        elseif c == 58 and not in_q then colon = i; break end
    end
    if not colon then return nil end
    local head, value = line:sub(1, colon - 1), line:sub(colon + 1)
    local name = head:match("^([^;]+)")
    if not name then return nil end
    local params = {}
    for seg in head:sub(#name + 1):gmatch(";([^;]*)") do
        local k, v = seg:match("^([^=]+)=(.*)$")
        if k then params[k:upper()] = (v:gsub('^"(.*)"$', "%1")) end
    end
    return name:upper(), params, value
end
M._split_prop = split_prop

function M.parse(text)
    if type(text) ~= "string" then return nil, "ics: input must be a string" end
    local warnings, warned = {}, {}
    local function warn(msg)
        if not warned[msg] then warned[msg] = true; warnings[#warnings + 1] = msg end
    end

    local function tz_offset(params)
        local tz = params.TZID
        if not tz or tz == "" then return 480 end
        local key = tz:lower()
        if TAIPEI_TZ[key] then return 480 end
        if UTC_TZ[key] then return 0 end
        warn("ics: unknown TZID '" .. tz .. "' treated as UTC+8")
        return 480
    end

    local events = {}
    local cur, depth = nil, 0

    local function handle(line)
        if line == "" then return end
        local up = line:sub(1, 12):upper()
        if up == "BEGIN:VEVENT" and #line == 12 then
            cur, depth = { exdates = {}, exdate_days = {} }, 0
            return
        end
        if not cur then return end
        if up:sub(1, 6) == "BEGIN:" then depth = depth + 1; return end -- VALARM 等巢狀元件：整段略過
        if line:upper() == "END:VEVENT" and depth == 0 then
            if cur.start then events[#events + 1] = cur end
            cur = nil
            return
        end
        if up:sub(1, 4) == "END:" then depth = math.max(0, depth - 1); return end
        if depth > 0 then return end

        local name, params, value = split_prop(line)
        if not name then return end
        if name == "UID" then cur.uid = value
        elseif name == "SUMMARY" then cur.title = unescape(value)
        elseif name == "STATUS" then cur.status = value:upper()
        elseif name == "RRULE" then cur.rrule = value
        elseif name == "DURATION" then cur.duration = duration(value)
        elseif name == "DTSTART" or name == "DTEND" or name == "RECURRENCE-ID" then
            local n, date_only = stamp(value, tz_offset(params))
            if n then
                date_only = date_only or params.VALUE == "DATE"
                if name == "DTSTART" then cur.start, cur.all_day = n, date_only
                elseif name == "DTEND" then cur.finish = n
                else cur.recurrence_id, cur.recurrence_date_only = n, date_only end
            else
                warn("ics: bad " .. name .. " '" .. value .. "'")
            end
        elseif name == "EXDATE" then
            local off = tz_offset(params)
            for x in value:gmatch("[^,]+") do
                local n, date_only = stamp(x, off)
                if n then
                    if date_only or params.VALUE == "DATE" then cur.exdate_days[day_of(n)] = true end
                    cur.exdates[#cur.exdates + 1] = n
                end
            end
        end
    end

    -- 行折疊：以空白或 Tab 開頭的行接到上一行（去掉那一個字元）。片段收進表再 concat，避免反覆串接長字串。
    local buf = {}
    for raw in text:gmatch("([^\n]*)\n?") do
        local l = raw:sub(-1) == "\r" and raw:sub(1, -2) or raw
        local c = l:byte(1)
        if (c == 32 or c == 9) and #buf > 0 then
            buf[#buf + 1] = l:sub(2)
        else
            if #buf > 0 then handle(#buf == 1 and buf[1] or table.concat(buf)) end
            buf = { l }
        end
    end
    if #buf > 0 then handle(table.concat(buf)) end

    for _, e in ipairs(events) do
        if not e.finish then
            if e.duration then e.finish = e.start + e.duration
            elseif e.all_day then e.finish = e.start + DAY
            else e.finish = e.start + 60 end
        end
        if e.finish < e.start then e.finish = e.start end
        e.duration = nil
        local t = e.title or ""
        e.cancelled = e.status == "CANCELLED"
            or t:match("^已取消[:：]") ~= nil or t:match("^[Cc]ancell?ed:") ~= nil
    end
    return events, warnings
end

--------------------------------------------------------------------------
-- RRULE
--------------------------------------------------------------------------
local WD = { SU = 0, MO = 1, TU = 2, WE = 3, TH = 4, FR = 5, SA = 6 }
local SUPPORTED = { FREQ = 1, INTERVAL = 1, COUNT = 1, UNTIL = 1, BYDAY = 1, BYMONTHDAY = 1,
                    BYMONTH = 1, BYSETPOS = 1, WKST = 1 }

local function nums(s)
    if not s then return nil end
    local out = {}
    for v in s:gmatch("[^,]+") do local n = tonumber(v); if n then out[#out + 1] = n end end
    return out
end

local function parse_rule(s)
    local r = {}
    for k, v in (s or ""):gmatch("([%w%-]+)=([^;]+)") do r[k:upper()] = v end
    local rule = {
        freq = r.FREQ and r.FREQ:upper(),
        interval = math.max(1, math.floor(tonumber(r.INTERVAL) or 1)),
        count = tonumber(r.COUNT),
        wkst = WD[(r.WKST or "MO"):upper()] or 1,
        unsupported = {},
    }
    for k in pairs(r) do if not SUPPORTED[k] then rule.unsupported[#rule.unsupported + 1] = k end end
    table.sort(rule.unsupported)
    if r.UNTIL then
        local n, date_only = stamp(r.UNTIL, 480)
        rule.until_min, rule.until_date_only = n, date_only
    end
    if r.BYDAY then
        rule.byday = {}
        for v in r.BYDAY:gmatch("[^,]+") do
            local ord, d = v:upper():match("^%s*([+-]?%d*)(%u%u)%s*$")
            if d and WD[d] then rule.byday[#rule.byday + 1] = { ord = tonumber(ord), wd = WD[d] } end
        end
    end
    rule.bymonthday = nums(r.BYMONTHDAY)
    rule.bysetpos = nums(r.BYSETPOS)
    local bm = nums(r.BYMONTH)
    if bm then
        table.sort(bm)
        rule.bymonth, rule.bymonth_list = {}, bm
        for _, m in ipairs(bm) do rule.bymonth[m] = true end
    end
    return rule
end
M._parse_rule = parse_rule

local function weekday_of_day(d) return (d + 4) % 7 end

-- 某月的候選日（日序，遞增）：BYMONTHDAY ∩ BYDAY（BYDAY 的序數在「該月」內計算）；兩者都沒有時用 DTSTART 的日
local function month_candidates(y, m, rule, default_dom)
    local dim = util.days_in_month(y, m)
    local first = util.days_from_civil(y, m, 1)
    local ok, any = {}, false
    if rule.bymonthday then
        any = true
        for _, v in ipairs(rule.bymonthday) do
            local d = v < 0 and dim + v + 1 or v
            if d >= 1 and d <= dim then ok[d] = true end
        end
    end
    if rule.byday then
        local hit = {}
        local wd1 = util.weekday(y, m, 1)
        for _, b in ipairs(rule.byday) do
            local firstd = 1 + (b.wd - wd1) % 7 -- 這個月第一個該星期幾
            if not b.ord or b.ord == 0 then
                for d = firstd, dim, 7 do hit[d] = true end
            elseif b.ord > 0 then
                local d = firstd + (b.ord - 1) * 7
                if d <= dim then hit[d] = true end
            else
                local lastd = firstd + math.floor((dim - firstd) / 7) * 7
                local d = lastd + (b.ord + 1) * 7
                if d >= 1 then hit[d] = true end
            end
        end
        if any then
            for d in pairs(ok) do if not hit[d] then ok[d] = nil end end
        else
            ok, any = hit, true
        end
    end
    if not any and default_dom <= dim then ok[default_dom] = true end -- 31 號在小月份直接跳過，不往前挪
    local out = {}
    for d in pairs(ok) do out[#out + 1] = first + d - 1 end
    table.sort(out)
    return out
end

local function apply_setpos(c, setpos)
    if not setpos or #c == 0 then return c end
    local pick, out = {}, {}
    for _, p in ipairs(setpos) do
        local i = p > 0 and p or (#c + p + 1)
        if c[i] then pick[i] = true end
    end
    for i, d in ipairs(c) do if pick[i] then out[#out + 1] = d end end
    return out
end

local function keep(c, pred)
    local out = {}
    for _, d in ipairs(c) do if pred(d) then out[#out + 1] = d end end
    return out
end

local function in_months(rule)
    return function(d) local _, m = util.civil_from_days(d); return rule.bymonth[m] end
end
local function on_weekdays(rule)
    return function(d)
        local w = weekday_of_day(d)
        for _, b in ipairs(rule.byday) do if b.wd == w then return true end end
        return false
    end
end
local function on_monthdays(rule)
    return function(d)
        local y, m, dd = util.civil_from_days(d)
        local dim = util.days_in_month(y, m)
        for _, v in ipairs(rule.bymonthday) do if (v < 0 and dim + v + 1 or v) == dd then return true end end
        return false
    end
end

-- 第 k 個週期：候選日（日序遞增、已套 BYSETPOS）, 週期第一天, 週期最後一天
local function period(rule, k, s_day, sy, sm, sd)
    local f, iv = rule.freq, rule.interval
    local c
    if f == "DAILY" then
        local d = s_day + k * iv
        c = { d }
        if rule.bymonth then c = keep(c, in_months(rule)) end
        if rule.bymonthday then c = keep(c, on_monthdays(rule)) end
        if rule.byday then c = keep(c, on_weekdays(rule)) end
        return apply_setpos(c, rule.bysetpos), d, d
    elseif f == "WEEKLY" then
        local ws = s_day - (weekday_of_day(s_day) - rule.wkst) % 7 + k * 7 * iv
        c = {}
        if rule.byday then
            for i = 0, 6 do c[#c + 1] = ws + i end
            c = keep(c, on_weekdays(rule))
        else
            c[1] = ws + (weekday_of_day(s_day) - rule.wkst) % 7
        end
        if rule.bymonth then c = keep(c, in_months(rule)) end
        return apply_setpos(c, rule.bysetpos), ws, ws + 6
    elseif f == "MONTHLY" then
        local mi = (sy * 12 + sm - 1) + k * iv
        local y, m = math.floor(mi / 12), mi % 12 + 1
        c = {}
        if not rule.bymonth or rule.bymonth[m] then c = month_candidates(y, m, rule, sd) end
        local first = util.days_from_civil(y, m, 1)
        return apply_setpos(c, rule.bysetpos), first, first + util.days_in_month(y, m) - 1
    elseif f == "YEARLY" then
        local y = sy + k * iv
        c = {}
        for _, m in ipairs(rule.bymonth_list or { sm }) do
            for _, d in ipairs(month_candidates(y, m, rule, sd)) do c[#c + 1] = d end
        end
        table.sort(c)
        return apply_setpos(c, rule.bysetpos), util.days_from_civil(y, 1, 1), util.days_from_civil(y, 12, 31)
    end
end

-- 週期長度上限（天），用來安全地「跳到範圍附近」（寧可少跳）
local PERIOD_MAX_DAYS = { DAILY = 1, WEEKLY = 7, MONTHLY = 31, YEARLY = 366 }

--- 週期性事件在 hi 之前的發生時間（分鐘，遞增），從 from 附近開始。
--- * COUNT 從 DTSTART 起算（被 EXDATE 的也算一次，依 RFC 5545），所以有 COUNT 時從頭走。
--- * 沒有 COUNT 時直接跳到 from 前兩個週期開始（舊的每週會議不用從 2015 年走起）。
--- * UNTIL 含當下；只有日期的 UNTIL（或全天事件）含整天。
--- * DTSTART 本身不符合規則時不算一次（同 python-dateutil；RFC 5545 對此未定義）。
local function occurrences(e, rule, from, hi, warn)
    local out = {}
    if not PERIOD_MAX_DAYS[rule.freq or ""] then
        warn("ics: unsupported FREQ '" .. tostring(rule.freq) .. "', only DTSTART used")
        return { e.start }
    end
    for _, k in ipairs(rule.unsupported) do warn("ics: RRULE part " .. k .. " ignored") end
    local s_day = day_of(e.start)
    local tod = e.start - s_day * DAY
    local sy, sm, sd = util.civil_from_days(s_day)
    local untl = rule.until_min
    if untl and (rule.until_date_only or e.all_day) then untl = day_of(untl) * DAY + DAY - 1 end

    local k0 = 0
    if not rule.count and from > e.start then
        k0 = math.max(0, math.floor((day_of(from) - s_day) / (PERIOD_MAX_DAYS[rule.freq] * rule.interval)) - 2)
    end
    local n = 0
    for k = k0, k0 + M.MAX_PERIODS do
        local cands, pfirst = period(rule, k, s_day, sy, sm, sd)
        if pfirst * DAY >= hi then break end
        if untl and pfirst * DAY > untl then break end
        for _, d in ipairs(cands) do
            local occ = d * DAY + tod
            if occ >= e.start then
                if (untl and occ > untl) or occ >= hi then return out end
                n = n + 1
                if rule.count and n > rule.count then return out end
                out[#out + 1] = occ
            end
        end
        if rule.count and n >= rule.count then break end
    end
    return out
end
M._occurrences = occurrences

--------------------------------------------------------------------------
-- 展開
--------------------------------------------------------------------------
--- events：M.parse 的結果；from_date／to_date："YYYY-MM-DD"（含頭含尾）。→ instances, warnings
function M.expand(events, from_date, to_date)
    local out, warnings, warned = {}, {}, {}
    local function warn(msg) if not warned[msg] then warned[msg] = true; warnings[#warnings + 1] = msg end end
    if type(events) ~= "table" then return out, warnings end
    local lo_day, hi_day = date_to_day(from_date), date_to_day(to_date) + 1
    local lo, hi = lo_day * DAY, hi_day * DAY

    -- RECURRENCE-ID 覆寫：uid → { min = {[分鐘]=ev}, day = {[日序]=ev}（只有日期的 RECURRENCE-ID）}
    local overrides = {}
    for _, e in ipairs(events) do
        if e.recurrence_id and e.uid then
            local o = overrides[e.uid] or { min = {}, day = {} }
            overrides[e.uid] = o
            if e.recurrence_date_only then o.day[day_of(e.recurrence_id)] = e
            else o.min[e.recurrence_id] = e end
        end
    end
    local used = {}

    local function emit(src, s, f, uid)
        if f < s then f = s end
        local first = day_of(s)
        local last = (f > s) and day_of(f - 1) or first
        if last < lo_day or first >= hi_day then return end
        for d = math.max(first, lo_day), math.min(last, hi_day - 1) do
            local inst = {
                date = date_str(d), title = src.title or M.NO_TITLE,
                cancelled = src.cancelled and true or false, uid = uid,
            }
            if src.all_day or d > first then
                inst.all_day = true
            else
                inst.all_day = false
                inst.start = hm(s)
                -- 跨日事件的第一天、或剛好在午夜結束 → "24:00"
                inst.finish = (last > first or (f > s and f % DAY == 0)) and "24:00" or hm(f)
            end
            out[#out + 1] = inst
        end
    end

    for _, e in ipairs(events) do
        if not e.recurrence_id then
            local dur = e.finish - e.start
            local occs
            if e.rrule then
                occs = occurrences(e, parse_rule(e.rrule), lo - dur - DAY, hi, warn)
            else
                occs = { e.start }
            end
            local ex = {}
            for _, x in ipairs(e.exdates or {}) do ex[x] = true end
            local o = e.uid and overrides[e.uid]
            for _, occ in ipairs(occs) do
                if not ex[occ] and not (e.exdate_days and e.exdate_days[day_of(occ)]) then
                    local ov = o and (o.min[occ] or o.day[day_of(occ)])
                    if ov then
                        used[ov] = true
                        emit(ov, ov.start, ov.finish, e.uid)
                    else
                        emit(e, occ, occ + dur, e.uid)
                    end
                end
            end
        end
    end
    -- 沒對到的覆寫：主事件不在檔案裡，或原本那次在展開範圍外、被改到範圍內
    for _, e in ipairs(events) do
        if e.recurrence_id and not used[e] then emit(e, e.start, e.finish, e.uid) end
    end

    table.sort(out, function(a, b)
        if a.date ~= b.date then return a.date < b.date end
        if a.all_day ~= b.all_day then return a.all_day end
        if (a.start or "") ~= (b.start or "") then return (a.start or "") < (b.start or "") end
        return a.title < b.title
    end)
    return out, warnings
end

--- 那一天的實例：去掉 cancelled，全天在前，再依開始時間
function M.day(instances, d)
    local r = {}
    for _, e in ipairs(instances or {}) do
        if e.date == d and not e.cancelled then r[#r + 1] = e end
    end
    table.sort(r, function(a, b)
        if a.all_day ~= b.all_day then return a.all_day end
        return (a.start or "") < (b.start or "")
    end)
    return r
end

return M
