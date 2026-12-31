-- The app's tile on the phone, for any PC: stock VISE 0.9.8 or newer, nothing else.
-- From Sahara Flex (the same file is in Hotbox and RydeMe Crazy). Call `tick` from the tick.

local GameUI = (function(): any local ok, m = pcall(require, "@/legacymotors_udj_game_ui"); return if ok then m else require("legacymotors_udj_game_ui") end)()

local Tile: any = {}
Tile.__index = Tile

local FIRST_TRY = 2 -- seconds after loading
local AGAIN = 3 -- seconds between tries
local HINTS = 5 -- times the player is told where the tile is, once each time the phone comes out
local LOOK = 0.5 -- seconds between looks at the phone's home screen
-- Homestead's own app only opens from the phone's first page, which goes to the apps that come
-- first, and it comes up to 56 s into the game. Only a player who has Homestead waits for it.
local HOMESTEAD_WAIT = 60

-- VISE's own two ways to the phone; the tests put a pretend phone here.
Tile.library = GameUI
function Tile.bridge(): any
    return (vise :: any).gameui
end

local function phone_api(): any
    local bridge = Tile.bridge()
    return if type(bridge) == "table" and type(bridge.phone) == "table" then bridge.phone else nil
end

-- options: id, label, key (its name: opens the app without its tile), open(), log(text), notify(text),
-- busy() (true while the app itself is up)
function Tile.new(options: any): any
    local known = vise.storage.get("phone_tile")
    local self: any = setmetatable({
        options = options, known = if type(known) == "table" then known else {},
        id = nil, direct = false, problem = nil, tries = 0, look = 0, wait = FIRST_TRY,
    }, Tile)
    if self.known.homestead then
        self.wait = HOMESTEAD_WAIT
    end
    return self
end

function Tile.remember(self: any, name: string, value: any)
    if self.known[name] ~= value then
        self.known[name] = value
        vise.storage.set("phone_tile", self.known)
    end
end

-- Past VISE's Luau library, for a library that is older or newer than VISE itself.
function Tile.add_directly(self: any): number?
    local api = phone_api()
    local bridge = Tile.bridge()
    if api == nil or type(api.app_add) ~= "function" or type(api.app_poll) ~= "function"
        or type(bridge.picture_load) ~= "function" then
        return nil
    end
    local loaded, icon = pcall(bridge.picture_load, "legacymotors_assets/legacymotors_icon.png")
    if not loaded or not icon then
        return nil
    end
    local added, id = pcall(api.app_add, self.options.id, self.options.label, icon)
    if not added or type(id) ~= "number" then
        return nil
    end
    local polled, answer, why = pcall(api.app_poll, id)
    if not polled or why == "not_supported" or type(answer) ~= "number" and why ~= nil then
        pcall(api.app_remove, id) -- a tile that opens nothing is worse than none
        return nil
    end
    self.direct = true
    return id
end

function Tile.try(self: any)
    local options = self.options
    self.tries += 1
    local ok, id, why = pcall(Tile.library.phone.app, {
        id = options.id, label = options.label, icon_path = "legacymotors_assets/legacymotors_icon.png", on_open = options.open,
    })
    if not ok then
        id, why = nil, id
    end
    if type(id) ~= "number" and self.tries >= 2 then
        id = self:add_directly()
    end
    if type(id) == "number" then
        self.id = id
        options.log("added to the phone's home screen" .. (if self.direct then " (directly)" else ""))
        return
    end
    if tostring(why) ~= self.problem then
        self.problem = tostring(why)
        options.log(string.format("no phone tile yet (%s)%s", self.problem, if options.key then "; " .. options.key .. " opens the app" else ""))
    end
    if self.tries == 10 then
        options.notify(if options.key
            then string.format("%s couldn't add its phone tile (%s). Press %s with your phone out.", options.label, self.problem or "?", options.key)
            else string.format("%s couldn't add its phone tile (%s).", options.label, self.problem or "?"))
    end
end

-- Tells where the tile is when it is not on the phone's first page, which other mods' apps may fill.
function Tile.look_at_home(self: any)
    local api = phone_api()
    if api == nil or type(api.home_apps) ~= "function" or type(api.home_status) ~= "function"
        or (self.options.busy and self.options.busy()) then
        return
    end
    local ok, apps = pcall(api.home_apps)
    if not ok or type(apps) ~= "table" then
        self.hinted = false -- the phone is not on its home screen: told again when it is
        return
    end
    local here = false
    for _, app in apps do
        here = here or app.id == self.id
        if type(app.display_name) == "string" and string.find(string.lower(app.display_name), "homestead", 1, true) then
            self:remember("homestead", true)
        end
    end
    local read, home = pcall(api.home_status)
    local hints = tonumber(self.known.hints) or 0
    if here or self.hinted or hints >= HINTS or not read or type(home) ~= "table" or home.page_index ~= 0 or home.page_count < 2 then
        return
    end
    self.hinted = true
    self:remember("hints", hints + 1)
    self.options.notify(string.format("%s is on your phone's next page: Down on the bottom row.%s",
        self.options.label, if self.options.key then " Or press " .. self.options.key .. "." else ""))
end

function Tile.tick(self: any, dt: number)
    if self.id == nil then
        self.wait -= dt
        if self.wait <= 0 then
            self.wait = AGAIN
            self:try()
        end
        return
    end
    if self.direct then
        local ok, opened = pcall(phone_api().app_poll, self.id)
        if ok and opened == self.id then
            self.options.open()
        end
    end
    self.look -= dt
    if self.look <= 0 then
        self.look = LOOK
        self:look_at_home()
    end
end

function Tile.remove(self: any)
    if self.id == nil then
        return
    end
    if self.direct then
        pcall(phone_api().app_remove, self.id)
    else
        pcall(Tile.library.phone.remove, "app", self.id)
    end
    self.id = nil
end

return Tile