-- Legacy Motors: a run of the paint chart and a whole delivery against a pretend game.
-- tools\test.ps1 puts the modules in front of this as MODULES["name"] = function() ... end.

local calls: { string } = {}
local storage: { [string]: any } = {}
local bank = 5000000
local HANDLE = "VEHICLE_HANDLE16" -- 16 bytes, like a handle
local create_polls = 0

-- a model's key as VISE gives it: a string of 64 bits that no number holds whole
local function key_of(s: string): string
    local a, b = #s, 7
    for i = 1, #s do
        a = (a * 31 + string.byte(s, i)) % 2 ^ 32
        b = (b * 131 + string.byte(s, i)) % 2 ^ 32
    end
    return string.format("0x%08X%08X", bit32.bor(a, 0x80000000), bit32.bor(b, 1))
end
local probed: { number } = {}
local function native_call(name: string, sig: string, ...: any): ...any
    table.insert(calls, name)
    local a = { ... }
    if name == "VEHICLE::_GET_PURCHASABLE_PAINT_RGB" then
        local h = a[1]
        if h == 0xD764C4F6 then -- Honey, given as B,G,R: the scanner must swap
            buffer.writeu32(a[2], 0, 20); buffer.writeu32(a[3], 0, 160); buffer.writeu32(a[4], 0, 230)
            return true
        end
        if h % 7 == 0 then
            buffer.writeu32(a[2], 0, h % 256); buffer.writeu32(a[3], 0, (h // 256) % 256); buffer.writeu32(a[4], 0, (h // 65536) % 256)
            return true
        end
        return false
    elseif name == "STREAMING::IS_MODEL_VALID" or name == "STREAMING::HAS_MODEL_LOADED" then
        return true
    elseif name == "PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING" then
        -- x, y, z, position out, heading out, flags
        buffer.writef32(a[4], 0, a[1] + 1); buffer.writef32(a[4], 4, a[2] + 1); buffer.writef32(a[4], 8, 10)
        buffer.writef32(a[5], 0, 90)
        return true
    elseif name == "SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE" then
        probed = { a[1], a[2], a[3], a[4], a[5], a[6] }
        return 1
    elseif name == "SHAPETEST::GET_SHAPE_TEST_RESULT" then
        -- flat ground at 10; a roof at 12 over everything when ROOFED
        for _, level in { if ROOFED then 12 else 10, 10 } do
            if probed[3] > level and probed[6] < level or probed[3] < level and probed[6] > level then
                buffer.writei32(a[2], 0, 1)
                buffer.writef32(a[3], 0, probed[1]); buffer.writef32(a[3], 4, probed[2]); buffer.writef32(a[3], 8, level)
                break
            end
        end
        return 2
    elseif name == "ENTITY::GET_ENTITY_COORDS" then
        return CAR_X or 50, 60, 10
    elseif name == "ENTITY::IS_ENTITY_DEAD" then
        return WRECKED == true
    elseif name == "CAMERA::IS_SPHERE_VISIBLE" then
        return false
    elseif name == "MISC::_IS_SAVE_IN_PROGRESS" then
        SAVE_CHECKS = (SAVE_CHECKS or 0) + 1
        return SAVE_CHECKS < 10
    elseif name == "VISE::_CREATE_VEHICLE_TRACKED" then
        error("VISE's create was used: it crashed the game")
    elseif name == "VISE::_CREATE_RESULT" then
        create_polls += 1
        if create_polls < 3 then return 1, nil end
        return 2, HANDLE
    elseif name == "ENTITY::DOES_ENTITY_EXIST" then
        return true
    elseif name == "VEHICLE::_ADD_VEHICLE_TO_STORED_VEHICLES" then
        return 42
    elseif name == "VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE" then
        return 0x1234
    elseif name == "VISE::_BANK_DEBIT" then
        if a[1] > bank then return 0 end
        bank -= a[1]
        return a[1]
    elseif name == "VISE::_BANK_CREDIT" then
        bank += a[1]
        return a[1]
    end
    return nil
end

_G.vise = {
    native = { call = native_call, handle_valid = function(h) return type(h) == "string" end, available = function() return true end },
    storage = { get = function(k) return storage[k] end, set = function(k, v) storage[k] = v end },
    log = function(t) print("log: " .. t) end,
    mm3_64 = key_of,
    joaat = function(s) return #s end,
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
local loaded = {}
_G.require = function(name: string): any
    name = string.gsub(name, "^@/", "")
    if loaded[name] == nil then
        local f = MODULES[name]
        if f == nil then error("no module " .. name) end
        loaded[name] = f()
    end
    return loaded[name]
end

-- the paint chart
local Paints = require("legacymotors_paints")
local ticks = 0
while not Paints.ready do
    Paints.tick()
    ticks += 1
    assert(ticks < 100, "paint scan never ended")
end
assert(not Paints.broken, "scan broken")
local honey = Paints.find(0xD764C4F6)
assert(honey.name == "Honey", "Honey missing: " .. tostring(honey.name))
assert(honey.r == 230 and honey.b == 20, "channels not swapped")
print(string.format("paints: %d found in %d ticks; Honey %d,%d,%d is %s", #Paints.list - 1, ticks, honey.r, honey.g, honey.b, honey.family))
for _, f in Paints.families() do
    assert(#Paints.by_family[f] > 0)
end

-- a whole order
local Catalog = require("legacymotors_catalog")
local Delivery = require("legacymotors_delivery")
local said = {}
Delivery.say = function(w) table.insert(said, w) end
local car = Catalog.CARS[1]
local Game = require("legacymotors_udj_vise_helpers")
local ok, taken = Game.debit_bank_account(car.price + car.fee)
assert(ok and taken == car.price + car.fee, "debit")
Delivery.start(car, honey.hash, taken)
assert(storage.pending ~= nil, "pending not saved")
for _ = 1, 200 do
    Delivery.tick(0.1)
    if not Delivery.busy() then break end
end
assert(not Delivery.busy(), "never delivered")
assert(storage.pending == nil, "pending left over")
local first = storage.garage[1]
assert(#storage.garage == 1 and first.model == car.model and first.name == car.name and first.paid == taken
    and first.paint == honey.hash and first.bought, "the app's own record is not whole")
assert(first.due == nil and first.registered == nil and storage.last_register == nil, "the first delivery is still due, or it was registered")
assert(Delivery.owned_count(car.model) == 1)
assert("0x" .. LAST_MAKE.key == key_of(car.model), "the key was changed on its way: " .. LAST_MAKE.key)
local away = math.sqrt((LAST_MAKE.x - 100) ^ 2 + (LAST_MAKE.y - 200) ^ 2)
assert(away >= 4 and away <= 70 and math.abs(LAST_MAKE.z - 10.6) < 0.01, "made at an odd place")
for _ = 1, 40 do Delivery.tick(0.1) end
local fitted_paint = false
for _, c in calls do
    if c == "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE" then fitted_paint = true end
    assert(c ~= "ENTITY::DELETE_ENTITY", "the bought car was taken away")
    assert(c ~= "VEHICLE::_ADD_VEHICLE_TO_STORED_VEHICLES", "it was put with the game's stored vehicles")
end
assert(fitted_paint, "paint not fitted")
print("bought: " .. said[#said])

-- bought, but the making fails: it is the player's all the same, nothing is refunded, delivery stays free
for _, how in { "refused", "no plugin", "no road" } do
    REFUSE, GARAGE_PLUGIN, ROOFED = how == "refused", if how == "no plugin" then false else nil, how == "no road"
    local real = vise.native.call
    if how == "no road" then
        vise.native.call = function(name, sig, ...)
            if name == "PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING" then return false end
            return real(name, sig, ...)
        end
    end
    local held, had = bank, #storage.garage
    Delivery.start(car, 0, 777)
    for _ = 1, 400 do Delivery.tick(0.1) end
    vise.native.call = real
    REFUSE, GARAGE_PLUGIN, ROOFED = nil, nil, nil
    local e = storage.garage[#storage.garage]
    assert(not Delivery.busy(), how .. ": still busy")
    assert(#storage.garage == had + 1 and e.due == true and bank == held, how .. ": the car was lost or refunded")
    assert(Delivery.fee(e) == 0 and storage.making == nil and storage.pending == nil, how .. ": left something over")
    print(how .. ": " .. said[#said])
    -- asked for again, it comes, and the next one costs
    Delivery.bring(e, 0)
    for _ = 1, 200 do Delivery.tick(0.1) end
    assert(Delivery.is_out(e.id) and e.due == nil and Delivery.fee(e) == Catalog.bring_fee(car.model), how .. ": the second try did not bring it")
end
-- a road nobody could check (a roof over all of it) will still do in the end
ROOFED = true
Delivery.bring(first, 0)
local asks_before = MADE_ASKS
WRECKED = true; assert(not Delivery.is_out(first.id)); WRECKED = nil
for _ = 1, 250 do Delivery.tick(0.1) end
assert(MADE_ASKS == asks_before + 1 and Delivery.is_out(first.id), "no car came where the lines found no clear spot")
ROOFED = nil
-- wrecked: said so, and it can be brought again
WRECKED = true
for _ = 1, 20 do Delivery.tick(0.1) end
assert(not Delivery.is_out(first.id) and string.find(said[#said], "wrecked", 1, true), "a wreck went unnoticed")
WRECKED = nil

-- records from 1.5.0 and before: kept, without what the registering left in them
storage.garage = { { id = "zion3_gta5-1", model = "zion3_gta5", name = "Zion Classic", paid = 182700, paint = 0, registered = true } }
storage.last_register = { registered = true }
Delivery.resume()
assert(#storage.garage == 1 and storage.garage[1].name == "Zion Classic" and storage.garage[1].registered == nil and storage.last_register == nil, "an old record was not carried over")
-- the game stopped while a car just bought was being made: taken back for its price, not sold again
table.insert(storage.garage, { id = "jester4_gta5-1", model = "jester4_gta5", name = "Jester RR", paid = 500, paint = 0, due = true })
storage.pending = { id = "bring-1", kind = "bring", garage_id = "jester4_gta5-1", model = "jester4_gta5", name = "Jester RR", paid = 0 }
storage.making = { model = "jester4_gta5", garage_id = "jester4_gta5-1" }
local start_bank, made_before = bank, MADE_ASKS
Delivery.resume()
for _ = 1, 100 do Delivery.tick(0.1) end
assert(MADE_ASKS == made_before, "a car was made at start-up")
assert(not Delivery.busy() and storage.pending == nil and storage.making == nil, "the leftover order is still there")
assert(bank == start_bank + 500 and #storage.garage == 1, "the car that stopped the game was not taken back")
assert(Delivery.crashes("jester4_gta5") and not Delivery.crashes(car.model), "the car that stopped the game is not marked")
print("start-up: " .. said[#said])
-- an owned one that stopped the game stays the player's
storage.making = { model = "zion3_gta5", garage_id = "zion3_gta5-1" }
Delivery.resume()
assert(#storage.garage == 1, "an owned car was taken away")
storage.crashes = nil
-- My Garage: a bought car brought to the player for a fee, with what was fitted to it
local Specs = require("legacymotors_specs")
local RIMS, WRAP, PAINT, PAINT2 = 0x975AC445, 0x805D8F10, 0xFDB508CB, 0x96853611
local fitted: { [number]: number } = {} -- slot -> item, of the pretend car
local slot_of = { [0xAAA1] = RIMS, [0xAAA2] = WRAP, [honey.hash] = PAINT, [0xAAA4] = PAINT2, [0xAAA5] = 0x659DA09B }
local add_order: { number } = {}
local road, gone, deleted_now = true, false, 0
DRIVING = nil
vise.native.call = function(name, sig, ...)
    local a = { ... }
    if name == "VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE" then
        return fitted[a[2]] or 0
    elseif name == "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE" then
        table.insert(add_order, a[2])
        local slot = slot_of[a[2]]
        assert(slot, "an unknown part was fitted")
        -- as the game does: a paint put on before the parts is dropped
        if slot == PAINT2 and not fitted[RIMS] then return nil end
        fitted[slot] = a[2]
        return nil
    elseif name == "ENTITY::DOES_ENTITY_EXIST" then
        return not gone
    elseif name == "ENTITY::DELETE_ENTITY" then
        deleted_now += 1
        return nil
    elseif name == "PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING" then
        if not road then return false end
        return native_call(name, sig, ...)
    end
    return native_call(name, sig, ...)
end
local function run(seconds: number)
    for _ = 1, seconds * 10 do Delivery.tick(0.1) end
end
local dukes = Catalog.find("dukes_gta5")
assert(dukes.name == "Dukes" and Catalog.find("vigilante_gta5").name == "Vigilante", "a car has the wrong name")
for _, c in Catalog.CARS do
    assert(not string.find(string.lower(c.name), "vitello"), c.model .. " is called a Vitello")
    local fee = Catalog.bring_fee(c.model)
    assert(fee >= 250 and fee <= 1500 and fee < c.price * 0.02, c.name .. ": odd delivery fee " .. fee)
end
MOCK_HANDLE = "DUKES_BOUGHT_16B"
Delivery.start(dukes, honey.hash, 50000)
run(20)
local g = Delivery.garage()
local mine = g[#g]
assert(mine.model == "dukes_gta5" and mine.name == "Dukes", "the Dukes is not in the garage by its name")
assert(Delivery.is_out(mine.id), "a car just bought is not known to be out")
-- modified in a shop: kept once the player has driven it
DRIVING = MOCK_HANDLE
fitted = { [RIMS] = 0xAAA1, [WRAP] = 0xAAA2, [PAINT] = honey.hash, [PAINT2] = 0xAAA4, [0x659DA09B] = 0xAAA5, [0x18824E6B] = 0x99 }
run(20)
mine = Delivery.garage()[#g]
assert(type(mine.specs) == "table" and #mine.specs == 5, "the parts were not kept (dirt is not a part)")
-- in it: not brought, the fee goes back
local cash = bank
bank -= 300
Delivery.bring(mine, 300)
run(10)
assert(not Delivery.busy() and bank == cash and deleted_now == 0, "a car being driven was moved, deleted or not refunded")
-- out: the same car is moved, none is made
DRIVING, PUT = nil, nil
local asks = MADE_ASKS
Delivery.bring(mine, 300)
run(10)
assert(not Delivery.busy() and PUT and PUT.vehicle == MOCK_HANDLE and MADE_ASKS == asks, "the car that is out was not simply moved")
assert(deleted_now == 0, "the player's car was deleted")
-- gone: a new one is made, put on the road, and gets every part back, paint after parts
gone = true
run(2)
assert(not Delivery.is_out(mine.id), "a car that is gone is still out")
gone, fitted, add_order, PUT = false, {}, {}, nil
MOCK_HANDLE = "DUKES_BROUGHT_16"
Delivery.bring(mine, 300)
run(30)
assert(not Delivery.busy() and MADE_ASKS == asks + 1 and PUT == nil, "no new car was made, or it was moved")
assert(Delivery.is_out(mine.id) and "0x" .. LAST_MAKE.key == key_of("dukes_gta5"), "it was not the Dukes that came")
for _, p in mine.specs do
    assert(fitted[p[1]] == p[2], string.format("part %X is not back on", p[2]))
end
assert(table.find(add_order, honey.hash) > table.find(add_order, 0xAAA1), "the paint went on before the parts")
assert(table.find(add_order, 0xAAA2) > table.find(add_order, honey.hash), "the wrap went on before the paint")
assert(#Delivery.garage() == #g, "bringing a car added one to the garage")
print("brought: " .. said[#said])
-- on the map: a car icon each, that follows the car and goes while the player drives it
local function icons(): (number, any)
    local n, last = 0, nil
    for _, b in BLIPS or {} do n += 1; last = b end
    return n, last
end
gone, GARAGE_PLUGIN = false, nil
if not Delivery.is_out(mine.id) then Delivery.bring(mine, 300); run(30) end
assert(Delivery.is_out(mine.id), "the Dukes is not out")
run(1)
local n, icon = icons()
assert(n == 1 and icon.o.sprite == 77 and icon.o.style == 78, "not one car icon on the map: " .. n)
CAR_X = 500; run(1)
assert(select(2, icons()).x == 500, "the icon does not follow the car")
DRIVING = MOCK_HANDLE; run(1)
assert(icons() == 0, "the icon stays while the car is driven")
NO_BLIP_YET, DRIVING = true, nil; run(2); assert(icons() == 0)
NO_BLIP_YET = nil; run(2)
assert(icons() == 1, "an icon the game refused at first never came")
-- put back in the garage: not from under the player; then it goes, and can be brought again
DRIVING = MOCK_HANDLE
local stored, why = Delivery.store(mine.id)
assert(not stored and string.find(why, "Get out", 1, true) and Delivery.is_out(mine.id), "a car was stored with the player in it")
DRIVING = nil
local deletes, parts_kept = deleted_now, #mine.specs
stored = Delivery.store(mine.id)
assert(stored and not Delivery.is_out(mine.id), "the car was not put back")
for _ = 1, 12 do Delivery.tick(0.1) end
assert(deleted_now == deletes + 1, "the stored car was not taken away")
run(1); assert(icons() == 0, "a stored car is still on the map")
-- the pretend game never deletes it: asked again a few times, then hidden and left alone
local hidden, before_native = 0, vise.native.call
vise.native.call = function(name, sig, ...)
    if name == "ENTITY::SET_ENTITY_VISIBLE" then hidden += 1 end
    return before_native(name, sig, ...)
end
PUT = nil; run(10)
assert(hidden == 1 and PUT and PUT.z < -100 and deleted_now == deletes + 4, "a car the game would not delete was not hidden")
assert(#Delivery.garage() == #g and #Delivery.garage()[#g].specs == parts_kept, "storing it lost the car or its parts")
assert(not Delivery.store(mine.id), "a car in the garage was stored again")
MOCK_HANDLE = "DUKES_THIRD_16BY"
Delivery.bring(mine, 300); run(30)
assert(Delivery.is_out(mine.id) and icons() == 1, "a stored car could not be brought again")
assert(string.find(said[#said], "red car icon", 1, true), "the message does not say how it is marked")

-- every car comes back exactly as it was put away, whatever the game puts on a new one
do
    local real_call = vise.native.call
    local TRACKER, DIRT = 0x8C570222, 0x18824E6B
    local on: { [number]: number } = {} -- slot -> item, of the pretend car
    local item_slot: { [number]: number } = {}
    local next_item, refuse = 0x100000, nil
    local function item(slot: number): number
        next_item += 1
        item_slot[next_item] = slot
        return next_item
    end
    vise.native.call = function(name, sig, ...)
        local a = { ... }
        if name == "VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE" then
            return on[a[2]] or 0
        elseif name == "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE" then
            if a[2] ~= refuse then
                on[assert(item_slot[a[2]] or (a[2] == honey.hash and PAINT), "unknown part")] = a[2]
            end
            return nil
        elseif name == "VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE" then
            assert(on[item_slot[a[2]]] == a[2], "a part that is not on was taken off")
            on[item_slot[a[2]]] = nil
            return nil
        elseif name == "VEHICLE::_GET_VEHICLE_MOD_ITEM_SLOT" then
            return item_slot[a[1]] or 0
        end
        return real_call(name, sig, ...)
    end
    -- what the game does with a new car: parts of its own in a fifth of the slots, others each time
    local function random_parts(odd: number)
        on = {}
        for i, s in Specs.SLOTS do
            if i % 5 == odd then on[s[1]] = item(s[1]) end
        end
        on[TRACKER] = item(TRACKER)
    end
    local NOT_COMPARED = { [DIRT] = true, [TRACKER] = true,
        [0xEEBEF1A2] = true, [0x3BE4D2CC] = true, [0xF634926D] = true }
    local function same(want: { [number]: number }, what: string)
        for _, s in Specs.SLOTS do
            if not NOT_COMPARED[s[1]] then
                assert(on[s[1]] == want[s[1]], string.format("%s: %s is %s, not %s", what, s[2], tostring(on[s[1]]), tostring(want[s[1]])))
            end
        end
    end
    -- brought: a new car, its random parts on it from the start
    local function bring(e: any, odd: number)
        MOCK_HANDLE = string.format("CAR%013d", next_item)
        random_parts(odd)
        Delivery.bring(e, 0)
        run(110)
        assert(Delivery.is_out(e.id), e.name .. " did not come")
        assert(on[TRACKER] == nil, "a tracker is on it")
    end
    local kept_garage, real_x, cars = Delivery.garage(), CAR_X, 0
    CAR_X, DRIVING = 50, nil
    for n, c in Catalog.CARS do
        storage.garage = {}
        MOCK_HANDLE = string.format("NEW%013d", n)
        random_parts(0)
        Delivery.start(c, 0, 1)
        run(30)
        local e = Delivery.garage()[1]
        assert(e.packed and Specs.of(e) and e.whole == Specs.WHOLE, c.name .. ": what it came with was not kept")
        local came = table.clone(on)
        -- never driven, put away, brought: the same car
        assert(Delivery.store(e.id)); run(2)
        bring(Delivery.garage()[1], 1)
        same(came, c.name .. " as bought")
        -- customized (a third of the slots changed, a third emptied, the rest left) and put away at once
        DRIVING = MOCK_HANDLE; run(2); DRIVING = nil
        for i, s in Specs.SLOTS do
            if s[1] ~= TRACKER then
                if (i + n) % 3 == 0 then on[s[1]] = item(s[1]) elseif (i + n) % 3 == 1 then on[s[1]] = nil end
            end
        end
        local left = table.clone(on)
        assert(Delivery.store(e.id)); run(2)
        bring(Delivery.garage()[1], n % 2)
        same(left, c.name .. " customized")
        -- changed again and lost, not put away: as last left
        DRIVING = MOCK_HANDLE
        on[RIMS], on[WRAP], on[0x473DDC0C] = item(RIMS), item(WRAP), nil
        run(20)
        left = table.clone(on)
        DRIVING, gone = nil, true; run(2); gone = false
        bring(Delivery.garage()[1], (n + 1) % 2)
        same(left, c.name .. " last left")
        assert(Delivery.store(e.id)); run(2)
        cars += 1
    end
    -- a part the game will not take: the record keeps it all the same
    local e = Delivery.garage()[1]
    local before = Specs.count(e)
    refuse = Specs.of(e)[1][2]
    bring(e, 1)
    assert(Specs.count(Delivery.garage()[1]) == before, "a refused part changed the record")
    refuse = nil
    assert(Delivery.store(e.id)); run(2)
    -- a record from before 1.8.0: made whole once the car is out
    local rims = item(RIMS)
    storage.garage = { { id = "old-1", model = "dukes_gta5", name = "Dukes", paint = 0, paid = 1, specs = { { RIMS, rims } } } }
    bring(storage.garage[1], 1)
    e = Delivery.garage()[1]
    assert(on[RIMS] == rims and e.whole == Specs.WHOLE and Specs.count(e) > 50, "an old record was not made whole")
    -- so does one of 1.8.0, which knew 208 slots: nothing it did not know is taken off
    assert(Delivery.store(e.id)); run(2)
    storage.garage = { { id = "old-2", model = "dukes_gta5", name = "Dukes", paint = 0, paid = 1, whole = 2, specs = { { RIMS, rims } } } }
    bring(storage.garage[1], 1)
    e = Delivery.garage()[1]
    assert(on[RIMS] == rims and e.whole == Specs.WHOLE and Specs.count(e) > 50, "a record of 1.8.0 was not made whole")

    -- a part comes out of the record as it went in, and a full garage of such cars fits in what VISE lets a script keep
    do
        local parts = {}
        for i = 1, 140 do
            local s, it = Specs.SLOTS[i * 5][1], 4294967294 - i * 7919 * 2003 % 4294967000
            item_slot[it] = s
            table.insert(parts, { s, it })
        end
        table.insert(parts, { RIMS, 0xDEADBEEF }) -- the game does not say where this one goes
        local entry: any = {}
        Specs.keep(entry, parts)
        assert(#entry.packed == 700 and #entry.specs == 1 and Specs.count(entry) == 141, "not packed as meant")
        assert(not string.find(entry.packed, '["\\%c]'), "a character JSON must escape")
        local back = {}
        for _, p in Specs.of(entry) :: any do back[p[1]] = p[2] end
        for _, p in parts do assert(back[p[1]] == p[2], string.format("%08X did not come back", p[2])) end
        assert((700 + 180) * Delivery.MOST_CARS < 60000, "a full garage does not fit in 64 KB")
    end

    -- the game brings back the car that was put away: that one goes, and nothing else does
    do
        local inner, world, drivers, held, gone_now = vise.native.call, {} :: { any }, {}, {}, {}
        local mine_was = table.clone(on)
        vise.native.call = function(name, sig, ...)
            local a = { ... }
            if name == "VISE::_POOL_SNAPSHOT" then return #world
            elseif name == "VISE::_POOL_SNAPSHOT_AT" then return world[a[2] + 1].v
            end
            for _, w in world do
                if a[1] == w.v then
                    if name == "VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE" then return w.on[a[2]] or 0
                    elseif name == "ENTITY::GET_ENTITY_MODEL" then return key_of(w.model)
                    elseif name == "ENTITY::DOES_ENTITY_EXIST" then return not gone_now[w.v]
                    elseif name == "ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return held[w.v] == true
                    elseif name == "VEHICLE::GET_PED_IN_VEHICLE_SEAT" then return drivers[w.v] end
                end
            end
            if name == "ENTITY::DELETE_ENTITY" then
                gone_now[buffer.tostring(a[1])] = true
                return nil
            end
            return inner(name, sig, ...)
        end
        random_parts(3)
        local traffic = on
        local nearly = table.clone(mine_was)
        nearly[RIMS] = item(RIMS)
        on = table.clone(mine_was)
        world = {
            { v = MOCK_HANDLE, model = "dukes_gta5", on = on }, -- ours, out
            { v = "TRAFFIC_DUKES_16", model = "dukes_gta5", on = traffic },
            { v = "OTHER_MODEL_CAR1", model = "zion3_gta5", on = mine_was },
            { v = "DRIVEN_BY_OTHERS", model = "dukes_gta5", on = mine_was },
            { v = "HELD_BY_A_MOD_16", model = "dukes_gta5", on = mine_was },
            { v = "THE_PLAYERS_SEAT", model = "dukes_gta5", on = mine_was },
            { v = "COPY_OF_MINE_016", model = "dukes_gta5", on = nearly },
        }
        drivers["DRIVEN_BY_OTHERS"], held["HELD_BY_A_MOD_16"], DRIVING = "SOMEBODY_ELSE_16", true, "THE_PLAYERS_SEAT"
        local ours_handle = MOCK_HANDLE
        run(30)
        assert(next(gone_now) == nil, "a car was taken away before any was put away or brought whole")
        assert(Delivery.store(e.id)); run(2)
        assert(gone_now[ours_handle], "the car put away is still there")
        run(30)
        assert(gone_now["COPY_OF_MINE_016"], "the second Dukes the game brought back is still there")
        for _, w in world do
            assert(w.v == "COPY_OF_MINE_016" or w.v == ours_handle or not gone_now[w.v], w.v .. " was taken away")
        end
        DRIVING = nil
        run(30)
        assert(gone_now["THE_PLAYERS_SEAT"], "a second one the player got out of stayed")
        world, held, drivers = {}, {}, {}
        -- brought again: one more comes back beside it, and the delivered one stays
        MOCK_HANDLE = "DUKES_AGAIN_0016"
        random_parts(1)
        world = { { v = MOCK_HANDLE, model = "dukes_gta5", on = on } }
        local before_put = Specs.of(Delivery.garage()[1])
        world = {}
        Delivery.bring(Delivery.garage()[1], 0); run(110)
        world = { { v = MOCK_HANDLE, model = "dukes_gta5", on = on }, { v = "COPY_NUMBER_TWO1", model = "dukes_gta5", on = table.clone(on) } }
        run(30)
        assert(before_put and Delivery.is_out(e.id) and not gone_now[MOCK_HANDLE], "the delivered car was taken away")
        assert(gone_now["COPY_NUMBER_TWO1"], "a second one beside the delivered car stayed")
        print("copies: only the game's second car is taken away")
        vise.native.call = inner
    end
    print(string.format("as left: %d cars, %d slots each", cars, #Specs.SLOTS))
    storage.garage = kept_garage
    vise.native.call, CAR_X = real_call, real_x
end

-- no plugin: the fee goes back
gone = true; run(2); assert(not Delivery.is_out(mine.id)); gone, road, GARAGE_PLUGIN = false, true, false
cash = bank
Delivery.bring(mine, 300)
run(25)
assert(bank == cash + 300 and string.find(said[#said], "couldn't deliver your Dukes", 1, true), "a failed delivery was not refunded")
GARAGE_PLUGIN = nil
-- the game stopped with a delivery on its way
storage.pending = { kind = "bring", id = "bring-1", model = "dukes_gta5", name = "Dukes", paid = 300, paint = 0 }
cash = bank
Delivery.resume()
assert(bank == cash + 300 and storage.pending == nil and #Delivery.garage() == #g, "a leftover delivery was not refunded")

local dearest, dear_name = 0, ""
for _, c in Catalog.CARS do
    assert(c.price + c.fee <= Catalog.MOST, c.name .. " costs more than BuckMe takes")
    if c.price + c.fee > dearest then dearest, dear_name = c.price + c.fee, c.name end
end
print(string.format("dearest: %s at %d", dear_name, dearest))
print("ALL OK")
