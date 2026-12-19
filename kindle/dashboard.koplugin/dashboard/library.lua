--[[ Manual Google Drive → Kindle book sync (rclone copy, never deletes).
Paths can be overridden on the Kindle in settings/dashboard/library.json:
  { "rclone": "...", "config": "...", "source": "remote:folder", "dest": "..." }
The sync runs as a detached shell job; the plugin polls its "done" file.
]]
local M = {}

M.DEFAULTS = {
    rclone = "/mnt/us/rclone/rclone",
    config = "/mnt/us/rclone/rclone.conf",
    source = "gdrive:Kindle 書庫",
    dest = "/mnt/us/documents/Kindle 書庫",
}

M.FORMATS = "*.{epub,pdf,mobi,azw3,cbz,cbr,txt,fb2,djvu}"

-- defaults overlaid with string values from the override table
function M.config(override)
    local c = {}
    for k, v in pairs(M.DEFAULTS) do c[k] = v end
    if type(override) == "table" then
        for k in pairs(M.DEFAULTS) do
            if type(override[k]) == "string" and override[k] ~= "" then c[k] = override[k] end
        end
    end
    return c
end

-- POSIX single-quote
function M.quote(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

-- shell line that runs the copy in the background, logging to log and writing
-- the exit code to done when finished
function M.command(c, log, done)
    local q = M.quote
    return table.concat({
        "(", q(c.rclone), "--config", q(c.config), "copy", q(c.source), q(c.dest),
        "--include", q(M.FORMATS), "--ignore-case", "-v", "--stats", "0",
        ">", q(log), "2>&1; echo $? >", q(done), ") >/dev/null 2>&1 &",
    }, " ")
end

-- log text + exit code -> { ok, copied = { names } }
function M.parse(log, code)
    local copied = {}
    for line in (log or ""):gmatch("[^\n]+") do
        local name = line:match("INFO%s*:%s*(.-):%s*Copied %(")
        if name then copied[#copied + 1] = name:match("([^/]+)$") or name end
    end
    return { ok = tonumber(code) == 0, copied = copied }
end

function M.message(r)
    if not r.ok then
        return "書庫同步失敗：請確認 Wi-Fi 已連線"
            .. (#r.copied > 0 and string.format("（已下載 %d 本）", #r.copied) or "")
    end
    if #r.copied == 0 then return "書庫已是最新，沒有新書" end
    local shown = {}
    for i = 1, math.min(#r.copied, 5) do shown[i] = "・" .. r.copied[i] end
    if #r.copied > 5 then shown[#shown + 1] = string.format("…等共 %d 本", #r.copied) end
    return string.format("下載 %d 本新書：\n", #r.copied) .. table.concat(shown, "\n")
end

return M
