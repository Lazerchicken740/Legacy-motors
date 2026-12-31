-- Legacy Motors: the paints a car can be bought in. The candidates are part names from the
-- game's catalog that may be paints (legacymotors_paint_names.luau); the game itself says which
-- really are purchasable paints, and their colour, through VEHICLE::_GET_PURCHASABLE_PAINT_RGB
-- (u32 paint, int* , int*, int* -> bool; each channel 0-255). Checked a few at a time from the
-- tick, so loading never stalls a frame. The chosen paint is fitted with
-- VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE, as Sahara Flex fits Honey on its gold van.

local Names = (function(): any local ok, m = pcall(require, "@/legacymotors_paint_names"); return if ok then m else require("legacymotors_paint_names") end)()

local Paints = {}

local PER_TICK = 120
local HONEY = 0xD764C4F6 -- a gold: tells which way round the game gives the channels

-- Colour families, the site's paint tabs. Each paint goes in one by its hue and lightness.
Paints.FAMILIES = { "Black", "White", "Grey", "Silver", "Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Pink", "Brown" }

-- { hash, name, r, g, b, family }; [1] is always the factory colour (nothing fitted).
Paints.list = { { hash = 0, name = "Factory Colour", r = 150, g = 150, b = 150, family = "Factory" } }
Paints.by_family = {} :: { [string]: { any } }
Paints.ready = false
Paints.broken = false -- the game would not answer: only the factory colour is offered

local next_index = 1
local found: { any } = {}
local names_seen: { [string]: boolean } = {}
local channels = { buffer.create(8), buffer.create(8), buffer.create(8) }

local function log(text: string)
    vise.log("[Legacy Motors] paints: " .. text)
end

local function ask(hash: number): (number?, number, number)
    for _, b in channels do
        buffer.writeu32(b, 0, 0)
        buffer.writeu32(b, 4, 0)
    end
    local ok, yes = pcall(vise.native.call, "VEHICLE::_GET_PURCHASABLE_PAINT_RGB", "u32,buf,buf,buf->b",
        hash, channels[1], channels[2], channels[3])
    if not ok then
        return nil, -1, -1 -- the call itself failed
    end
    if yes ~= true then
        return nil, 0, 0
    end
    return buffer.readu32(channels[1], 0) % 256, buffer.readu32(channels[2], 0) % 256, buffer.readu32(channels[3], 0) % 256
end

local function family_of(r: number, g: number, b: number): string
    local mx, mn = math.max(r, g, b), math.min(r, g, b)
    local light, chroma = (mx + mn) / 510, (mx - mn) / 255
    if chroma < 0.12 then
        if light < 0.16 then return "Black" end
        if light > 0.85 then return "White" end
        return if light > 0.55 then "Silver" else "Grey"
    end
    local hue
    if mx == r then
        hue = ((g - b) / (mx - mn)) % 6
    elseif mx == g then
        hue = (b - r) / (mx - mn) + 2
    else
        hue = (r - g) / (mx - mn) + 4
    end
    hue *= 60
    if light < 0.16 and chroma < 0.3 then return "Black" end
    if hue < 15 or hue >= 340 then
        return if light < 0.3 and chroma < 0.5 then "Brown" else "Red"
    elseif hue < 40 then
        return if light < 0.45 then "Brown" else "Orange"
    elseif hue < 70 then
        return if light < 0.35 then "Brown" else "Yellow"
    elseif hue < 170 then
        return "Green"
    elseif hue < 255 then
        return "Blue"
    elseif hue < 295 then
        return "Purple"
    end
    return "Pink"
end

local function finish(swap: boolean)
    for _, p in found do
        if swap then
            p.r, p.b = p.b, p.r
        end
        p.family = family_of(p.r, p.g, p.b)
    end
    -- light to dark inside each family, as a paint shop's chart runs
    table.sort(found, function(a, c)
        local la, lc = a.r * 0.3 + a.g * 0.59 + a.b * 0.11, c.r * 0.3 + c.g * 0.59 + c.b * 0.11
        if la ~= lc then return la > lc end
        return a.name < c.name
    end)
    for _, f in Paints.FAMILIES do
        Paints.by_family[f] = {}
    end
    for _, p in found do
        table.insert(Paints.list, p)
        table.insert(Paints.by_family[p.family], p)
    end
    Paints.ready = true
    local counts = {}
    for _, f in Paints.FAMILIES do
        table.insert(counts, f .. " " .. #Paints.by_family[f])
    end
    log(string.format("%d of %d names are paints%s (%s)", #found, #Names, if swap then ", channels swapped" else "", table.concat(counts, ", ")))
end

-- Call from the tick until Paints.ready.
function Paints.tick()
    if Paints.ready then
        return
    end
    local stop = math.min(#Names, next_index + PER_TICK - 1)
    for i = next_index, stop do
        local entry = Names[i]
        local r, g, b = ask(entry[1])
        if r == nil and g == -1 then
            Paints.broken = true
            Paints.ready = true
            log("the game will not say which parts are paints; only the factory colour is offered")
            return
        end
        if r ~= nil then
            local key = string.lower(entry[2])
            if not names_seen[key] then
                names_seen[key] = true
                table.insert(found, { hash = entry[1], name = entry[2], r = r, g = g, b = b })
            end
        end
    end
    next_index = stop + 1
    if next_index > #Names then
        local hr, _, hb = ask(HONEY)
        finish(hr ~= nil and hr < hb)
    end
end

-- The families that hold any paint, for the tabs.
function Paints.families(): { string }
    local out = {}
    for _, f in Paints.FAMILIES do
        if Paints.by_family[f] and #Paints.by_family[f] > 0 then
            table.insert(out, f)
        end
    end
    return out
end

function Paints.find(hash: number): any
    for _, p in Paints.list do
        if p.hash == hash then
            return p
        end
    end
    return Paints.list[1]
end

-- Fits the paint on the car. Nothing for the factory colour.
function Paints.fit(vehicle: string, hash: number)
    if hash == 0 then
        return
    end
    pcall(vise.native.call, "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32,b->", vehicle, hash, false)
end

return Paints
