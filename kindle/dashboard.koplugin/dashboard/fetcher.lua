--[[ Fetch weather and Taiwan holidays, keep the last good copy on disk.
Offline or failing requests keep the cache; nothing here shows dialogs.

Cache shape (what Model:apply_cache expects):
  { wx = { c1 = parsed, c2 = parsed }, last_success = epoch,
    holidays = { ["2026-12-25"] = {...} }, holiday_years = { ["2026"] = true } }
]]
local logger = require("logger")
local http = require("dashboard/http")
local store = require("dashboard/store")
local weather = require("dashboard/weather")
local calendar = require("dashboard/calendar")

local HOLIDAY_URL = "https://cdn.jsdelivr.net/gh/ruyut/TaiwanCalendar/data/%d.json"

local M = {}

local function online()
    local ok, NetworkMgr = pcall(require, "ui/network/manager")
    if not ok then return true end
    local ok2, res = pcall(function() return NetworkMgr:isOnline() end)
    return (not ok2) or res
end

local function holidays_cache()
    return store.load("holidays") or { years = {} }
end

local function build(wx_cache, hol)
    local merged, years = {}, {}
    for y, map in pairs(hol.years or {}) do
        years[tostring(y)] = true
        for k, v in pairs(map) do merged[k] = v end
    end
    return {
        wx = wx_cache and wx_cache.wx or {},
        last_success = wx_cache and wx_cache.last_success or nil,
        holidays = merged,
        holiday_years = years,
    }
end

function M.load_cache()
    return build(store.load("weather"), holidays_cache())
end

function M.refresh_weather(cities)
    local cache = store.load("weather") or { wx = {} }
    cache.wx = cache.wx or {}
    local wanted = {}
    for _, c in ipairs(cities) do wanted[c.key] = true end
    for k in pairs(cache.wx) do if not wanted[k] then cache.wx[k] = nil end end -- cities removed or renamed
    local all_ok = true
    for _, c in ipairs(cities) do
        local data, err = http.get_json(weather.url(c.lat, c.lon), 20)
        local parsed, perr
        if data then parsed, perr = weather.parse(data) end
        if parsed then
            cache.wx[c.key] = parsed
        else
            all_ok = false
            logger.warn("dashboard: weather", c.key, err or perr)
        end
    end
    if all_ok then cache.last_success = os.time() end
    store.save("weather", cache)
    return cache
end

function M.ensure_holidays(years)
    local hol = holidays_cache()
    hol.years = hol.years or {}
    local changed = false
    for _, y in ipairs(years) do
        if not hol.years[tostring(y)] then
            local data, err = http.get_json(string.format(HOLIDAY_URL, y), 20)
            if type(data) == "table" and #data > 0 then
                hol.years[tostring(y)] = calendar.parse_tw(data)
                changed = true
            else
                -- 404 until the government publishes next year's calendar: try again next refresh
                logger.info("dashboard: holidays", y, "not available:", err)
            end
        end
    end
    if changed then store.save("holidays", hol) end
    return hol
end

--- Load one year's holidays on demand (calendar browsing). Returns merged cache or nil offline.
function M.fetch_year(year)
    if not online() then return nil end
    local hol = M.ensure_holidays({ year })
    return build(store.load("weather"), hol)
end

--- One refresh cycle. Returns the merged cache.
function M.refresh_all(cities, now)
    if not online() then
        logger.info("dashboard: offline, keeping cache")
        return M.load_cache()
    end
    local wx = M.refresh_weather(cities)
    local hol = M.ensure_holidays(calendar.years_needed(now))
    return build(wx, hol)
end

return M
