--[[ Drawing helpers for the dashboard (KOReader runtime only).
All coordinates are logical landscape pixels (1448x1072, PW3 rotated).
]]
local Blitbuffer = require("ffi/blitbuffer")
local Font = require("ui/font")
local ImageWidget = require("ui/widget/imagewidget")
local Screen = require("device").screen
local TextWidget = require("ui/widget/textwidget")

local M = {}

M.BLACK = Blitbuffer.COLOR_BLACK
M.WHITE = Blitbuffer.COLOR_WHITE
M.GRAY_C = Blitbuffer.COLOR_LIGHT_GRAY -- #ccc
M.GRAY_9 = Blitbuffer.COLOR_GRAY_9     -- #999
M.GRAY_5 = Blitbuffer.COLOR_GRAY_4     -- #444 (secondary text)

-- Fonts live in koreader/fonts/dashboard/ (see tools/deploy.sh).
local FONT_FILE = {
    bold = "dashboard/NotoSansTC-Bold.otf",   -- CSS weight 600-800
    black = "dashboard/NotoSansTC-Black.otf", -- CSS weight 900
}

-- Font:getFace() multiplies the size by Screen:scaleBySize(); undo that so
-- `px` is the real em size in pixels (same meaning as CSS font-size).
local faces = {}
function M.face(weight, px)
    local key = weight .. px
    if not faces[key] then
        local k = Screen:scaleBySize(6000) / 6000
        faces[key] = Font:getFace(FONT_FILE[weight], (px - 0.02) / k)
    end
    return faces[key]
end

local function text_widget(text, weight, px, color, max_width)
    return TextWidget:new{
        text = text,
        face = M.face(weight, px),
        fgcolor = color or M.BLACK,
        max_width = max_width,
        truncate_with_ellipsis = true,
    }
end

--- Width in pixels of `text` rendered at weight/px.
-- Noto Sans TC has no emoji: drop emoji / pictographs, variation selectors and ZWJ
-- (they would render as tofu boxes), then trim the leftover spaces.
function M.strip_emoji(s)
    if not s then return s end
    local out = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        local b1, b2, b3, b4 = ch:byte(1, 4)
        local cp
        if b1 < 0x80 then cp = b1
        elseif b1 < 0xE0 then cp = (b1 - 0xC0) * 0x40 + (b2 or 0x80) - 0x80
        elseif b1 < 0xF0 then cp = ((b1 - 0xE0) * 0x40 + (b2 or 0x80) - 0x80) * 0x40 + (b3 or 0x80) - 0x80
        else cp = (((b1 - 0xF0) * 0x40 + (b2 or 0x80) - 0x80) * 0x40 + (b3 or 0x80) - 0x80) * 0x40 + (b4 or 0x80) - 0x80 end
        local drop = cp >= 0x1F000 and cp <= 0x1FAFF      -- emoji & pictographs
            or cp >= 0x2600 and cp <= 0x27BF              -- misc symbols, dingbats
            or cp >= 0x2B00 and cp <= 0x2BFF              -- arrows/stars
            or cp == 0xFE0F or cp == 0xFE0E or cp == 0x200D
            or cp >= 0xE0020 and cp <= 0xE007F            -- tag sequences (flags)
        if cp == 0x2713 or cp == 0x26A0 or cp == 0x2602 then drop = false end -- ✓ ⚠ ☂ drawn by the dashboard itself
        if not drop then out[#out + 1] = ch end
    end
    return (table.concat(out):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s%s+", " "))
end

function M.text_width(text, weight, px)
    text = M.strip_emoji(text)
    local tw = text_widget(text, weight, px)
    local w = tw:getSize().w
    tw:free()
    return w
end

--- Draw text inside box (x,y,w,h). align: "left"|"center"|"right".
-- Text is vertically centred on the box. Returns drawn width.
function M.text(bb, text, weight, px, x, y, w, h, align, color)
    text = M.strip_emoji(text)
    if not text or text == "" then return 0 end
    local tw = text_widget(text, weight, px, color, w)
    local size = tw:getSize()
    local tx = x
    if align == "center" then
        tx = x + math.floor((w - size.w) / 2)
    elseif align == "right" then
        tx = x + w - size.w
    end
    local ty = y + math.floor((h - size.h) / 2)
    tw:paintTo(bb, tx, ty)
    tw:free()
    return size.w
end

function M.rect(bb, x, y, w, h, color)
    bb:paintRect(x, y, w, h, color)
end

function M.round_rect(bb, x, y, w, h, color, r)
    bb:paintRoundedRect(x, y, w, h, color, r or 0)
end

function M.border(bb, x, y, w, h, bw, color, r)
    bb:paintBorder(x, y, w, h, bw, color or M.BLACK, r or 0, true)
end

-- Dashed border (personal leave cells).
function M.dashed_border(bb, x, y, w, h, bw, dash, gap)
    dash, gap = dash or 6, gap or 4
    local step = dash + gap
    for i = x, x + w - 1, step do
        local len = math.min(dash, x + w - i)
        bb:paintRect(i, y, len, bw, M.BLACK)
        bb:paintRect(i, y + h - bw, len, bw, M.BLACK)
    end
    for j = y, y + h - 1, step do
        local len = math.min(dash, y + h - j)
        bb:paintRect(x, j, bw, len, M.BLACK)
        bb:paintRect(x + w - bw, j, bw, len, M.BLACK)
    end
end

-- -45deg stripes: white 5px / #ccc 3px (personal leave).
function M.stripes(bb, x, y, w, h)
    for j = 0, h - 1 do
        for i = 0, w - 1 do
            if (i + j) % 8 >= 5 then
                bb:setPixel(x + i, y + j, M.GRAY_C)
            end
        end
    end
end

-- SVG images, cached per (file, w, h).
local images = {}
function M.svg(bb, file, x, y, w, h)
    local key = file .. w .. "x" .. h
    local img = images[key]
    if not img then
        img = ImageWidget:new{
            file = file, width = w, height = h,
            scale_factor = 0, alpha = true, file_do_cache = false,
        }
        img:_render()
        images[key] = img
    end
    local size = img:getSize()
    img:paintTo(bb, x + math.floor((w - size.w) / 2), y + math.floor((h - size.h) / 2))
end

function M.free()
    for _, img in pairs(images) do img:free() end
    images = {}
end

return M
