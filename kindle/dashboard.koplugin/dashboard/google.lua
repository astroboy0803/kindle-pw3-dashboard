--[[ Google Tasks / Calendar client (KOReader runtime).
Credentials live only on the Kindle (written by tools/oauth_setup.lua):
  settings/dashboard/google_client.json   Desktop-app OAuth client
  settings/dashboard/google_token.json    refresh_token + cached access_token
Every function returns data or nil + error string; nothing throws.
]]
local DataStorage = require("datastorage")
local logger = require("logger")
local http = require("dashboard/http")

local M = {}

local DIR = DataStorage:getSettingsDir() .. "/dashboard/"
local TASKS = "https://tasks.googleapis.com/tasks/v1"
local CAL = "https://www.googleapis.com/calendar/v3"

local function read_json(name)
    local f = io.open(DIR .. name, "r")
    if not f then return nil end
    local s = f:read("*a"); f:close()
    local ok, t = pcall(http.json_decode, s)
    return ok and type(t) == "table" and t or nil
end

local function write_json(name, t)
    local ok, rj = pcall(require, "rapidjson")
    local s = ok and rj.encode(t) or require("json").encode(t)
    local f = io.open(DIR .. name .. ".tmp", "w")
    if not f then return false end
    f:write(s); f:close()
    os.execute("chmod 600 '" .. DIR .. name .. ".tmp'")
    return os.rename(DIR .. name .. ".tmp", DIR .. name)
end

local function urlencode(s)
    return (tostring(s):gsub("[^%w%-%._~]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function form(t)
    local parts = {}
    for k, v in pairs(t) do parts[#parts + 1] = urlencode(k) .. "=" .. urlencode(v) end
    return table.concat(parts, "&")
end

--- true when the one-time authorization has been done.
function M.is_authorized()
    local t = read_json("google_token.json")
    return t ~= nil and t.refresh_token ~= nil and read_json("google_client.json") ~= nil
end

local token_cache
local function access_token(force)
    token_cache = token_cache or read_json("google_token.json")
    local tok = token_cache
    if not tok or not tok.refresh_token then return nil, "not authorized" end
    if not force and tok.access_token and (tok.expires_at or 0) > os.time() + 60 then
        return tok.access_token
    end
    local cj = read_json("google_client.json")
    local c = cj and (cj.installed or cj.web)
    if not c then return nil, "missing client" end
    local code, body = http.request{
        method = "POST", url = "https://oauth2.googleapis.com/token",
        headers = { ["Content-Type"] = "application/x-www-form-urlencoded" },
        body = form{ client_id = c.client_id, client_secret = c.client_secret,
                     refresh_token = tok.refresh_token, grant_type = "refresh_token" },
    }
    local ok, resp = pcall(http.json_decode, body or "")
    if code ~= 200 or not ok or type(resp) ~= "table" or not resp.access_token then
        local err = ok and type(resp) == "table" and resp.error or tostring(code)
        logger.warn("dashboard google: token refresh failed:", err)
        -- invalid_grant = revoked / expired (e.g. app left in "Testing"): needs re-authorization
        return nil, err == "invalid_grant" and "reauth" or ("token " .. tostring(err))
    end
    tok.access_token = resp.access_token
    tok.expires_at = os.time() + (tonumber(resp.expires_in) or 3600) - 60
    write_json("google_token.json", tok)
    return tok.access_token
end

local function api(method, url, body)
    local token, err = access_token()
    if not token then return nil, err end
    for attempt = 1, 2 do
        local code, resp = http.request{
            method = method, url = url,
            headers = { Authorization = "Bearer " .. token,
                        ["Content-Type"] = body and "application/json" or nil },
            body = body,
        }
        if code == 401 and attempt == 1 then
            token, err = access_token(true)
            if not token then return nil, err end
        elseif code and code >= 200 and code < 300 then
            if resp == "" then return {} end
            local ok, t = pcall(http.json_decode, resp)
            if ok and type(t) == "table" then return t end
            return nil, "bad json"
        else
            return nil, "HTTP " .. tostring(code)
        end
    end
    return nil, "unauthorized"
end

-- ------------------------------------------------------------------ Tasks

--- { {id, title}, ... } in Google's order.
function M.task_lists()
    local t, err = api("GET", TASKS .. "/users/@me/lists?maxResults=100")
    if not t then return nil, err end
    local out = {}
    for _, l in ipairs(t.items or {}) do out[#out + 1] = { id = l.id, title = l.title } end
    return out
end

--- Raw API items (incomplete only, including subtasks).
function M.tasks(list_id)
    local items, page_token = {}, nil
    repeat
        local url = TASKS .. "/lists/" .. urlencode(list_id)
            .. "/tasks?showCompleted=false&showHidden=false&maxResults=100"
            .. (page_token and ("&pageToken=" .. urlencode(page_token)) or "")
        local t, err = api("GET", url)
        if not t then return nil, err end
        for _, it in ipairs(t.items or {}) do items[#items + 1] = it end
        page_token = t.nextPageToken
    until not page_token
    return items
end

function M.complete_task(list_id, task_id)
    return api("PATCH", TASKS .. "/lists/" .. urlencode(list_id) .. "/tasks/" .. urlencode(task_id),
        '{"status":"completed"}')
end

-- --------------------------------------------------------------- Calendar

--- { {id, name}, ... } of the user's calendar list.
function M.calendars()
    local t, err = api("GET", CAL .. "/users/me/calendarList?maxResults=250")
    if not t then return nil, err end
    local out = {}
    for _, c in ipairs(t.items or {}) do
        out[#out + 1] = { id = c.id, name = c.summaryOverride or c.summary, primary = c.primary }
    end
    return out
end

--- Raw event items between two RFC3339 times (recurring events expanded by Google).
function M.events(calendar_id, time_min, time_max)
    local items, page_token = {}, nil
    repeat
        local url = CAL .. "/calendars/" .. urlencode(calendar_id) .. "/events?singleEvents=true"
            .. "&orderBy=startTime&maxResults=250&timeZone=Asia%2FTaipei"
            .. "&timeMin=" .. urlencode(time_min) .. "&timeMax=" .. urlencode(time_max)
            .. (page_token and ("&pageToken=" .. urlencode(page_token)) or "")
        local t, err = api("GET", url)
        if not t then return nil, err end
        for _, it in ipairs(t.items or {}) do items[#items + 1] = it end
        page_token = t.nextPageToken
    until not page_token
    return items
end

return M
