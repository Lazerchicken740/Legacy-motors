-- Legacy Motors: draws the dealership's website inside the phone's screen: a light page under a dark brand
-- bar, two sections (Store and Garage), a showroom photo over the stock list, a page per car with its
-- facts and price, and a checkout. Laid out on a page 336 units wide and scaled to the screen. Only draws;
-- knows no game state. Text is kept short: every letter is one of the ~360 sprites the game draws a frame
-- for all scripts. Corners are square: a round box costs seven sprites, a square one costs one.

local Draw = (function(): any local ok, m = pcall(require, "@/legacymotors_udj_ui_kit_draw"); return if ok then m else require("legacymotors_udj_ui_kit_draw") end)()

local View = {}

View.PAGE_W = 336
View.LIST_ROWS = 4
View.SWATCH_COLS, View.SWATCH_ROWS = 5, 4

local PAGE = { 241, 242, 245, 1 }
local CARD = { 255, 255, 255, 1 }
local BAR = { 18, 20, 26, 1 }
local INK = { 24, 27, 34, 1 }
local GREY = { 104, 109, 121, 1 }
local PALE = { 168, 172, 182, 1 }
local LINE = { 219, 222, 228, 1 }
local GOLD = { 216, 178, 62, 1 }
local WHITE = { 255, 255, 255, 1 }
local RED = { 200, 30, 40, 1 }
local RED_SOFT = { 251, 235, 236, 1 }
local GREEN = { 24, 132, 74, 1 }
local TYRE = { 12, 12, 12, 1 }
local GLASS = { 20, 24, 30, 0.95 }

local M = 14
local W = View.PAGE_W
local INNER = W - M * 2
local BAR_H = 40
local NAV_H = 32
local TOP = BAR_H + NAV_H -- where a page's own content starts
local FOOTER_H = 22
local BUTTON_H, BUTTON_GAP = 36, 6

local ox, oy, s = 0, 0, 1
local page_h = 0

-- The lettering has no umlauts (Übermacht, Överflöd); by their bytes, as this file may be read as any text.
local PLAIN = { ["\195\156"] = "U", ["\195\150"] = "O", ["\195\182"] = "o", ["\195\188"] = "u", ["\195\132"] = "A", ["\195\164"] = "a" }

local function text(words: string, x: number, y: number, size: number, color: { number }, o: any?)
    words = string.gsub(words, "\195.", PLAIN)
    local opts = o or {}
    Draw.text(words, ox + x * s, oy + y * s, {
        size = size * s, color = color,
        face = opts.face or (if opts.bold then "bold" else "plain"),
        align = opts.align,
        max_width = if opts.max then opts.max * s else nil,
        wrap = if opts.wrap then opts.wrap * s else nil,
    })
end

local function box(x: number, y: number, w: number, h: number, radius: number, color: { number })
    if radius > 0 then
        Draw.round_rect(ox + x * s, oy + y * s, w * s, h * s, radius * s, color)
    else
        Draw.rect(ox + x * s, oy + y * s, w * s, h * s, color)
    end
end

-- A white card with a hairline round it: two sprites.
local function card(x: number, y: number, w: number, h: number, edge: { number }?, fill: { number }?, thick: number?)
    local t = thick or 1
    box(x - t, y - t, w + t * 2, h + t * 2, 0, edge or LINE)
    box(x, y, w, h, 0, fill or CARD)
end

local function dot(x: number, y: number, size: number, color: { number })
    Draw.shape("circle", ox + (x - size / 2) * s, oy + (y - size / 2) * s, size * s, size * s, color)
end

local function mark(name: string, x: number, y: number, size: number, color: { number })
    Draw.shape(name, ox + x * s, oy + y * s, size * s, size * s, color)
end

local function rgb(p: any, alpha: number?): { number }
    return { p.r, p.g, p.b, alpha or 1 }
end
-- A car seen from the side, `w` wide, its body in `paint`. Eight shapes, so cheap.
local function car_shape(x: number, y: number, w: number, paint: { number }, faded: boolean?)
    local h = w * 0.36
    local a = if faded then 0.35 else 1
    local body = { paint[1], paint[2], paint[3], a }
    box(x + w * 0.24, y + h * 0.10, w * 0.46, h * 0.42, h * 0.22, body) -- roof
    box(x + w * 0.29, y + h * 0.17, w * 0.17, h * 0.27, h * 0.06, { GLASS[1], GLASS[2], GLASS[3], a })
    box(x + w * 0.48, y + h * 0.17, w * 0.17, h * 0.27, h * 0.06, { GLASS[1], GLASS[2], GLASS[3], a })
    box(x, y + h * 0.40, w, h * 0.38, h * 0.16, body) -- body
    for _, at in { 0.21, 0.79 } do
        dot(x + w * at, y + h * 0.80, h * 0.40, { TYRE[1], TYRE[2], TYRE[3], a })
        dot(x + w * at, y + h * 0.80, h * 0.18, { 120, 120, 126, a })
    end
end

-- The car's photos from the GTA 5 sites (legacymotors_assets/cars): <car>.png the big one,
-- <car>_s.png the listing one, <car>_paint.png its body paint in grey (tinted to the colour
-- picked), <car>_gloss.png the photo's highlights on that paint. Loaded when first shown.
local function photo(car: string, part: string): any
    local file = if part == "" then car else car .. "_" .. part
    local ok, p = pcall(Draw.picture, "legacymotors_assets/cars/" .. file .. ".png", "legacymotors_car_" .. file)
    return if ok then p else nil
end

local FADED = { 150, 150, 155, 0.5 }

-- The car's photo in x, y, w (2:1), in `paint` (a paint with r, g, b; hash 0 is the factory
-- colour, which is the photo as it is). Without the photo: the drawn car.
local function car_picture(car: string, x: number, y: number, w: number, paint: any?, faded: boolean?, small: boolean?, tall: number?)
    local h = w / 2
    local base = photo(car, if small then "s" else "")
    if base == nil then
        local tint = if paint ~= nil then rgb(paint) else { 190, 192, 198, 1 }
        car_shape(x, y + h * 0.15, w, tint, faded)
        return
    end
    local px, py, pw, ph = ox + x * s, oy + y * s, w * s, h * s
    if tall then -- its middle, `tall` high
        local cut = (1 - w / (tall * 2)) / 2
        local part = { cut, 0, 1 - cut, 1 }
        Draw.image(base, px, py, pw, tall * s, if faded then FADED else nil, part)
        local body = if paint and (paint.hash or 0) ~= 0 and not faded and not small then photo(car, "paint") else nil
        if body then
            Draw.image(body, px, py, pw, tall * s, rgb(paint), part)
            local gloss = photo(car, "gloss")
            if gloss then Draw.image(gloss, px, py, pw, tall * s, nil, part) end
        end
        return
    end
    Draw.image(base, px, py, pw, ph, if faded then FADED else nil)
    if faded or small or paint == nil or (paint.hash or 0) == 0 then
        return
    end
    local body, gloss = photo(car, "paint"), photo(car, "gloss")
    if body ~= nil then
        Draw.image(body, px, py, pw, ph, rgb(paint))
        if gloss ~= nil then
            Draw.image(gloss, px, py, pw, ph, nil)
        end
    end
end

-- The site's top: the brand and the bank balance, then the two sections. `m.section` is underlined.
local function header(m: any)
    box(0, 0, W, BAR_H, 0, BAR)
    text("LEGACY", M, 10, 18, GOLD, { face = "condensed" })
    text("MOTORS", M + 62, 10, 18, WHITE, { face = "condensed" })
    text(m.balance or "", W - M, 13, 12, PALE, { align = "right" })
    box(0, BAR_H, W, NAV_H, 0, CARD)
    box(0, TOP - 1, W, 1, 0, LINE)
    for i, name in { "Store", "Garage" } do
        local on = m.section == name
        local x = (i - 1) * W / 2
        text(if name == "Garage" and (m.owned_n or 0) > 0 then string.format("Garage (%d)", m.owned_n) else name,
            x + W / 4, BAR_H + 8, 13, if on then INK else GREY, { bold = on, align = "center" })
        if on then
            box(x, TOP - 3, W / 2, 3, 0, RED)
        end
    end
end

local function footer(hint: string)
    box(0, page_h - FOOTER_H, W, FOOTER_H, 0, BAR)
    text(hint, W / 2, page_h - FOOTER_H + 5, 10, PALE, { align = "center", max = INNER })
end

-- Buttons down the bottom: the one that spends money is red, the rest white. The selected one is framed.
local function buttons(list: { any }, selected: number)
    local top = page_h - FOOTER_H - 8 - #list * (BUTTON_H + BUTTON_GAP)
    for i, b in list do
        local y = top + (i - 1) * (BUTTON_H + BUTTON_GAP)
        local buy = b.kind == "buy"
        local on = i == selected
        card(M, y, INNER, BUTTON_H, if on then INK elseif buy then RED else LINE, if buy then RED else CARD, if on then 2 else 1)
        text(b.label, W / 2, y + 9, 14, if buy then WHITE else INK, { bold = true, align = "center", max = INNER - 20 })
    end
end

-- A fact in a small tile: its name over its value.
local function tile(x: number, y: number, w: number, label: string, value: string, paint: any?)
    card(x, y, w, 40)
    text(label, x + 7, y + 6, 9, GREY)
    if paint then
        dot(x + 12, y + 27, 10, LINE)
        dot(x + 12, y + 27, 8, rgb(paint))
    end
    local inset = if paint then 20 else 7
    text(value, x + inset, y + 20, 11, INK, { bold = true, max = w - inset - 5 })
end

-- One line of a price list or a car's papers.
local function line(y: number, label: string, value: string, color: { number }?, big: boolean?)
    local size = if big then 15 else 12
    text(label, M + 12, y, size, if big then INK else GREY, { bold = big })
    text(value, W - M - 12, y, size, color or INK, { bold = true, align = "right", max = 180 })
end

-- What the page of a car says when its pack is not installed.
local function not_installed(c: any, py: number, why: string)
    card(M, py, INNER, 86, RED, RED_SOFT)
    text("Not installed", M + 12, py + 9, 13, RED, { bold = true })
    text("This car comes in " .. c.pack .. ". Install that pack (6Mods or by hand) and restart the game to " .. why .. ".",
        M + 12, py + 28, 11, INK, { wrap = INNER - 24 })
end

-- Screens ---------------------------------------------------------------------

local SCREENS: { [string]: (m: any) -> () } = {}

-- The store: the chosen car in the showroom, then the stock of its class.
local HERO_H = 146
function SCREENS.list(m)
    header(m)
    local pick = nil
    for _, r in m.rows do
        if r.index == m.selected then pick = r end
    end
    if pick then
        -- the photo is 2:1: its middle, across the whole page
        local part = if m.hero_ready then "" else "s"
        local p = photo(pick.car, part)
        if p then
            local cut = (1 - HERO_H / (W / 2)) / 2
            Draw.image(p, ox, oy + TOP * s, W * s, HERO_H * s, if pick.installed then nil else { 150, 150, 155, 1 }, { 0, cut, 1, 1 - cut })
        end
        box(0, TOP + HERO_H - 36, W, 36, 0, { 12, 14, 18, 0.72 })
        text(pick.name, M, TOP + HERO_H - 28, 17, WHITE, { bold = true, max = 200 })
        text(if pick.installed then pick.price else "Unavailable", W - M, TOP + HERO_H - 27, 16, if pick.installed then GOLD else PALE, { bold = true, align = "right" })
    end
    -- the class, as the site's filter
    local fy = TOP + HERO_H
    box(0, fy, W, 32, 0, CARD)
    box(0, fy + 31, W, 1, 0, LINE)
    mark("chevron_left", M - 2, fy + 8, 16, RED)
    mark("chevron_right", W - M - 14, fy + 8, 16, RED)
    text(m.class_name, W / 2, fy + 8, 14, INK, { bold = true, align = "center" })
    text(string.format("%d/%d", m.selected, m.total), W - M - 22, fy + 10, 10, GREY, { align = "right" })
    local top = fy + 39
    local row_h = 70
    for i, r in m.rows do
        local y = top + (i - 1) * (row_h + 6)
        local on = r.index == m.selected
        card(M, y, INNER, row_h, if on then RED else LINE, CARD, if on then 2 else 1)
        car_picture(r.car, M, y, row_h * 2 - 20, nil, not r.installed, true, row_h)
        local tx = M + row_h * 2 - 8
        text(r.name, tx, y + 10, 14, if r.installed then INK else GREY, { bold = true, max = W - M - 8 - tx })
        if r.installed then
            text(r.price, tx, y + 30, 13, RED, { bold = true })
            text(if r.owned > 1 then "Owned x" .. r.owned elseif r.owned == 1 then "Owned" else "In stock", tx, y + 49, 10, if r.owned > 0 then GREEN else GREY)
        else
            text("Not installed", tx, y + 32, 11, GREY)
        end
    end
    footer(m.hint)
end

-- The garage: the player's own cars, apart from what is for sale.
function SCREENS.garage(m)
    header(m)
    text("My Garage", M, TOP + 12, 19, INK, { bold = true })
    if m.total > 0 then
        text(string.format("%d/%d", m.selected, m.total), W - M, TOP + 18, 11, GREY, { align = "right" })
    end
    local top = TOP + 46
    local row_h = 98
    for i, r in m.rows do
        local y = top + (i - 1) * (row_h + 9)
        local on = r.index == m.selected
        card(M, y, INNER, row_h, if on then RED else LINE, CARD, if on then 2 else 1)
        car_picture(r.car, M, y, 150, r.paint, not r.installed, (r.paint.hash or 0) == 0, row_h)
        local tx = M + 160
        text(r.name, tx, y + 11, 15, if r.installed then INK else GREY, { bold = true, max = W - M - 8 - tx })
        dot(tx + 5, y + 41, 10, LINE)
        dot(tx + 5, y + 41, 8, rgb(r.paint))
        text(r.paint.name, tx + 15, y + 34, 11, GREY, { max = W - M - 22 - tx })
        text(r.note, tx, y + 54, 11, if r.installed then (if r.busy then RED else GREEN) else RED, { bold = true })
        if r.installed then
            text(r.fee, tx, y + 74, 11, INK)
        end
    end
    if #m.rows == 0 then
        card(M, top, INNER, 96)
        text("Your garage is empty", W / 2, top + 26, 15, INK, { bold = true, align = "center" })
        text("Cars you buy in the Store are kept here.", W / 2, top + 52, 11, GREY, { align = "center" })
    end
    footer(m.hint)
end

-- The top of a car's own page: its photo in its paint across the page, its maker and name.
local function car_top(m: any): number
    local c = m.car
    header(m)
    car_picture(c.car, 0, TOP, W, m.paint, not c.installed)
    local y = TOP + W / 2
    box(0, y, W, 50, 0, CARD)
    box(0, y + 49, W, 1, 0, LINE)
    text(c.maker, M, y + 7, 11, GREY)
    text(c.name, M, y + 20, 20, INK, { bold = true, max = 190 })
    return y + 50
end

-- A car the player owns: where it is, what is fitted to it, and what bringing it costs.
function SCREENS.owned(m)
    local y = car_top(m) + 10
    text(m.note, W - M, y - 32, 12, if m.busy then RED else GREEN, { bold = true, align = "right" })
    if m.car.installed then
        card(M, y, INNER, 122)
        line(y + 9, "Colour", m.paint.name)
        line(y + 31, "Setup", if m.parts > 0 then m.parts .. " saved parts" else "Factory")
        line(y + 53, "Bought for", m.paid)
        box(M + 12, y + 75, INNER - 24, 1, 0, LINE)
        line(y + 83, "Delivery", m.fee, RED, true)
        text("To the road nearest you", M + 12, y + 103, 10, GREY)
    else
        not_installed(m.car, y, "have it delivered")
    end
    buttons(m.buttons, m.button)
    footer(m.hint)
end

function SCREENS.detail(m)
    local c = m.car
    local y = car_top(m)
    if c.installed then
        text(c.price, W - M, y - 32, 19, RED, { bold = true, align = "right" })
        local w = (INNER - 12) / 3
        tile(M, y + 9, w, "Class", c.class_name)
        tile(M + w + 6, y + 9, w, "Colour", m.paint.name, m.paint)
        tile(M + (w + 6) * 2, y + 9, w, "Delivery", c.fee)
        text(c.description or "", M, y + 57, 11, GREY, { wrap = INNER })
    else
        not_installed(c, y + 12, "buy it")
    end
    buttons(m.buttons, m.button)
    footer(m.hint)
end

function SCREENS.paint(m)
    header(m)
    local y = TOP + 10
    text("Choose your colour", M, y, 16, INK, { bold = true })
    if not m.paints_ready then
        text("Loading the paint chart...", W / 2, y + 120, 13, GREY, { align = "center" })
        footer(m.hint)
        return
    end
    local pick = m.hovered or m.paint
    -- the car in the colour, then its name
    car_picture(m.car.car, M + 40, y + 28, INNER - 80, pick)
    local ny = y + 28 + (INNER - 80) / 2 + 8
    text(pick.name, W / 2, ny, 14, INK, { bold = true, align = "center", max = INNER })
    text(m.page_text or "", W / 2, ny + 19, 10, GREY, { align = "center" })
    -- the family
    local fy = ny + 38
    local on_tabs = m.paint_row == 0
    card(M, fy, INNER, 28, if on_tabs then RED else LINE, CARD, if on_tabs then 2 else 1)
    mark("chevron_left", M + 8, fy + 6, 16, RED)
    mark("chevron_right", W - M - 24, fy + 6, 16, RED)
    text(m.family or "", W / 2, fy + 6, 13, INK, { bold = true, align = "center" })
    -- the swatches
    local gy = fy + 38
    local cols, gap = View.SWATCH_COLS, 8
    local size = (INNER - (cols - 1) * gap) / cols
    local tall = math.min(size, (page_h - FOOTER_H - 8 - gy) / View.SWATCH_ROWS - gap)
    for i, p in m.swatches do
        local x = M + (i - 1) % cols * (size + gap)
        local sy = gy + (i - 1) // cols * (tall + gap)
        card(x, sy, size, tall, if p.index == m.swatch then RED else LINE, rgb(p), if p.index == m.swatch then 3 else 1)
    end
    footer(m.hint)
end

function SCREENS.confirm(m)
    header(m)
    local c = m.car
    local y = TOP + 12
    text("Checkout", M, y, 19, INK, { bold = true })
    card(M, y + 34, INNER, 306)
    car_picture(c.car, M, y + 34, INNER, m.paint)
    local ty = y + 34 + INNER / 2 + 10
    text(c.maker .. " " .. c.name, M + 12, ty, 15, INK, { bold = true, max = INNER - 24 })
    line(ty + 26, "Colour", m.paint.name)
    line(ty + 46, "Price", c.price)
    line(ty + 66, "Delivery", c.fee)
    box(M + 12, ty + 88, INNER - 24, 1, 0, LINE)
    line(ty + 98, "Total", c.total, RED, true)
    text("Paid from your bank", M + 12, ty + 118, 10, GREY)
    buttons(m.buttons, m.button)
    footer(m.hint)
end

-- Selling an owned car: what it is, what the dealer pays, and that it is for good.
function SCREENS.sell(m)
    header(m)
    local c = m.car
    local y = TOP + 12
    text("Sell your car", M, y, 19, INK, { bold = true })
    card(M, y + 34, INNER, 286)
    car_picture(c.car, M, y + 34, INNER, m.paint, not c.installed)
    local ty = y + 34 + INNER / 2 + 10
    text(c.maker .. " " .. c.name, M + 12, ty, 15, INK, { bold = true, max = INNER - 24 })
    line(ty + 26, "Bought for", m.paid)
    box(M + 12, ty + 48, INNER - 24, 1, 0, LINE)
    line(ty + 58, "We pay", m.worth, RED, true)
    text("The car, its parts and its paint are gone for good.", M + 12, ty + 86, 10, GREY, { max = INNER - 24 })
    buttons(m.buttons, m.button)
    footer(m.hint)
end

function SCREENS.result(m)
    header(m)
    local good = m.result_good
    local y = TOP + 14
    -- the site's banner: green for a sale, red when it did not go through
    box(M, y, INNER, 34, 0, if good then GREEN else RED)
    if good then mark("check", M + 9, y + 9, 16, WHITE) end
    text(m.result_title, W / 2, y + 9, 14, WHITE, { bold = true, align = "center", max = INNER - 56 })
    local ty = y + 34
    if m.car ~= nil then
        car_picture(m.car.car, M, ty, INNER, m.paint, not good)
        ty += INNER / 2 + 14
        text(m.car.maker .. " " .. m.car.name, W / 2, ty, 16, INK, { bold = true, align = "center", max = INNER })
        ty += 26
    end
    text(m.result_body, W / 2, ty, 12, GREY, { wrap = INNER - 12, align = "center" })
    buttons(m.buttons, m.button)
    footer(m.hint)
end
function View.draw(x: number, y: number, w: number, h: number, m: any)
    ox, oy, s = x, y, w / W
    page_h = h / s
    Draw.clip({ x, y, w, h })
    box(0, 0, W, page_h, 0, PAGE)
    SCREENS[m.screen](m)
    Draw.clip(nil)
end

-- A short message on the left of the screen while the phone is away.
function View.toast(words: string, shown: number)
    local u = Draw.height() / 1080
    local w = 420 * u
    local x, y = 24 * u, 300 * u
    local a = math.clamp(shown, 0, 1)
    Draw.round_rect(x, y, w, 74 * u, 10 * u, { 10, 10, 12, 0.86 * a })
    Draw.rect(x, y, 4 * u, 74 * u, { GOLD[1], GOLD[2], GOLD[3], a })
    Draw.text("LEGACY MOTORS", x + 16 * u, y + 9 * u, { size = 13 * u, color = { GOLD[1], GOLD[2], GOLD[3], a }, face = "condensed" })
    Draw.text(words, x + 16 * u, y + 28 * u, { size = 14 * u, color = { 255, 255, 255, a }, face = "plain", wrap = w - 30 * u })
end

return View
