-- Legacy Motors: the cars the player owns, and bringing them. The app keeps its own record of every car
-- bought (storage "garage"): which it is, its colour, what was paid, when, and the parts fitted to it since.
-- That record is the only thing that makes a car owned; nothing is registered with the story or with
-- Scooter Brothers. A car is the player's the moment it is paid for, whatever becomes of its delivery.
--
-- Bringing one works the way Ultimate Driver Jobs brings its cabs: a clear place by the player is looked
-- for (road first, open ground, nothing overhead), the car is made right there, held, filled up, given its
-- own parts and paint, and shown on the map (legacymotors_map). One that is still out is moved, not copied; one that was
-- wrecked or is gone can be brought again. One order at a time. Calls natives: use it from the tick.
--
-- The making itself is asked of plugins\legacymotors_garage.asi over VISE's event bus (legacymotors:make,
-- answered on legacymotors:made), as VISE's own way crashed the game with these cars.
local Paints = (function(): any local ok, m = pcall(require, "@/legacymotors_paints"); return if ok then m else require("legacymotors_paints") end)()
local Specs = (function(): any local ok, m = pcall(require, "@/legacymotors_specs"); return if ok then m else require("legacymotors_specs") end)()
local Nav = (function(): any local ok, m = pcall(require, "@/legacymotors_udj_world_nav"); return if ok then m else require("legacymotors_udj_world_nav") end)()
local Game = (function(): any local ok, m = pcall(require, "@/legacymotors_udj_vise_helpers"); return if ok then m else require("legacymotors_udj_vise_helpers") end)()
local Catalog = (function(): any local ok, m = pcall(require, "@/legacymotors_catalog"); return if ok then m else require("legacymotors_catalog") end)()
local Map = (function(): any local ok, m = pcall(require, "@/legacymotors_map"); return if ok then m else require("legacymotors_map") end)()
local probe = (function(): any local ok, m = pcall(require, "@/legacymotors_probe"); return if ok then m else require("legacymotors_probe") end)()

local Delivery = {}

local MODEL_WAIT = 15 -- seconds for the model to load
local MAKE_WAIT = 12 -- seconds for the game to make it
local PLUGIN_ANSWER = 4 -- seconds for the plugin to say it is on it
local TRIES = 3 -- times it is asked for before giving up
local TRY_GAP = 1.5 -- seconds between those
local FIT_WAIT = 60 -- seconds at most for a car's own parts to go on
local PAINT_SETTLE = 1.5 -- seconds between the paint going on and the car being handed over
local TRACKER_SLOT = 0x8C570222 -- the TRACKER mod slot: a bought car has none

-- The script sets these: whether the phone is out (the game holds back a car made while it is),
-- and where messages for the player go.
Delivery.phone_out = function(): boolean return false end
Delivery.say = function(_: string) end

local order: any = nil
-- The bought cars out in the world now, by their garage id. Handles do not outlive the game, so not saved.
local out: { [string]: string } = {}
local function log(text: string)
    vise.log("[Legacy Motors] delivery: " .. text)
end

local function call(native: string, signature: string, ...: any): ...any
    local r = table.pack(pcall(vise.native.call, native, signature, ...))
    if r[1] then
        return table.unpack(r, 2, r.n)
    end
    log(native .. " failed: " .. tostring(r[2]))
    return nil
end

local function exists(e: any): boolean
    return type(e) == "string" and vise.native.handle_valid(e) and call("ENTITY::DOES_ENTITY_EXIST", "h->b", e) == true
end

local function save()
    vise.storage.set("pending", if order == nil then nil
        else { model = order.model, name = order.name, paid = order.paid, id = order.id, kind = "bring", garage_id = order.garage_id })
end

-- The garage: every car bought. An entry is { id, model, name, paint, paid, bought, due, specs }: `due` while
-- the delivery that came with the purchase has not been made yet.
function Delivery.garage(): { any }
    local g = vise.storage.get("garage")
    return if type(g) == "table" then g else {}
end

-- VISE lets a script keep 64 KB and a car with every part takes up to 880 characters, so the garage holds
-- this many. (Past that a car could be paid for and then not be kept.)
Delivery.MOST_CARS = 68
function Delivery.full(): boolean
    return #Delivery.garage() >= Delivery.MOST_CARS
end

function Delivery.owned_count(model: string): number
    local n = 0
    for _, entry in Delivery.garage() do
        if entry.model == model then
            n += 1
        end
    end
    return n
end
-- Pays `amount` back to the bank. False when not all of it went: the rest is owed and paid later (pay_owed),
-- as BuckMe may be full or not ready.
function Delivery.give_back(amount: number): boolean
    local ok, credited = Game.credit_bank_account(amount)
    if ok and credited >= amount then
        return true
    end
    local owed = (tonumber(vise.storage.get("owed")) or 0) + amount - (if ok then math.max(0, credited) else 0)
    vise.storage.set("owed", owed)
    return false
end

-- How many parts are kept of an owned car.
function Delivery.parts_count(entry: any): number
    return Specs.count(entry)
end

local function entry_of(id: string): any
    for _, entry in Delivery.garage() do
        if entry.id == id then
            return entry
        end
    end
    return nil
end

-- Keeps what is fitted to an owned car with its garage entry.
local function keep_specs(id: string, parts: { any })
    local g = Delivery.garage()
    for _, entry in g do
        if entry.id == id then
            log(string.format("%s: %d parts kept (%s)", tostring(entry.name), #parts, Specs.change(Specs.of(entry), parts)))
            Specs.keep(entry, parts)
            for _, p in parts do
                -- painted in a shop since: the app shows the new colour, when it knows it
                if p[1] == Specs.PRIMARY_PAINT and Paints.find(p[2]).hash == p[2] then
                    entry.paint = p[2]
                end
            end
            if vise.storage.set("garage", g) == false then
                log("VISE did not keep it: the script's storage is full (max_storage_bytes in vise.ini)")
            end
            return
        end
    end
end

-- Changes one entry of the garage and keeps it.
local function update_entry(id: string, change: (any) -> ())
    local g = Delivery.garage()
    for _, entry in g do
        if entry.id == id then
            change(entry)
            vise.storage.set("garage", g)
            return
        end
    end
end

-- What bringing an owned car costs: nothing for the delivery that came with the purchase.
function Delivery.fee(entry: any): number
    return if entry.due then 0 else Catalog.bring_fee(entry.model)
end
-- The cars watched for changes, by garage id: each that is out until it is known what is on it, and from then
-- on the one the player drove last. Not only while they sit in it, as a mod shop may take them out of it.
local watchers: { [string]: any } = {}
local last_driven: string? = nil
local drive_wait = 0

-- `known`: the parts it is sure to have on, or nil.
local function watch_car(id: string, v: string, known: { any }?)
    local w = watchers[id]
    local entry = entry_of(id)
    if entry and (w == nil or w.vehicle ~= v) then
        -- a record that is not whole is made whole from what the car is found to have on
        local whole = entry.whole == Specs.WHOLE
        watchers[id] = Specs.watcher(v, not whole, if whole then known else nil)
    end
end

local function tick_specs(dt: number)
    drive_wait -= dt
    if drive_wait <= 0 then
        drive_wait = 1
        local v = if next(out) ~= nil then Game.current_vehicle() else nil
        for id, car in out do
            if v ~= nil and car == v then
                last_driven = id
            end
        end
        for id, w in table.clone(watchers) do
            if out[id] ~= w.vehicle or not exists(w.vehicle) then
                watchers[id] = nil
            end
        end
    end
    for id, w in watchers do
        if w.base == nil or id == last_driven then
            local parts = Specs.watch(w, dt)
            if parts then
                keep_specs(id, parts)
            end
        end
    end
end
local owed_wait = 0
local function pay_owed(dt: number)
    owed_wait -= dt
    if owed_wait > 0 then
        return
    end
    owed_wait = 10
    local owed = tonumber(vise.storage.get("owed")) or 0
    if owed <= 0 then
        return
    end
    local ok, credited = Game.credit_bank_account(owed)
    if ok and credited > 0 then
        vise.storage.set("owed", math.max(0, owed - credited))
        log("refund paid: " .. credited)
    end
end

-- True when an order is on its way.
function Delivery.busy(): boolean
    return order ~= nil
end

-- The name of the car being brought now, and its garage id.
function Delivery.current(): (string?, string?)
    if order == nil then
        return nil, nil
    end
    return order.name, order.garage_id
end
-- Seconds since 1970 by VISE's clock (scripts have no `os`), else a random number: only an id.
local function stamp(): number
    local t = vise and (vise :: any).time
    if type(t) == "table" and type(t.now) == "function" then
        local ok, now = pcall(t.now)
        if ok and type(now) == "number" then
            return math.floor(now)
        end
    end
    return math.random(1, 2 ^ 30)
end

-- Has an owned car brought to the player. `entry` is one of Delivery.garage(), `fee` what was paid for it.
function Delivery.bring(entry: any, fee: number)
    order = {
        model = entry.model, name = entry.name, paid = fee,
        id = string.format("bring-%d", stamp()), garage_id = entry.id,
        stage = "waiting", age = 0, tries = 0,
    }
    save()
    log(string.format("order %s: bring %s (%s), paid %d", order.id, entry.name, tostring(entry.id), fee))
end

-- A car that is paid for: the player's from here on. Its first delivery is part of the price.
-- `car` from the catalog, `paint` a paint hash (0: factory).
function Delivery.start(car: any, paint: number, paid: number)
    local g = Delivery.garage()
    local when = stamp()
    local id = string.format("%s-%d", car.model, when)
    while entry_of(id) do
        when += 1
        id = string.format("%s-%d", car.model, when)
    end
    local entry = { id = id, model = car.model, name = car.name, paint = paint, paid = paid, bought = when, due = true }
    table.insert(g, entry)
    vise.storage.set("garage", g)
    log(string.format("%s bought for %d, paint %08X: in the garage as %s", car.name, paid, paint, id))
    Delivery.bring(entry, 0)
end

local function is_dead(v: string): boolean
    return call("ENTITY::IS_ENTITY_DEAD", "h->b", v) == true
end

-- Whether an owned car (an entry of Delivery.garage()) is out in the world, and whether the player is in it.
function Delivery.is_out(id: string): boolean
    local v = out[id]
    if v == nil then
        return false
    end
    if not exists(v) or is_dead(v) then
        out[id] = nil
        return false
    end
    return true
end

function Delivery.driving(id: string): boolean
    return Delivery.is_out(id) and Game.current_vehicle() == out[id]
end

-- Cars on their way out of the world. The game may refuse to delete one made for us, so it is asked again
-- each second, and one that will not go is hidden, far under the ground, and left to the game.
local going: { any } = {}
local AWAY_TRIES = 4
local storing: { any } = {} -- cars being put away (tick_storing)

local function ask_away(v: string)
    call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", v, true, true)
    call("ENTITY::DELETE_ENTITY", "buf->", buffer.fromstring(v))
end

local function take_away(v: any)
    if exists(v) and Game.current_vehicle() ~= v then
        ask_away(v)
        table.insert(going, { vehicle = v, age = 0, tries = 1 })
    end
end

local function tick_going(dt: number)
    for i = #going, 1, -1 do
        local g = going[i]
        g.age += dt
        if g.age >= 1 then
            g.age = 0
            if not exists(g.vehicle) then
                log("taken away")
                table.remove(going, i)
            elseif g.tries < AWAY_TRIES then
                g.tries += 1
                ask_away(g.vehicle)
            else
                local x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", g.vehicle, false)
                call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", g.vehicle, false)
                call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", g.vehicle, false, false, false)
                call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", g.vehicle, true)
                if type(x) == "number" then
                    Game.teleport_entity(g.vehicle, x, y, z - 150, nil)
                end
                call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(g.vehicle))
                log("the game would not delete it: hidden")
                table.remove(going, i)
            end
        end
    end
end

-- The game brings back a car of the player's that is gone: a second one, with everything that was on the first,
-- stood by the one we delivered (2026-12-30). So once a car was put away or brought, one of its model that is
-- not ours, has nobody at the wheel and has on it what ours had is taken away. Traffic has other parts.
local put_away: { [string]: { any } } = {} -- garage id -> the parts on it
local COPY_LEAST = 60 -- parts a record must have to know a car by
local COPY_AGAIN = 10 -- seconds before a car that was not one is looked at again
local copy_wait, copy_look, copy_seen = 0, nil :: any, {} :: { [string]: number }

local sold: { [string]: any } = {} -- cars sold since the script started, by garage id: the game may bring one back too

local function remember(id: string)
    if sold[id] then return end -- what was on it is kept from the sale
    local entry = entry_of(id)
    local parts = if entry and entry.whole == Specs.WHOLE then Specs.of(entry) else nil
    put_away[id] = if parts and #parts >= COPY_LEAST then parts else nil
end

local function tick_copies(dt: number)
    for v, left in copy_seen do
        copy_seen[v] = if left > dt then left - dt else nil
    end
    local function ours(v: string): boolean
        if (order and order.vehicle == v) or Game.current_vehicle() == v then return true end
        for _, car in out do if car == v then return true end end
        for _, s in storing do if s.vehicle == v then return true end end
        for _, g in going do if g.vehicle == v then return true end end
        return call("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", v) == true -- another mod's, or the story's
            or exists(call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", v, -1))
    end
    if copy_look then
        local c = copy_look
        if not exists(c.vehicle) or ours(c.vehicle) then
            copy_look = nil
        elseif Specs.finish(c.watcher) then
            copy_look = nil
            for id, parts in put_away do
                local entry = entry_of(id) or sold[id]
                if entry and entry.model == c.model and Specs.alike(c.watcher, parts) then
                    log(string.format("the game brought back a second %s: taken away", entry.name))
                    take_away(c.vehicle)
                    return
                end
            end
            copy_seen[c.vehicle] = COPY_AGAIN
        end
        return
    end
    copy_wait -= dt
    -- one being made by the plugin is not known to be ours yet
    if copy_wait > 0 or next(put_away) == nil or (order and order.stage == "making") then
        return
    end
    copy_wait = 2
    local models: { [string]: string } = {}
    for id in put_away do
        local entry = entry_of(id) or sold[id]
        if entry then models[string.lower(tostring(vise.mm3_64(entry.model)))] = entry.model end
    end
    for i = 0, (tonumber(call("VISE::_POOL_SNAPSHOT", "i32->i32", 1)) or 0) - 1 do
        local v = call("VISE::_POOL_SNAPSHOT_AT", "i32,i32->h", 1, i)
        if type(v) == "string" and not copy_seen[v] and exists(v) then
            local model = models[string.lower(tostring(call("ENTITY::GET_ENTITY_MODEL", "h->u64", v)))]
            if model and not ours(v) then
                copy_look = { vehicle = v, model = model, watcher = Specs.watcher(v, true, nil) }
                Specs.last_look(copy_look.watcher)
                return
            end
        end
    end
end

-- Cars being put away: a last look at what is on each, whatever was changed a moment ago, then it goes.
local function tick_storing()
    for i = #storing, 1, -1 do
        local s = storing[i]
        local done, parts = true, nil
        if exists(s.vehicle) and s.watcher then
            done, parts = Specs.finish(s.watcher)
        end
        if done then
            if parts then
                keep_specs(s.id, parts)
            end
            remember(s.id)
            table.remove(storing, i)
            take_away(s.vehicle)
        end
    end
end

-- Puts a car that is out back in the garage, with the parts that are on it. False and why when it cannot be.
function Delivery.store(id: string): (boolean, string?)
    if order and order.garage_id == id then
        return false, "It is still being delivered. Wait for it to arrive first."
    elseif not Delivery.is_out(id) then
        return false, "It is in your garage already."
    elseif Delivery.driving(id) then
        return false, "Get out of it first."
    end
    local v = out[id]
    out[id] = nil
    log("put back in the garage: " .. id)
    local w = watchers[id]
    watchers[id] = nil
    if w and w.vehicle == v then
        Specs.last_look(w)
    else
        w = nil
    end
    table.insert(storing, { id = id, vehicle = v, watcher = w })
    return true, nil
end

-- What the dealer pays for an owned car: a part of its price here, never of more than was paid for it.
function Delivery.worth(entry: any): number
    local car = Catalog.find(entry.model)
    local paid = tonumber(entry.paid) or 0
    local price = if car then math.min(car.price, paid) else paid
    return math.max(0, math.floor(price * Catalog.SELL_PART / 50) * 50)
end

-- Sells an owned car that is in the garage: it leaves the record, then the money goes to the bank.
-- Returns whether it was sold, why not, and whether the bank took all of the money at once.
function Delivery.sell(id: string): (boolean, string?, boolean?)
    if order and order.garage_id == id then
        return false, "It is still being delivered. Wait for it to arrive first."
    elseif Delivery.is_out(id) then
        return false, "Return it to your garage first."
    end
    local g = Delivery.garage()
    for i, entry in g do
        if entry.id == id then
            local worth = Delivery.worth(entry)
            remember(id)
            sold[id] = { model = entry.model, name = entry.name }
            table.remove(g, i)
            vise.storage.set("garage", g)
            log(string.format("%s sold for %d (%s)", tostring(entry.name), worth, id))
            return true, nil, worth <= 0 or Delivery.give_back(worth)
        end
    end
    return false, "It is not in your garage any more."
end

-- Tells the player when a car of theirs was wrecked: it can be brought again.
local wreck_wait = 0
local function tick_wrecks(dt: number)
    wreck_wait -= dt
    if wreck_wait > 0 then
        return
    end
    wreck_wait = 1
    for id, v in table.clone(out) do
        if not exists(v) then
            out[id] = nil
            log("a car that was out is gone: " .. id)
        elseif is_dead(v) then
            out[id] = nil
            call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(v))
            local entry = entry_of(id)
            if entry then
                Delivery.say(string.format("Your %s was wrecked. We'll bring it again, as you had it, from your Garage.", entry.name))
            end
        end
    end
end

-- Gives a delivery fee back and says why the car is not there. The car stays the player's.
local function not_brought(name: string, paid: number, why: string, advice: string?)
    log(string.format("could not bring the %s (%s), fee %d", name, why, paid))
    local words = string.format("We couldn't deliver your %s. ", name) .. (if advice then advice .. " " else "")
    if paid <= 0 then
        Delivery.say(words .. "It is safe in your Garage: delivery is still free.")
    elseif Delivery.give_back(paid) then
        Delivery.say(words .. string.format("Your %s fee has been refunded.", Catalog.money(paid)))
    else
        Delivery.say(words .. "Your fee will be back in your bank shortly.")
    end
end

-- At the start of the script. An order left over is never carried on: making a car while the game is still
-- loading crashed it (2026-12-30). The car is the player's all the same; a fee paid goes back. If the game
-- stopped while a car was being made, that car is marked and not sold again (Delivery.crashes); one just
-- bought is then taken back for its full price, as it could never be brought.
function Delivery.resume()
    -- records of the old kind: what the story's garage said means nothing any more
    local g, changed = Delivery.garage(), false
    for _, entry in g do
        if entry.registered ~= nil then
            entry.registered = nil
            changed = true
        end
    end
    if changed then
        vise.storage.set("garage", g)
    end
    vise.storage.set("last_register", nil)

    local making = vise.storage.get("making")
    vise.storage.set("making", nil)
    if type(making) == "string" then
        making = { model = making }
    end
    if type(making) == "table" and type(making.model) == "string" then
        local bad = vise.storage.get("crashes")
        bad = if type(bad) == "table" then bad else {}
        bad[making.model] = true
        vise.storage.set("crashes", bad)
        log(making.model .. " was being made when the game stopped: not sold again")
        for i, entry in g do
            if entry.id == making.garage_id and entry.due then
                table.remove(g, i)
                vise.storage.set("garage", g)
                log(string.format("%s taken back, refunding %d", entry.name, entry.paid))
                Delivery.give_back(entry.paid)
                Delivery.say(string.format("Your game closed while your %s was on its way. We took it back and refunded %s.",
                    entry.name, Catalog.money(entry.paid)))
                break
            end
        end
    end

    local p = vise.storage.get("pending")
    if type(p) == "table" then
        vise.storage.set("pending", nil)
        local paid = tonumber(p.paid) or 0
        log("order left from before (" .. tostring(p.id) .. "): not carried on")
        if paid > 0 then
            not_brought(tostring(p.name or p.model), paid, "it was left over when the game started")
        end
    end
end

-- True for a car whose making once stopped the game.
function Delivery.crashes(model: string): boolean
    local bad = vise.storage.get("crashes")
    return type(bad) == "table" and bad[model] == true
end

-- Stages ------------------------------------------------------------------------

local function enter(o: any, stage: string)
    o.stage, o.age = stage, 0
end

local function fail(o: any, why: string, advice: string?)
    vise.storage.set("making", nil)
    take_away(o.vehicle)
    call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", vise.mm3_64(o.model))
    order = nil
    save()
    not_brought(o.name, o.paid, why, advice)
end

local STAGES: { [string]: (o: any, dt: number) -> () } = {}
-- The game saves after a purchase (the bank's transaction asks for it). A car made while a save is
-- queued or running crashed the game (2026-12-30: an access violation as the autosave started, the
-- car being made), so nothing is made until no save has been about for SAVE_QUIET seconds.
local SAVE_QUIET = 3
local function saving(): boolean
    return call("MISC::_IS_SAVE_IN_PROGRESS", "->b") == true
        or call("MISC::_IS_AUTO_SAVE_PENDING", "->b") == true
        or call("MISC::_IS_AUTOSAVE_QUEUED", "->b") == true
end

local function road_near(x: number, y: number, z: number): (number?, number, number, number)
    local position, heading = buffer.create(16), buffer.create(16)
    local found = call("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "v3,buf,buf,i32->b", x, y, z, position, heading, 1)
    if found ~= true then
        return nil, 0, 0, 0
    end
    local rx, ry, rz = buffer.readf32(position, 0), buffer.readf32(position, 4), buffer.readf32(position, 8)
    if rx ~= rx or ry ~= ry or rz ~= rz or (rx == 0 and ry == 0) then
        return nil, 0, 0, 0
    end
    local h = buffer.readf32(heading, 0)
    if h ~= h then h = 0 end
    -- entity headings are radians; more than a full turn can only be degrees
    return rx, ry, rz, if math.abs(h) > math.pi * 2 then math.rad(h) else h
end

function STAGES.waiting(o, dt)
    if saving() or Delivery.phone_out() then
        o.quiet = 0
        return
    end
    o.quiet = (o.quiet or 0) + dt
    if o.quiet < SAVE_QUIET then
        return
    end
    if Delivery.is_out(o.garage_id) then
        enter(o, "fetch")
        return
    end
    if call("STREAMING::IS_MODEL_VALID", "u64->b", vise.mm3_64(o.model)) ~= true then
        fail(o, "the game has no " .. o.model .. ": its pack is not installed", "Its car pack is not installed.")
        return
    end
    call("STREAMING::REQUEST_MODEL", "u64->", vise.mm3_64(o.model))
    enter(o, "model")
end

function STAGES.model(o)
    if call("STREAMING::HAS_MODEL_LOADED", "u64->b", vise.mm3_64(o.model)) == true then
        enter(o, "spot")
    elseif o.age > MODEL_WAIT then
        fail(o, "its model never loaded")
    end
end

-- The place ------------------------------------------------------------------------
-- As Ultimate Driver Jobs finds one: the roads round the player first, nearest first, then ground people can
-- walk on; level, with room for the car, nothing standing there and nothing overhead. Out of the player's
-- sight at first; after LATE seconds one in view will do, and a road the lines could not check.
local LATE = 6
local GIVE_UP = 16
local LOOK_EVERY = 0.5 -- the looking is not cheap
local HALF = 2.6 -- half a car's length
local ROOF = 3.5 -- metres over it that must be open
local REACHES = { 6, 14, 26, 45 } -- metres from the player that are looked round
local LEAST, FURTHEST = 4, 70

local function ground(x: number, y: number, top: number, low: number): number?
    local _, _, hz, entity = probe(x, y, top, x, y, low)
    if hz == nil or entity ~= nil then -- nothing under it, or something stands there
        return nil
    end
    return hz
end

local function clear_spot(s: any): number?
    local g = ground(s.x, s.y, s.z + 2, s.z - 2)
    if g == nil or math.abs(g - s.z) > 1 then
        return nil
    end
    local fx, fy = -math.sin(s.heading), math.cos(s.heading)
    for _, along in { -HALF, HALF } do
        local at = ground(s.x + fx * along, s.y + fy * along, g + 2.5, g - 2)
        if at == nil or math.abs(at - g) > 0.8 then
            return nil
        end
    end
    if probe(s.x, s.y, g + 0.4, s.x, s.y, g + ROOF) ~= nil then
        return nil
    end
    return g
end

local SAFE_FLAGS = 4 + 8 -- GET_SAFE_COORD_FOR_PED: not inside, not in water
local function safe_near(x: number, y: number, z: number): (number?, number, number)
    local at = buffer.create(32)
    if call("PATH::GET_SAFE_COORD_FOR_PED", "v3,b,buf,i32->b", x, y, z, false, at, SAFE_FLAGS) ~= true then
        return nil, 0, 0
    end
    return buffer.readf32(at, 0), buffer.readf32(at, 4), buffer.readf32(at, 8)
end

local function find_spot(tries: number, late: boolean): any
    local ok, px, py, pz = Nav.player_coords()
    if not ok then
        return nil
    end
    local seen: { [string]: boolean } = {}
    local unchecked: any = nil
    local function try(x: number?, y: number, z: number, heading: number, road: boolean): any
        if x == nil then
            return nil
        end
        local key = string.format("%.0f %.0f", x, y)
        local d = Nav.dist2d(x, y, px, py)
        if seen[key] or d < LEAST or d > FURTHEST or math.abs(z - pz) > 8 then
            return nil
        end
        seen[key] = true
        local s = { x = x, y = y, z = z, heading = heading }
        if road and unchecked == nil then
            unchecked = s
        end
        local g = clear_spot(s)
        if g and (late or call("CAMERA::IS_SPHERE_VISIBLE", "v3,f32->b", x, y, g + 1, HALF + 0.5) ~= true) then
            s.z = g
            return s
        end
        return nil
    end
    local turn = tries * 0.4 -- not the same places every time
    for _, reach in REACHES do
        for k = 0, 7 do
            local a = turn + k * math.pi / 4
            local rx, ry, rz, h = road_near(px + math.cos(a) * reach, py + math.sin(a) * reach, pz)
            local s = try(rx, ry, rz, h, true)
            if s then return s end
        end
    end
    for k = 0, 7 do
        local a = turn + k * math.pi / 4
        local sx, sy, sz = safe_near(px + math.cos(a) * 6, py + math.sin(a) * 6, pz)
        if sx then
            local rx, _, _, h = road_near(sx, sy, sz)
            local s = try(sx, sy, sz, if rx then h else a - math.pi / 2, false)
            if s then return s end
        end
    end
    return if late then unchecked else nil
end

-- Looks twice a second. A place, or nil: then the order may have been given up.
local function look(o: any, dt: number): any
    o.look_wait = (o.look_wait or 0) - dt
    if o.look_wait > 0 then
        return nil
    end
    o.look_wait = LOOK_EVERY
    local s = find_spot(o.tries, o.age > LATE)
    if s == nil and o.age > GIVE_UP then
        fail(o, "no road or open ground by the player", "There was no clear spot near you. Try again by a road.")
    end
    return s
end

-- Making it -------------------------------------------------------------------------
-- The plugin's answers, by ask: "working", then the car's handle in hex or "none". An answer nobody waits
-- for any more is a car that came late: it is taken away again.
local made: { [string]: string } = {}
local strays: { string } = {}
local function unhex(s: string): string?
    if #s ~= 32 or string.find(s, "[^%x]") then
        return nil
    end
    return (string.gsub(s, "%x%x", function(h) return string.char(tonumber(h, 16) :: number) end))
end

do
    local ev = (vise :: any).events
    if type(ev) == "table" and type(ev.on) == "function" then
        ev.on("legacymotors:made", function(payload: any)
            if type(payload) ~= "string" then
                return
            end
            local ask, rest = string.match(payload, "^([^|]+)|(.*)$")
            if ask == nil then
                return
            elseif order and order.ask == ask then
                made[ask] = rest
            else
                local handle = unhex(rest)
                if handle then table.insert(strays, handle) end
            end
        end)
    end
end

-- The model's key as the plugin reads it: 16 hex digits. Never through a number: Lua's hold 53 bits of the
-- 64, and the game then has no such car (the Dukes was E94A4D8CE4FB47DA and was asked for as ...4800).
local function model_hex(model: string): string
    return (string.gsub(tostring(vise.mm3_64(model)), "^0[xX]", ""))
end

function STAGES.spot(o, dt)
    if saving() or Delivery.phone_out() then
        o.age = 0
        return
    end
    if o.tries > 0 and o.age < TRY_GAP then
        return
    end
    local s = look(o, dt)
    if s == nil then
        return
    end
    local ev = (vise :: any).events
    if type(ev) ~= "table" or type(ev.emit) ~= "function" then
        fail(o, "VISE has no event bus to reach the plugin")
        return
    end
    o.tries += 1
    o.spot = s
    o.working = false
    o.ask = string.format("%s-%d", o.id, o.tries)
    vise.storage.set("making", { model = o.model, garage_id = o.garage_id })
    log(string.format("asking for %s (%s) at (%.0f, %.0f, %.1f), try %d", o.model, model_hex(o.model), s.x, s.y, s.z, o.tries))
    enter(o, "making")
    ev.emit("legacymotors:make", string.format("%s|%s|%.3f|%.3f|%.3f|%.4f", o.ask, model_hex(o.model), s.x, s.y, s.z + 0.6, s.heading))
end

function STAGES.making(o)
    local answer = made[o.ask]
    if answer == "working" then
        made[o.ask] = nil
        o.working = true
        return
    end
    if answer == nil and (if o.working then o.age <= MAKE_WAIT else o.age <= PLUGIN_ANSWER) then
        return
    end
    made[o.ask] = nil
    vise.storage.set("making", nil)
    local handle = if answer then unhex(answer) else nil
    if handle and vise.native.handle_valid(handle) then
        o.vehicle = handle
        -- held, or the game may clear it away before the player reaches it (held until it is put back or wrecked)
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", handle, true, true)
        call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", handle, true, 0, true)
        call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", vise.mm3_64(o.model))
        log("made")
        enter(o, "dress")
    elseif handle then
        fail(o, "VISE does not take the handle " .. tostring(answer)) -- it is there: no second one
    elseif answer == nil and not o.working then
        fail(o, "the plugin did not answer (plugins\\legacymotors_garage.asi)", "The Legacy Motors plugin is not running.")
    elseif o.tries < TRIES then
        log("not made (" .. tostring(answer) .. "), trying again")
        enter(o, "spot")
    else
        fail(o, "it was never made")
    end
end

-- Its own parts and paint (or the paint picked), no tracker, a full tank, the player's own.
function STAGES.dress(o)
    local v = o.vehicle
    if not exists(v) then
        fail(o, "it was gone before it was ready")
        return
    end
    local entry = entry_of(o.garage_id)
    local parts = if entry then Specs.of(entry) else nil
    remember(o.garage_id)
    if parts then
        o.fitting = Specs.fitter(v, parts, entry.whole == Specs.WHOLE)
        o.specs = parts
    else
        Paints.fit(v, if entry then tonumber(entry.paint) or 0 else 0)
    end
    local fitted = call("VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE", "h,u32->u32", v, TRACKER_SLOT)
    if type(fitted) == "number" and fitted ~= 0 and fitted ~= 0xFFFFFFFF then
        call("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE", "h,u32,b->", v, fitted, false)
    end
    call("VEHICLE::SET_VEHICLE_ALARM", "h,b->", v, false)
    call("VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER", "h,b->", v, true)
    call("VEHICLE::SET_VEHICLE_IS_STOLEN", "h,b->", v, false)
    call("VEHICLE::SET_VEHICLE_DIRT_LEVEL", "h,f32->", v, 0)
    Game.set_petrol_level_fraction(v, 1)
    Game.set_vehicle_petrol_tank_health(v, 1)
    enter(o, if o.fitting then "fit" else "settle")
end
function STAGES.fit(o, dt)
    if not exists(o.vehicle) then
        fail(o, "it was gone while its parts went on")
        return
    end
    if Specs.fit(o.fitting, dt) or o.age > FIT_WAIT then
        local job = o.fitting
        log(string.format("%s: %d parts fitted, %d of the game's own taken off in %.1f s%s", o.name, job.fitted, job.removed, o.age,
            if #job.wrong > 0 then "; not as kept: " .. table.concat(job.wrong, ", ") else ""))
        o.as_kept = #job.wrong == 0 and job.pass > 1
        o.fitting = nil
        enter(o, "settle")
    end
end

function STAGES.settle(o)
    if o.age >= PAINT_SETTLE then
        enter(o, "arrive")
    end
end
function STAGES.arrive(o)
    if not exists(o.vehicle) then
        fail(o, "it was gone before it arrived")
        return
    end
    out[o.garage_id] = o.vehicle
    watch_car(o.garage_id, o.vehicle, if o.as_kept then o.specs else nil)
    local shown = Map.mark(o.garage_id, o.vehicle)
    order = nil
    save()
    update_entry(o.garage_id, function(entry) entry.due = nil end)
    log(o.name .. " brought to the player")
    Delivery.say(string.format("Your %s has been delivered. %s", o.name,
        if shown then "Look for the red car icon on your map." else "It is on the road near you."))
end

-- The car is already out: the same one is moved, with whatever was done to it since.
function STAGES.fetch(o, dt)
    local v = out[o.garage_id]
    if not exists(v) then
        out[o.garage_id] = nil
        enter(o, "waiting") -- gone meanwhile: a new one is made
        return
    end
    -- o.vehicle stays unset until the car is moved: fail() deletes o.vehicle, and this one is the player's
    if Game.current_vehicle() == v then
        fail(o, "the player is in it", "You are in it already.")
        return
    end
    local s = look(o, dt)
    if s == nil then
        return
    end
    call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", v, true, true)
    if not Game.teleport_entity(v, s.x, s.y, s.z + 0.6, s.heading) then
        fail(o, "it could not be moved")
        return
    end
    call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
    log(string.format("moved to (%.0f, %.0f, %.0f)", s.x, s.y, s.z))
    o.vehicle = v
    enter(o, "arrive")
end

function Delivery.tick(dt: number)
    pay_owed(dt)
    tick_storing()
    tick_going(dt)
    tick_copies(dt)
    tick_specs(dt)
    tick_wrecks(dt)
    Map.tick(dt, out, Game.current_vehicle())
    while #strays > 0 do
        local v = table.remove(strays) :: string
        local owned = order ~= nil and order.vehicle == v
        for _, car in out do owned = owned or car == v end
        if not owned then
            log("one came late: taken away")
            take_away(v)
        end
    end
    local o = order
    if o == nil then
        return
    end
    o.age += dt
    STAGES[o.stage](o, dt)
end

-- The script goes: the cars stay where they are, the game's to look after.
function Delivery.unload()
    Map.clear()
    for _, v in out do
        if exists(v) then
            call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(v))
        end
    end
end

return Delivery