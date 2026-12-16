-- VRFW vrfw_dual_element_hud
VRFW.dual_element_pitch = 46
VRFW.dual_element_max = 4                -- icons per row (instance 1 + the 3 extra instances)
VRFW.dual_element_enemy_layer = 222949092 --[[soccer01_06_p1_element_icon_enemy]]
VRFW.dual_element_cmd = @crc:CMND_VRFW_TECHNIQUE_ELEMENTS@
VRFW.dual_element_wheel_cmd = @crc:CMND_VRFW_ELEMENT_WHEEL@

-- the move's elements for this executor (a list of 2-4), nil = no dual element (retail)
function VRFW.dual_element_list(chara, skill)
  if chara == nil or skill == nil or skill == 0 then
    return nil
  end
  local n, e1, e2, e3, e4 = VRFW.host.command(VRFW.dual_element_cmd, chara, skill)
  if type(n) ~= "number" or n < 2 then
    return nil
  end
  local l = {}
  for _, e in ipairs({e1, e2, e3, e4}) do
    if #l < n and #l < VRFW.dual_element_max and type(e) == "number" and e > 0 then
      l[#l + 1] = e
    end
  end
  if #l < 2 then
    return nil
  end
  return l
end

-- the move's table element (retail CMND_GET_SOCCER_SKILL_INFO, field 7) as a one-element list
local function dual_element_table(skill)
  if skill == nil or skill == 0 then
    return {}
  end
  local _, e = VRFW.host.command(@crc:CMND_GET_SOCCER_SKILL_INFO@, skill, 7)
  if type(e) == "number" and e > 0 then
    return {e}
  end
  return {}
end

local function dual_element_set_icon(layer, index, e)
  local icon = 0
  if type(GetElementIcon) == "function" then
    local ok, v = pcall(GetElementIcon, e)
    if ok and v ~= nil then
      icon = v
    end
  end
  if icon == 0 then
    return
  end
  VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, VRFW.crc32("#/menu/200_icon/15_icon_common/<LG>/icon_common.g4tx"), icon, @crc:icon_type_dmy02@, 0, index)
end

-- Place one instance at row position k (0-based, left to right) of n, retail size, same y.
local function dual_element_place(layer, index, k, n)
  local x = (k - (n - 1)) * VRFW.dual_element_pitch
  if layer ~= VRFW.dual_element_enemy_layer then
    x = k * VRFW.dual_element_pitch
  end
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, x, 0, 0, index)
end

local function dual_element_reset(layer, index)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, 0, 0, 0, index)
end

local dual_element_prev_icon = SetupVsElementIconLayerMenu
function SetupVsElementIconLayerMenu(a1, a2, a3, a4, a5, ...)
  local extra = type(a2) == "number" and a2 >= 2
  local l
  if extra or a3 == 1 then
    local ok, v = pcall(VRFW.dual_element_list, a4, a5)
    if ok then
      l = v
    end
  end
  local r = {n = 0}
  if type(dual_element_prev_icon) == "function" then
    if extra and l ~= nil and a2 <= #l then
      -- An extra icon of a dual move.
      r = table.pack(dual_element_prev_icon(a1, a2, 1, a4, a5, ...))
    else
      r = table.pack(dual_element_prev_icon(a1, a2, a3, a4, a5, ...))
    end
  end
  pcall(function()
    if extra then
      if l == nil or a2 > #l then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
        return
      end
      -- instances 2..n = row positions 0..n-2 (elements 1..n-1)
      dual_element_set_icon(a1, a2, l[a2 - 1])
      dual_element_place(a1, a2, a2 - 2, #l)
      return
    end
    if a3 ~= 1 then
      return -- type 0 = the character's element icon
    end
    if l == nil then
      dual_element_reset(a1, a2)
      return
    end
    dual_element_set_icon(a1, a2, l[#l])
    dual_element_place(a1, a2, #l - 1, #l)
  end)
  return table.unpack(r, 1, r.n)
end

local dual_element_prev_arrow = UpdateVsElementIconCompatibilityArrow
function UpdateVsElementIconCompatibilityArrow(a1, a2, a3, a4, a5, a6, a7, ...)
  local r = {n = 0}
  if type(dual_element_prev_arrow) == "function" then
    r = table.pack(dual_element_prev_arrow(a1, a2, a3, a4, a5, a6, a7, ...))
  end
  pcall(function()
    if type(a2) == "number" and a2 >= 2 then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
      return -- the extra icons' arrows: never shown
    end
    if a3 ~= 1 then
      return -- the characters' arrow: retail
    end
    local mine = VRFW.dual_element_list(a4, a5)
    local theirs = VRFW.dual_element_list(a6, a7)
    if mine == nil and theirs == nil then
      return
    end
    mine = mine or dual_element_table(a5)
    theirs = theirs or dual_element_table(a7)
    local flag = VRFW.host.command(VRFW.dual_element_wheel_cmd, mine[1] or 0, mine[2] or 0, mine[3] or 0, mine[4] or 0, theirs[1] or 0, theirs[2] or 0, theirs[3] or 0, theirs[4] or 0)
    if type(flag) == "number" then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, flag == 1)
    end
  end)
  return table.unpack(r, 1, r.n)
end
