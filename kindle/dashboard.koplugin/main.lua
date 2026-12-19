--[[ dashboard.koplugin — entry point.
Opens a full-screen landscape dashboard on top of KOReader.
Menu: 工具 → 看板 (first item). Long-press anywhere on the dashboard to leave.
]]
local ConfirmBox = require("ui/widget/confirmbox")
local Device = require("device")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local logger = require("logger")
local Screen = Device.screen

local Dashboard = WidgetContainer:extend{
    name = "dashboard",
    is_doc_only = false,
}

-- Put 看板 first in the 工具 menu (plugins are otherwise appended at the end).
-- The order tables are shared modules, so editing them once affects every menu build.
for _, mod in ipairs{ "ui/elements/filemanager_menu_order", "ui/elements/reader_menu_order" } do
    local ok, order = pcall(require, mod)
    if ok and type(order) == "table" and type(order.tools) == "table" then
        local present = false
        for _, id in ipairs(order.tools) do if id == "dashboard" then present = true end end
        if not present then table.insert(order.tools, 1, "dashboard") end
    end
end

local SETTING_AUTOSTART = "dashboard_autostart"
local SETTING_FLIP = "dashboard_flip" -- true = 轉 180 度（逆時針橫放）

function Dashboard:init()
    self.ui.menu:registerToMainMenu(self)
    -- dev: a file named "autostart" in the plugin folder also opens it (tools/deploy.sh --open)
    local dev_flag = io.open(self.path .. "/autostart", "r")
    if dev_flag then dev_flag:close() end
    if (dev_flag or G_reader_settings:isTrue(SETTING_AUTOSTART)) and not Dashboard._autostarted
            and not self.ui.document then
        Dashboard._autostarted = true
        UIManager:nextTick(function() self:open() end)
    end
end

function Dashboard:addToMainMenu(menu_items)
    menu_items.dashboard = {
        text = "看板",
        sorting_hint = "tools",
        sub_item_table = {
            {
                text = "開啟看板",
                callback = function() self:open() end,
            },
            {
                text = "同步書庫（Google Drive）",
                callback = function() self:syncLibrary() end,
            },
            {
                text = "畫面轉 180 度",
                checked_func = function() return G_reader_settings:isTrue(SETTING_FLIP) end,
                callback = function()
                    G_reader_settings:flipNilOrFalse(SETTING_FLIP)
                    G_reader_settings:flush() -- save now: a forced KOReader stop would lose it
                end,
            },
            {
                text = "KOReader 啟動時自動開啟看板",
                checked_func = function() return G_reader_settings:isTrue(SETTING_AUTOSTART) end,
                callback = function()
                    G_reader_settings:flipNilOrFalse(SETTING_AUTOSTART)
                    G_reader_settings:flush() -- save now: a forced KOReader stop would lose it
                end,
            },
        },
    }
end

-- Manual Drive → Kindle book copy in the background (no schedule: new books are rare). Polls the job's done file.
local SYNC_POLL_S, SYNC_MAX_S = 2, 1800

function Dashboard:syncLibrary()
    local InfoMessage = require("ui/widget/infomessage")
    if Dashboard._syncing then
        UIManager:show(InfoMessage:new{ text = "書庫同步中，完成後會通知你", timeout = 3 })
        return
    end
    local Library = require("dashboard/library")
    local cfg = Library.config(require("dashboard/store").load("library"))
    if not require("libs/libkoreader-lfs").attributes(cfg.rclone, "mode") then
        UIManager:show(InfoMessage:new{ text = "找不到 rclone：" .. cfg.rclone })
        return
    end
    local function start()
        local tmp = "/tmp/dashboard-library"
        os.remove(tmp .. ".done")
        Dashboard._syncing = true
        os.execute(Library.command(cfg, tmp .. ".log", tmp .. ".done"))
        UIManager:show(InfoMessage:new{ text = "開始同步書庫，下載期間可以繼續看書", timeout = 3 })
        local waited = 0
        local function poll()
            local f = io.open(tmp .. ".done", "r")
            if not f then
                waited = waited + SYNC_POLL_S
                if waited < SYNC_MAX_S then UIManager:scheduleIn(SYNC_POLL_S, poll) return end
                Dashboard._syncing = false
                UIManager:show(InfoMessage:new{ text = "書庫同步超過 30 分鐘仍未完成，請稍後再試" })
                return
            end
            local code = f:read("*a"); f:close()
            local lf = io.open(tmp .. ".log", "r")
            local log = lf and lf:read("*a") or ""
            if lf then lf:close() end
            Dashboard._syncing = false
            local r = Library.parse(log, code)
            if not r.ok then logger.warn("dashboard: library sync failed:", log:sub(-600)) end
            UIManager:show(InfoMessage:new{ text = Library.message(r) })
            local ok, FileManager = pcall(require, "apps/filemanager/filemanager")
            if ok and FileManager.instance and #r.copied > 0 then FileManager.instance:onRefresh() end
        end
        UIManager:scheduleIn(SYNC_POLL_S, poll)
    end
    local ok, NetworkMgr = pcall(require, "ui/network/manager")
    if ok and NetworkMgr.runWhenOnline then NetworkMgr:runWhenOnline(start) else start() end
end

-- Kindle: keep the Amazon screensaver away while the dashboard is up.
local function prevent_screensaver(on)
    if Device:isKindle() then
        os.execute("lipc-set-prop com.lab126.powerd preventScreenSaver " .. (on and "1" or "0"))
    end
end

function Dashboard:open()
    if self.controller then return end
    -- Your own screen lives in custom/app.lua (not part of this repo); otherwise the sample is used.
    local lfs = require("libs/libkoreader-lfs")
    local app_name = lfs.attributes(self.path .. "/custom/app.lua", "mode") and "custom/app" or "sample/app"
    local ok, Controller = pcall(require, app_name)
    if not ok then
        logger.err("dashboard: cannot load", app_name, Controller)
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = "看板畫面載入失敗，詳見 crash.log" })
        return
    end
    self.saved_rotation = Screen:getRotationMode()
    Screen:setRotationMode(G_reader_settings:isTrue(SETTING_FLIP)
        and Screen.DEVICE_ROTATED_COUNTER_CLOCKWISE or Screen.DEVICE_ROTATED_CLOCKWISE)
    -- No preventScreenSaver: it also blocks the power button. The controller keeps the
    -- device awake by resetting the sleep timers every minute instead.
    prevent_screensaver(false)
    self.controller = Controller:new{
        on_exit_request = function() self:confirmClose() end,
    }
    self.controller:start()
end

function Dashboard:confirmClose()
    UIManager:show(ConfirmBox:new{
        text = "離開看板，回到 KOReader？",
        ok_text = "離開",
        cancel_text = "取消",
        ok_callback = function() self:close() end,
    })
end

function Dashboard:close()
    if not self.controller then return end
    self.controller:stop()
    self.controller = nil
    prevent_screensaver(false)
    Screen:setRotationMode(self.saved_rotation or Screen.DEVICE_ROTATED_UPRIGHT)
    UIManager:onRotation()
end

return Dashboard
