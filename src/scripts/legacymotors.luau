-- Legacy Motors: a car dealer's website on the phone, for the GTA 5 cars of our packs.
-- Needs VISE only (the phone tile, the bank and the natives are VISE's). Open it from its tile on
-- the phone. Cars of packs that are not installed are greyed out, and their page says which pack
-- to install. A bought car is paid from the bank and is the player's at once: the app keeps its own record of
-- it. The Garage section lists the cars bought here, by their own names, and brings one for a small fee.

local function lib(name: string): any
    local ok, m = pcall(require, "@/" .. name)
    return if ok then m else require(name)
end

local Draw = lib("legacymotors_udj_ui_kit_draw")
local Input = lib("legacymotors_udj_ui_kit_input")
local GameControls = lib("legacymotors_udj_ui_kit_game")
local GameUI = lib("legacymotors_udj_game_ui")
local Game = lib("legacymotors_udj_vise_helpers")
local Catalog = lib("legacymotors_catalog")
local Descriptions = lib("legacymotors_descriptions")
local Paints = lib("legacymotors_paints")
local Delivery = lib("legacymotors_delivery")
local View = lib("legacymotors_view")
local Phone = lib("legacymotors_phone")
local Tile = lib("legacymotors_tile")

local ON_PHONE_SCREEN = true -- on the phone's own screen; over it only when that cannot be had
local PHONE_RECT = { 0.775, 0.445, 0.175, 0.485 } -- for drawing over the phone: VISE's default
local TOAST_LIFE = 7

local function log(text: string)
    vise.log("[Legacy Motors] " .. text)
end

-- Which cars are installed --------------------------------------------------------

-- Each GTA 5 Cars pack's loader writes scripts\lib\gta5cars_installed.luau at every start: the
-- cars whose files are there. A pack without the loader leaves no list; then the game is asked.
local listed, Installed = pcall(require, "gta5cars_installed")
if not listed then
    listed, Installed = pcall(require, "@/gta5cars_installed")
end
if not listed or type(Installed) ~= "table" then
    Installed = nil
end

local checked = false
local function check_installed()
    local n = 0
    for _, car in Catalog.CARS do
        local in_list = if Installed then Installed[car.model] == true else nil
        local ok, valid = pcall(vise.native.call, "STREAMING::IS_MODEL_VALID", "u64->b", vise.mm3_64(car.model))
        local game_says = if ok and type(valid) == "boolean" then valid else nil
        -- the game has the last word when it answers; else the loader's list
        car.installed = if game_says ~= nil then game_says else (in_list == true)
        if car.installed then
            n += 1
        end
    end
    checked = true
    log(string.format("%d of %d cars installed (%s)", n, #Catalog.CARS, if Installed then "loader list and game" else "game only"))
end

-- The app ---------------------------------------------------------------------

local app: any = {
    open = false, time = 0, screen = "list", section = "Store",
    class_i = 1, rows_at = {}, scroll = {}, garage_row = 1, garage_scroll = 1, hero = nil, hero_age = 0,
    car = nil, paint_i = 1, button = 1,
    family_i = 1, paint_row = 0, swatch = 1, swatch_scroll = 0,
    toasts = {}, balance_text = "", balance_wait = 0,
}

local function say(words: string)
    table.insert(app.toasts, { words = words, age = 0 })
    log("says: " .. words)
end
Delivery.say = say

local function cars_in_class(id: number): { any }
    local out = {}
    for _, car in Catalog.CARS do
        if car.class == id and (car.installed or not car.retired) then
            table.insert(out, car)
        end
    end
    -- installed first, then by price, dearest first, as a dealer's window runs
    table.sort(out, function(a, b)
        if (a.installed == true) ~= (b.installed == true) then
            return a.installed == true
        end
        if a.price ~= b.price then
            return a.price > b.price
        end
        return a.name < b.name
    end)
    return out
end

-- Only the classes that hold any car.
local CLASSES: { any } = {}
for _, c in Catalog.CLASSES do
    local n = 0
    for _, car in Catalog.CARS do
        if car.class == c.id then n += 1 end
    end
    if n > 0 then table.insert(CLASSES, c) end
end
local function in_garage(): boolean
    return app.section == "Garage"
end

-- What the garage lists: a row for every car bought, the newest first.
local function garage_rows(): { any }
    local rows = {}
    local list = Delivery.garage()
    for i = #list, 1, -1 do
        local entry = list[i]
        local car = Catalog.find(entry.model)
            or { model = entry.model, name = entry.name or entry.model, maker = "", class = -1, pack = "", price = 0, fee = 0 }
        table.insert(rows, { entry = entry, car = car })
    end
    return rows
end

local function class_cars(): { any }
    return cars_in_class(CLASSES[app.class_i].id)
end

local function selected_row(): number
    return app.rows_at[app.class_i] or 1
end

local function families(): { string }
    local list = { "Factory" }
    for _, f in Paints.families() do
        table.insert(list, f)
    end
    return list
end

local function family_paints(): { any }
    local f = families()[app.family_i] or "Factory"
    if f == "Factory" then
        return { Paints.list[1] }
    end
    return Paints.by_family[f] or {}
end

local function chosen_paint(): any
    return Paints.list[app.paint_i] or Paints.list[1]
end

local function index_of_paint(p: any): number
    for i, q in Paints.list do
        if q == p then return i end
    end
    return 1
end

local function total(car: any): number
    return car.price + car.fee
end

-- Bank ------------------------------------------------------------------------

local function read_balance(): number?
    local ok, v = pcall(vise.native.call, "VISE::_GET_BANK_BALANCE", "->i64")
    if ok and type(v) == "number" and v >= 0 then
        return v
    end
    return nil
end

local function refresh_balance(dt: number)
    app.balance_wait -= dt
    if app.balance_wait > 0 then
        return
    end
    app.balance_wait = 2
    local b = read_balance()
    app.balance_text = if b then "BANK " .. Catalog.money(b) else ""
end

-- Screens' buttons --------------------------------------------------------------

local function goto_screen(name: string)
    app.screen = name
    app.button = 1
    Input.settle()
end

local function close_app()
    if not app.open then
        return
    end
    app.open = false
    app.letting_go = true
    Phone.detach()
    log("closed")
end

local function open_app()
    if app.open or Phone.taken() then
        return
    end
    if not checked then
        check_installed()
    end
    app.open = true
    app.phone_seen = false
    app.screen_wait = 0
    app.putting_away = false
    goto_screen(if in_garage() then "garage" else "list")
    log("opened")
end

-- Takes `price` from the bank. The game's bank takes a large sum in one go as 0 (seen: over about
-- $2.6M with $998M in the bank, while $182,700 went through), so a sum it refuses is taken in
-- parts, smaller parts after a refusal. All or nothing: if a part still fails, what was taken goes back.
local PART, LEAST_PART = 250000, 5000
local function charge(price: number): (boolean, number)
    local ok, taken = Game.debit_bank_account(price)
    if not ok or taken >= price then
        return ok, taken
    end
    local got, part = math.max(0, taken), PART
    while got < price do
        local want = math.min(part, price - got)
        local okp, t = Game.debit_bank_account(want)
        if not okp then
            if got > 0 then Game.credit_bank_account(got) end
            return false, -1
        end
        if t >= want then
            got += t
        elseif part > LEAST_PART then
            if t > 0 then got += t end
            part = math.max(LEAST_PART, part // 4)
        else
            -- the bank really holds less: give back what was taken
            if got + math.max(0, t) > 0 then Game.credit_bank_account(got + math.max(0, t)) end
            log(string.format("bank holds less than %d (took %d before refusing)", price, got))
            return true, 0
        end
    end
    log(string.format("charged %d in parts", got))
    return true, got
end

-- `stay`: the app stays open after it, as no car is waiting for the phone to go away.
local function result(good: boolean, title: string, body: string, stay: boolean?)
    app.result_stay = stay == true or not good
    app.result_good, app.result_title, app.result_body = good, title, body
    app.balance_wait = 0
    goto_screen("result")
end

-- Says which car the app is busy with, so it is not taken for the one just asked for. True when it is busy.
local function busy_with_another(): boolean
    if not Delivery.busy() then
        return false
    end
    result(false, "One delivery at a time", string.format(
        "We are still bringing your %s. Put your phone away so it can arrive, then come back. Nothing was charged for this one.",
        Delivery.current() or "last car"))
    return true
end

local function buy()
    local car = app.car
    local price = total(car)
    if busy_with_another() then
        return
    elseif Delivery.crashes(car.model) then
        result(false, "Not available", string.format("Making the %s crashed your game once, so it can't be bought. Nothing was charged.", car.name))
        return
    end
    if Delivery.full() then
        result(false, "Garage full", string.format("Your Garage holds %d cars. Sell one from its page in the Garage to make room. Nothing was charged.", Delivery.MOST_CARS))
        return
    end
    local ok, taken = charge(price)
    if not ok or taken < 0 then
        log("debit failed: bank not ready")
        result(false, "Bank unavailable", "Your bank could not be reached. Nothing was charged. Try again in a moment.")
        return
    elseif taken < price then
        log(string.format("declined: %s costs %d", car.name, price))
        result(false, "Payment declined", string.format("Not enough in your bank. The %s costs %s with delivery.", car.name, Catalog.money(price)))
        return
    end
    local started, why = pcall(Delivery.start, car, chosen_paint().hash, price)
    if started then
        result(true, "It's yours", string.format(
            "Your %s is in your Garage. Put your phone away and it will be brought to the road nearest you.", car.name))
    else
        -- paid but not recorded: the money straight back
        log("order failed, refunding " .. price .. ": " .. tostring(why))
        result(false, "Order failed", if Delivery.give_back(price) then "Something went wrong with the order. You have been refunded in full."
            else "Something went wrong with the order. Your refund will reach your bank shortly.")
    end
end

-- Has the owned car on the page (app.owned) brought to the player, for the fee.
local function bring()
    local entry, car = app.owned.entry, app.owned.car
    local fee = Delivery.fee(entry)
    if busy_with_another() then
        return
    elseif Delivery.driving(entry.id) then
        result(false, "You're driving it", string.format("You are in your %s already. Nothing was charged.", car.name))
        return
    elseif not Delivery.is_out(entry.id) and Delivery.crashes(entry.model) then
        result(false, "Not available", string.format("Making the %s crashed your game once, so it can't be delivered. Nothing was charged.", car.name))
        return
    end
    if fee > 0 then
        local ok, taken = charge(fee)
        if not ok or taken < 0 then
            result(false, "Bank unavailable", "Your bank could not be reached. Nothing was charged. Try again in a moment.")
            return
        elseif taken < fee then
            result(false, "Payment declined", string.format("Not enough in your bank. Delivery costs %s.", Catalog.money(fee)))
            return
        end
    end
    local started, why = pcall(Delivery.bring, entry, fee)
    if started then
        result(true, "Delivery on its way", string.format(
            "Put your phone away and your %s will be brought to the road nearest you, with a car icon on your map.", car.name))
    else
        log("delivery failed, refunding " .. fee .. ": " .. tostring(why))
        result(false, "Delivery failed", if fee <= 0 or Delivery.give_back(fee) then "Something went wrong. You were not charged."
            else "Something went wrong. Your refund will reach your bank shortly.")
    end
end

local function fee_words(entry: any): string
    local fee = Delivery.fee(entry)
    return if fee > 0 then Catalog.money(fee) else "Free"
end

-- Puts the car on the page back in the garage: free.
local function store()
    local entry, car = app.owned.entry, app.owned.car
    local done, why = Delivery.store(entry.id)
    if done then
        result(true, "Back in your garage", string.format("Your %s is stored as you had it. Have it delivered whenever you need it.", car.name), true)
    else
        result(false, "Not returned", why or "It could not be returned.")
    end
end

-- Sells the car on the page, once the player said so on the page before (screen "sell").
local function sell()
    local entry, car = app.owned.entry, app.owned.car
    local worth = Delivery.worth(entry)
    local done, why, paid = Delivery.sell(entry.id)
    if not done then
        result(false, "Not sold", why or "It could not be sold.")
        return
    end
    app.owned_gone = true
    result(true, "Sold", if paid then string.format("Your %s is sold. %s is in your bank.", car.name, Catalog.money(worth))
        else string.format("Your %s is sold. %s will reach your bank shortly.", car.name, Catalog.money(worth)), true)
end

local function owned_buttons(): { any }
    local back = { label = "Back", run = function() goto_screen("garage") end }
    local sale = { label = "Sell  " .. Catalog.money(Delivery.worth(app.owned.entry)), run = function()
        goto_screen("sell")
        app.button = 2 -- on "Keep it"
    end }
    if not app.owned.car.installed then
        return { back, sale }
    end
    local list = { { label = "Deliver  " .. fee_words(app.owned.entry), kind = "buy", run = bring }, back }
    if Delivery.is_out(app.owned.entry.id) then
        table.insert(list, 2, { label = "Return to Garage", run = store })
    else
        table.insert(list, 2, sale)
    end
    return list
end

-- Where the result page goes back to: the page the order was made on.
local function leave_result()
    if app.owned_gone then -- sold: it has no page any more
        app.owned_gone, app.owned = false, nil
        goto_screen("garage")
        return
    end
    goto_screen(if in_garage() then "owned" else "detail")
end

local function detail_buttons(): { any }
    if not app.car.installed then
        return { { label = "Back to Store", run = function() goto_screen("list") end } }
    end
    return {
        { label = "Buy Now  " .. Catalog.money(total(app.car)), kind = "buy", run = function() goto_screen("confirm") end },
        { label = "Choose Colour", run = function()
            local fam = families()
            local p = chosen_paint()
            app.family_i = math.max(1, table.find(fam, p.family or "Factory") or 1)
            app.paint_row, app.swatch_scroll = 1, 0
            local list = family_paints()
            app.swatch = math.max(1, table.find(list, p) or 1)
            app.swatch_scroll = math.max(0, (app.swatch - 1) // View.SWATCH_COLS - (View.SWATCH_ROWS - 1))
            goto_screen("paint")
        end },
        { label = "Back to Store", run = function() goto_screen("list") end },
    }
end

local function current_buttons(): { any }
    if app.screen == "detail" then
        return detail_buttons()
    elseif app.screen == "owned" then
        return owned_buttons()
    elseif app.screen == "sell" then
        return {
            { label = "Sell for " .. Catalog.money(Delivery.worth(app.owned.entry)), kind = "buy", run = sell },
            { label = "Keep it", run = function() goto_screen("owned") end },
        }
    elseif app.screen == "confirm" then
        return {
            { label = "Pay  " .. Catalog.money(total(app.car)), kind = "buy", run = buy },
            { label = "Cancel", run = function() goto_screen("detail") end },
        }
    elseif app.screen == "result" then
        if not app.result_stay then
            return { { label = "Done", run = function()
                close_app()
                app.putting_away = true -- the phone goes away, and the car comes
            end } }
        end
        return { { label = "Back", run = leave_result } }
    end
    return {}
end

-- Controls ----------------------------------------------------------------------

-- LB and RB (Q and E): from the store to the garage and back. True when it changed.
local function change_section(): boolean
    if Input.pressed("tab_left") or Input.pressed("tab_right") then
        app.section = if in_garage() then "Store" else "Garage"
        goto_screen(if in_garage() then "garage" else "list")
        return true
    end
    return false
end

local function use_garage()
    if change_section() then
        return
    end
    local rows = garage_rows()
    if Input.pressed("up") then
        app.garage_row = if app.garage_row <= 1 then math.max(1, #rows) else app.garage_row - 1
    elseif Input.pressed("down") then
        app.garage_row = if app.garage_row >= #rows then 1 else app.garage_row + 1
    elseif Input.pressed("accept") and rows[app.garage_row] then
        app.owned = rows[app.garage_row]
        goto_screen("owned")
    elseif Input.pressed("back") then
        close_app()
    end
end

local function use_list()
    if change_section() then
        return
    end
    local cars = class_cars()
    local side = if Input.pressed("right") then 1 elseif Input.pressed("left") then -1 else 0
    if side ~= 0 then
        app.class_i = (app.class_i - 1 + side) % #CLASSES + 1
        return
    end
    local row = selected_row()
    if Input.pressed("up") then
        app.rows_at[app.class_i] = if row <= 1 then #cars else row - 1
    elseif Input.pressed("down") then
        app.rows_at[app.class_i] = if row >= #cars then 1 else row + 1
    elseif Input.pressed("accept") and cars[row] then
        app.car = cars[row]
        app.paint_i = 1
        goto_screen("detail")
        if not app.car.installed then
            log(app.car.name .. " needs " .. Catalog.pack_name(app.car.pack))
        end
    elseif Input.pressed("back") then
        close_app()
    end
end

local function use_buttons(back: () -> ())
    local list = current_buttons()
    if Input.pressed("up") then
        app.button = if app.button <= 1 then #list else app.button - 1
    elseif Input.pressed("down") then
        app.button = if app.button >= #list then 1 else app.button + 1
    elseif Input.pressed("accept") and list[app.button] then
        list[app.button].run()
    elseif Input.pressed("back") then
        back()
    end
end

local function use_paint()
    if not Paints.ready then
        if Input.pressed("back") then goto_screen("detail") end
        return
    end
    local fam = families()
    local list = family_paints()
    local cols, rows = View.SWATCH_COLS, View.SWATCH_ROWS
    if Input.pressed("tab_right") or Input.pressed("tab_left") or (app.paint_row == 0 and (Input.pressed("right") or Input.pressed("left"))) then
        local side = if Input.pressed("right") or Input.pressed("tab_right") then 1 else -1
        app.family_i = (app.family_i - 1 + side) % #fam + 1
        app.swatch, app.swatch_scroll = 1, 0
        return
    end
    if app.paint_row == 0 then
        if Input.pressed("down") or Input.pressed("accept") then
            app.paint_row = 1
        elseif Input.pressed("back") then
            goto_screen("detail")
        end
        return
    end
    local i = app.swatch
    if Input.pressed("left") then
        i = math.max(1, i - 1)
    elseif Input.pressed("right") then
        i = math.min(#list, i + 1)
    elseif Input.pressed("up") then
        if i - cols < 1 then
            app.paint_row = 0
            return
        end
        i -= cols
    elseif Input.pressed("down") then
        i = math.min(#list, i + cols)
    elseif Input.pressed("accept") and list[i] then
        app.paint_i = index_of_paint(list[i])
        log("colour: " .. list[i].name)
        goto_screen("detail")
        app.button = 1
        return
    elseif Input.pressed("back") then
        goto_screen("detail")
        return
    end
    app.swatch = i
    local row = (i - 1) // cols
    if row < app.swatch_scroll then
        app.swatch_scroll = row
    elseif row >= app.swatch_scroll + rows then
        app.swatch_scroll = row - rows + 1
    end
end

local function hint(): string
    local a, b = Input.name("accept"), Input.name("back")
    local l, r = Input.name("tab_left"), Input.name("tab_right")
    if app.screen == "list" then
        return string.format("%s/%s Garage   Left/Right class   %s view", l, r, a)
    elseif app.screen == "garage" then
        return string.format("%s/%s Store   %s view   %s close", l, r, a, b)
    elseif app.screen == "paint" then
        return string.format("Arrows choose   %s pick   %s back", a, b)
    end
    return string.format("%s select   %s back", a, b)
end

local function use_app()
    Input.block_game()
    Phone.take_buttons(Input.device())
    if app.screen == "list" then
        use_list()
    elseif app.screen == "garage" then
        use_garage()
    elseif app.screen == "detail" then
        use_buttons(function() goto_screen("list") end)
    elseif app.screen == "owned" then
        use_buttons(function() goto_screen("garage") end)
    elseif app.screen == "paint" then
        use_paint()
    elseif app.screen == "sell" then
        use_buttons(function() goto_screen("owned") end)
    elseif app.screen == "confirm" then
        use_buttons(function() goto_screen("detail") end)
    elseif app.screen == "result" then
        use_buttons(function()
            if app.result_stay then leave_result() else close_app() end
        end)
    end
end

-- What the view draws -----------------------------------------------------------------

local function car_key(car: any): string
    return (string.gsub(car.model, "_gta5$", ""))
end

local function car_model(car: any): any
    return {
        car = car_key(car), description = Descriptions[car_key(car)],
        name = car.name, maker = car.maker, installed = car.installed == true,
        class_name = Catalog.class_name(car.class), pack = Catalog.pack_name(car.pack),
        price = Catalog.money(car.price), fee = Catalog.money(car.fee), total = Catalog.money(total(car)),
    }
end

-- Where an owned car is, in a word or two, and whether it is on its way.
local function whereabouts(entry: any, car: any): (string, boolean)
    local _, coming = Delivery.current()
    if car.installed ~= true then
        return "Not installed", false
    elseif coming == entry.id then
        return "On its way", true
    end
    return if Delivery.is_out(entry.id) then "Out now" else "In garage", false
end

-- The first row shown of `n`, `per` at a time, so that `row` is among them.
local function scrolled(top: number, row: number, per: number): number
    if row < top then return row end
    return if row > top + per - 1 then row - per + 1 else top
end

local HERO_AFTER = 0.25 -- seconds on a car before its big photo is loaded, so running down the list is smooth

local function model(dt: number): any
    local m: any = { screen = app.screen, section = app.section, owned_n = #Delivery.garage(), balance = app.balance_text, hint = hint(),
        buttons = current_buttons(), button = app.button, paint = chosen_paint(),
        result_good = app.result_good == true, result_title = app.result_title or "", result_body = app.result_body or "" }
    if app.screen == "list" then
        local cars = class_cars()
        local row = math.clamp(selected_row(), 1, math.max(1, #cars))
        app.rows_at[app.class_i] = row
        local top = scrolled(app.scroll[app.class_i] or 1, row, View.LIST_ROWS)
        app.scroll[app.class_i] = top
        m.rows = {}
        for i = top, math.min(#cars, top + View.LIST_ROWS - 1) do
            local c = cars[i]
            table.insert(m.rows, { index = i, car = car_key(c), name = c.name, price = Catalog.money(c.price),
                installed = c.installed == true, owned = Delivery.owned_count(c.model) })
        end
        app.hero_age = if app.hero == cars[row] then app.hero_age + dt else 0
        app.hero = cars[row]
        m.hero_ready = app.hero_age >= HERO_AFTER
        m.selected, m.total = row, #cars
        m.class_name = CLASSES[app.class_i].name
    elseif app.screen == "garage" then
        local cars = garage_rows()
        app.garage_row = math.clamp(app.garage_row, 1, math.max(1, #cars))
        app.garage_scroll = scrolled(app.garage_scroll, app.garage_row, View.LIST_ROWS)
        m.rows = {}
        for i = app.garage_scroll, math.min(#cars, app.garage_scroll + View.LIST_ROWS - 1) do
            local entry, car = cars[i].entry, cars[i].car
            local note, busy = whereabouts(entry, car)
            table.insert(m.rows, { index = i, car = car_key(car), name = car.name, installed = car.installed == true,
                paint = Paints.find(tonumber(entry.paint) or 0), note = note, busy = busy, fee = "Delivery " .. fee_words(entry) })
        end
        m.selected, m.total = app.garage_row, #cars
    elseif in_garage() and app.owned then
        local entry = app.owned.entry
        m.car = car_model(app.owned.car)
        m.paint = Paints.find(tonumber(entry.paint) or 0)
        m.note, m.busy = whereabouts(entry, app.owned.car)
        m.parts = Delivery.parts_count(entry)
        m.paid = Catalog.money(tonumber(entry.paid) or 0)
        m.fee = fee_words(entry)
        m.worth = Catalog.money(Delivery.worth(entry))
    elseif app.car then
        m.car = car_model(app.car)
    end
    if app.screen == "paint" then
        m.paints_ready = Paints.ready
        local fam = families()
        m.family = fam[app.family_i]
        m.paint_row = app.paint_row
        local list = family_paints()
        local per = View.SWATCH_COLS * View.SWATCH_ROWS
        local first = app.swatch_scroll * View.SWATCH_COLS + 1
        m.swatches = {}
        for i = first, math.min(#list, first + per - 1) do
            local p = list[i]
            table.insert(m.swatches, { index = i, r = p.r, g = p.g, b = p.b })
        end
        m.swatch = if app.paint_row == 0 then -1 else app.swatch
        m.hovered = if app.paint_row == 0 then nil else list[app.swatch]
        m.page_text = if #list > per then string.format("%d colours, scroll for more", #list)
            else string.format("%d colour%s", #list, if #list == 1 then "" else "s")
    end
    return m
end

local function phone_rect(): (number, number, number, number)
    local bridge = (vise :: any).gameui
    local p = if type(bridge) == "table" then bridge.phone else nil
    if type(p) == "table" then
        local ok, x, y, w, h = pcall(p.screen_rect)
        if ok and type(x) == "number" and type(w) == "number" and w > 0 and type(h) == "number" and h > 0 then
            return x, y, w, h
        end
    end
    return PHONE_RECT[1], PHONE_RECT[2], PHONE_RECT[3], PHONE_RECT[4]
end

local function draw_app(dt: number)
    local m = model(dt)
    if ON_PHONE_SCREEN then
        if Phone.draw(function(w, h) View.draw(0, 0, w, h, m) end) then
            return
        end
        app.screen_wait += dt
        if app.screen_wait < 2 then
            return -- the phone is still on its way up
        elseif app.screen_wait - dt < 2 then
            log("could not draw on the phone's screen, drawing over it instead")
        end
    end
    local x, y, w, h = phone_rect()
    View.draw(x * Draw.width(), y * Draw.height(), w * Draw.width(), h * Draw.height(), m)
end

-- The way in that needs no tile: L, or LB and RB together, while the phone's home screen is up. For a phone
-- whose pages other mods' apps have filled.
local function use_shortcut()
    local pressed = Input.combo("open", "L", { "LB", "RB" }) -- asked every tick, or a held key counts as a press
    if pressed and not app.open and not app.putting_away and Phone.on_home() then
        log("opened with the shortcut")
        open_app()
    end
end

-- The phone tile and the tick ------------------------------------------------------------

local tile = Tile.new({
    id = "legacymotors", label = "Legacy Motors", key = "L or LB+RB", open = open_app, log = log,
    busy = function() return app.open end,
    notify = function(words: string) say(words) end,
})

GameControls.install({
    hooks = { blur = function() return false end },
    busy = function() return app.open end,
})

Delivery.phone_out = function(): boolean
    return app.open or Phone.is_out()
end

local BUTTONS_USED = { "up", "down", "left", "right", "accept", "back" }
local function any_button_held(): boolean
    for _, action in BUTTONS_USED do
        if Input.held(action) then return true end
    end
    return false
end

local ready = false

local function tick(dt: number)
    if not vise.native.available() then
        return
    end
    if not ready then
        ready = true
        Delivery.resume()
        log("loaded; opens from its phone tile")
    end
    app.time += dt
    GameControls.next_tick()
    Input.poll(dt)
    tile:tick(dt)
    use_shortcut()
    GameUI.update() -- runs open_app when the phone tile is chosen
    Paints.tick()
    Delivery.tick(dt)

    if app.open then
        refresh_balance(dt)
        if Phone.is_out() then
            app.phone_seen = true
        elseif app.phone_seen then
            close_app() -- the player put the phone away
        end
        if app.open then
            use_app()
        end
    end
    if app.letting_go and not app.open then
        if any_button_held() then
            Input.block_game()
            Phone.take_buttons(Input.device()) -- or the press that closed the app would reach the phone
        else
            app.letting_go = false
            Phone.give_buttons_back()
        end
    elseif app.putting_away then
        app.putting_away = Phone.put_away(dt)
    end

    Draw.begin_frame(dt)
    if app.open then
        draw_app(dt)
    else
        local t = app.toasts[1]
        if t then
            t.age += dt
            local shown = math.min(t.age * 4, (TOAST_LIFE - t.age) * 2, 1)
            View.toast(t.words, shown)
            if t.age >= TOAST_LIFE then
                table.remove(app.toasts, 1)
            end
        end
    end
    Draw.end_frame()
end

-- An error in one tick is logged and the app goes on: VISE stops a handler that raises,
-- which froze the phone's screen. After a burst of them the app closes itself.
local faults, fault_quiet = 0, 0
vise.on_tick(function(dt: number)
    local ok, err = pcall(tick, dt)
    if ok then
        fault_quiet += dt
        if fault_quiet > 30 then faults = 0 end
        return
    end
    faults += 1
    fault_quiet = 0
    if faults <= 5 then
        vise.log("[Legacy Motors] error (kept running): " .. tostring(err))
    end
    pcall(Draw.end_frame)
    if faults == 20 and app.open then
        pcall(close_app)
        vise.log("[Legacy Motors] too many errors: closed the app")
    end
end)

vise.on_unload(function(reason: string)
    Delivery.unload()
    if reason ~= "shutdown" then
        Phone.detach()
        Phone.give_buttons_back()
        tile:remove()
    end
end)

log("script loaded")
