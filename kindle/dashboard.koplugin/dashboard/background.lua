--[[ Run a function in a forked subprocess (KOReader ffi/util.runInSubProcess) and call
on_done in the UI process when it exits. The child communicates only through files
(dashboard/store.lua caches), so the UI never blocks on the network.
]]
local UIManager = require("ui/uimanager")
local ffiutil = require("ffi/util")
local logger = require("logger")

local M = {}

local running = nil -- { pid, on_done, started }
local TIMEOUT = 180 -- seconds; kill a stuck fetch

local function poll()
    if not running then return end
    if ffiutil.isSubProcessDone(running.pid) then
        local done = running.on_done
        running = nil
        if done then done(true) end
        return
    end
    if os.time() - running.started > TIMEOUT then
        logger.warn("dashboard background: timeout, killing", running.pid)
        ffiutil.terminateSubProcess(running.pid)
        local done = running.on_done
        running = nil
        if done then done(false) end
        return
    end
    UIManager:scheduleIn(1, poll)
end

function M.busy() return running ~= nil end

--- Start func in a subprocess unless one is already running. Returns true if started.
function M.run(func, on_done)
    if running then return false end
    local pid, err = ffiutil.runInSubProcess(function()
        local ok, e = pcall(func)
        if not ok then logger.warn("dashboard background child error:", e) end
    end)
    if not pid then
        logger.warn("dashboard background: cannot fork:", err)
        return false
    end
    running = { pid = pid, on_done = on_done, started = os.time() }
    UIManager:scheduleIn(1, poll)
    return true
end

function M.cancel()
    if running then
        ffiutil.terminateSubProcess(running.pid)
        running = nil
    end
    UIManager:unschedule(poll)
end

return M
