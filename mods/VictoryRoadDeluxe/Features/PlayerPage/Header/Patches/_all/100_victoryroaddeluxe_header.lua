-- lua_patch.scope: lazy

-- The one-row player header: its free strip's pieces, the band colour, the rarity title and the dorsal digits' place.
-- A library: 100_victoryroaddeluxe_header_hooks.lua wraps the game's status plate, layer callbacks and Step in the VMs
-- that draw the header and calls H.plate, H.opened and H.step, so it loads at the header's first use.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.header == nil then
  local H = {}
  VictoryRoadDeluxe.header = H
  H.HOST = "VictoryRoadDeluxe.header"
  -- The header plate layers whose object Features/PlayerPage/Menus/PlayerHeader/header.toml swaps for the one-row header.
  H.LAYERS = {[VRFW.crc32("soccer11_04_formation_chara_status")] = true, [VRFW.crc32("soccer11_04_chara_status")] = true}
  H.SLOT = {x = 1570, x_end = 1682, top = -163, height = 64}   -- the header's free strip (screen px)
  H.GAP = 8                              -- the gap between two pieces (px)
  H.DORSAL = {icon_right = 1856, parent_x = 1920, digit = 24 * 0.85, gap = 4}   -- the kit icon's right edge and one digit's width
  H.DORSAL_NUMBER = VRFW.crc32("_num_back01")       -- the dorsal's number primitive and node
  H.SET_NUMBER = VRFW.commands.PRIM_VALUE   -- (layer, instance, primitive, value)
  H.NODE_POS = VRFW.commands.NODE_POSITION                -- the node position command (layer, inst, node, axis, value)
  H.dorsal = {}                          -- "layer:inst" -> the dorsal set by the plate's last fill
  H.dorsalDigits = {}
  H.dorsalUnseen = false                 -- logged once: a header fill without a dorsal number
  H.items = nil
  H.BAND_HOST = "VictoryRoadDeluxe.header_band"
  H.bandItems = nil
  H.STATUS_TEXTURE = VRFW.crc32("#/menu/00_soccer/soccer11/soccer11_04/<LG>/soccer11_04.g4tx")
  H.STATUS_BAND_SLOT = VRFW.crc32("status_chr_base01_s01")
  H.CHARA = VRFW.commands.CHARA_STATUS   -- (hdl, 12) = the card's rarity
  H.SWAP_SPRITE = VRFW.commands.SET_SPRITE   -- (layer, texture, sprite, slot, 0, inst)
  H.ctx = {}                             -- per piece key: the ctx of its last fill
  H.RARITY_HOST = "VictoryRoadDeluxe.header_rarity"
  H.rarityItems = nil
  H.RARITY_MESH = VRFW.crc32("_player_rarity01")   -- the row's rarity title
  H.MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE   -- (layer, mesh, on, inst)
  H.RARITY_NODE = 1457835367             -- the rarity title's node
  H.NODE_VISIBLE = VRFW.commands.NODE_VISIBLE            -- the node visibility command (layer, node, on, inst)
  H.rarityOff = {}
  H.TITLE_REQUEST = 2881088748           -- the plate's request of its rarity title sprite
  H.SHOW_WHEN_LOADED_ARGUMENT = 6        -- the title request's argument that shows the title once loaded
  H.HIDE_ON_REDRAW_ARGUMENT = 7          -- the title request's argument that hides it while it redraws
  H.TITLE_RARITY_ARGUMENT = 5            -- its argument "rarity" (the sprite is rarity + 1)
  H.TITLE_PAINT = "VictoryRoadDeluxe.header.title"   -- the paint id of a plate's rarity title wait (VRFW.paint.loaded)
  H.titleRarity = {}
  H.titlePending = {}                    -- "layer:inst" -> true while the plate's new title sprite has not loaded yet.

  local function Pack(...)
    return {n = select("#", ...), ...}
  end

  -- the [[entry]] functions of a host in its order (VRFW.menu.entries)
  local function HostItems(host)
    local out = {}
    local M = rawget(VRFW, "menu")
    if type(M) == "table" and type(M.entries) == "function" then
      local ok, list = pcall(M.entries, host)
      if ok and type(list) == "table" then
        for _, e in ipairs(list) do
          if e.kind == "lua" and type(e.value) == "string" and e.value ~= "" then
            out[#out + 1] = {key = e.key or e.value, path = e.value}
          end
        end
      end
    end
    return out
  end

  -- the declared pieces, in the host's order
  function H.read_items()
    if H.items == nil then
      H.items = HostItems(H.HOST)
    end
    return H.items
  end

  -- the declared band colours, in the host's order
  function H.band_items()
    if H.bandItems == nil then
      H.bandItems = HostItems(H.BAND_HOST)
    end
    return H.bandItems
  end

  -- the declared rarity title rules, in the host's order
  function H.rarity_items()
    if H.rarityItems == nil then
      H.rarityItems = HostItems(H.RARITY_HOST)
    end
    return H.rarityItems
  end

  -- the card's rarity (the retail GetCharaStatusRarity when the VM has it)
  local function CardRarity(hdl)
    local f = rawget(_ENV, "GetCharaStatusRarity")
    if type(f) == "function" then
      local ok, r = pcall(f, hdl)
      if ok and type(r) == "number" then
        return r
      end
    end
    local r = VRFW.host.command(H.CHARA, hdl, 12)
    return type(r) == "number" and r or nil
  end

  -- the retail rarity look on a band (a soccer11_04 status plate copy filled with hdl)
  function H.rarity_band(layer, inst, hdl)
    local crc = rawget(_ENV, "CRC32")
    local rarity = type(hdl) == "number" and hdl ~= 0 and CardRarity(hdl) or nil
    if type(crc) ~= "function" or rarity == nil or rarity < 0 then
      return false
    end
    local number = rarity == 8 and 10 or rarity + 1
    local sprite = crc(string.format("status_chr_base01_s%02u", number))
    return (VRFW.host.menu_command(H.SWAP_SPRITE, layer, H.STATUS_TEXTURE, sprite, H.STATUS_BAND_SLOT, 0, inst or 0))
  end

  function H.band_colour(layer, inst, hdl)
    for _, it in ipairs(H.band_items()) do
      local f = VRFW.menu.lua_function(it.path)
      if f ~= nil then
        local ok, painted = pcall(f, layer, inst or 0, hdl)
        if ok and painted then
          return true
        end
      end
    end
    return H.rarity_band(layer, inst, hdl)
  end

  function H.shows_rarity(hdl)
    for _, it in ipairs(H.rarity_items()) do
      local f = VRFW.menu.lua_function(it.path)
      if f ~= nil then
        local ok, shows = pcall(f, hdl)
        if ok and shows == false then
          return false
        end
      end
    end
    return true
  end

  local function TitleOff(layer, inst)
    VRFW.host.menu_command(H.MESH_VISIBLE, layer, H.RARITY_MESH, false, inst)
    VRFW.host.menu_command(H.NODE_VISIBLE, layer, H.RARITY_NODE, false, inst)
  end

  -- A plate whose rarity title is off keeps it off: every script's show of its mesh or node is dropped here (the
  -- retail plate fill shows it again; the layer's setup and open reset it, and H.opened hides it there). Until
  -- 2026-11-29 H.step hid it again every frame in every header VM (audit 2026-11-29 R1).
  local function KeepTitleOff(nxt, id, layer, part, on, inst, ...)
    if on == true and H.rarityOff[tostring(layer) .. ":" .. tostring(inst or 0)] ~= nil
        and ((id == H.MESH_VISIBLE and part == H.RARITY_MESH) or (id == H.NODE_VISIBLE and part == H.RARITY_NODE)) then
      return nil
    end
    return nxt(id, layer, part, on, inst, ...)
  end
  VRFW.host.hook_command({H.MESH_VISIBLE, H.NODE_VISIBLE}, KeepTitleOff, H.HOST .. ".rarity_title", {menu = true})

  local function RarityTitle(layer, inst, shows)
    local key = tostring(layer) .. ":" .. tostring(inst)
    if shows then
      H.rarityOff[key] = nil
      VRFW.host.menu_command(H.NODE_VISIBLE, layer, H.RARITY_NODE, true, inst)
      return
    end
    H.rarityOff[key] = {layer, inst}
    TitleOff(layer, inst)
  end

  function H.opened(layer, inst)
    if not H.LAYERS[layer] then
      return
    end
    inst = inst or 0
    local key = tostring(layer) .. ":" .. tostring(inst)
    H.rarityOff[key] = {layer, inst}
    H.titleRarity[key] = nil
    H.titlePending[key] = nil
    VRFW.paint.unload(layer, inst, H.TITLE_PAINT)
    H.dorsal[key] = nil
    H.dorsalDigits[key] = nil
    TitleOff(layer, inst)
  end

  -- the dorsal's number node placed for the digits of the number the fill set (only when the count changes)
  local function PlaceDorsal(layer, inst)
    local key = tostring(layer) .. ":" .. tostring(inst)
    local value = H.dorsal[key]
    if type(value) ~= "number" then
      if not H.dorsalUnseen then
        H.dorsalUnseen = true
        VRFW.host.command(VRFW.commands.VRFW_LOG, "VictoryRoadDeluxe.header", "no dorsal number in the plate fill")
      end
      return
    end
    local digits, rest = 1, math.floor(math.abs(value))
    while rest >= 10 do
      rest = math.floor(rest / 10)
      digits = digits + 1
    end
    if H.dorsalDigits[key] == digits then
      return
    end
    H.dorsalDigits[key] = digits
    local D = H.DORSAL
    VRFW.host.menu_command(H.NODE_POS, layer, inst, H.DORSAL_NUMBER, 0,
      D.icon_right + D.gap + digits * D.digit - D.parent_x)
  end

  -- The plate's new rarity title sprite is in: the title shows.
  local function ShowTitle(layer, inst)
    H.titlePending[tostring(layer) .. ":" .. tostring(inst)] = nil
    VRFW.host.menu_command(H.NODE_VISIBLE, layer, H.RARITY_NODE, true, inst)
    VRFW.host.menu_command(H.MESH_VISIBLE, layer, H.RARITY_MESH, true, inst)
  end

  function H.fill(layer, inst, hdl, shows)
    if not H.LAYERS[layer] then
      return
    end
    if shows == nil then
      shows = H.shows_rarity(hdl)
    end
    RarityTitle(layer, inst or 0, shows)
    PlaceDorsal(layer, inst or 0)
    local x = H.SLOT.x
    for _, it in ipairs(H.read_items()) do
      local f = VRFW.menu.lua_function(it.path)
      if f ~= nil then
        local c = H.ctx[it.key] or {}
        H.ctx[it.key] = c
        c.key, c.layer, c.inst, c.hdl = it.key, layer, inst or 0, hdl
        c.x, c.top, c.height, c.room = x, H.SLOT.top, H.SLOT.height, H.SLOT.x_end - x
        local ok, w = pcall(f, "fill", c)
        if ok and type(w) == "number" and w > 0 then
          x = x + w + H.GAP
        end
      end
    end
  end

  -- At the start of the script's OnInit (the hooks file): each piece declares what it needs before the screen sets up
  -- its layers (fn("declare"): the PE block's layers hidden at their setup, Features/Energy/PlayerHeader/
  -- Patches/100_pe_plate.lua).
  function H.declare()
    for _, it in ipairs(H.read_items()) do
      local f = VRFW.menu.lua_function(it.path)
      if f ~= nil then
        pcall(f, "declare", {key = it.key})
      end
    end
  end

  function H.step()
    if H.items == nil then
      return
    end
    for _, it in ipairs(H.items) do
      local c = H.ctx[it.key]
      if c ~= nil then
        local f = VRFW.menu.lua_function(it.path)
        if f ~= nil then
          pcall(f, "step", c)
        end
      end
    end
  end

  -- The plate fill's menu command hook: the rarity title waits until its sprite is drawn, and the dorsal number is kept.
  local function HeaderFillHook(layer, inst, shows)
    local key = tostring(layer) .. ":" .. tostring(inst)
    return function(command, id, ...)
      if id == H.TITLE_REQUEST and select(3, ...) == H.RARITY_MESH then
        local args = Pack(...)
        local rarity = args[H.TITLE_RARITY_ARGUMENT]
        local changed = H.titleRarity[key] == nil or H.titleRarity[key] ~= rarity
        H.titleRarity[key] = rarity
        if not shows then
          H.titlePending[key] = nil
          VRFW.paint.unload(layer, inst, H.TITLE_PAINT)
        elseif changed or H.titlePending[key] ~= nil then
          H.titlePending[key] = true
        else
          return command(id, ...)
        end
        if args.n < H.HIDE_ON_REDRAW_ARGUMENT then
          args.n = H.HIDE_ON_REDRAW_ARGUMENT
        end
        if args[H.HIDE_ON_REDRAW_ARGUMENT] == nil then
          args[H.HIDE_ON_REDRAW_ARGUMENT] = true
        end
        args[H.SHOW_WHEN_LOADED_ARGUMENT] = false
        local r = Pack(command(id, table.unpack(args, 1, args.n)))
        -- The title shows once its sprite is in (no Lua runs meanwhile); a plate not set up yet shows it at once.
        if H.titlePending[key] ~= nil and not VRFW.paint.loaded(layer, inst, H.TITLE_PAINT, ShowTitle) then
          ShowTitle(layer, inst)
        end
        return table.unpack(r, 1, r.n)
      end
      if id == H.MESH_VISIBLE and select(2, ...) == H.RARITY_MESH and select(3, ...) == true
          and H.titlePending[key] ~= nil then
        return nil
      end
      if id == H.SET_NUMBER and select(3, ...) == H.DORSAL_NUMBER then
        H.dorsal[key] = select(4, ...)
      end
      return command(id, ...)
    end
  end

  local function HeaderTitleDecision(layer, hdl)
    if not H.LAYERS[layer] then
      return nil
    end
    return H.shows_rarity(hdl)
  end

  --- Internal: The game's status plate fill `game_plate`(a1, a2, a3, ...) with the header's commands, then the header's
  --- own fill (100_victoryroaddeluxe_header_hooks.lua wraps the game function with it).
  function H.plate(game_plate, a1, a2, a3, ...)
    local okDecision, shows = pcall(HeaderTitleDecision, a1 or 0, a3)
    if not okDecision then
      shows = nil
    end
    local overrides = {}
    -- the decision first, so KeepTitleOff lets this fill's own show through (or drops it) as decided
    local key = tostring(a1 or 0) .. ":" .. tostring(a2 or 0)
    if shows == true then
      H.rarityOff[key] = nil
    elseif shows == false then
      H.rarityOff[key] = {a1 or 0, a2 or 0}
    end
    if shows ~= nil then
      local hook = HeaderFillHook(a1 or 0, a2 or 0, shows)
      overrides.menu = {[H.TITLE_REQUEST] = hook, [H.MESH_VISIBLE] = hook, [H.SET_NUMBER] = hook}
    end
    local r = Pack(VRFW.host.with_commands(overrides, game_plate, a1, a2, a3, ...))
    pcall(H.fill, a1 or 0, a2 or 0, a3, shows)
    return table.unpack(r, 1, r.n)
  end
end
