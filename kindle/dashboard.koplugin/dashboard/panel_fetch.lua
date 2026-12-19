--[[ Fetch the panel data (Google Tasks, the chosen Google calendars, a published .ics calendar)
and write it to the cache. Meant to run in a background subprocess (see background.lua),
so slow HTTPS never freezes the screen.

Sources config (only on the Kindle): settings/dashboard/sources.json, see settings.lua

Cache files written (settings/dashboard/):
  tasks.json   { lists = {{id,title}}, items = { [list_id] = raw API items }, at = epoch }
  events.json  { personal = raw Google event items, work = ics instances, from = "YYYY-MM-DD", to = ..., at = epoch }
  panel_status.json { ok_at = epoch|nil, error = string|nil, at = epoch }
]]
local logger = require("logger")
local store = require("dashboard/store")
local util = require("dashboard/util")

local M = {}

M.DAYS = 31 -- today .. today+30 (about one month ahead)

local function try(name)
    local ok, mod = pcall(require, name)
    return ok and mod or nil
end

function M.sources()
    return require("dashboard/settings").load_sources()
end

local EVENT_KEYS = { personal = true, work = true, from = true, to = true, at = true }

local function fetch_tasks(google)
    local lists, err = google.task_lists()
    if not lists then return nil, err end
    local items = {}
    for _, l in ipairs(lists) do
        local t, e = google.tasks(l.id)
        if not t then return nil, e end
        items[l.id] = t
    end
    return { lists = lists, items = items, at = os.time() }
end

local function fetch_personal(google, wanted, from, to)
    local cals, err = google.calendars()
    if not cals then return nil, err end
    local want = {}
    for _, n in ipairs(wanted or {}) do want[n] = true end
    local out = {}
    for _, c in ipairs(cals) do
        if want[c.name] or (#(wanted or {}) == 0 and c.primary) then
            local items, e = google.events(c.id, from .. "T00:00:00+08:00", to .. "T00:00:00+08:00")
            if not items then return nil, e end
            for _, it in ipairs(items) do it._calendar = c.name; out[#out + 1] = it end
        end
    end
    return out
end

local function fetch_work(url, from, to)
    local ics = try("dashboard/ics")
    if not ics then return nil, "ics module missing" end
    local http = require("dashboard/http")
    local body, err = http.get(url:gsub("#.*$", ""), 30)
    if not body then return nil, err end
    local events = ics.parse(body)
    return ics.expand(events, from, util.add_days(to, -1))
end

--- Fetch everything that is configured. Returns status table (also stored).
function M.run(now)
    now = now or os.time()
    local status = { at = now, errors = {} }
    local today = util.today_str(now)
    local from, to = today, util.add_days(today, M.DAYS)
    local src = M.sources()
    local google = try("dashboard/google")
    local events = store.load("events") or {}
    for k in pairs(events) do if not EVENT_KEYS[k] then events[k] = nil end end -- drop keys of older versions
    events.from, events.to = from, to

    if google and google.is_authorized() then
        local tasks, err = fetch_tasks(google)
        if tasks then store.save("tasks", tasks) else status.errors[#status.errors + 1] = "tasks: " .. tostring(err) end
        local personal, err2 = fetch_personal(google, src.google_calendars, from, to)
        if personal then events.personal = personal else status.errors[#status.errors + 1] = "calendar: " .. tostring(err2) end
    else
        status.google = "not_authorized" -- not an error: shown as 「Google 尚未授權」 in the panel
    end

    if src.ics_url then
        local work, err = fetch_work(src.ics_url, from, to)
        if work then events.work = work else status.errors[#status.errors + 1] = "ics: " .. tostring(err) end
    end

    events.at = now
    store.save("events", events)
    if #status.errors == 0 then status.ok_at = now
    else
        local prev = store.load("panel_status") or {}
        status.ok_at = prev.ok_at
        logger.warn("dashboard panel fetch:", table.concat(status.errors, "; "))
    end
    store.save("panel_status", status)
    return status
end

return M
