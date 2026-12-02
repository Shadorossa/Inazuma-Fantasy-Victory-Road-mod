-- lua_patch.scope: lazy

-- VRFW.card_skin_menu: the skin screen of a card (docs/framework/card-skins.md «The skin screen»; the screen
-- vrfw_card_skin_menu, Interface/Menus/card_skin): the card's own look and every skin it can wear, a skin it lacks
-- locked with its token cost, the card in the look under the cursor; picking a skin it lacks asks to unlock it with
-- tokens. Only commands of Characters/Bank/Scripts/card_skin.lua; no rule or number lives here.
if VRFW.card_skin_menu == nil then
  local Cmd = VRFW.commands
  local M = {}
  --- Advanced: Namespace of the card skin panel: open(handle) runs it inside the caller's coroutine.
  VRFW.card_skin_menu = M

  --- Advanced: The input command of the action that opens the panel (Interface/Menus/Inputs/card_skin.toml: VRFW.CardSkin.Open).
  M.OPEN_COMMAND = "CMD_VRFW_CARD_SKIN"

  --- Advanced: The game's key tag of the open action: a text that draws the bound key for the player's device.
  function M.glyph()
    return "<" .. M.OPEN_COMMAND .. ">"
  end

  -- The card each screen of this VM said it shows ([menu] = handle), and the screens whose input is off ([menu] = true).
  local shows, input_off = {}, {}

  -- What the open key does for screen `menu` now: its card while its input is on, nothing (0) while it lent its input
  -- to a menu or list over it (a move picker that reads SELECT itself).
  local function publish(menu)
    local handle = input_off[menu] and 0 or (shows[menu] or 0)
    VRFW.host.command(Cmd.VRFW_CARD_SKIN_SHOWN_SET, menu, handle)
  end

  --- Advanced: Says that screen `menu` (its hash) shows owned card `handle` (0 = none): while that screen is up it owns
  --- the open key, which opens the panel for this card instead of the player plate's (a skill table that turns players
  --- with L1 / R1). While the screen's input is off (VRFW.menu_input.set) the key opens nothing: the menu over it owns it.
  function M.show_card(menu, handle)
    shows[menu] = handle or 0
    VRFW.menu_input.on_change("VRFW.card_skin_menu", function(changed, on)
      if shows[changed] ~= nil then
        input_off[changed] = not on
        publish(changed)
      end
    end)
    publish(menu)
  end

  --- Advanced: The screen still up that owns the open key and the card it offers: menu hash, handle (0 = none now, the
  --- key opens nothing); nil when no screen over the plate owns it.
  function M.shown_card()
    local menu, handle = VRFW.host.command(Cmd.VRFW_CARD_SKIN_SHOWN)
    if type(menu) ~= "number" or type(handle) ~= "number" then
      return nil
    end
    if VRFW.host.menu_command(Cmd.IS_EXIST_MENU_OBJECT, menu) ~= true then
      return nil
    end
    return menu, handle
  end

  local T = {
    ORIGINAL = "vrfw_card_skin_original",    -- the card's own look
    CONFIRM = "vrfw_card_skin_confirm",      -- {n} = tokens spent, {item} = the token item's name, {skin} = the look
    DONE = "vrfw_card_skin_done",            -- {skin} = the look unlocked and worn
    NO_TOKENS = "vrfw_card_skin_no_tokens",  -- {n} = tokens one unlock takes, {item} = the token item's name
    FAILED = "vrfw_card_skin_failed",
  }

  -- The logger is made at the first line logged: the library load only defines (library_guard G20).
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW card skins")
    logger(...)
  end

  local function text(id, values)
    local s = VRFW.host.command(Cmd.TEXT_GET, VRFW.crc32(id))
    s = type(s) == "string" and s or id
    for key, value in pairs(values or {}) do
      s = s:gsub("{" .. key .. "}", function() return tostring(value) end)
    end
    return s
  end

  -- Unlocks skin `skin` (a row of CMND_VRFW_CARD_SKIN_LIST) of card `handle` with its tokens and wears it: asks first,
  -- takes the tokens, gives them back when the unlock is refused. True when the skin was unlocked.
  local function buy(handle, skin, item, cost)
    -- the token item's own name (each skin file names its own item)
    local name = tostring(VRFW.host.command(Cmd.ITEM_PARAM, item, 0) or "")
    if VRFW.recruit.items(item) < cost then
      VRFW.question.notice(text(T.NO_TOKENS, {n = cost, item = name}))
      return false
    end
    if not VRFW.question.ask(text(T.CONFIRM, {n = cost, item = name, skin = skin.name})) then return false end
    local paid, why = VRFW.recruit.charge(item, cost)
    if not paid then
      log("token not taken:", tostring(why))
      VRFW.question.notice(text(T.FAILED))
      return false
    end
    local unlocked = VRFW.host.command(Cmd.VRFW_CARD_SKIN_USE_TOKEN, handle, skin.key)
    if unlocked ~= true then
      VRFW.recruit.give(item, cost)
      log("unlock refused, tokens given back:", tostring(unlocked))
      VRFW.question.notice(text(T.FAILED))
      return false
    end
    VRFW.host.command(Cmd.VRFW_CARD_SKIN_WEAR, handle, skin.key)
    VRFW.question.notice(text(T.DONE, {skin = skin.name}))
    log("unlocked and worn:", skin.key)
    return true
  end

  -- The rarity banner of rarity value `look` (the game's rarity title): { atlas, sprite, width, height }; nil for none.
  local function banner_of(look)
    local atlas, sprite, width, height = VRFW.card_style.look_title(look)
    if atlas == nil then return nil end
    return {atlas = atlas, sprite = sprite, width = width, height = height}
  end

  -- The row of skin `skin` (a row of CMND_VRFW_CARD_SKIN_LIST) of card `handle`: one it has, or one tokens unlock
  -- (locked, with its token item and count); nil for a prize-only skin it lacks.
  local function skin_row(handle, skin)
    local row = {name = tostring(skin.name), banner = banner_of(skin.look), look = skin.look,
      frame = VRFW.card_style.look_frame(handle, skin.look) or 0, worn = skin.worn == true}
    if skin.unlocked then
      row.act = {wear = skin.key}
      return row
    end
    if not skin.token then return nil end
    local item, cost = VRFW.host.command(Cmd.VRFW_CARD_SKIN_TOKEN_PRICE, skin.key)
    if type(item) ~= "number" then return nil end
    cost = VRFW.recruit.price(tonumber(cost) or 1)   -- the framework's price: «x0» while prices are free
    row.locked, row.cost = true, {count = cost, item = item}
    row.act = {buy = skin, item = item, cost = cost}
    return row
  end

  --- Advanced: The rows of the skin screen of owned card `handle`: «Original» (the card's own look, the banner of his
  --- own rarity), then every skin he can wear in the skins' order (lowest first), each { name, banner = { atlas,
  --- sprite, width, height } or nil, look (the rarity value the big card is drawn in, VRFW.card_style.in_look; false =
  --- his own look), frame (the card frame of that look), worn, locked, cost = { count, item }, act }; answers the rows
  --- and the worn row, or nil when no skin is declared for him. Call only from a menu callback.
  function M.rows(handle)
    local skins = VRFW.host.command(Cmd.VRFW_CARD_SKIN_LIST, handle)
    if type(skins) ~= "table" or #skins == 0 then
      return nil
    end
    local rows, worn = {}, 1
    rows[1] = {name = text(T.ORIGINAL), banner = banner_of(VRFW.card_style.card_rarity(handle)), look = false,
      frame = VRFW.card_style.look_frame(handle, nil) or 0, act = {wear = ""}, worn = true}
    for i = #skins, 1, -1 do
      local row = skin_row(handle, skins[i])
      if row ~= nil then
        rows[#rows + 1] = row
        if row.worn then
          rows[1].worn, worn = false, #rows
        end
      end
    end
    return rows, worn
  end

  -- Opens the skin screen for card `handle` and waits until it closes; answers the row picked, or nil (Back, or the
  -- screen never came up).
  local function pick(handle, count)
    local L = VRFW.host.command(Cmd.VRFW_CARD_SKIN_MENU)
    if type(L) ~= "table" or type(L.menu) ~= "string" then
      log("open: [config.card_skin_menu] is not served")
      return nil
    end
    local menu, result = VRFW.crc32(L.menu), VRFW.crc32(tostring(L.result))
    if VRFW.host.menu_command(Cmd.IS_EXIST_MENU_OBJECT, menu) == true then
      log("open: the skin screen is already up")
      return nil
    end
    VRFW.param.clear(result)
    VRFW.param.replace(VRFW.crc32(tostring(L.card_param)), handle)
    VRFW.host.command(Cmd.OPEN_MENU_OBJECT, menu)
    local opened = VRFW.menu_over.wait(menu)
    local picked = math.floor(tonumber(VRFW.param.take(result)) or 0)
    log("screen", opened and "closed" or "never came up", "pick", picked)
    if not opened or picked < 1 or picked > count then
      return nil
    end
    return picked
  end

  --- Advanced: The skin screen of the owned card `handle`: wear one of its looks, or unlock a skin it lacks with tokens. Answers true when the card's look changed. Call only from a menu coroutine (OnInit, Step or another callback).
  function M.open(handle)
    if coroutine.running() == nil then
      log("open: not in a coroutine")
      return false
    end
    local rows, worn = M.rows(handle)
    if rows == nil then
      return false
    end
    local picked = pick(handle, #rows)
    local act = picked and rows[picked].act or nil
    if act == nil then return false end
    if act.buy ~= nil then return buy(handle, act.buy, act.item, act.cost) end
    if picked == worn then return false end
    local done = VRFW.host.command(Cmd.VRFW_CARD_SKIN_WEAR, handle, act.wear)
    if done ~= true then
      log("wear refused:", tostring(done))
      VRFW.question.notice(text(T.FAILED))
      return false
    end
    log("worn:", act.wear == "" and "original" or act.wear)
    return true
  end
end
