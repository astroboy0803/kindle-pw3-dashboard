-- dashboard/util.lua
-- 純邏輯共用函式：日期運算（不依賴時區）、四捨五入、數值檢查、UTF-8 字寬估算。
-- 不 require 任何 KOReader 模組；不呼叫 os.time() 取得「現在」。
local M = {}

--- 是否為可用數字（JSON null 在 LuaJSON 會變成 sentinel function，rapidjson 是 lightuserdata）
function M.num(v)
    if type(v) == "number" and v == v then return v end
    return nil
end

--- 四捨五入到整數（.5 往正無限大：22.5 → 23，-2.5 → -2）
function M.round(x)
    x = M.num(x)
    if not x then return nil end
    return math.floor(x + 0.5)
end

-- 公曆日期 ↔ 日序（Howard Hinnant days_from_civil），與時區無關
local function days_from_civil(y, m, d)
    if m <= 2 then y = y - 1 end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local mp = (m + 9) % 12
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

local function civil_from_days(z)
    z = z + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local y = yoe + era * 400
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local d = doy - math.floor((153 * mp + 2) / 5) + 1
    local m = mp < 10 and mp + 3 or mp - 9
    if m <= 2 then y = y + 1 end
    return y, m, d
end
M.days_from_civil = days_from_civil
M.civil_from_days = civil_from_days

--- 星期：0=週日 … 6=週六
function M.weekday(y, m, d)
    return (days_from_civil(y, m, d) + 4) % 7 -- 1970-01-01 是週四
end

function M.days_in_month(y, m)
    local ny, nm = y, m + 1
    if nm == 13 then ny, nm = y + 1, 1 end
    return days_from_civil(ny, nm, 1) - days_from_civil(y, m, 1)
end

function M.ymd(y, m, d)
    return string.format("%04d-%02d-%02d", y, m, d)
end

--- "2026-12-31" + n 天 → "2027-01-01"
function M.add_days(ymd_str, n)
    local y, m, d = ymd_str:match("^(%d+)-(%d+)-(%d+)")
    return M.ymd(civil_from_days(days_from_civil(tonumber(y), tonumber(m), tonumber(d)) + n))
end

--- 把 now 正規化成 os.date("*t") 格式的 table。
--- now 可以是 table（直接用）或 epoch 秒（用 os.date 依裝置本地時區換算）。
function M.to_tm(now)
    if type(now) == "table" then return now end
    if type(now) == "number" then return os.date("*t", now) end
    error("now must be a table or epoch seconds")
end

--- 把 now 轉成 epoch 秒（table 用 os.time(tbl) 換算，不是取得現在時間）。
function M.to_epoch(now)
    if type(now) == "number" then return now end
    if type(now) == "table" then
        return os.time({ year = now.year, month = now.month, day = now.day,
                         hour = now.hour or 12, min = now.min or 0, sec = now.sec or 0 })
    end
    error("now must be a table or epoch seconds")
end

--- now → "2026-12-19"
function M.today_str(now)
    local t = M.to_tm(now)
    return M.ymd(t.year, t.month, t.day)
end

--- now → "2026-12-19T17:00"（整點，與 Open-Meteo hourly.time 同格式）
function M.hour_str(now)
    local t = M.to_tm(now)
    return string.format("%04d-%02d-%02dT%02d:00", t.year, t.month, t.day, t.hour or 0)
end

--- now + n 小時的整點字串（跨日正確）
function M.hour_str_plus(now, n)
    local t = M.to_tm(now)
    local h = (t.hour or 0) + n
    local date = M.add_days(M.ymd(t.year, t.month, t.day), math.floor(h / 24))
    return string.format("%sT%02d:00", date, h % 24)
end

--- 拆成 UTF-8 字元陣列
function M.utf8_chars(s)
    local chars = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        chars[#chars + 1] = ch
    end
    return chars
end

-- 字寬表（單位 em），2026-12-19 以 fonts/NotoSansTC-Bold.otf 實測（Pillow ImageFont.getlength）。
-- 中文、全形標點、☂ ⚠ ↓ · … 都是 1.0；未列出的非 ASCII 字一律當 1.0（保守）。
local ASCII_W = {
    [" "] = 0.23, ["%"] = 0.97, ["-"] = 0.37, ["/"] = 0.39, ["."] = 0.33, [","] = 0.33, [":"] = 0.33,
    ["("] = 0.38, [")"] = 0.38,
}
local NONASCII_W = { ["°"] = 0.41, ["–"] = 0.55, ["✓"] = 0.73 }
local DIGIT_W = 0.59
local ASCII_DEFAULT_W = 0.65 -- 英文字母最寬 0.92（W）；本專案字串不含英文，取保守值

-- NotoSansTC-Black.otf（CSS weight 900）實測：數字 0.61、/ 0.385、: 0.351、空白 0.229
local BLACK_ASCII_W = { [" "] = 0.23, ["/"] = 0.39, [":"] = 0.36 }
local BLACK_DIGIT_W = 0.61
local BLACK_ASCII_DEFAULT_W = 0.7

--- 估算顯示寬度（單位 em，即「幾個全形字寬」）。乘上字級 px 就是像素寬。
--- weight：nil／"bold"（NotoSansTC-Bold）或 "black"（NotoSansTC-Black，只量過數字與 / : 空白）
function M.text_width(s, weight)
    local black = weight == "black"
    local w = 0
    for _, ch in ipairs(M.utf8_chars(s)) do
        if #ch == 1 then
            if ch:match("%d") then w = w + (black and BLACK_DIGIT_W or DIGIT_W)
            elseif black then w = w + (BLACK_ASCII_W[ch] or BLACK_ASCII_DEFAULT_W)
            else w = w + (ASCII_W[ch] or ASCII_DEFAULT_W) end
        else
            w = w + (NONASCII_W[ch] or 1)
        end
    end
    return w
end

--- 簡化計數（specs/util/spec.md）：全形算 1、半形字元算 0.55、半形空白不計。
function M.spec_count(s)
    local w = 0
    for _, ch in ipairs(M.utf8_chars(s)) do
        if #ch == 1 then
            if ch ~= " " then w = w + 0.55 end
        else
            w = w + 1
        end
    end
    return w
end

return M
