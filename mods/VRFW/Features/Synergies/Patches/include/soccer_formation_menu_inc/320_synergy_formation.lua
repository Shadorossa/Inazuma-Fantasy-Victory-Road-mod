-- Internal: Every menu that includes the formation screens (team dock, pre-match lineup, in-match formation) draws a declared synergy's detail with the framework's rows.
-- An include's patch runs before the including menu's `_all` files (002_commands.lua among them), and VRFW.synergy is a
-- lazy library (`_all/030_synergy_rows.lua`) that loads on the first read or write of that member: touching it here
-- loaded the library before VRFW.commands existed (`attempt to index field 'commands'`) and the synergy rows never ran
-- in the team dock. So this file keeps its own state and reads VRFW.synergy only inside the wrappers, at call time.
--- Internal: state of the synergy detail panel in the formation screens (the wrappers this file set, the first error).
VRFW.synergy_formation = VRFW.synergy_formation or {}
local W = VRFW.synergy_formation

local DETAIL = 1473585342                  -- team16_02_synergy_item_detail
-- The include's two draws of this detail, (layer, item, team): the own team's and a viewed team's.
local DRAW = { [1150348853] = true, [2887296767] = true }

-- The rows' extra layers open with the screen and are hidden at every setup until a panel shows them: declared when
-- the host settles (after the `_all` files, before any setup; the library is read only then).
VRFW.host_queue = type(VRFW.host_queue) == "table" and VRFW.host_queue or {}
table.insert(VRFW.host_queue, { "call", function() VRFW.synergy.declare_extras() end })

local function report(e)
  if W.err == nil then
    --- Internal: text of the first error of the synergy formation panel.
    W.err = tostring(e)
    VRFW.logger.new("VRFW synergy formation panel")("error", W.err)
  end
end

local function wrap(name, make)
  local cur = _G[name]
  if type(cur) ~= "function" or cur == W[name] then return end
  W[name] = make(cur)
  _G[name] = W[name]
end

-- The focused synergy button's detail: the game's draw first, then the framework's rows for the item it drew.
wrap("ChangeFocusToSynergyAttachmentButton", function(orig)
  return function(...)
    local item = 0
    local r = table.pack(pcall(VRFW.host.with_function, "funcLuaMenuCommand", function(real)
      return function(cmd, ...)
        local layer, a = ...
        if DRAW[cmd] and layer == DETAIL and type(a) == "number" then item = a end
        return real(cmd, ...)
      end
    end, orig, ...))
    if not r[1] then error(r[2], 0) end
    local S = VRFW.synergy
    if S ~= nil and S.apply_panel ~= nil then
      local ok, e = pcall(S.apply_panel, item)
      if not ok then report(e) end
    end
    return table.unpack(r, 2, r.n)
  end
end)

-- The detail hidden (the focus left the synergy buttons): the rows' extra pieces are turned off.
wrap("UnsetFocusSynergyAttachmentButton", function(orig)
  return function(...)
    local r = table.pack(orig(...))
    local S = VRFW.synergy
    if S ~= nil and S.hide_extras ~= nil then pcall(S.hide_extras) end
    return table.unpack(r, 1, r.n)
  end
end)

-- An instance of the rows' extra layers that is built is placed and shown (every including menu's OnOpenLayer calls this).
wrap("OnOpenLayerFormationCommon", function(orig)
  return function(a1, a2, ...)
    local r = table.pack(orig(a1, a2, ...))
    local S = VRFW.synergy
    if S ~= nil and S.built ~= nil then pcall(S.built, a1, a2) end
    return table.unpack(r, 1, r.n)
  end
end)
