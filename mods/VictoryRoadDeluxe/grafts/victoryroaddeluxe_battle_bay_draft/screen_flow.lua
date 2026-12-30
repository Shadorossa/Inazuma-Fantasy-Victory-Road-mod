-- The Draft screen's flow: open, the team panel, start, cursor moves, picks, back, the quit question and the per-frame step.
-- open the Draft layers (once per screen) and give the control focus to the anchor
function VictoryRoadDeluxe.battle_bay_draft_open()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if not B.opened then
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, B.SLOT)
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, B.CARD)
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, VictoryRoadDeluxe.battle_bay_draft_pack.QUAD)
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, VictoryRoadDeluxe.battle_bay_draft_pack.TXT)
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, VictoryRoadDeluxe.battle_bay_draft_pack.CREST)
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, B.ANCHOR)
    VictoryRoadDeluxe.battle_bay_draft_side_layers(true)
    B.opened = true
  end
  VictoryRoadDeluxe.battle_bay_draft_formation_layers(true)
  -- Moves the anchor (a button object) off screen and makes it invisible.
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, B.ANCHOR, B.ANCHOR_X, B.ANCHOR_Y, 0, 0)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.ANCHOR, 0, false)
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, B.ANCHOR, true)
  funcLuaMenuCommand(VRFW.commands.FOCUS_SET, B.ANCHOR, 0, true)
end

-- close the Draft layers (their card textures are released), the panel back, the focus off the anchor
function VictoryRoadDeluxe.battle_bay_draft_close_layers()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.shown ~= nil then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, B.shown[1], B.shown[2],
                       VictoryRoadDeluxe.battle_bay_draft_cursor_label(B.shown[1], B.shown[2]), false)
    B.shown = nil
  end
  pcall(VictoryRoadDeluxe.battle_bay_draft_pack_end)
  B.cands = {}
  B.captain, B.nextCaptain = false, false
  B.mode = nil
  B.reapply = nil
  B.probe = nil
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, B.ANCHOR, false)
  if B.opened then
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, B.SLOT)
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, B.CARD)
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, VictoryRoadDeluxe.battle_bay_draft_pack.QUAD)
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, VictoryRoadDeluxe.battle_bay_draft_pack.TXT)
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, VictoryRoadDeluxe.battle_bay_draft_pack.CREST)
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, B.ANCHOR)
    pcall(VictoryRoadDeluxe.battle_bay_draft_side_layers, false)
    B.opened = false
  end
  pcall(VictoryRoadDeluxe.battle_bay_draft_formation_layers, false)
  B.quitTo = nil
  B.ready = {}
  local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_screen_off)
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("screen off error", tostring(err))
  end
end

function VictoryRoadDeluxe.battle_bay_draft_grid_back()
  local B = VictoryRoadDeluxe.battle_bay_draft
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.CURSOR, 0, true)
  if VictoryRoadDeluxe.battle_bay_draft_free() then
    -- The grid came back with the stash (see VictoryRoadDeluxe.battle_bay_draft_screen_off).
    funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, B.GRID, true)
    local cur = VRFW.focus.get(B.GRID)
    if type(cur) == "number" then
      funcLuaMenuCommand(VRFW.commands.ATTACH_CLEAR, B.GRID, cur, true)
    end
    if SetButtonGuideText ~= nil then
      pcall(SetButtonGuideText, -1)
    end
    B.refresh = B.REFRESH_FRAMES
    return
  end
  local ok, err = pcall(OnCloseEndLayer, B.DIFFWIN, 0)
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("grid back error", tostring(err))
  end
  B.refresh = B.REFRESH_FRAMES
end

-- Refreshes the tile and the panel.
function VictoryRoadDeluxe.battle_bay_draft_refresh(tile, panel, keep)
  local B = VictoryRoadDeluxe.battle_bay_draft
  tile = tile or B.tile
  local page = funcLuaCommand(B.PAGE_REFRESH)
  local redrawn = false
  if type(page) == "number" and VRFW.battle_bay_pages ~= nil and (VRFW.battle_bay_pages ~= nil and VRFW.battle_bay_pages.query ~= nil) and (VRFW.battle_bay_pages ~= nil and VRFW.battle_bay_pages.redraw ~= nil) then
    VRFW.battle_bay_pages.query()
    redrawn = pcall(VRFW.battle_bay_pages.redraw)
  end
  if not redrawn then
    -- Skips the page handling when there is no pages service.
    local args = {}
    for i, rec in pairs(B.slotArgs) do
      args[#args + 1] = {i, rec}
    end
    for _, a in ipairs(args) do
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.GRID, a[1], a[2][1] ~= 0)
      if not keep then
        funcLuaMenuCommand(VRFW.team.ICON_RESET, B.GRID, a[1], B.EMBLEM_TEX)
      end
      pcall(SetupEmblemIcon, a[1], a[2][1], a[2][2], a[2][3])
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, B.GRID, B.EMBLEM_NODE, a[2][1] ~= 0, a[1])
    end
  end
  -- Sets focus and cursor on the tile.
  if tile >= 0 then
    local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, B.GRID) or 0
    funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, B.GRID, true)
    funcLuaMenuCommand(VRFW.commands.FOCUS_SET, B.GRID, tile, true)
    funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, B.GRID, B.GRID_CURSOR, tile, n)
  end
  if panel ~= nil then
    panel()
  else
    VictoryRoadDeluxe.battle_bay_draft_panel_back()
  end
  VictoryRoadDeluxe.battle_bay_draft_log("grid refreshed", page, redrawn, tile)
end

function VictoryRoadDeluxe.battle_bay_draft_panel()
  local B = VictoryRoadDeluxe.battle_bay_draft
  B.ours = true
  pcall(UpdateTeamNameText, VictoryRoadDeluxe.battle_bay_draft_team(), true)
  local ok, err = pcall(UpdateFormation, VictoryRoadDeluxe.battle_bay_draft_team(), true)
  B.ours = false
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("panel error", tostring(err))
  end
end

-- Goes back from the panel (VictoryRoadDeluxe.battle_bay_draft_panel).
function VictoryRoadDeluxe.battle_bay_draft_panel_back()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if not VictoryRoadDeluxe.battle_bay_draft_free() or B.side ~= false then
    VictoryRoadDeluxe.battle_bay_draft_panel()
    return
  end
  B.ours = true
  local p1 = B.drawn[true]
  if p1 ~= nil and p1 ~= 0 then
    pcall(UpdateTeamNameText, p1, true)
    pcall(UpdateFormation, p1, true)
  end
  pcall(UpdateTeamNameText, VictoryRoadDeluxe.battle_bay_draft_team(), false)
  local ok, err = pcall(UpdateFormation, VictoryRoadDeluxe.battle_bay_draft_team(), false)
  B.ours = false
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("panel error (right)", tostring(err))
  end
end

function VictoryRoadDeluxe.battle_bay_draft_start(tile)
  local B = VictoryRoadDeluxe.battle_bay_draft
  local ok, phase = VictoryRoadDeluxe.battle_bay_draft_info()
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("no loader draft: the Draft tile does nothing")
    return
  end
  B.tile = tile
  B.used = true
  if phase == 2 and VictoryRoadDeluxe.battle_bay_draft_loadout_read() and VictoryRoadDeluxe.battle_bay_draft_tactic_next() ~= nil then
    -- a draft left between its players and its tactics
    VictoryRoadDeluxe.battle_bay_draft_begin(tile, false, false)
    return
  end
  if phase == 2 and VictoryRoadDeluxe.battle_bay_draft_free() then
    -- Decides the tile automatically in a free match with a complete draft (a run's squad, phase 3, is not one).
    B.autoDecide = true
    B.refresh = 1
    return
  end
  if phase == 2 then
    -- Handles a tile that was already drafted (back from the difficulty window).
    B.bypass = true
    pcall(OnDecideFocus, B.GRID, tile)
    B.bypass = false
    return
  end
  if phase ~= 1 and not VictoryRoadDeluxe.battle_bay_draft_free() then
    -- The Campaign's Draft opens the filter panel first; its start button calls draft_begin.
    B.filterTile = tile
    B.filterCo = coroutine.create(VictoryRoadDeluxe.battle_bay_draft_filters_then_begin)
    VictoryRoadDeluxe.battle_bay_draft_filters_step()
    return
  end
  VictoryRoadDeluxe.battle_bay_draft_begin(tile, phase ~= 1, false)
end

-- Begins (fresh) or resumes the Draft on `tile`; `filtered` applies the panel's filters.
function VictoryRoadDeluxe.battle_bay_draft_begin(tile, fresh, filtered)
  local B = VictoryRoadDeluxe.battle_bay_draft
  if fresh then
    local okb, total = funcLuaCommand(B.BEGIN, filtered and 1 or 0)
    if okb ~= true then
      VictoryRoadDeluxe.battle_bay_draft_log("begin refused by the loader")
      VictoryRoadDeluxe.battle_bay_draft_guide(VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_ERROR))
      return
    end
    VictoryRoadDeluxe.battle_bay_draft_log("begin", tile, total)
  end
  if not VictoryRoadDeluxe.battle_bay_draft_load_slots() then
    VictoryRoadDeluxe.battle_bay_draft_log("no slots from the loader")
    funcLuaCommand(B.LEAVE)
    return
  end
  B.refresh = nil
  B.mode = "pitch"
  B.sel = 0
  B.cands = {}
  VictoryRoadDeluxe.battle_bay_draft_screen_on()
  VictoryRoadDeluxe.battle_bay_draft_open()
  VictoryRoadDeluxe.battle_bay_draft_panel()
  VictoryRoadDeluxe.battle_bay_draft_draw_pitch()
  VictoryRoadDeluxe.battle_bay_draft_side_refresh()
  VictoryRoadDeluxe.battle_bay_draft_cursor()
  VictoryRoadDeluxe.battle_bay_draft_show_guide()
  B.probe = B.PROBE_FRAMES
  VictoryRoadDeluxe.battle_bay_draft_mouse_open()
  VictoryRoadDeluxe.battle_bay_draft_log("screen", #B.slots, "slots, formation", B.formation)
  B.quitTo = nil
  -- the players of a resumed draft are all picked: the next tactic pack opens
  B.nextTactic = not fresh and VictoryRoadDeluxe.battle_bay_draft_filled() >= #B.slots and VictoryRoadDeluxe.battle_bay_draft_tactic_next() ~= nil
  if not (fresh and VictoryRoadDeluxe.battle_bay_draft_formation_open("start")) then
    VictoryRoadDeluxe.battle_bay_draft_formation_render()
  end
end

-- nearest slot in the direction (dx, dy) (screen, y up) from the selected one
function VictoryRoadDeluxe.battle_bay_draft_move(dx, dy)
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.ptr ~= nil then
    B.ptr.key_step() -- the keys own the selection until the pointer really moves again
  end
  if B.mode == "formation" then
    if dx ~= 0 then
      VictoryRoadDeluxe.battle_bay_draft_formation_move(dx)
    end
    return
  end
  if B.mode == "cands" or B.mode == "tactics" then
    if VictoryRoadDeluxe.battle_bay_draft_pack_busy() then
      return -- the pack is still being turned (Enter shows all)
    end
    -- Treats the candidates as a row on the pack's band.
    local d = (dy ~= 0) and -dy or dx
    if d ~= 0 then
      VictoryRoadDeluxe.battle_bay_draft_select_candidate(math.max(0, math.min(#B.cands - 1, B.csel + d)))
    end
    return
  end
  if B.mode ~= "pitch" then
    return
  end
  local from = B.where[B.sel]
  if from == nil then
    return
  end
  local layer, to = VictoryRoadDeluxe.battle_bay_draft_focus_move(from[1], from[2], #B.slots, dx, dy)
  for k = 0, #B.slots - 1 do
    local w = B.where[k]
    if layer ~= nil and w ~= nil and w[1] == layer and w[2] == to then
      VictoryRoadDeluxe.battle_bay_draft_select_slot(k)
      return
    end
  end
end

function VictoryRoadDeluxe.battle_bay_draft_next_empty(from)
  local B = VictoryRoadDeluxe.battle_bay_draft
  for d = 0, #B.slots - 1 do
    local k = (from + d) % #B.slots
    if B.slots[k + 1].param == 0 then
      return k
    end
  end
  return from
end

-- The cards of a pack in a command's answer `r`, three values each from place `first` on: card, position class, team.
function VictoryRoadDeluxe.battle_bay_draft_read_cands(r, first, count)
  local cards = {}
  for i = 0, count - 1 do
    cards[i + 1] = {param = r[first + 3 * i], pos = r[first + 1 + 3 * i], team = r[first + 2 + 3 * i]}
  end
  return cards
end

-- Opens the captain's pack when the draft waits for its captain; whether it did.
function VictoryRoadDeluxe.battle_bay_draft_captain_open()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if VictoryRoadDeluxe.battle_bay_draft_filled() > 0 then
    return false
  end
  local r = table.pack(VRFW.host.command(B.CAPTAINS))
  if r[1] ~= true then
    return false
  end
  B.captain, B.k = true, B.sel
  B.cands = VictoryRoadDeluxe.battle_bay_draft_read_cands(r, 3, r[2] or 0)
  B.mode, B.csel = "cands", 0
  VictoryRoadDeluxe.battle_bay_draft_pack_start()
  return true
end

-- Takes the focused card of the open player pack -> ok, whether it was the last one, its card; the captain's pack says
-- the place he plays on (B.k).
function VictoryRoadDeluxe.battle_bay_draft_take()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.captain then
    local ok, place, param = funcLuaCommand(B.CAPTAIN_PICK, B.csel)
    if ok ~= true then
      return false
    end
    B.captain, B.k = false, place
    B.slots[place + 1].captain = true
    return true, false, param
  end
  local ok, done, _, param = funcLuaCommand(B.PICK, B.k, B.csel)
  return ok, done, param
end

-- Handles Enter.
function VictoryRoadDeluxe.battle_bay_draft_decide()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.mode == "formation" then
    VictoryRoadDeluxe.battle_bay_draft_formation_confirm()
    return
  end
  if B.mode == "pitch" then
    if VictoryRoadDeluxe.battle_bay_draft_filled() >= #B.slots then
      local slot = VictoryRoadDeluxe.battle_bay_draft_tactic_next()
      if slot ~= nil then
        -- the special tactics' packs come after the players
        if VictoryRoadDeluxe.battle_bay_draft_tactic_open(slot) then
          funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0010@ --[[decide]])
          return
        end
        -- No tactic pack opens: the squad starts with the tactics it has, as Battle Bay Deluxe after the last player.
        VictoryRoadDeluxe.battle_bay_draft_tactics_unavailable(slot)
      end
      B.mode = "start"
    elseif VictoryRoadDeluxe.battle_bay_draft_captain_open() then
      B.nextCaptain = false
    elseif B.slots[B.sel + 1].param == 0 then
      local r = table.pack(funcLuaCommand(B.CANDS, B.sel))
      if r[1] ~= true then
        VictoryRoadDeluxe.battle_bay_draft_log("no candidates for slot", B.sel)
        return
      end
      B.k = r[2]
      B.cands = VictoryRoadDeluxe.battle_bay_draft_read_cands(r, 6, r[5] or 0)
      B.mode = "cands"
      B.csel = 0
      VictoryRoadDeluxe.battle_bay_draft_pack_start()
    else
      return
    end
  elseif B.mode == "cands" or B.mode == "tactics" then
    if VictoryRoadDeluxe.battle_bay_draft_pack_busy() then
      VictoryRoadDeluxe.battle_bay_draft_pack_done(true) -- Enter during the animation: all 5 at once
      VictoryRoadDeluxe.battle_bay_draft_show_guide()
      return
    end
    if B.mode == "tactics" then
      VictoryRoadDeluxe.battle_bay_draft_tactic_decide()
      return
    end
    local ok, done, param = VictoryRoadDeluxe.battle_bay_draft_take()
    if ok ~= true then
      VictoryRoadDeluxe.battle_bay_draft_log("pick refused", B.k, B.csel)
      VictoryRoadDeluxe.battle_bay_draft_exit()
      VictoryRoadDeluxe.battle_bay_draft_guide(VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_ERROR))
      return
    end
    B.slots[B.k + 1].param = param
    VictoryRoadDeluxe.battle_bay_draft_draw_slot(B.k)
    -- the card flies to its place (B.pos: menu coordinates, y up), the screen comes back
    VictoryRoadDeluxe.battle_bay_draft_pack_outro(B.csel, B.pos[B.k][1], -B.pos[B.k][2],
                                                  B.SLOT_SCALE * VictoryRoadDeluxe.battle_bay_draft_pack.LAND)
    B.mode = "pitch"
    if done then
      -- the last player: the special tactics' packs follow once the card has landed, or the match can start
      B.nextTactic = VictoryRoadDeluxe.battle_bay_draft_tactic_next() ~= nil
      B.mode = B.nextTactic and "pitch" or "start"
    end
    for i = 0, B.N_CANDS - 1 do
      VictoryRoadDeluxe.battle_bay_draft_draw_candidate(i)
    end
    B.sel = B.k
  elseif B.mode == "start" then
    VictoryRoadDeluxe.battle_bay_draft_finish()
    return
  elseif B.mode == "quit" or B.mode == "auto" then
    return
  end
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0010@ --[[decide]])
  VictoryRoadDeluxe.battle_bay_draft_cursor()
  VictoryRoadDeluxe.battle_bay_draft_show_guide()
end

-- Handles Back.
function VictoryRoadDeluxe.battle_bay_draft_back()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.mode == "formation" then
    VictoryRoadDeluxe.battle_bay_draft_formation_back()
    return
  end
  if B.mode == "cands" or B.mode == "tactics" then
    if VictoryRoadDeluxe.battle_bay_draft_pack_busy() then
      VictoryRoadDeluxe.battle_bay_draft_pack_done(true) -- Back during the animation: all 5 at once too
      return
    end
    -- the 5 of a pack cannot be left without a pick (no reroll by backing out)
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, B.SE_NG)
    local what = B.TXT_PICK_TACTIC
    if B.mode == "cands" then
      local rec = B.slots[B.k + 1]
      what = B.captain and B.TXT_PICK_CAPTAIN or B.TXT_POS[rec and rec.pos or 0]
    end
    VictoryRoadDeluxe.battle_bay_draft_guide(VictoryRoadDeluxe.battle_bay_draft_text(what) .. ": " .. VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_PICK_ONE))
    VictoryRoadDeluxe.battle_bay_draft_log("pick open: back refused", B.mode, B.k, B.tslot)
    return
  elseif B.mode == "quit" or B.mode == "auto" then
    return
  elseif B.mode == "pitch" then
    VictoryRoadDeluxe.battle_bay_draft_quit_open(nil)
    return
  elseif B.mode == "start" then
    B.mode = "pitch"
  end
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@ --[[back]])
  VictoryRoadDeluxe.battle_bay_draft_cursor()
  VictoryRoadDeluxe.battle_bay_draft_show_guide()
end

function VictoryRoadDeluxe.battle_bay_draft_quit_ask()
  local B = VictoryRoadDeluxe.battle_bay_draft
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, B.MENU, false)
  local text = VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_QUIT_ASK)
  local yes = VRFW.question.ask(text, {on_open = function() funcLuaCommand(VRFW.commands.QUESTION_OPEN_CUE, 1) end}) -- the cursor starts on No
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, B.MENU, true)
  return yes
end

function VictoryRoadDeluxe.battle_bay_draft_quit_open(to)
  local B = VictoryRoadDeluxe.battle_bay_draft
  B.mode = "quit"
  B.quitTo = to
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@ --[[back]])
  B.quitCo = coroutine.create(VictoryRoadDeluxe.battle_bay_draft_quit_ask)
  VictoryRoadDeluxe.battle_bay_draft_quit_step()
end

function VictoryRoadDeluxe.battle_bay_draft_quit_step()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.quitCo == nil then
    return
  end
  local ok, yes = coroutine.resume(B.quitCo)
  if ok and coroutine.status(B.quitCo) ~= "dead" then
    return
  end
  B.quitCo = nil
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("quit window error", tostring(yes))
    VRFW.host.try_menu_command(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, B.MENU, true)
    yes = false
  end
  if B.mode ~= "quit" then
    return
  end
  if yes == true then
    VictoryRoadDeluxe.battle_bay_draft_log("left with", VictoryRoadDeluxe.battle_bay_draft_filled(), "picks")
    VictoryRoadDeluxe.battle_bay_draft_exit()
    return
  end
  B.mode = B.quitTo or "pitch"
  B.quitTo = nil
  VictoryRoadDeluxe.battle_bay_draft_cursor()
  VictoryRoadDeluxe.battle_bay_draft_show_guide()
end

-- Select on the pitch while places are open: the question «pick the remaining players automatically?»
function VictoryRoadDeluxe.battle_bay_draft_auto_key()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.mode ~= "pitch" or B.pk ~= nil or VictoryRoadDeluxe.battle_bay_draft_filled() >= #B.slots then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, B.SE_NG)
    return
  end
  B.mode = "auto"
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0010@ --[[decide]])
  B.autoCo = coroutine.create(VictoryRoadDeluxe.battle_bay_draft_auto_ask)
  VictoryRoadDeluxe.battle_bay_draft_auto_step()
end

function VictoryRoadDeluxe.battle_bay_draft_auto_ask()
  local B = VictoryRoadDeluxe.battle_bay_draft
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, B.MENU, false)
  local yes = VRFW.question.ask(VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_AUTO_ASK),
    {on_open = function() funcLuaCommand(VRFW.commands.QUESTION_OPEN_CUE, 1) end}) -- the cursor starts on No
  funcLuaMenuCommand(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, B.MENU, true)
  return yes
end

-- Step while the question is open; Yes fills every open place by the script's rule, No leaves the pitch as it was.
function VictoryRoadDeluxe.battle_bay_draft_auto_step()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.autoCo == nil then
    return
  end
  local ok, yes = coroutine.resume(B.autoCo)
  if ok and coroutine.status(B.autoCo) ~= "dead" then
    return
  end
  B.autoCo = nil
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("auto window error", tostring(yes))
    VRFW.host.try_menu_command(@crc:CMND_MAKE_ACHIEVE_MESSAGE@, B.MENU, true)
    yes = false
  end
  if B.mode ~= "auto" then
    return
  end
  B.mode = "pitch"
  if yes == true then
    VictoryRoadDeluxe.battle_bay_draft_auto_fill()
  end
  VictoryRoadDeluxe.battle_bay_draft_cursor()
  VictoryRoadDeluxe.battle_bay_draft_show_guide()
end

-- the script picks every open place; the places it filled are drawn, then the tactics' packs or Start follow
function VictoryRoadDeluxe.battle_bay_draft_auto_fill()
  local B = VictoryRoadDeluxe.battle_bay_draft
  local ok, fin = funcLuaCommand(B.AUTO)
  if ok ~= true then
    VictoryRoadDeluxe.battle_bay_draft_log("automatic picks refused by the script")
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, B.SE_NG)
    return
  end
  for k = 0, #B.slots - 1 do
    local q = table.pack(funcLuaCommand(B.SLOT_INFO, k))
    local rec = B.slots[k + 1]
    if q[1] == true and type(q[6]) == "number" and q[6] ~= rec.param then
      rec.param, rec.captain = q[6], q[10] == true
      VictoryRoadDeluxe.battle_bay_draft_draw_slot(k)
    end
  end
  VictoryRoadDeluxe.battle_bay_draft_log("automatic picks:", VictoryRoadDeluxe.battle_bay_draft_filled(), "of", #B.slots)
  if fin == true then
    B.nextTactic = VictoryRoadDeluxe.battle_bay_draft_tactic_next() ~= nil
    B.mode = B.nextTactic and "pitch" or "start"
  end
end

-- Leaves the Draft screen; the draft waits in the save slot.
function VictoryRoadDeluxe.battle_bay_draft_exit()
  funcLuaCommand(VictoryRoadDeluxe.battle_bay_draft.LEAVE)
  VictoryRoadDeluxe.battle_bay_draft_close_layers()
  VictoryRoadDeluxe.battle_bay_draft_grid_back()
  VictoryRoadDeluxe.battle_bay_draft_panel_back()
end

-- Finishes the draft once 16 players are drafted and confirmed.
function VictoryRoadDeluxe.battle_bay_draft_finish()
  local B = VictoryRoadDeluxe.battle_bay_draft
  VictoryRoadDeluxe.battle_bay_draft_close_layers()
  if VictoryRoadDeluxe.battle_bay_draft_free() then
    -- Free match: decides the tile directly.
    VictoryRoadDeluxe.battle_bay_draft_log("complete: the tile's decide (free match)")
    VictoryRoadDeluxe.battle_bay_draft_grid_back()
    VictoryRoadDeluxe.battle_bay_draft_panel_back()
    B.autoDecide = true
    return
  end
  VictoryRoadDeluxe.battle_bay_draft_panel()
  VictoryRoadDeluxe.battle_bay_draft_log("complete: the tile's decide (the run starts with the grid's settings, run_settings.lua)")
  B.bypass = true
  local ok, err = pcall(OnDecideFocus, B.GRID, B.tile)
  B.bypass = false
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_log("start error", tostring(err))
  end
end

function VictoryRoadDeluxe.battle_bay_draft_step()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.pk ~= nil then
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_pack_step)
    if not ok then
      VictoryRoadDeluxe.battle_bay_draft_logger().once("pack_error", "pack error", tostring(err))
      pcall(VictoryRoadDeluxe.battle_bay_draft_pack_end)
      if B.mode == "cands" then
        for i = 0, B.N_CANDS - 1 do
          pcall(VictoryRoadDeluxe.battle_bay_draft_draw_candidate, i) -- the plain cards at the pack's spots (no pack)
        end
      elseif B.mode == "tactics" then
        B.mode, B.cands = "pitch", {} -- no tactic pack: Enter or a click on the plates opens it again
        pcall(VictoryRoadDeluxe.battle_bay_draft_show_guide)
      end
      pcall(VictoryRoadDeluxe.battle_bay_draft_cursor)
    end
  end
  local oks, errs = pcall(VictoryRoadDeluxe.battle_bay_draft_side_step)
  if not oks then
    VictoryRoadDeluxe.battle_bay_draft_logger().once("side_error", "side step error", tostring(errs))
  end
  if B.quitCo ~= nil then
    VictoryRoadDeluxe.battle_bay_draft_quit_step()
  end
  if B.autoCo ~= nil then
    VictoryRoadDeluxe.battle_bay_draft_auto_step()
  end
  if B.filterCo ~= nil then
    VictoryRoadDeluxe.battle_bay_draft_filters_step()
  end
  if VictoryRoadDeluxe.battle_bay_draft_formation.dirty and B.mode ~= nil then
    local okf, errf = pcall(VictoryRoadDeluxe.battle_bay_draft_formation_render)
    if not okf then
      VictoryRoadDeluxe.battle_bay_draft_logger().once("formation_error", "formation step error", tostring(errf))
    end
  end
  local okm, errm = pcall(VictoryRoadDeluxe.battle_bay_draft_mouse)
  if not okm then
    B.polled = false
    VictoryRoadDeluxe.battle_bay_draft_logger().once("mouse_error", "mouse error", tostring(errm))
  end
  if B.refresh ~= nil then
    B.refresh = B.refresh - 1
    if B.refresh <= 0 then
      B.refresh = nil
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_refresh)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_logger().once("refresh_error", "refresh error", tostring(err))
      end
      if B.autoDecide then
        -- Free match: clears the automatic decision.
        B.autoDecide = false
        local done = VRFW.host.command(B.DECIDE, B.tile)
        VictoryRoadDeluxe.battle_bay_draft_log("free match decide", tostring(done), B.tile)
      end
    end
  end
  if B.reapply ~= nil and B.mode ~= nil then
    B.reapply = B.reapply - 1
    for k = 0, #B.slots - 1 do
      local w = B.where[k]
      if w ~= nil and B.slots[k + 1].param == 0 and B.ready[w[1] .. ":" .. w[2]] then
        VictoryRoadDeluxe.battle_bay_draft_rehide(w[1], w[2])
      end
    end
    if B.reapply <= 0 then
      B.reapply = nil
    end
  end
  if B.probe ~= nil and B.mode ~= nil then
    B.probe = B.probe - 1
    if B.probe <= 0 then
      B.probe = nil
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_probe)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_logger().once("probe_error", "probe error", tostring(err))
      end
    end
  end
end
