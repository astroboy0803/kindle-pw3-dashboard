--[[ HTTPS GET + JSON decode, following KOReader's own pattern
(frontend/ui/wikipedia.lua getUrlContent). Never throws.
]]
local logger = require("logger")

local M = {}

local function json_decode(s)
    local ok, rj = pcall(require, "rapidjson")
    if ok then return rj.decode(s) end
    return require("json").decode(s)
end

--- Returns body string, or nil + error string.
function M.get(url, timeout)
    local http = require("socket.http")
    local ltn12 = require("ltn12")
    local socket = require("socket")
    local socketutil = require("socketutil")
    timeout = timeout or 15
    socketutil:set_timeout(timeout, timeout * 2)
    local sink = {}
    local ok, code, _, status = pcall(function()
        return socket.skip(1, http.request{
            url = url,
            method = "GET",
            headers = { ["User-Agent"] = "kindle-dashboard/1.0" },
            sink = socketutil.table_sink(sink),
        })
    end)
    socketutil:reset_timeout()
    if not ok then return nil, tostring(code) end
    if code ~= 200 then
        return nil, "HTTP " .. tostring(code) .. " " .. tostring(status or "")
    end
    return table.concat(sink)
end

--- Generic request. opts = { method, url, headers, body, timeout }.
-- Returns status code (number or nil) and body string (or error message).
function M.request(opts)
    local http = require("socket.http")
    local ltn12 = require("ltn12")
    local socket = require("socket")
    local socketutil = require("socketutil")
    local timeout = opts.timeout or 20
    socketutil:set_timeout(timeout, timeout * 2)
    local sink = {}
    local headers = { ["User-Agent"] = "kindle-dashboard/1.0" }
    for k, v in pairs(opts.headers or {}) do headers[k] = v end
    if opts.body then headers["Content-Length"] = tostring(#opts.body) end
    local ok, code = pcall(function()
        return socket.skip(1, http.request{
            url = opts.url,
            method = opts.method or "GET",
            headers = headers,
            source = opts.body and ltn12.source.string(opts.body) or nil,
            sink = socketutil.table_sink(sink),
        })
    end)
    socketutil:reset_timeout()
    if not ok then return nil, tostring(code) end
    return code, table.concat(sink)
end

local function redact(url)
    if type(url) ~= "string" then return url end
    return (url:gsub("([?&]Authorization=)[^&]+", "%1***"))
end

--- Returns decoded table, or nil + error string.
function M.get_json(url, timeout)
    local t0 = os.time()
    local body, err = M.get(url, timeout)
    if not body then
        logger.warn("dashboard http:", redact(url), err)
        return nil, err
    end
    local ok, data = pcall(json_decode, body)
    if not ok or type(data) ~= "table" then
        return nil, "bad json: " .. tostring(data)
    end
    logger.dbg("dashboard http ok:", redact(url), os.time() - t0, "s")
    return data
end

M.json_decode = json_decode
return M
