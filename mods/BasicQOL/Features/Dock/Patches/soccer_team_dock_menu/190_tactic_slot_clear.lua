-- Team dock: Select (CMD_FUNC2: pad Select / View, keyboard Tab) on a special tactic slot of the player's own team empties
-- that slot at once (docs/mods/basicqol.md, B6 «Tactic slot clear»). The slot stays empty, the other tactics keep their
-- slots. The write is the retail one (CMND_SET_TEAM_SET_INFO field 4 with tactic 0: the slot's tactic and its item go to
-- 0, the state of a team that never had a tactic there). The key row is Menus/tactic_slot_clear.toml; the guide shows
-- «Quitar» only while the focus is on a slot that holds a tactic.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.tactic_slot_clear == nil then
  local STEM = "soccer_team_dock_menu"
  local NAME = "basicqol_tactic_slot_clear"                -- the Select row's function and the guide entry's text key
  local K = {
    FUNCTION = VRFW.crc32(NAME),                           -- OnFunction: the Select row of the tactic slots
    KEY = VRFW.name_ids.CMD_FUNC2,                         -- what a click on the guide entry sends
    GLYPH = VRFW.menu_keys.GLYPH_FUNC2,                    -- the guide glyph of CMD_FUNC2
    TEXT = VRFW.crc32(NAME),                               -- «Quitar»
    FOCUS = VRFW.name_ids.team00_11_p1_tactics_focus,      -- the editable tactic slots (instance = slot)
    SLOT_LAYER = VRFW.name_ids.soccer08_12_tactics_cmd,    -- the slot boxes (retail SetupTacticsLayer)
    INFO_LAYER = VRFW.name_ids.team03_01_tactics_info,     -- the tactic card of the focused slot (retail SetupTacticsInfo)
    HAS_FOCUS = VRFW.commands.IS_CTRL_FOCUS_ACTIVE,        -- (layer) -> the layer has the control focus
    FOCUSED = VRFW.commands.FOCUS_INDEX,              -- (layer) -> the focused instance
    TEAM_GET = VRFW.commands.GET_TEAM_SET_INFO,            -- (set, team, field, slot) -> ok, value
    TEAM_SET = VRFW.commands.SET_TEAM_SET_INFO,            -- (set, team, field, value, slot)
    GET_TACTIC = 9,                                        -- TEAM_GET field: the tactic of a slot (0 = empty)
    SET_TACTIC = 4,                                        -- TEAM_SET field: a slot's tactic (0 empties it and its item)
    ROWS = VRFW.commands.VRFW_DOCK_TACTIC_ROWS,            -- () -> rows shown, rows that can be edited, retail rows
    SOUND = VRFW.commands.SND_PLAY_SE,
    SE_DONE = VRFW.name_ids.sy0000,
    SE_REFUSED = VRFW.name_ids.sy0003,
  }
  local C = { K = K, shown = false }
  BasicQOL.tactic_slot_clear = C
  local log = VRFW.logger.new("BasicQOL tactic slot clear")

  -- A local of the dock script (n5 = the team set shown, n10 = its team: 0 the 11-a-side one).
  local function dock_local(name)
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[STEM] or nil
    local ok, value = pcall(function() return host ~= nil and host.L ~= nil and host.L[name] or nil end)
    return ok and type(value) == "number" and value or nil
  end

  -- The tactic slots the dock edits now (the retail 3, 4 while the fourth tactic slot is on).
  local function editable_slots()
    local _, editable = VRFW.host.command(K.ROWS)
    return type(editable) == "number" and editable or 0
  end

  -- The player's own team: no other mode or the team editor holds the dock.
  local function own_team()
    local dock = VRFW.team_dock
    return not (type(dock) == "table" and dock.is_owned())
  end

  -- The focused tactic slot that holds a tactic: set, team, slot, tactic; nil when there is none.
  local function clearable_slot()
    if not own_team() or VRFW.host.menu_command(K.HAS_FOCUS, K.FOCUS) ~= true then return nil end
    local set, team = dock_local("n5"), dock_local("n10") or 0
    local slot = VRFW.host.menu_command(K.FOCUSED, K.FOCUS)
    if set == nil or type(slot) ~= "number" or slot < 0 or slot >= editable_slots() then return nil end
    local ok, tactic = VRFW.host.command(K.TEAM_GET, set, team, K.GET_TACTIC, slot)
    if ok ~= true or type(tactic) ~= "number" or tactic == 0 then return nil end
    return set, team, slot, tactic
  end

  -- The guide again when the «Quitar» entry has to come or go.
  local function refresh_guide()
    local now = clearable_slot() ~= nil
    if now == C.shown then return end
    local guide = rawget(_ENV, "SetupButtonGuideText")
    if type(guide) == "function" then guide() end
  end

  local function clear()
    local set, team, slot, tactic = clearable_slot()
    if set == nil then
      VRFW.host.command(K.SOUND, K.SE_REFUSED)
      return
    end
    VRFW.host.command(K.TEAM_SET, set, team, K.SET_TACTIC, 0, slot)
    local ok, now = VRFW.host.command(K.TEAM_GET, set, team, K.GET_TACTIC, slot)
    log(string.format("team set %d team %d: tactic slot %d emptied (was %08X, now %s)", set, team, slot, tactic,
      ok == true and string.format("%08X", now or 0) or "unread"))
    VRFW.host.command(K.SOUND, K.SE_DONE)
    -- the slot box and the focused tactic's card, drawn as the retail dock draws them
    local draw_slot, draw_info = rawget(_ENV, "SetupTacticsLayer"), rawget(_ENV, "SetupTacticsInfo")
    if type(draw_slot) == "function" then draw_slot(K.SLOT_LAYER, slot) end
    if type(draw_info) == "function" then draw_info(K.INFO_LAYER, 0, slot, set) end
    refresh_guide()
  end

  if VRFW.footer_prompts ~= nil then
    VRFW.footer_prompts.add({
      name = "BasicQOL.TacticSlotClear",
      menu = STEM,
      text = K.TEXT,
      icon = K.GLYPH,
      command = K.KEY,
      order = 100,
      when = function()
        C.shown = clearable_slot() ~= nil
        return C.shown
      end,
    })
    VRFW.footer_prompts.attach(STEM, "SetupButtonGuideText")
  end

  VRFW.host.on(STEM, "OnFunction", {id = "BasicQOL.tactic_slot_clear", phase = "around", fn = function(nxt, a1, ...)
    if a1 ~= K.FUNCTION then return nxt(a1, ...) end
    clear()
  end})

  VRFW.host.on(STEM, "OnChangeFocus", {id = "BasicQOL.tactic_slot_clear", phase = "around", fn = function(nxt, ...)
    local r = table.pack(nxt(...))
    refresh_guide()
    return table.unpack(r, 1, r.n)
  end})
end
