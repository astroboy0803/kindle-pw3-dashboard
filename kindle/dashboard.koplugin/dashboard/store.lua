--[[ Small JSON cache in koreader/settings/dashboard/. Writes are atomic
(write .tmp, then rename) so a power cut never leaves half a file.
]]
local DataStorage = require("datastorage")
local lfs = require("libs/libkoreader-lfs")

local M = {}

local function dir()
    local d = DataStorage:getSettingsDir() .. "/dashboard"
    if lfs.attributes(d, "mode") ~= "directory" then lfs.mkdir(d) end
    return d
end

local function encode(t)
    local ok, rj = pcall(require, "rapidjson")
    if ok then return rj.encode(t) end
    return require("json").encode(t)
end

function M.load(name)
    local f = io.open(dir() .. "/" .. name .. ".json", "r")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    local ok, t = pcall(require("dashboard/http").json_decode, s)
    if ok and type(t) == "table" then return t end
    return nil
end

function M.save(name, t)
    local path = dir() .. "/" .. name .. ".json"
    local ok, s = pcall(encode, t)
    if not ok then return false, s end
    local f, err = io.open(path .. ".tmp", "w")
    if not f then return false, err end
    f:write(s)
    f:close()
    return os.rename(path .. ".tmp", path)
end

return M
