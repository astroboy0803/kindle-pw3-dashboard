-- spec/run.lua — 極簡測試框架。用法：cd dashboard.koplugin && luajit spec/run.lua [檔名過濾字串]
-- 會依序載入 spec/*_spec.lua。任何失敗時以 exit code 1 結束。

-- 讓 require("dashboard.xxx") 與 require("spec.xxx") 在任何 cwd 下都能用
local script = arg and arg[0] or "spec/run.lua"
local root = script:match("^(.*)/spec/run%.lua$") or "."
package.path = root .. "/?.lua;" .. package.path

local T = { passed = 0, failed = 0, failures = {}, stack = {} }
_G.__SPEC_ROOT = root

local function fmt(v)
    if type(v) == "string" then return string.format("%q", v) end
    if type(v) ~= "table" then return tostring(v) end
    local parts = {}
    local n = 0
    for k, x in pairs(v) do
        n = n + 1
        if n > 12 then parts[#parts + 1] = "…"; break end
        parts[#parts + 1] = tostring(k) .. "=" .. (type(x) == "table" and "{…}" or fmt(x))
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

local function deep_eq(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do if not deep_eq(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local spec = {}

function spec.describe(name, fn)
    table.insert(T.stack, name)
    fn()
    table.remove(T.stack)
end

function spec.it(name, fn)
    local full = table.concat(T.stack, " › ") .. " › " .. name
    local ok, err = xpcall(fn, debug.traceback)
    if ok then
        T.passed = T.passed + 1
    else
        T.failed = T.failed + 1
        T.failures[#T.failures + 1] = full .. "\n    " .. tostring(err):gsub("\n", "\n    ")
    end
end

local function fail(msg, level) error(msg, (level or 2) + 1) end

function spec.eq(actual, expected, label)
    if not deep_eq(actual, expected) then
        fail(string.format("%sexpected %s, got %s", label and (label .. ": ") or "", fmt(expected), fmt(actual)))
    end
end
function spec.truthy(v, label) if not v then fail((label or "value") .. " expected truthy, got " .. fmt(v)) end end
function spec.falsy(v, label) if v then fail((label or "value") .. " expected falsy, got " .. fmt(v)) end end
function spec.le(a, b, label) if not (a <= b) then fail(string.format("%s%s > %s", label and (label .. ": ") or "", fmt(a), fmt(b))) end end
function spec.matches(s, pat, label)
    if type(s) ~= "string" or not s:find(pat) then fail(string.format("%s%s does not match %q", label and (label .. ": ") or "", fmt(s), pat)) end
end
function spec.no_error(fn, label)
    local ok, err = pcall(fn)
    if not ok then fail((label or "call") .. " raised: " .. tostring(err)) end
end

package.loaded["spec.framework"] = spec

-- 找出 spec 檔
local filter = arg and arg[1]
local files = {}
-- spec/ = shared modules; custom/spec/ = your own screen (only if custom/ exists)
for _, dir in ipairs({ "spec/", "custom/spec/" }) do
    local p = io.popen('ls "' .. root .. '/' .. dir .. '" 2>/dev/null')
    local found = {}
    for f in p:lines() do
        if f:match("_spec%.lua$") and (not filter or f:find(filter, 1, true)) then found[#found + 1] = dir .. f end
    end
    p:close()
    table.sort(found)
    for _, f in ipairs(found) do files[#files + 1] = f end
end

for _, f in ipairs(files) do
    local chunk, err = loadfile(root .. "/" .. f)
    if not chunk then
        T.failed = T.failed + 1
        T.failures[#T.failures + 1] = f .. ": load error: " .. tostring(err)
    else
        table.insert(T.stack, f)
        local ok, e = xpcall(chunk, debug.traceback)
        if not ok then
            T.failed = T.failed + 1
            T.failures[#T.failures + 1] = f .. ": top-level error: " .. tostring(e)
        end
        table.remove(T.stack)
    end
end

for _, msg in ipairs(T.failures) do print("FAIL  " .. msg) end
print(string.format("\n%d passed, %d failed (%d files)", T.passed, T.failed, #files))
os.exit(T.failed == 0 and 0 or 1)
