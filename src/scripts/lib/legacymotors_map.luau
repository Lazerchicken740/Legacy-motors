-- Legacy Motors: the player's cars that are out, on the map and the minimap: a car icon each, while the player
-- is not in it. As Ultimate Driver Jobs marks its vehicles: the game makes no blips on entities (tried: it
-- shows none), so it is a map blip at the car's place, moved along with it. Call from the tick.
local Nav = (function(): any local ok, m = pcall(require, "@/legacymotors_udj_world_nav"); return if ok then m else require("legacymotors_udj_world_nav") end)()
local GameUI = (function(): any local ok, m = pcall(require, "@/legacymotors_udj_game_ui"); return if ok then m else require("legacymotors_udj_game_ui") end)()
local Icons = (function(): any local ok, m = pcall(require, "@/legacymotors_mapicon"); return if ok then m else require("legacymotors_mapicon") end)()

local Map = {}

local MARKER = 0x1857A152 -- the map marker's style
local RETRY = 1 -- seconds: a car just made may not take an icon yet
local MOVE = 0.25 -- seconds between moves of the icons

local blips = Nav.BlipTracker.new()
local marks: { [string]: { vehicle: string, blip: number?, wait: number } } = {}
local look: any = nil -- the blip's options, once made

local function log(text: string)
    vise.log("[Legacy Motors] map: " .. text)
end

-- The white car in a red frame; without the picture, the game's own marker in red.
local function car_look(): any
    if look then
        return look
    end
    look = { style = MARKER, color = Nav.COLORS.RED }
    local ok, sprite, why = pcall(GameUI.map.sprite, "legacymotors_map_car", { rgba = Icons.rgba("car"), width = Icons.SIZE, height = Icons.SIZE })
    if not ok or type(sprite) ~= "number" then
        log("no car icon, a plain marker instead: " .. tostring(if ok then why else sprite))
        return look
    end
    local made, style, style_why = pcall(GameUI.map.style, "legacymotors_map_car", { parent = MARKER, sprite = sprite,
        sprite_color = 0xFFFFFF, frame_color = 0xD7263D })
    if made and type(style) == "number" then
        look = { style = style, sprite = sprite }
    else
        log("no style for the car icon: " .. tostring(if made then style_why else style))
        look = { style = MARKER, sprite = sprite }
    end
    return look
end

local function place(entity: string): (number?, number, number)
    local ok, x, y, z = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", entity, false)
    if ok and type(x) == "number" then
        return x, y, z
    end
    return nil, 0, 0
end

local function unmark(id: string)
    local m = marks[id]
    marks[id] = nil
    if m and m.blip then
        blips:remove_blip(m.blip)
    end
end

-- Puts the car on the map now, or as soon as the game will have it. True when it is there.
function Map.mark(id: string, vehicle: string): boolean
    local m = marks[id]
    if m and m.vehicle ~= vehicle then
        unmark(id)
        m = nil
    end
    if m == nil then
        m = { vehicle = vehicle, blip = nil, wait = 0 }
        marks[id] = m
    end
    if m.blip == nil then
        m.wait = RETRY
        local x, y, z = place(vehicle)
        if x then
            m.blip = blips:add_coord_blip(x, y, z, car_look())
            if m.blip then
                log("a car is on the map")
            end
        end
    end
    return m.blip ~= nil
end

local move_wait = 0
-- `out`: garage id -> car, those in the world. `driven`: the car the player is in, or nil.
function Map.tick(dt: number, out: { [string]: string }, driven: string?)
    blips:tick()
    for id, m in table.clone(marks) do
        if out[id] ~= m.vehicle or m.vehicle == driven then
            unmark(id)
        end
    end
    move_wait -= dt
    local move = move_wait <= 0
    if move then
        move_wait = MOVE
    end
    for id, vehicle in out do
        if vehicle ~= driven then
            local m = marks[id]
            if m == nil then
                Map.mark(id, vehicle)
            elseif m.blip == nil then
                m.wait -= dt
                if m.wait <= 0 then Map.mark(id, vehicle) end
            elseif move then
                local x, y, z = place(vehicle)
                if x then blips:set_blip_coords(m.blip, x, y, z) end
            end
        end
    end
end

function Map.clear()
    for id in table.clone(marks) do
        unmark(id)
    end
end

return Map