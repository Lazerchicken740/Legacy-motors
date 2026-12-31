-- Legacy Motors (from Sahara Flex): the phone in the player's hand. Finds it, puts the app on its screen
-- in place of the game's home screen, and keeps the buttons from the game
-- meanwhile. Call everything here from the tick.

local Draw = (function(): any local ok, m = pcall(require, "@/legacymotors_udj_ui_kit_draw"); return if ok then m else require("legacymotors_udj_ui_kit_draw") end)()

local Phone = {}

local SCREEN_W, SCREEN_H = 690, 1206 -- pixels, the shape of the phone's screen
local LAYER = 28 -- the kind of render target the phone takes
local TOKEN = vise.joaat("legacymotors")

-- Every game action that the menu buttons stand for: up, down, left, right,
-- accept, back, X, Y, LB and RB, each in the game menu, script and frontend sets.
local MENU_ACTIONS = {
    0x911CB09E, 0x0DC15ADD, 0x6319DB71, 0x4403F97F, 0xB1DA5574, 0x05CA7C52,
    0xAD7FCC5B, 0x1AF81D9E, 0xA65EBAB4, 0x65F9EC5B, 0x82A9B758, 0xDEB34313,
    0x43DBF61F, 0x37933367, 0xC7B5340A, 0x308588E6, 0x22A3B800, 0x156F7119,
    0xFBD7B3E6, 0xA4DB0458, 0x6DB8C62F, 0xD596CFB0, 0x771D6E13, 0x7C0162C0,
    0xCBD5B26E, 0xE624C062, 0xE885EF16, 0x110AD1D2, 0x91E9231C, 0x17BEC168,
}

local screen: { entity: any, id: number, previous: number, default: number }? = nil
local BACK_ACTIONS = { 0x308588E6, 0x22A3B800, 0x156F7119 } -- back, in the same three sets

local muted_tile: number? = nil
local first_slot: number? = nil
local said: { [string]: boolean } = {}

local function log_once(message: string)
    if not said[message] then
        said[message] = true
        vise.log("[Legacy Motors] " .. message)
    end
end

local function call(native: string, signature: string, ...: any): (boolean, any)
    return pcall(vise.native.call, native, signature, ...)
end

local function ask(native: string, signature: string, ...: any): any
    local ok, answer = call(native, signature, ...)
    return if ok then answer else nil
end

local function bridge(name: string, ...: any): any
    local gameui = (vise :: any).gameui
    local api = if type(gameui) == "table" then gameui.phone else nil
    if type(api) ~= "table" or type(api[name]) ~= "function" then
        return nil
    end
    local ok, answer = pcall(api[name], ...)
    return if ok then answer else nil
end

-- The phone the player is holding, or nil.
local function held_phone(): any
    local ped = ask("PLAYER::PLAYER_PED_ID", "->h")
    local model = if ped then ask("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED", "h->u32", ped) else nil
    if type(model) ~= "number" or model == 0 then
        return nil
    end
    for _, hand in { "RIGHT", "LEFT" } do
        local held = ask("ENTITY::_GET_ENTITY_ATTACHED_TO_PED_" .. hand .. "_HAND", "h->h", ped)
        if held and vise.native.handle_valid(held) and ask("ENTITY::GET_ENTITY_MODEL", "h->u32", held) == model then
            return held
        end
    end
    return nil
end

-- VISE's is_open covers only the phone's home screen, so the hand counts too.
function Phone.is_out(): boolean
    return bridge("is_open") == true or held_phone() ~= nil
end

-- Whether the phone's own home screen is up (any page of it), with no app over it.
function Phone.on_home(): boolean
    return bridge("is_open") == true and not Phone.taken()
end

-- Whether another mod's app is on the phone's screen now.
function Phone.taken(): boolean
    local state = bridge("screen_state")
    local token = if type(state) == "table" then state.overlay_token else nil
    return type(token) == "number" and token ~= 0 and token ~= TOKEN
end

-- The screen -----------------------------------------------------------------

-- Swaps the phone's picture for one of ours. False until the phone is ready.
function Phone.attach(): boolean
    if screen then
        return true
    end
    local entity = held_phone()
    if entity == nil then
        return false
    end
    local default = ask("HUD::GET_DEFAULT_SCRIPT_RENDERTARGET_RENDER_ID", "->i32")
    local previous = ask("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", entity, 0)
    if type(default) ~= "number" or type(previous) ~= "number" or previous <= 0 then
        return false
    end
    local id = ask("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", SCREEN_W, SCREEN_H, LAYER, false)
    if type(id) ~= "number" or id <= 0 or id == previous then
        return false
    end
    if not call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", entity, 0, id) then
        call("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", id)
        return false
    end
    screen = { entity = entity, id = id, previous = previous, default = default }
    bridge("overlay_set", TOKEN, true, "Legacy Motors") -- tells other mods that the screen is taken
    log_once(string.format("on the phone's screen (target %d in place of %d)", id, previous))
    return true
end

-- Gives the phone its own picture back.
function Phone.detach()
    local s = screen
    if s == nil then
        return
    end
    screen = nil
    if vise.native.handle_valid(s.entity) and ask("ENTITY::DOES_ENTITY_EXIST", "h->b", s.entity) == true then
        call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", s.entity, 0, s.previous)
    end
    call("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", s.id)
    bridge("overlay_set", TOKEN, false)
end

-- Runs `paint(width, height)`, in ui_kit units, with everything it draws going
-- to the phone's screen. False when the phone cannot be drawn on.
function Phone.draw(paint: (number, number) -> ()): boolean
    if not Phone.attach() then
        return false
    end
    local s = screen :: any
    if not call("HUD::SET_TEXT_RENDER_ID", "i32->", s.id) then
        Phone.detach()
        return false
    end
    local real_w, real_h = Draw.state.screen_w, Draw.state.screen_h
    Draw.set_screen(SCREEN_W, SCREEN_H)
    local ok, why = pcall(paint, Draw.width(), Draw.height())
    Draw.set_screen(real_w, real_h)
    call("HUD::SET_TEXT_RENDER_ID", "i32->", s.default) -- whatever happened: other mods draw next
    if not ok then
        error(why, 0)
    end
    return true
end

-- The buttons ----------------------------------------------------------------

local function mute_tile(tile: number?)
    if tile ~= muted_tile then
        if muted_tile then
            bridge("select_watch", muted_tile, false)
        end
        muted_tile = if tile and bridge("select_watch", tile, true) == true then tile else nil
    end
end

-- Keeps this frame's menu buttons from the game, and so from the home screen
-- under the app. `device` is what the player last used. A controller VISE cannot
-- read for itself is left alone: the app could not hear it either.
function Phone.take_buttons(device: string)
    if device == "keyboard" or vise.input.pad_connected() then
        for _, action in MENU_ACTIONS do
            call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, action, false)
        end
    else
        log_once("this controller is not visible to VISE, so the phone hears it too")
    end

    -- Should the home screen move all the same, its tiles must not open.
    local state = bridge("screen_state")
    if type(state) == "table" then
        mute_tile(if (state.focused_tile_id or 0) ~= 0 then state.focused_tile_id else nil)
        first_slot = first_slot or state.focused_slot
        if state.focused_slot ~= first_slot then
            log_once("the phone's home screen still hears the buttons")
        end
    end
end

function Phone.give_buttons_back()
    mute_tile(nil)
    first_slot = nil
end

-- Putting it away ------------------------------------------------------------

local pressing = 0 -- seconds spent on it so far
local home_was_open = false

-- The game's phone state for the player: -1 when it is away, 9 while it is out (seen in
-- the game, build 1.0.2.1). Nil if the game will not say.
local function phone_state(): number?
    local ped = ask("PLAYER::PLAYER_PED_ID", "->h")
    local state = if ped then ask("MOBILE::_GET_MOBILE_PHONE_STATE_FOR_PED", "h->i32", ped) else nil
    return if type(state) == "number" then state else nil
end

-- Presses the phone's own back button, as the player would, until the phone is
-- away. Call every tick for as long as it returns true.
function Phone.put_away(dt: number): boolean
    local home_open = bridge("is_open") == true
    home_was_open = home_was_open or home_open
    local state = phone_state()
    -- Away only once the game says so: the home screen closing can leave it in the hand.
    local away = if state == 9 then false -- out: keep pressing
        elseif state == -1 then not home_open
        else (not Phone.is_out() or (home_was_open and not home_open))
    if away or pressing > 4 then
        vise.log("[Legacy Motors] " .. (if away then "put the phone away" else "the phone would not go away by itself"))
        pressing = 0
        home_was_open = false
        return false
    end
    if pressing % 0.4 < 0.1 then -- short presses with gaps, or it is one long one
        for _, action in BACK_ACTIONS do
            call("PAD::SET_CONTROL_VALUE_NEXT_FRAME", "i32,u32,f32->b", 0, action, 1)
        end
    end
    pressing += dt
    return true
end

-- For the delivery photo (the player asked): the phone comes up in the player's hand, as
-- if they pressed the phone button. True once it is out; call every tick until then.
local PHONE_ACTION = 0x4CF871D0
local raising = 0
function Phone.raise(dt: number): boolean
    if phone_state() == 9 or held_phone() ~= nil then
        raising = 0
        return true
    end
    if raising > 3 then
        log_once("the phone would not come up for the photo")
        return false
    end
    if raising % 0.6 < 0.1 then -- short presses with gaps
        call("PAD::SET_CONTROL_VALUE_NEXT_FRAME", "i32,u32,f32->b", 0, PHONE_ACTION, 1)
    end
    raising += dt
    return false
end

function Phone.stop_raising()
    raising = 0
end

return Phone
