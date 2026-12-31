-- Legacy Motors: the app itself against a pretend phone: opens from the tile, walks every page with
-- pretend button presses, buys a car, and counts what each frame would draw.
-- tools\test.ps1 puts the modules in front of this as MODULES["name"] = function() ... end.

local storage: { [string]: any } = {}
local bank = 5000000
local ticker: any = nil
local opened: any = nil
local presses: { [string]: boolean } = {}
local sprites, worst = 0, 0
local pictures_asked: { [string]: boolean } = {}
local tinted_last: any = nil
local texts: { string } = {}

-- a model's key as VISE gives it: a string of 64 bits that no number holds whole
local function key_of(s: string): string
    local a, b = #s, 7
    for i = 1, #s do
        a = (a * 31 + string.byte(s, i)) % 2 ^ 32
        b = (b * 131 + string.byte(s, i)) % 2 ^ 32
    end
    return string.format("0x%08X%08X", bit32.bor(a, 0x80000000), bit32.bor(b, 1))
end
local function native_call(name: string, sig: string, ...: any): ...any
    local a = { ... }
    if name == "VEHICLE::_GET_PURCHASABLE_PAINT_RGB" then
        if a[1] % 5 == 0 or a[1] == 0xD764C4F6 then
            buffer.writeu32(a[2], 0, a[1] % 256); buffer.writeu32(a[3], 0, (a[1] // 256) % 256); buffer.writeu32(a[4], 0, (a[1] // 65536) % 256)
            return true
        end
        return false
    elseif name == "STREAMING::IS_MODEL_VALID" then
        return a[1] ~= key_of("vigilante_gta5") -- every car but the Vigilante: its pack is "not installed"
    elseif name == "VISE::_GET_BANK_BALANCE" then
        return bank
    elseif name == "VISE::_BANK_CREDIT" then
        bank += a[1]
        return a[1]
    elseif name == "VISE::_BANK_DEBIT" then
        -- as in the game: a large sum in one go is refused even with plenty in the bank
        if a[1] > bank or a[1] > 2000000 then return 0 end
        bank -= a[1]
        return a[1]
    end
    return nil
end

_G.vise = {
    native = { call = native_call, handle_valid = function(h) return type(h) == "string" end, available = function() return true end },
    storage = { get = function(k) return storage[k] end, set = function(k, v) storage[k] = v end },
    log = function(t)
        print("log: " .. t)
        -- the app keeps running past an error now: the test must still fail on one
        assert(not string.find(t, "error (kept running)", 1, true) and not string.find(t, "order failed", 1, true), "the app raised: " .. t)
    end,
    mm3_64 = key_of,
    joaat = function(s) return #s end,
    on_tick = function(f) ticker = f end,
    on_unload = function() end,
    gameui = { picture_load = function(path) return "k" .. path end },
    -- the plugin, pretended: it says it is on it, then which car it made
    events = (function()
        local heard: { [string]: (any) -> () } = {}
        return {
            on = function(n, f) heard[n] = f; return 1 end,
            emit = function(n, p)
                assert(n == "legacymotors:make", "asked for something else than a car: " .. n)
                if GARAGE_PLUGIN == false then return 0 end
                assert((SAVE_CHECKS or 10) >= 10, "a car was made while the game saved")
                local ask, key, x, y, z, turn = string.match(p, "^([%w%-_%.]+)|(%x+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)$")
                assert(ask and #ask <= 64, "the plugin cannot read " .. p)
                MADE_ASKS = (MADE_ASKS or 0) + 1
                LAST_MAKE = { ask = ask, key = key, x = tonumber(x), y = tonumber(y), z = tonumber(z), turn = tonumber(turn) }
                heard["legacymotors:made"](ask .. "|working")
                if REFUSE then
                    heard["legacymotors:made"](ask .. "|none")
                    return 0
                end
                local h = MOCK_HANDLE or "VEHICLE_HANDLE16"
                heard["legacymotors:made"](ask .. "|" .. (string.gsub(h, ".", function(c) return string.format("%02x", string.byte(c)) end)))
                return 0
            end,
        }
    end)(),}
local fakes: { [string]: any } = {
    legacymotors_udj_ui_kit_input = {
        poll = function() end, settle = function() end, block_game = function() end,
        pressed = function(a) return presses[a] == true end, combo = function() return presses.combo == true end, held = function() return false end,
        device = function() return "keyboard" end, name = function(a) return string.upper(a) end,
    },
    legacymotors_udj_ui_kit_game = { install = function() end, next_tick = function() end },
    legacymotors_udj_game_ui = { update = function() end, map = { sprite = function() return 1 end, style = function() return 2 end } },
    legacymotors_udj_vise_helpers = {
        debit_bank_account = function(n) return true, vise.native.call("VISE::_BANK_DEBIT", "i64->i64", n) end,
        credit_bank_account = function(n) bank += n; return true, n end,
        current_vehicle = function() return nil end, player_ped = function() return nil end, entity_heading = function() return false, 0 end,
        teleport_entity = function() return true end,
        set_petrol_level_fraction = function() return true end, set_vehicle_petrol_tank_health = function() return true end,
    },
    legacymotors_udj_world_nav = { player_coords = function() return false, 0, 0, 0 end, dist2d = function() return 0 end,
        COLORS = { RED = 1 }, BlipTracker = { new = function() return { tick = function() end, add_coord_blip = function() return 1 end,
            set_blip_coords = function() return true end, remove_blip = function() return true end } end } },
    legacymotors_udj_vehicle_helpers = { current_vehicle = function() return nil end },
    legacymotors_phone = {
        taken = function() return false end, on_home = function() return ON_HOME == true end, is_out = function() return PHONE_OUT ~= false end, detach = function() end,
        take_buttons = function() end, give_buttons_back = function() end, put_away = function() return false end,
        draw = function(paint)
            local D = require("legacymotors_udj_ui_kit_draw")
            D.set_screen(690, 1206)
            paint(D.width(), D.height())
            return true
        end,
    },
    legacymotors_tile = { new = function(o) opened = o.open; return { tick = function() end, remove = function() end } end },
}

local loaded = {}
_G.require = function(name: string): any
    name = string.gsub(name, "^@/", "")
    if loaded[name] == nil then
        if fakes[name] then
            loaded[name] = fakes[name]
        elseif name == "gta5cars_installed" then
            error("not here") -- as on a PC with no loader list
        else
            local f = MODULES[name]
            if f == nil then error("no module " .. name) end
            loaded[name] = f()
        end
    end
    return loaded[name]
end

-- The real drawing kit, keeping its pieces in a list. Watched: the words, the photos, how many pieces.
local Draw = require("legacymotors_udj_ui_kit_draw")
Draw.use("record")
do
    local real_text, real_image, real_end = Draw.text, Draw.image, Draw.end_frame
    Draw.text = function(t, x, y, o)
        assert(type(t) == "string" and x == x and y == y, "odd text")
        table.insert(texts, t)
        return real_text(t, x, y, o)
    end
    Draw.image = function(p, x, y, w, h, c, uv)
        assert(w > 0 and h > 0 and x == x and y == y, "image at a bad place")
        local path = string.sub(p.key, 2)
        assert(string.match(path, "^legacymotors_assets/cars/[%w_]+%.png$"), "odd picture path " .. path)
        pictures_asked[path] = true
        if string.find(path, "_paint.png", 1, true) then tinted_last = c end
        return real_image(p, x, y, w, h, c, uv)
    end
    Draw.end_frame = function()
        sprites = Draw.count()
        worst = math.max(worst, sprites)
        real_end()
    end
end
-- With SHOTS set, every piece of the frame is printed, for a picture of the page.
local function shot(name: string)
    print(string.format("page %-8s %d sprites", name, sprites))
    if SHOTS then
        print("SHOT " .. name)
        for _, p in Draw.state.record do
            print("P " .. table.concat({ p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[12], p[13], p[14], p[15] }, "\t"))
        end
    end
end

MODULES["legacymotors"]()
assert(ticker and opened, "no tick or tile")
for _ = 1, 40 do ticker(0.016) end -- the paint chart loads

local function frame(press: string?)
    presses = {}
    if press then presses[press] = true end
    texts = {}
    ticker(0.016)
end
local function shows(words: string): boolean
    for _, t in texts do
        if string.find(t, words, 1, true) then return true end
    end
    return false
end

opened()
frame()
assert(shows("Super") and shows("Store") and shows("Garage") and not shows("My Garage"), "the store did not open on Super")
frame("right"); frame()
assert(shows("Sports"), "right did not go to Sports")
frame("left"); frame()
for _ = 1, 20 do frame() end
shot("store")
for _ = 1, 9 do -- every class, and never the garage among them
    frame("right"); frame()
    assert(not shows("My Garage"), "the garage is among the store's classes")
end
assert(shows("Super"), "the classes do not go round")
-- the Vigilante is not installed: last in its class
frame("up"); frame()
assert(shows("Vigilante") and shows("Not installed") and shows("Unavailable"), "a missing car is not greyed out")
frame("accept"); frame()
shot("missing")
assert(shows("GTA 5 Cars - Vigilante"), "no install prompt naming the pack")
assert(not shows("Buy Now"), "a missing car can be bought")
frame("accept"); frame() -- Back
frame("down"); frame() -- round to the first
frame("right"); frame("right"); frame("right"); frame() -- Muscle
while not shows("Dukes") do frame("down"); frame() end
for _ = 1, 40 do
    frame("accept"); frame()
    local on_it = false
    for _, t in texts do on_it = on_it or t == "Dukes" end
    if on_it then break end
    frame("back"); frame("down"); frame()
end
assert(shows("Buy Now") and shows("Dukes"), "an installed car has no Buy Now")
local described = false
for _, t in texts do
    if #t > 60 and string.find(t, "%.$") then described = true end
end
assert(described, "the car's page has no description")
assert(tinted_last == nil, "the factory colour should be the photo as it is")
frame("down"); frame("accept"); frame()
assert(shows("Choose your colour"), "no paint page")
frame("tab_right"); frame("down"); frame("right"); frame()
shot("paint")
frame("accept"); frame()
assert(shows("Buy Now"), "picking a colour did not go back to the car")
assert(not shows("Factory Colour"), "the colour did not change")
assert(type(tinted_last) == "table", "the photo was not drawn in the colour picked")
shot("car")
-- buy it
local before = bank
frame("accept"); frame()
assert(shows("Checkout") and shows("Delivery") and shows("Total"), "no checkout")
shot("checkout")
frame("accept"); frame()
assert(shows("It's yours"), "purchase did not go through")
shot("bought")
local function shows_registration(): boolean return shows("egist") or shows("Scooter") end
assert(not shows_registration(), "registration is still spoken of")
assert(bank < before and #storage.garage == 1 and storage.garage[1].name == "Dukes", "not charged, or not in the app's record at once")
print(string.format("charged %d", before - bank))
-- its delivery is not done: the garage has it already, on its way
frame("back"); opened(); frame()
frame("tab_right"); frame()
assert(shows("My Garage") and shows("Dukes") and shows("On its way") and shows("Delivery Free"), "the bought car is not in the garage at once")
-- another one meanwhile: says whose delivery it is, charges nothing
table.insert(storage.garage, { id = "z-1", model = "zion3_gta5", name = "Zion Classic", paint = 0, paid = 182700 })
frame(); frame("up"); frame("up"); frame()
frame("accept"); frame()
assert(shows("Zion Classic"), "not the Zion's page")
before = bank
frame("accept"); frame()
assert(shows("One delivery at a time") and bank == before, "a second order was taken")
local named = false
for _, t in texts do named = named or string.find(t, "still bringing your Dukes", 1, true) ~= nil end
assert(named, "it does not say which car is being brought")
shot("busy")
frame("accept"); frame()
frame("back"); frame("back"); frame()
-- put away: the order ends (this pretend world has no road, so it stays in the garage)
local MyDelivery = require("legacymotors_delivery")
presses = {}
PHONE_OUT = false
for _ = 1, 600 do ticker(0.1) end
assert(not MyDelivery.busy() and #storage.garage == 2, "the first order never ended, or lost the car")
PHONE_OUT = nil
storage.garage = {
    { id = "v-1", model = "vigilante_gta5", name = "Vigilante", paint = 0, paid = 1 },
    { id = "z-1", model = "zion3_gta5", name = "Zion Classic", paint = 0, paid = 182700 },
    { id = "j-1", model = "jester3_gta5", name = "Jester Classic", paint = 0, paid = 2 },
    { id = "k-1", model = "kanjo_gta5", name = "Blista Kanjo", paint = 0, paid = 3 },
    { id = "d-1", model = "dukes_gta5", name = "Dukes", paint = 0xD764C4F6, paid = 48750, specs = { { 1, 2 }, { 3, 4 } } },
}
opened(); frame()
assert(shows("My Garage") and shows("Dukes") and not shows("Vitello"), "the garage does not show the cars' own names")
assert(shows("In garage"), "the garage does not say where the cars are")
frame("up"); frame()
if not shows("Vigilante") then frame("up"); frame() end
frame("down"); frame()
while not shows("Dukes") do frame("up"); frame() end
for _ = 1, 10 do
    frame("accept"); frame()
    if shows("2 saved parts") then break end
    frame("back"); frame("down"); frame()
end
assert(shows("Dukes") and shows("Honey") and shows("$48,750"), "the page of an owned car lacks its colour, setup or price")
shot("owned")
frame("back"); frame()
shot("garage")
frame("accept"); frame()
bank = 10
frame("accept"); frame()
assert(shows("Payment declined") and bank == 10, "delivery without money")
frame("accept"); frame()
assert(shows("Deliver  $"), "back from the result did not return to the owned car")
bank = 5000
frame("accept"); frame()
assert(shows("Delivery on its way") and bank < 5000 and bank >= 3500, "delivery was not ordered")
assert(storage.pending and storage.pending.garage_id == "d-1", "the delivery order was not kept")
print(string.format("delivery fee %d; most sprites in a frame: %d", 5000 - bank, worst))
-- a car that is out: its page has Return to Garage, which stores it and leaves the app open
frame("back"); presses = {}; PHONE_OUT = false -- the delivery asked for above ends first
for _ = 1, 600 do ticker(0.1) end
PHONE_OUT = nil
do
    local real_out, real_store, stored = MyDelivery.is_out, MyDelivery.store, nil
    MyDelivery.is_out = function(id) return id == "d-1" and stored == nil end
    MyDelivery.store = function(id) stored = id; return true, nil end
    opened(); frame()
    assert(shows("Out now"), "the garage does not say the car is out")
    frame("accept"); frame()
    assert(shows("Return to Garage"), "no way to put a car back")
    shot("out")
    frame("down"); frame("accept"); frame()
    assert(stored == "d-1" and shows("Back in your garage"), "Return to Garage did not store the car")
    frame("accept"); frame()
    assert(shows("Dukes") and shows("In garage") and not shows("Return to Garage"), "the page after it is not the stored car's")
    frame("back"); frame()
    assert(shows("My Garage"), "Back did not go to the garage")
    MyDelivery.is_out, MyDelivery.store = real_out, real_store
end
-- no tile needed: the shortcut opens it from the phone's home screen, and only there
frame("back"); frame()
frame("combo"); frame()
assert(not shows("My Garage"), "the shortcut worked away from the home screen")
ON_HOME = true
frame("combo"); frame()
assert(shows("My Garage"), "the shortcut did not open the app")
-- the hint about the next page: each time the phone comes out, a few times at most
do
    local Real = MODULES["legacymotors_tile"]()
    local home, told = true, 0
    Real.bridge = function() return { phone = {
        home_apps = function() return if home then { { id = 9 } } else false end,
        home_status = function() return { page_index = 0, page_count = 2 } end } } end
    local t = Real.new({ id = "x", label = "Legacy Motors", key = "L or LB+RB", open = function() end, log = function() end,
        notify = function(w) assert(string.find(w, "L or LB+RB", 1, true)); told += 1 end })
    t.id = 5
    for _ = 1, 20 do t:tick(0.5) end
    assert(told == 1, "told more than once while the phone is out")
    for _ = 1, 10 do home = false; t:tick(0.5); home = true; t:tick(0.5) end
    assert(told == 5, "the hint never stops: " .. told)
end
-- selling: asked twice, the first answer being to keep it
frame("back"); opened(); frame()
do
    storage.garage = { { id = "s-1", model = "dukes_gta5", name = "Dukes", paint = 0, paid = 48750 },
        { id = "s-2", model = "zion3_gta5", name = "Zion Classic", paint = 0, paid = 1000 } }
    frame(); frame("up"); frame("up"); frame()
    while not (shows("Sell  $")) do
        frame("accept"); frame()
        if not shows("Bought for") or not shows("$48,750") then frame("back"); frame("down"); frame() end
    end
    shot("owned2")
    local had = bank
    frame("down"); frame("accept"); frame()
    assert(shows("Sell your car") and shows("Keep it") and shows("$28,800"), "no page asking whether to sell, or a wrong price")
    shot("sell")
    frame("accept"); frame()
    assert(#storage.garage == 2 and bank == had and shows("Bought for") and not shows("Sell your car"), "the first press sold the car")
    frame("down"); frame("accept"); frame(); frame("up"); frame("accept"); frame()
    assert(shows("Sold") and #storage.garage == 1 and storage.garage[1].id == "s-2" and bank == had + 28800, "not sold, or not paid")
    shot("sold")
    frame("accept"); frame()
    assert(shows("My Garage") and shows("Zion Classic"), "after a sale the garage is not shown")
    -- full: nothing more is sold to the player, and it says what to do
    for i = #storage.garage + 1, MyDelivery.MOST_CARS do
        table.insert(storage.garage, { id = "f-" .. i, model = "kanjo_gta5", name = "Blista Kanjo", paint = 0, paid = 3 })
    end
    frame("tab_right"); frame(); bank = 5000000
    while not shows("Buy Now") do frame("accept"); frame(); if not shows("Buy Now") then frame("back"); opened(); frame("down"); frame() end end
    frame("accept"); frame(); frame("accept"); frame()
    assert(shows("Garage full") and bank == 5000000 and #storage.garage == MyDelivery.MOST_CARS, "a car was sold to a full garage")
    shot("full")
    frame("accept"); frame(); frame("back"); frame(); frame("tab_right"); frame()
    assert(shows("My Garage"), "not back in the garage")
end
-- an empty garage
storage.garage = {}
frame("back"); opened(); frame()
assert(shows("Your garage is empty"), "an empty garage says nothing")
assert(worst < 340, "a frame draws too much for the game's budget (360 for all scripts)")
print("ALL OK")
