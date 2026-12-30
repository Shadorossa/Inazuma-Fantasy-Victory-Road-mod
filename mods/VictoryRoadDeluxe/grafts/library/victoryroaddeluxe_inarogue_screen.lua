-- INAROGUE's own screens (inarogue_menu, the map, the shop, the coaches, the album): the pieces they share, taken with
-- --@lib victoryroaddeluxe_inarogue_screen.lua#<Section>. A section uses the including screen's own locals (C, MENU,
-- ROW_MESHES, CUR, Kit, Log, vrfw_co, L_GUIDE_LINE, L_BTN_GUIDE, K_ENTER, TEX_UI), so it sits where the screen declared them.
--@section Header --- The header as INAROGUE's screens set it up (the game's mode plate 02).
-- the header layer `layer` set up as the game's own screens do, with INAROGUE's mode plate
local function SetupRogueHeader(layer)
  VRFW.top_header.setup(layer, "mode_base02", VRFW.top_header.SAVE_SCREEN_TITLE)
end
--@section RowAnchor --- The list item used as the input anchor, with its texts, plates and cursor trace off.
-- instance `idx` of list item layer `layer` blanked: no texts, no plates, no cursor trace
local function BlankRowAnchor(layer, idx)
  funcLuaMenuCommand(C.TEXT, layer, @crc:_text_list01_on@, "", idx)
  funcLuaMenuCommand(C.TEXT, layer, @crc:_text_list01_off@, "", idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, layer, @crc:_text_list01_on@, false, idx)
  funcLuaMenuCommand(C.TEXT_VISIBLE, layer, @crc:_text_list01_off@, false, idx)
  for _, m in ipairs(ROW_MESHES) do
    funcLuaMenuCommand(C.MESH_VISIBLE, layer, m, false, idx)
  end
  funcLuaMenuCommand(C.ATTACH_TRACE, layer, idx, CUR, false)
end
--@section Coroutine --- One frame of the screen's coroutine (vrfw_co).
-- one frame of the screen's coroutine; an error is logged under `screen`, ends it and gives the menu its input back
local function ResumeCo(screen)
  if vrfw_co == nil then
    return
  end
  if coroutine.status(vrfw_co) == "dead" then
    vrfw_co = nil
    return
  end
  local ok, err = coroutine.resume(vrfw_co)
  if not ok then
    PRINT(screen .. ": " .. tostring(err))
    Log("error", tostring(err))
    vrfw_co = nil
    VRFW.menu_input.set(MENU, true)
  elseif coroutine.status(vrfw_co) == "dead" then
    vrfw_co = nil
  end
end
--@section Message --- A notice window over the screen (its input off meanwhile).
-- The menu stays off while the general window is up.
local function Message(text)
  VRFW.menu_input.set(MENU, false)
  VRFW.question.notice(text)
  VRFW.menu_input.set(MENU, true)
end
--@section Ask --- A yes / no question over the screen (its input off meanwhile).
-- The menu stays off while the general window is up.
local function Ask(text)
  VRFW.menu_input.set(MENU, false)
  local yes = VRFW.question.ask(text)
  VRFW.menu_input.set(MENU, true)
  return yes
end
--@section GuideLine --- The guide line left empty and hidden.
local function UpdateGuideLine()
  funcLuaMenuCommand(C.TEXT, L_GUIDE_LINE, @crc:_text_guide01@, "", 0)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_GUIDE_LINE, 0, false)
end
--@section ButtonGuide --- The footer with Accept only.
local function UpdateButtonGuide()
  funcLuaMenuCommand(VRFW.commands.GUIDE_TEXTS, MENU, L_BTN_GUIDE, {VRFW.menu_keys.TEXT_ACCEPT}, {VRFW.menu_keys.GLYPH_ENTER}, {0}, {}, {})
  funcLuaMenuCommand(VRFW.commands.GUIDE_KEYS, MENU, L_BTN_GUIDE, {K_ENTER})
  funcLuaMenuCommand(C.GUIDE_OPT, MENU, L_BTN_GUIDE, false)
end
--@section Text --- A text key's text with {1}, {2}... filled.
-- Returns a text row in the game's language with {1}.. replaced.
local function Text(key, ...)
  return VRFW.text_fold.fill_template(Kit.text(key[1]), ...)
end
--@section FormationName --- The name the game gives a formation.
-- The name the game gives formation `id` ("" when it has none).
local function FormationName(id)
  local ok, text = Call(VRFW.commands.GET_SOCCER_FORMATION_INFO, 7, id)   -- 7: the text id of its name
  local name = ok == true and text ~= nil and Call(VRFW.commands.TEXT_OF_ID, text)
  return type(name) == "string" and name or ""
end
--@section UI --- A sprite of the screen's UI atlas (TEX_UI) on instance `idx` of `layer`.
local function UI(layer, idx, sprite, x, y, w, h)
  Kit.textured_quad(layer, idx, CRC32(TEX_UI), CRC32(sprite), x, y, w, h)
end
--@section TeamLink --- The 5v5 and the 11v11 team of one team set linked.
-- The 11v11 team (0) and the 5v5 team (1) of a team set linked: each player of one team gets a position in the other, a
-- 5v5-only player without room goes back to the bank, and the 5v5's first five positions are filled (the goalkeeper
-- hole first by the 11v11 goalkeeper). `ops`: hdl_at(team, pos), place(hdl, pos, team) -> bool, to_bank(hdl, pos),
-- log(...). Answers the number of changes.
local function LinkRogueTeams(ops)
  local T = {[0] = {pos = {}, where = {}}, [1] = {pos = {}, where = {}}}
  for team = 0, 1 do
    for pos = 0, 19 do
      local h = ops.hdl_at(team, pos)
      if h ~= 0 then
        T[team].pos[pos], T[team].where[h] = h, pos
      end
    end
  end
  -- first free position of `team` in [a, b] (nil = none)
  local function free(team, a, b)
    for p = a, b do
      if T[team].pos[p] == nil then
        return p
      end
    end
    return nil
  end
  local n = 0
  for h, p in pairs(T[0].where) do
    if p ~= 19 and T[1].where[h] == nil then
      local q = p >= 16 and free(1, 16, 18) or free(1, 0, 15)
      if q ~= nil and ops.place(h, q, 1) then
        T[1].pos[q], T[1].where[h] = h, q
        n = n + 1
        ops.log("link: 11v11 pos", p, "hdl", h, "-> 5v5 pos", q)
      end
    end
  end
  for h, p in pairs(T[1].where) do
    if p ~= 19 and T[0].where[h] == nil then
      local q = p >= 16 and free(0, 16, 18) or free(0, 0, 15)
      if q ~= nil and ops.place(h, q, 0) then
        T[0].pos[q], T[0].where[h] = h, q
        ops.log("link: 5v5 pos", p, "hdl", h, "-> 11v11 pos", q)
      else
        ops.to_bank(h, p)
        T[1].pos[p], T[1].where[h] = nil, nil
        ops.log("link: 5v5-only hdl", h, "has no room in the 11v11: back to the bank")
      end
      n = n + 1
    end
  end
  for hole = 0, 4 do
    if T[1].pos[hole] == nil then
      local best, rank = nil, nil
      for p = 1, 15 do
        local h = T[1].pos[p]
        local p0 = h ~= nil and T[0].where[h] or nil
        if h ~= nil and (p >= 5 or (hole == 0 and p0 == 0)) then
          local r = 1000 + p                                  -- any other 5v5 bench player, by 5v5 position
          if hole == 0 and p0 == 0 then
            r = 0                                             -- the goalkeeper hole: the 11v11 goalkeeper
          elseif p0 ~= nil and p0 >= 1 and p0 <= 10 then
            r = 100 + p0                                      -- an 11v11 starter, in 11v11 position order
          end
          if rank == nil or r < rank then
            best, rank = h, r
          end
        end
      end
      if best ~= nil then
        local from = T[1].where[best]
        if ops.place(best, hole, 1) then
          T[1].pos[from], T[1].pos[hole], T[1].where[best] = nil, best, hole
          n = n + 1
          ops.log("link: 5v5 hole", hole, "<- 5v5 pos", from, "hdl", best, "11v11 pos", tostring(T[0].where[best]))
        end
      end
    end
  end
  return n
end
--@section SaveWatch --- INAROGUE's slot saved: the request sent once no save or load job is pending, sent again when none ran.
-- A save of INAROGUE's slot asked under `tag`, the one way its screens ask for one: watch.step() once a frame answers
-- "waiting" until the save ran ("saved") or no save job came after SAVE_WATCH.TRIES requests ("gave up"). The request
-- (VRFW.reset.save) waits while a save or load job is pending (CMND_VRFW_SLOT_BUSY); a loader without that command
-- takes it at once ("sent"). watch.send() sends a request still waiting at once (a screen that closes).
local SAVE_WATCH = {BUSY = @crc:CMND_VRFW_SLOT_BUSY@, FRAMES = 45, TRIES = 3}
local function SaveWatch(tag, log)
  local w = {sent = false, seen = false, frames = 0, tries = 0}
  local function request()
    w.tries = w.tries + 1
    w.sent, w.seen, w.frames = true, false, 0
    VRFW.reset.save()
    log("save request", tag, w.tries)
  end
  function w.send()
    if not w.sent then
      request()
    end
  end
  function w.step()
    local busy = VRFW.host.command(SAVE_WATCH.BUSY)
    if busy == nil then
      w.send()
      return "sent"
    end
    if not w.sent then
      if busy ~= true then
        request()
      end
      return "waiting"
    end
    if busy == true then
      w.seen = true
      return "waiting"
    end
    if w.seen then
      log("save done", tag, w.tries)
      return "saved"
    end
    w.frames = w.frames + 1
    if w.frames >= SAVE_WATCH.FRAMES then
      if w.tries >= SAVE_WATCH.TRIES then
        log("save gave up: no save job came", tag, w.tries)
        return "gave up"
      end
      w.sent = false
    end
    return "waiting"
  end
  return w
end
