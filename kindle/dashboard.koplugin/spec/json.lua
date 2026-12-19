-- spec/json.lua — 只給測試用的極簡 JSON decoder（讀 fixtures）。
-- null 解成 json.null（function sentinel），模擬 KOReader 的 LuaJSON 行為，用來測試模組對 null 的容錯。
local M = {}
M.null = function() end

local function decode_error(s, i, msg) error(string.format("json: %s at %d near %q", msg, i, s:sub(i, i + 10))) end

local esc = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

local function utf8_encode(cp)
    if cp < 0x80 then return string.char(cp) end
    if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40) end
    if cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
    end
    return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40,
        0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

local parse

local function skip(s, i)
    local _, e = s:find("^[ \n\r\t]*", i)
    return e + 1
end

local function parse_string(s, i)
    local out, j = {}, i + 1
    while true do
        local c = s:sub(j, j)
        if c == "" then decode_error(s, j, "unterminated string") end
        if c == '"' then return table.concat(out), j + 1 end
        if c == "\\" then
            local n = s:sub(j + 1, j + 1)
            if n == "u" then
                local cp = tonumber(s:sub(j + 2, j + 5), 16)
                if cp >= 0xD800 and cp <= 0xDBFF and s:sub(j + 6, j + 7) == "\\u" then
                    local lo = tonumber(s:sub(j + 8, j + 11), 16)
                    cp = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00)
                    j = j + 6
                end
                out[#out + 1] = utf8_encode(cp)
                j = j + 6
            else
                out[#out + 1] = esc[n] or decode_error(s, j, "bad escape")
                j = j + 2
            end
        else
            local k = s:find('["\\]', j)
            if not k then decode_error(s, j, "unterminated string") end
            out[#out + 1] = s:sub(j, k - 1)
            j = k
        end
    end
end

parse = function(s, i)
    i = skip(s, i)
    local c = s:sub(i, i)
    if c == "{" then
        local obj = {}
        i = skip(s, i + 1)
        if s:sub(i, i) == "}" then return obj, i + 1 end
        while true do
            local k
            k, i = parse_string(s, skip(s, i))
            i = skip(s, i)
            if s:sub(i, i) ~= ":" then decode_error(s, i, "expected :") end
            obj[k], i = parse(s, i + 1)
            i = skip(s, i)
            local d = s:sub(i, i)
            if d == "}" then return obj, i + 1 end
            if d ~= "," then decode_error(s, i, "expected , or }") end
            i = i + 1
        end
    elseif c == "[" then
        local arr, n = {}, 0
        i = skip(s, i + 1)
        if s:sub(i, i) == "]" then return arr, i + 1 end
        while true do
            n = n + 1
            arr[n], i = parse(s, i)
            i = skip(s, i)
            local d = s:sub(i, i)
            if d == "]" then return arr, i + 1 end
            if d ~= "," then decode_error(s, i, "expected , or ]") end
            i = i + 1
        end
    elseif c == '"' then
        return parse_string(s, i)
    elseif s:sub(i, i + 3) == "true" then return true, i + 4
    elseif s:sub(i, i + 4) == "false" then return false, i + 5
    elseif s:sub(i, i + 3) == "null" then return M.null, i + 4
    else
        local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", i)
        if not num or num == "" then decode_error(s, i, "unexpected character") end
        return tonumber(num), i + #num
    end
end

function M.decode(s)
    local v, i = parse(s, 1)
    i = skip(s, i)
    if i <= #s then decode_error(s, i, "trailing garbage") end
    return v
end

function M.read_file(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return M.decode(s)
end

return M
