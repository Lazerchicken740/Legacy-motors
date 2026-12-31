-- Legacy Motors: every GTA 5 car of our packs, which pack it comes in, and what it costs.
-- Prices go by class (CLASS_PRICES below): each car sits in its class's price band by how
-- dear GTA 5 made it next to the other cars of the same class. Change a band to make a whole
-- class dearer or cheaper; change a car's `gta5` value to move it inside its band.

local Catalog = {}

-- The packs, as their 6Mods pages name them. A car whose pack is not installed is greyed out
-- and the app tells the player which pack to install.
Catalog.PACKS = {
    supercars = "GTA 5 Cars - Supercars",
    pack2 = "GTA 5 Cars - Pack 2",
    pack3 = "GTA 5 Cars - Pack 3",
    pack4 = "GTA 5 Cars - Pack 4",
    pack5 = "GTA 5 Cars - Pack 5",
    pack6 = "GTA 5 Cars - Pack 6",
    pack7 = "GTA 5 Cars - Pack 7",
    vigilante = "GTA 5 Cars - Vigilante",
}

-- The site's tabs, in order: GTA 5's class numbers.
Catalog.CLASSES = {
    { id = 7, name = "Super" },
    { id = 6, name = "Sports" },
    { id = 5, name = "Sports Classics" },
    { id = 4, name = "Muscle" },
    { id = 9, name = "Off-Road" },
    { id = 2, name = "SUVs" },
    { id = 3, name = "Coupes" },
    { id = 1, name = "Sedans" },
    { id = 0, name = "Compacts" },
}

-- Dollars, lowest and highest of each class. Story money in GTA 6 is earned slowly, so a
-- supercar is a goal, not a first buy.
Catalog.CLASS_PRICES = {
    [7] = { 450000, 1450000 }, -- Super
    [6] = { 115000, 420000 }, -- Sports
    [5] = { 180000, 780000 }, -- Sports Classics
    [4] = { 48000, 145000 }, -- Muscle
    [9] = { 24000, 210000 }, -- Off-Road
    [2] = { 48000, 165000 }, -- SUVs
    [3] = { 95000, 155000 }, -- Coupes
    [1] = { 35000, 85000 }, -- Sedans
    [0] = { 22000, 48000 }, -- Compacts
}

-- The first delivery, paid with the car: a part of the price, at least this.
Catalog.FEE_PART, Catalog.FEE_LEAST = 0.015, 750
-- Having an owned car brought to the player: a small part of its price, between these two.
Catalog.BRING_PART, Catalog.BRING_LEAST, Catalog.BRING_MOST = 0.002, 250, 1500
-- What the dealer pays for a car the player sells back: this part of its price.
Catalog.SELL_PART = 0.6
-- The most any car costs, delivery included (BuckMe's limit for one purchase).
Catalog.MOST = 1500000

-- model: the game's model name; class: GTA 5's; gta5: its GTA 5 price (only its place in the class counts).
-- price: what it costs here, for a car GTA 5 made cheaper or dearer than the rest of its class was when the
-- class got its prices, so that adding it moves no other car's price.
-- retired: in no pack for now, so shown only to a player who still has it.
Catalog.CARS = {
    { model = "zentorno_gta5", name = "Zentorno", maker = "Pegassi", class = 7, gta5 = 725000, pack = "supercars" },
    { model = "adder_gta5", name = "Adder", maker = "Truffade", class = 7, gta5 = 1000000, pack = "supercars" },
    { model = "t20_gta5", name = "T20", maker = "Progen", class = 7, gta5 = 2200000, pack = "supercars" },
    { model = "turismor_gta5", name = "Turismo R", maker = "Grotti", class = 7, gta5 = 500000, pack = "supercars" },
    { model = "osiris_gta5", name = "Osiris", maker = "Pegassi", class = 7, gta5 = 1950000, pack = "supercars" },
    { model = "entityxf_gta5", name = "Entity XF", maker = "Överflöd", class = 7, gta5 = 795000, pack = "supercars" },
    { model = "krieger_gta5", name = "Krieger", maker = "Benefactor", class = 7, gta5 = 2875000, pack = "supercars" },
    { model = "nero_gta5", name = "Nero", maker = "Truffade", class = 7, gta5 = 1440000, pack = "supercars" },
    { model = "prototipo_gta5", name = "X80 Proto", maker = "Grotti", class = 7, gta5 = 2700000, pack = "supercars" },
    { model = "fmj_gta5", name = "FMJ", maker = "Vapid", class = 7, gta5 = 1750000, pack = "supercars" },
    { model = "vacca_gta5", name = "Vacca", maker = "Pegassi", class = 7, gta5 = 240000, pack = "supercars" },
    { model = "bullet_gta5", name = "Bullet", maker = "Vapid", class = 7, gta5 = 155000, pack = "supercars" },
    { model = "jester4_gta5", name = "Jester RR", maker = "Dinka", class = 6, gta5 = 1970000, pack = "supercars" },

    { model = "kanjo_gta5", name = "Blista Kanjo", maker = "Dinka", class = 0, gta5 = 580000, pack = "pack2" },
    { model = "jester3_gta5", name = "Jester Classic", maker = "Dinka", class = 6, gta5 = 790000, pack = "pack2" },
    { model = "sentinel3_gta5", name = "Sentinel Classic", maker = "Übermacht", class = 6, gta5 = 650000, pack = "pack2" },
    { model = "zion3_gta5", name = "Zion Classic", maker = "Übermacht", class = 5, gta5 = 812000, pack = "pack2" },
    { model = "glendale_gta5", name = "Glendale", maker = "Benefactor", class = 1, gta5 = 200000, pack = "pack2" },
    { model = "massacro_gta5", name = "Massacro", maker = "Dewbauchee", class = 6, gta5 = 275000, pack = "pack2" },
    { model = "dukes_gta5", name = "Dukes", maker = "Imponte", class = 4, gta5 = 62000, pack = "pack2" },
    { model = "ninef_gta5", name = "9F", maker = "Obey", class = 6, gta5 = 120000, pack = "pack2" },
    { model = "reaper_gta5", name = "Reaper", maker = "Pegassi", class = 7, gta5 = 1595000, pack = "pack2" },
    { model = "nightshade_gta5", name = "Nightshade", maker = "Imponte", class = 4, gta5 = 585000, pack = "pack2" },
    { model = "tampa_gta5", name = "Tampa", maker = "Declasse", class = 4, gta5 = 375000, pack = "pack2" },

    { model = "openwheel1_gta5", name = "BR8", maker = "Benefactor", class = 7, gta5 = 3400000, pack = "pack3" },
    { model = "lm87_gta5", name = "LM87", maker = "Benefactor", class = 7, gta5 = 2915000, pack = "pack3" },
    { model = "italigto_gta5", name = "Itali GTO", maker = "Grotti", class = 6, gta5 = 1965000, pack = "pack3" },
    { model = "pariah_gta5", name = "Pariah", maker = "Ocelot", class = 6, gta5 = 1420000, pack = "pack3" },
    { model = "ztype_gta5", name = "Z-Type", maker = "Truffade", class = 5, gta5 = 950000, pack = "pack3" },
    { model = "stingergt_gta5", name = "Stinger GT", maker = "Grotti", class = 5, gta5 = 875000, pack = "pack3" },
    { model = "infernus_gta5", name = "Infernus", maker = "Pegassi", class = 7, gta5 = 440000, pack = "pack3" },
    { model = "cheetah_gta5", name = "Cheetah", maker = "Grotti", class = 7, gta5 = 650000, pack = "pack3" },
    { model = "tyrant_gta5", name = "Tyrant", maker = "Överflöd", class = 7, gta5 = 2515000, pack = "pack3" },
    { model = "entity2_gta5", name = "Entity XXR", maker = "Överflöd", class = 7, gta5 = 2305000, pack = "pack3" },
    { model = "vagner_gta5", name = "Vagner", maker = "Dewbauchee", class = 7, gta5 = 1535000, pack = "pack3" },
    { model = "visione_gta5", name = "Visione", maker = "Grotti", class = 7, gta5 = 2250000, pack = "pack3" },
    { model = "deveste_gta5", name = "Deveste Eight", maker = "Principe", class = 7, gta5 = 1795000, pack = "pack3" },
    { model = "autarch_gta5", name = "Autarch", maker = "Överflöd", class = 7, gta5 = 1955000, pack = "pack3" },
    { model = "xa21_gta5", name = "XA-21", maker = "Ocelot", class = 7, gta5 = 2375000, pack = "pack3" },
    { model = "sc1_gta5", name = "SC1", maker = "Übermacht", class = 7, gta5 = 1603000, pack = "pack3" },
    { model = "penetrator_gta5", name = "Penetrator", maker = "Ocelot", class = 7, gta5 = 880000, pack = "pack3" },

    { model = "kuruma_gta5", name = "Kuruma", maker = "Karin", class = 6, gta5 = 126350, pack = "pack4" },
    { model = "comet2_gta5", name = "Comet", maker = "Pfister", class = 6, gta5 = 100000, pack = "pack4" },
    { model = "feltzer2_gta5", name = "Feltzer", maker = "Benefactor", class = 6, gta5 = 145000, pack = "pack4" },
    { model = "elegy2_gta5", name = "Elegy RH8", maker = "Annis", class = 6, gta5 = 95000, pack = "pack4" },
    { model = "specter_gta5", name = "Specter", maker = "Dewbauchee", class = 6, gta5 = 599000, pack = "pack4" },
    { model = "pfister811_gta5", name = "811", maker = "Pfister", class = 7, gta5 = 1135000, pack = "pack4" },
    { model = "italigtb_gta5", name = "Itali GTB", maker = "Progen", class = 7, gta5 = 1189000, pack = "pack4" },
    { model = "seven70_gta5", name = "Seven-70", maker = "Dewbauchee", class = 6, gta5 = 695000, pack = "pack4" },
    { model = "gp1_gta5", name = "GP1", maker = "Progen", class = 7, gta5 = 1260000, pack = "pack4" },
    { model = "torero_gta5", name = "Torero", maker = "Pegassi", class = 5, gta5 = 998000, pack = "pack4" },
    { model = "taipan_gta5", name = "Taipan", maker = "Cheval", class = 7, gta5 = 1980000, pack = "pack4" },
    { model = "tigon_gta5", name = "Tigon", maker = "Lampadati", class = 7, gta5 = 2310000, pack = "pack4" },
    { model = "ignus_gta5", name = "Ignus", maker = "Pegassi", class = 7, gta5 = 2765000, pack = "pack4" },
    { model = "zeno_gta5", name = "Zeno", maker = "Överflöd", class = 7, gta5 = 2820000, pack = "pack4" },
    { model = "s80_gta5", name = "S80RR", maker = "Annis", class = 7, gta5 = 2575000, pack = "pack4" },
    { model = "schlagen_gta5", name = "Schlagen GT", maker = "Benefactor", class = 6, gta5 = 1300000, pack = "pack4" },
    { model = "turismo2_gta5", name = "Turismo Classic", maker = "Grotti", class = 5, price = 290000, pack = "pack4" },

    { model = "zr350_gta5", name = "ZR350", maker = "Annis", class = 6, gta5 = 1615000, pack = "pack5", retired = true },
    { model = "rt3000_gta5", name = "RT3000", maker = "Dinka", class = 6, gta5 = 1715000, pack = "pack5" },
    { model = "corsita_gta5", name = "Corsita", maker = "Lampadati", class = 6, gta5 = 1795000, pack = "pack5" },
    { model = "sm722_gta5", name = "SM722", maker = "Benefactor", class = 6, gta5 = 2115000, pack = "pack5" },

    { model = "champion_gta5", name = "Champion", maker = "Dewbauchee", class = 7, gta5 = 2995000, pack = "pack5" },
    { model = "coquette6_gta5", name = "Coquette D5", maker = "Invetero", class = 6, gta5 = 1500000, pack = "pack5" },
    { model = "coquette3_gta5", name = "Coquette BlackFin", maker = "Invetero", class = 4, price = 160000, pack = "pack5" },
    { model = "monroe_gta5", name = "Monroe", maker = "Pegassi", class = 5, price = 240000, pack = "pack5" },
    { model = "stinger_gta5", name = "Stinger", maker = "Grotti", class = 5, gta5 = 850000, pack = "pack5" },
    { model = "casco_gta5", name = "Casco", maker = "Lampadati", class = 5, gta5 = 904400, pack = "pack5" },

    { model = "euros_gta5", name = "Euros", maker = "Annis", class = 6, gta5 = 1800000, pack = "pack6" },
    { model = "calico_gta5", name = "Calico GTF", maker = "Karin", class = 6, gta5 = 1995000, pack = "pack6" },
    { model = "locust_gta5", name = "Locust", maker = "Ocelot", class = 6, gta5 = 1625000, pack = "pack6" },

    { model = "sandking_gta5", name = "Sandking XL", maker = "Vapid", class = 9, gta5 = 45000, pack = "pack7" },
    { model = "trophytruck_gta5", name = "Trophy Truck", maker = "Vapid", class = 9, gta5 = 550000, pack = "pack7" },
    { model = "caracara2_gta5", name = "Caracara 4x4", maker = "Vapid", class = 9, gta5 = 875000, pack = "pack7" },
    { model = "everon_gta5", name = "Everon", maker = "Karin", class = 9, gta5 = 1475000, pack = "pack7" },
    { model = "bodhi2_gta5", name = "Bodhi", maker = "Canis", class = 9, gta5 = 25000, pack = "pack7" },
    { model = "mesa3_gta5", name = "Merryweather Mesa", maker = "Canis", class = 9, gta5 = 87000, pack = "pack7" },
    { model = "kalahari_gta5", name = "Kalahari", maker = "Canis", class = 9, gta5 = 40000, pack = "pack7" },
    { model = "brawler_gta5", name = "Brawler", maker = "Coil", class = 9, gta5 = 715000, pack = "pack7" },
    { model = "rancherxl_gta5", name = "Rancher XL", maker = "Declasse", class = 9, gta5 = 20000, pack = "pack7" },
    { model = "sadler_gta5", name = "Sadler", maker = "Vapid", class = 9, gta5 = 35000, pack = "pack7" },
    { model = "yosemite3_gta5", name = "Yosemite Rancher", maker = "Declasse", class = 9, gta5 = 700000, pack = "pack7" },
    { model = "baller_gta5", name = "Baller", maker = "Gallivanter", class = 2, gta5 = 90000, pack = "pack7" },
    { model = "cavalcade_gta5", name = "Cavalcade", maker = "Albany", class = 2, gta5 = 60000, pack = "pack7" },
    { model = "novak_gta5", name = "Novak", maker = "Lampadati", class = 2, gta5 = 608000, pack = "pack7" },
    { model = "rebla_gta5", name = "Rebla GTS", maker = "Übermacht", class = 2, gta5 = 1175000, pack = "pack7" },
    { model = "windsor_gta5", name = "Windsor", maker = "Enus", class = 3, gta5 = 845000, pack = "pack7" },
    { model = "sabregt_gta5", name = "Sabre Turbo", maker = "Declasse", class = 4, price = 45000, pack = "pack7" },
    { model = "voodoo_gta5", name = "Voodoo", maker = "Declasse", class = 4, price = 42000, pack = "pack7" },
    { model = "stalion_gta5", name = "Stallion", maker = "Declasse", class = 4, gta5 = 71000, pack = "pack7" },
    { model = "btype_gta5", name = "Roosevelt", maker = "Albany", class = 5, price = 270000, pack = "pack7" },

    { model = "vigilante_gta5", name = "Vigilante", maker = "Grotti", class = 7, gta5 = 3750000, pack = "vigilante" },
}

-- Rounds a price the way a dealer writes one.
local function dealer_round(dollars: number): number
    local step = if dollars >= 1000000 then 10000 elseif dollars >= 100000 then 5000 else 500
    return math.floor(dollars / step + 0.5) * step
end

-- Puts a price on every car: its place in its class (by the logarithm of its GTA 5 price,
-- so one very dear car does not squash the rest) mapped onto the class's band.
function Catalog.price_all()
    local low, high = {}, {}
    for _, car in Catalog.CARS do
        if car.gta5 then
            local v = math.log(car.gta5)
            low[car.class] = math.min(low[car.class] or v, v)
            high[car.class] = math.max(high[car.class] or v, v)
        end
    end
    for _, car in Catalog.CARS do
        if car.gta5 then
            local band = Catalog.CLASS_PRICES[car.class] or { 100000, 500000 }
            local span = high[car.class] - low[car.class]
            local part = if span > 0 then (math.log(car.gta5) - low[car.class]) / span else 0.5
            car.price = dealer_round(band[1] + (band[2] - band[1]) * part)
        end
        car.fee = math.max(Catalog.FEE_LEAST, math.floor(car.price * Catalog.FEE_PART / 50 + 0.5) * 50)
        -- BuckMe takes no more than this in one purchase: no car costs more, delivery included
        if car.price + car.fee > Catalog.MOST then
            car.price = Catalog.MOST - car.fee
        end
    end
end

-- The car of a model name, nil when the catalogue no longer has it.
function Catalog.find(model: string): any
    for _, car in Catalog.CARS do
        if car.model == model then
            return car
        end
    end
    return nil
end

function Catalog.bring_fee(model: string): number
    local car = Catalog.find(model)
    local fee = if car then math.floor(car.price * Catalog.BRING_PART / 50 + 0.5) * 50 else 0
    return math.clamp(fee, Catalog.BRING_LEAST, Catalog.BRING_MOST)
end

function Catalog.class_name(id: number): string
    for _, c in Catalog.CLASSES do
        if c.id == id then
            return c.name
        end
    end
    return "Other"
end

function Catalog.pack_name(id: string): string
    return Catalog.PACKS[id] or id
end

-- "1284500" -> "$1,284,500"
function Catalog.money(dollars: number): string
    local digits = tostring(math.floor(math.abs(dollars)))
    local out = ""
    while #digits > 3 do
        out = "," .. string.sub(digits, -3) .. out
        digits = string.sub(digits, 1, -4)
    end
    return (if dollars < 0 then "-$" else "$") .. digits .. out
end

Catalog.price_all()

return Catalog
