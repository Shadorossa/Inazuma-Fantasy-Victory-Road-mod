-- lua_patch.scope: every (publishes its carrier as globals at load)

BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
BasicQOL.tp_carrier = type(BasicQOL.tp_carrier) == "table" and BasicQOL.tp_carrier or {}

-- Menu commands of a layer's character model (set the character, play a motion, ask whether it is built) and the
-- standing motion (立ち1L) the performer waits in; a table, not main-chunk locals (every menu script holds this file).
BasicQOL.tp_carrier.CARRIER = { SET_CHARA = VRFW.commands.SET_MODEL_CHARA, MOTION = VRFW.commands.MODEL_PLAY_MOTION,
  READY = VRFW.commands.MODEL_COMPLETE,
  STANDING = 2263925137 }   -- a motion clip id of the game data (立ち1L); VRFW names commands and keys, not clips

-- the cross-call "BasicQOL.tp_carrier.carrier" of the preview: set / poll / end a cast model on instance `inst` of
-- `layer`. set: x = the model (chara model id), `open` 1 = the layer instance is opened first (an added layer no group
-- opens), `key` gets 2 at once when the layer has no such instance (its add_layer count), `kit` = the team kit it wears
-- as "<uniform> <shirt number> <look flags>" (the uniform as unsigned decimal, often from 2^31 up; tonumber gives it
-- back exactly; "" = none: a ball or keshin keeps its own look); poll: x = the parameter
-- key that gets 1 (built) or 2 (gave up); end: `open` 1 = the model is cleared and the instance closed again.
-- The kit is one argument: the game's cross-menu call drops a call with more than 8 arguments after menu and name
-- (nie.exe v7.2.1 handler 0xCA5D80), and a set with the kit as three arguments had 9 (owner test train56: no model
-- built, an empty preview).
function BasicQOL.tp_carrier.carrier(op, layer, x, inst, open, key, kit)
  local T = BasicQOL.tp_carrier
  if type(layer) ~= "number" then return false end
  inst = type(inst) == "number" and inst or 0
  T.polls = T.polls or {}
  local slot = tostring(layer) .. ":" .. tostring(inst)
  if op == "set" then
    local n = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, layer)
    if type(n) ~= "number" or inst >= n then
      if type(key) == "number" then VRFW.param.set(key, 2) end
      return true
    end
    if open == 1 then VRFW.host.menu_command(VRFW.commands.OPEN_LAYER, layer, inst) end
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    VRFW.host.menu_command(T.CARRIER.SET_CHARA, layer, inst, x)
    local uniform, number, flags = tostring(kit or ""):match("^(%d+) (%d+) (%d+)$")
    uniform, number, flags = tonumber(uniform), tonumber(number), tonumber(flags)
    if uniform ~= nil and uniform ~= 0 then
      -- the team's kit, as the team dock's model view sets it (SetScnCharaUserBelongTeamKit)
      VRFW.host.menu_command(VRFW.commands.MODEL_KIT, layer, inst, uniform, number or 0, flags or 0, 0)
      VRFW.host.menu_command(VRFW.commands.MODEL_BELONG_KIT, layer, inst, true)
    end
    VRFW.host.menu_command(T.CARRIER.MOTION, layer, inst, T.CARRIER.STANDING, 0, 0)
    VRFW.host.menu_command(VRFW.commands.CHARA_MODEL_CHANGE, layer, inst, 0, 9)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    T.polls[slot] = 0
    return true
  elseif op == "poll" then
    T.polls[slot] = (T.polls[slot] or 0) + 1
    local n = T.polls[slot]
    local ready = VRFW.host.menu_command(T.CARRIER.READY, layer, inst, 0)
    local v = (ready == true and n > 3) and 1 or (n > 600 and 2 or 0)
    if v ~= 0 and type(x) == "number" then
      VRFW.param.set(x, v)
    end
    return true
  elseif op == "end" then
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    if open == 1 then
      VRFW.host.menu_command(T.CARRIER.SET_CHARA, layer, inst, 0, 0)
      VRFW.host.menu_command(VRFW.commands.CLOSE_LAYER, layer, inst)
    end
    T.polls[slot] = nil
    return true
  end
  return false
end

-- the cross-call "BasicQOL.tp_carrier.bars": hides every shown instance of the listed layers of this menu (hide 1) or
-- shows them again. Every instance: a button guide entry is an instance of mainmenu01_07_button_guide (5 in
-- ability_list_menu), so hiding instance 0 left the footer drawn (owner test train32). The listed layers stay hidden
-- until the show: a show or an open of one of them while the preview plays (the screen's own refresh of its page
-- guide and return arrow, owner test train34: both drawn over the cut-in) is turned into a hidden instance, given back
-- at the show if it was meant to be seen.
function BasicQOL.tp_carrier.bars(hide, list)
  local T = BasicQOL.tp_carrier
  if hide == 1 or hide == true then
    T.hidden_bars = T.hidden_bars or {}
    T.guarded = T.guarded or {}
    local seen = {}
    for s in tostring(list or ""):gmatch("[^,]+") do
      local l = tonumber(s)
      local n = l ~= nil and VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, l) or 0
      local before = #T.hidden_bars
      for idx = 0, (type(n) == "number" and n or 0) - 1 do
        if VRFW.host.menu_command(VRFW.commands.IS_LAYER_VISIBLE, l, idx) == true then
          VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, l, idx, false)
          T.hidden_bars[#T.hidden_bars + 1] = {l, idx}
        end
      end
      if l ~= nil then
        T.guarded[l] = true
        seen[#seen + 1] = VRFW.ids.hex_text(l) .. ":" .. tostring(n) .. "/" .. (#T.hidden_bars - before)
      end
    end
    -- TEMP (techpreview7): per listed layer, instances / shown ones hidden
    T.temp_log("TEMP bars hide in", tostring(VRFW.host.stem()), table.concat(seen, ","))
  else
    T.guarded = nil
    if #(T.blocked or {}) > 0 then
      T.temp_log("TEMP bars: shows held back while the preview played", tostring(VRFW.host.stem()), #T.blocked)
    end
    T.blocked = nil
    local b = T.hidden_bars or {}
    T.hidden_bars = nil
    for i = #b, 1, -1 do
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, b[i][1], b[i][2], true)
    end
  end
  return true
end

function BasicQOL.tp_carrier.temp_log(...)
  local T = BasicQOL.tp_carrier
  T.logger = T.logger or VRFW.logger.new("basicqol_tech_preview")
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  T.logger(table.concat(t, " "))
end

-- an instance of a guarded layer the screen wants seen while the preview plays: kept hidden, shown at the end
local function HoldBack(layer, idx)
  local T = BasicQOL.tp_carrier
  T.blocked = T.blocked or {}
  T.blocked[#T.blocked + 1] = {layer, idx}
  for _, e in ipairs(T.hidden_bars or {}) do
    if e[1] == layer and e[2] == idx then return end
  end
  T.hidden_bars = T.hidden_bars or {}
  T.hidden_bars[#T.hidden_bars + 1] = {layer, idx}
end

-- the screen hid an instance of a guarded layer itself: it is not shown at the end
local function Forget(layer, idx)
  local b = BasicQOL.tp_carrier.hidden_bars or {}
  for i = #b, 1, -1 do
    if b[i][1] == layer and b[i][2] == idx then table.remove(b, i) end
  end
end

if BasicQOL.tp_carrier.guard_hooked == nil then
  BasicQOL.tp_carrier.guard_hooked = true
  local OWNER = "BasicQOL.tp_carrier.guard"
  VRFW.host.hook_command(VRFW.commands.SET_LAYER_VISIBLE, function(nxt, id, layer, idx, on, ...)
    local g = BasicQOL.tp_carrier.guarded
    if g ~= nil and g[layer] then
      if on == true then
        HoldBack(layer, type(idx) == "number" and idx or 0)
        return nxt(id, layer, idx, false, ...)
      end
      Forget(layer, type(idx) == "number" and idx or 0)
    end
    return nxt(id, layer, idx, on, ...)
  end, OWNER, {menu = true})
  VRFW.host.hook_command(VRFW.commands.OPEN_LAYER, function(nxt, id, layer, idx, ...)
    local r = table.pack(nxt(id, layer, idx, ...))
    local g = BasicQOL.tp_carrier.guarded
    if g ~= nil and g[layer] then
      local i = type(idx) == "number" and idx or 0
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, i, false)
      HoldBack(layer, i)
    end
    return table.unpack(r, 1, r.n)
  end, OWNER, {menu = true})
end

-- cross-calls reach a function by its global name
rawset(_ENV, "BasicQOL.tp_carrier.carrier", BasicQOL.tp_carrier.carrier)
rawset(_ENV, "BasicQOL.tp_carrier.bars", BasicQOL.tp_carrier.bars)
