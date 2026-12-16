-- The match HUD's fourth tactic plate (docs/framework/fourth-tactic.md). The retail command menu draws plate 3 as the
-- super tactic: SetupTacticsCmdInfo gives index 3 the super base and no tactic icon, and the tactics screen guide asks
-- IsSuperTacticsIndex(3) for the team-buff atlas. While the match plays four special tactics (CMND_VRFW_FOURTH_TACTIC)
-- plate 3 is drawn as the plates 0..2: the special base, the tactic icon, the special tactic atlas on the guide.
VRFW.fourth_tactic_hud = VRFW.fourth_tactic_hud or {}
do
  local C = {
    STATE = VRFW.commands.VRFW_FOURTH_TACTIC,                     -- () -> plays, usable
    SPRITE = VRFW.commands.SET_SPRITE,                            -- (layer, atlas, sprite, mesh, 0, instance)
    NODE = VRFW.commands.NODE_VISIBLE,                            -- (layer, node, visible, instance)
    MESH = VRFW.commands.SET_MESH_VISIBLE,                        -- (layer, mesh, visible, instance)
    PLATE = VRFW.crc32("soccer08_12_cmd_act_tactics_cmd"),        -- the tactic plates (instance = slot)
    GUIDE = VRFW.crc32("soccer08_14_tactics_screen_guide"),       -- the tactics screen guide
    PLATE_ATLAS = VRFW.crc32("#/menu/00_soccer/soccer08/soccer08_12/<LG>/soccer08_12.g4tx"),
    ICON_ATLAS = VRFW.crc32("#/menu/200_icon/13_icon_tactics/icon_tactics.g4tx"),
    BASE = VRFW.crc32("cmd_base_t01"),                            -- the plate base mesh and its special sprite
    SUPER_POS = VRFW.crc32("_pos_base03"),                        -- the super tactic's base node
    ICON_NODE = VRFW.crc32("_icon_tactics_dmy01"),
    ICON_MESH = VRFW.crc32("icon_tactics_dmy01"),
    GUIDE_POS = VRFW.crc32("_pos_sp_tactics01"),                  -- the guide's place of index 3
    -- the super tactic's own art round that place: the gold plate with its shade and the two pulsing rings
    GUIDE_SUPER_ART = {
      VRFW.crc32("_tactics_base01"), VRFW.crc32("_tactics_sp_guide_base01"),
      VRFW.crc32("_tactics_guide_eff01"), VRFW.crc32("_tactics_guide_eff02"),
    },
  }
  local M = VRFW.fourth_tactic_hud
  local cache = { tactic = nil, plays = false, drawn = false, super_drawn = false }   -- drawn: slot 3 holds a tactic with an icon

  -- Whether this match plays four special tactics, asked again when plate 3 shows another tactic.
  local function plays(tactic)
    if cache.tactic ~= tactic then
      local on = VRFW.host.command(C.STATE)
      cache.tactic, cache.plays = tactic, on == true
    end
    return cache.plays
  end

  local is_super = IsSuperTacticsIndex
  if type(is_super) == "function" and M.is_super ~= is_super then
    --- Internal: wrapped IsSuperTacticsIndex(index): index 3 is no super tactic while the match plays four tactics.
    M.is_super = function(index)
      if index == 3 and cache.plays then
        return false
      end
      return is_super(index)
    end
    IsSuperTacticsIndex = M.is_super
  end

  local guide = SetupTacticsScreenGuide
  if type(guide) == "function" and M.guide ~= guide then
    --- Internal: wrapped SetupTacticsScreenGuide(index): the fourth tactic's icon sits in the guide's index-3 place,
    --- without the super tactic's gold plate and rings; a slot without a tactic or an icon leaves the place hidden (its
    --- quad would show the layout's blank picture).
    M.guide = function(index, ...)
      local r = table.pack(guide(index, ...))
      if index == 3 then
        if cache.plays then
          VRFW.host.menu_command(C.NODE, C.GUIDE, C.GUIDE_POS, cache.drawn, 0)
        end
        for _, mesh in ipairs(C.GUIDE_SUPER_ART) do
          VRFW.host.menu_command(C.MESH, C.GUIDE, mesh, cache.super_drawn, 0)
        end
      end
      return table.unpack(r, 1, r.n)
    end
    SetupTacticsScreenGuide = M.guide
  end

  local setup = SetupTacticsCmdInfo
  if type(setup) == "function" and M.setup ~= setup then
    --- Internal: wrapped SetupTacticsCmdInfo(index, tactic, name, icon, state, guide mode, …): plate 3 drawn as a
    --- special tactic plate while the match plays four tactics.
    M.setup = function(index, tactic, name, icon, state, guide_mode, ...)
      if index == 3 then
        plays(tactic or 0)
        cache.drawn = (tactic or 0) ~= 0 and (icon or 0) ~= 0
        cache.super_drawn = cache.drawn and not cache.plays
      end
      local r = table.pack(setup(index, tactic, name, icon, state, guide_mode, ...))
      if index == 3 and cache.plays and guide_mode ~= true then
        local prohibited = type(IsProhibitionSkill) == "function" and IsProhibitionSkill(state or 0)
        VRFW.host.menu_command(C.NODE, C.PLATE, C.SUPER_POS, false, index)
        VRFW.host.menu_command(C.SPRITE, C.PLATE, C.PLATE_ATLAS, C.BASE, C.BASE, 0, index)
        if (tactic or 0) ~= 0 and (icon or 0) ~= 0 and not prohibited then
          VRFW.host.menu_command(C.MESH, C.PLATE, C.ICON_NODE, true, index)
          VRFW.host.menu_command(C.SPRITE, C.PLATE, C.ICON_ATLAS, icon, C.ICON_MESH, 0, index)
        end
      end
      return table.unpack(r, 1, r.n)
    end
    SetupTacticsCmdInfo = M.setup
  end
end
