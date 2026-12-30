
--- Advanced: Namespace of the free match difficulty extension.
VRFW.free_match = VRFW.free_match or {}
local FM = VRFW.free_match
--- Internal: set of bypassed difficulty locks.
FM.bypassed = FM.bypassed or {}

local K = {
  RULES = VRFW.commands.VRFW_FM_RULES,        -- CMND_VRFW_FM_RULES
  DIFFS = VRFW.commands.VRFW_FM_DIFFICULTIES,        -- CMND_VRFW_FM_DIFFICULTIES
  CLASS = VRFW.commands.VRFW_FM_CLASS,               -- CMND_VRFW_FM_CLASS
  TXT_ASK = 4268189860,      -- crc32("vrfw_fm_ask_team"): "Play against {1}?"
  TXT_LOCKED = 2350615877,
  TEXT_GET = VRFW.commands.TEXT_GET,     -- CMND_TEXT_GET
  CLEAR = VRFW.commands.GET_SOCCER_GAME_CLEAR_FLAG,         -- CMND_GET_SOCCER_GAME_CLEAR_FLAG
  LIST = VRFW.name_ids.team05_03_soccer_cpu_opponent_list,
  ITEM = VRFW.name_ids.mainmenu90_19_vs_cpu_list_item,
  MENU = VRFW.name_ids.soccer_vs_cpu_list_menu,
  ORB_LAYER = VRFW.name_ids.vsroute01_06b_town_map_piece_clear_icon,
  POS = {[6] = VRFW.name_ids._pos_clear01, [7] = VRFW.name_ids._pos_clear02, [8] = VRFW.name_ids._pos_clear03, [9] = VRFW.name_ids._pos_clear04},
  ORB_ATLAS = 2855820778,    -- #/menu/30_vsroute/vsroute01/vsroute01_06b/vsroute01_06b.g4tx
  ORB_SPRITE = {[6] = VRFW.name_ids.clear_icon01, [7] = VRFW.name_ids.clear_icon02, [8] = VRFW.name_ids.clear_icon03, [9] = VRFW.name_ids.clear_icon04},   -- clear_icon01..04: each orb's retail sprite and slot
  -- The quads of each class orb besides the orb itself (its two glow copies and its ring), hidden under a rank hexagon.
  ORB_GLOWS = {
    [6] = {"_clear_icon01_add01", "_clear_icon01_add02", "_clear_ring01_01"},
    [7] = {"_clear_icon02_add01", "_clear_icon02_add02", "_clear_ring02_01"},
    [8] = {"_clear_icon03_add01", "_clear_icon03_add02", "_clear_ring03_01"},
    [9] = {"_clear_icon04_add01", "_clear_icon04_add02", "_clear_ring04_01"},
  },
  POS_BASE01 = 1517329426, POS_BASE02 = 3279539624, CLEAR_BASE01 = 1003654013, POS_CLEAR05 = 1736224650,
  SAVED_TAB = VRFW.menu_keys.FREE_MATCH_TAB_BYTE, -- the temp byte the screen keeps its tab in (retail n6)
  logs = 0,
}

local capped_logger = VRFW.logger.new("VRFW fm_difficulty")
local function Log(...)
  if K.logs >= 20 then
    return
  end
  K.logs = K.logs + 1
  capped_logger(...)
end

-- Internal: the rules (nil = the DLL did not answer: retail)
function FM.rules()
  if FM.rules_cache == nil then
    local r = {VRFW.host.command(K.RULES)}
    if r[1] == true then
      FM.rules_cache = {ticks = r[2] ~= false, best = r[3] == true, direct = r[4] == true, together = r[5] == true, top = r[6] == true,
                  cls = r[7] ~= false, cascade = r[8] == true}
    else
      FM.rules_cache = false
    end
  end
  return FM.rules_cache or nil
end

-- Internal: true while a mod uses the list for something else
function FM.bypass(id, on)
  FM.bypassed[id] = on and true or nil
end
--- Advanced: Restores the retail difficulty locks; no args; answers nothing.
function FM.off()
  for _, v in pairs(FM.bypassed) do
    if v then
      return true
    end
  end
  return false
end

-- The classes of `game`, ascending (cached per open): `all` = with the gated classes whose gate is closed now; nil = the DLL did not answer
local function class_list(game, all)
  --- Internal: cached difficulty lists by game: offered now, and every class with a row.
  FM.cache = FM.cache or { offered = {}, all = {} }
  local by_game = all and FM.cache.all or FM.cache.offered
  local t = by_game[game]
  if t == nil then
    t = {}
    local r = {VRFW.host.command(K.DIFFS, game, all and 1 or 0)}
    if r[1] == true and type(r[2]) == "number" then
      for i = 1, r[2] do
        if type(r[2 + i]) == "number" then
          t[#t + 1] = r[2 + i]
        end
      end
    end
    by_game[game] = t
  end
  if #t == 0 then
    return nil
  end
  return t
end

-- Advanced: the classes `game` offers now, ascending (a gated class only while its gate is open); nil = the DLL did not answer
function FM.diffs(game)
  return class_list(game, false)
end

-- Advanced: every class `game` has a row of, gated ones included (their won orbs stay); nil = the DLL did not answer
function FM.won_classes(game)
  return class_list(game, true)
end

-- Internal: the orb rank of class `d` (OrbRank, default the class number): the «best» orb is the won class of the highest rank
function FM.orb_rank(d)
  --- Internal: cached orb ranks by class.
  FM.ranks = FM.ranks or {}
  local rank = FM.ranks[d]
  if rank == nil then
    local r = {VRFW.host.command(K.CLASS, d)}
    rank = r[1] == true and type(r[8]) == "number" and r[8] or d
    FM.ranks[d] = rank
  end
  return rank
end

-- Internal: the preview class of `game`: its lowest offered class, or the highest with Preview = "top"
function FM.preview(game)
  local R, t = FM.rules(), FM.diffs(game)
  if R == nil or t == nil then
    return nil
  end
  return R.top and t[#t] or t[1]
end

-- True when class `d` of `game` was won in a free match (the retail clear flag).
local function retail_cleared(game, d)
  return funcLuaCommand(K.CLEAR, game, d) == true
end

--- Advanced: The class of `game` of the highest orb rank that cleared(game, d) answers true for (default: the retail clear flag), gated classes included; 0 = none.
function FM.best(game, cleared)
  cleared = cleared or retail_cleared
  local best, best_rank = 0, nil
  for _, d in ipairs(FM.won_classes(game) or {}) do
    local rank = FM.orb_rank(d)
    if (best_rank == nil or rank > best_rank) and cleared(game, d) then
      best, best_rank = d, rank
    end
  end
  return best
end

-- Each class orb of list row `instance` shows the class's declared Orb on `game`, else its retail sprite (rows are reused).
local function paint_orbs(instance, game)
  local own = {}
  for d = 6, 9 do
    own[d] = VRFW.match_difficulty.class_orb(game, d)
  end
  if next(own) == nil and not FM.orbs_painted then
    return
  end
  FM.orbs_painted = true
  for d = 6, 9 do
    funcLuaMenuCommand(VRFW.image_spill.SET_SPRITE, K.ORB_LAYER, K.ORB_ATLAS, own[d] or K.ORB_SPRITE[d], K.ORB_SPRITE[d], 0, instance)
  end
end

-- Class orb `d` of list row `instance` shows the rank hexagon `sprite` (crc32) without its glows and ring; with sprite nil,
-- a row that showed a hexagon gets them back (rows are reused).
local function paint_badge(instance, d, sprite)
  FM.badged = FM.badged or {}
  local badged = FM.badged[instance] or {}
  FM.badged[instance] = badged
  if sprite == nil and not badged[d] then
    return
  end
  if sprite ~= nil then
    funcLuaMenuCommand(VRFW.image_spill.SET_SPRITE, K.ORB_LAYER, K.ORB_ATLAS, sprite, K.ORB_SPRITE[d], 0, instance)
    FM.orbs_painted = true
  end
  for _, mesh in ipairs(K.ORB_GLOWS[d]) do
    funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, K.ORB_LAYER, VRFW.ids.crc32(mesh), sprite == nil, instance)
  end
  badged[d] = sprite ~= nil
end

-- The offered class of `game` of the highest orb rank whose difficulty has a rank hexagon set; 0 = none.
local function badge_class(game)
  local best, best_rank = 0, nil
  for _, d in ipairs(FM.diffs(game) or {}) do
    local rank = FM.orb_rank(d)
    if (best_rank == nil or rank > best_rank) and VRFW.match_difficulty.rank_badge("free_match", d) ~= nil then
      best, best_rank = d, rank
    end
  end
  return best
end

--- Advanced: Paints the orb of list row `instance` for `game` as the Orb rule says, with cleared(game, d) (default: the retail clear flag).
--- A class whose difficulty has a RankBadge shows its rank hexagon instead of its orb (VRFW.free_match_rank); with Orb =
--- "best" and no class won, the empty hexagon of the top class that has one.
--- The engine calls UpdateItem for every row on every frame, and the retail UpdateItem sets the four class marks
--- (K.POS) from the retail clear flags each time. A row keeps what it shows (FM.drawn[instance]: game, rule, marks):
--- the same game under the same rule only gets its four marks back; a new game or rule is drawn whole. The clear
--- flags and the wins cannot change while the list is open (a match leaves it), and FM.drawn starts empty at OnInit.
function FM.draw_orb(instance, game, cleared)
  FM.drawn = FM.drawn or {}
  local row = FM.drawn[instance]
  if row == nil or row.game ~= game or row.cleared ~= cleared then
    row = { game = game, cleared = cleared, marks = FM.paint_row(instance, game, cleared) }
    FM.drawn[instance] = row
  end
  for d = 6, 9 do
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, K.ORB_LAYER, K.POS[d], row.marks[d] == true, instance)
  end
end

-- The class marks `game` shows by the Orb rule: class -> its rank hexagon sprite (VRFW.free_match_rank.badge), false for a
-- class that shows its orb; `cleared` = the rule its wins are read with, nil = the retail clear flag.
local function marks_of(game, cleared)
  local R, won, marks = FM.rules(), cleared or retail_cleared, {}
  if R ~= nil and R.best then
    local shown = FM.best(game, won)
    if shown == 0 then shown = badge_class(game) end
    if shown ~= 0 then marks[shown] = false end
  else
    for d = 6, 9 do
      if won(game, d) == true then marks[d] = false end
    end
  end
  for d in pairs(marks) do
    marks[d] = VRFW.free_match_rank.badge(game, d, cleared) or false
  end
  return marks
end

--- Internal: Paints row `instance` for `game` whole (orb sprites, rank hexagons, the best-orb frame) and answers the
--- class marks it shows (class -> true), which FM.draw_orb sets on every UpdateItem.
function FM.paint_row(instance, game, cleared)
  local R = FM.rules()
  local marks = {}
  pcall(paint_orbs, instance, game)
  if R ~= nil and R.best then
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, K.ORB_LAYER, instance, true)
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, K.ORB_LAYER, K.POS_BASE01, true, instance)
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, K.ORB_LAYER, K.POS_BASE02, true, instance)
    funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, K.ORB_LAYER, K.CLEAR_BASE01, false, instance)
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, K.ORB_LAYER, K.POS_CLEAR05, false, instance)
  end
  for d, hexagon in pairs(marks_of(game, cleared)) do
    marks[d] = true
    pcall(paint_badge, instance, d, hexagon or nil)
  end
  return marks
end

--- Advanced: The list's rows read their wins through `rule()` -> cleared(game, d) or nil (nil = the retail clear flag):
--- a mod whose list mode has wins of its own (VictoryRoadDeluxe's pachangas) sets it once; FM.draw_orb is the only
--- drawer of the orbs, so a row is drawn once per UpdateItem whatever the mode.
function FM.set_row_rule(owner, rule)
  FM.row_rule = { owner = owner, fn = rule }
end

-- The cleared(game, d) rule the rows use now; nil = the retail clear flag.
local function row_cleared()
  local r = FM.row_rule
  if r == nil or type(r.fn) ~= "function" then
    return nil
  end
  local ok, cleared = pcall(r.fn)
  return ok and type(cleared) == "function" and cleared or nil
end

--- Advanced: The match the list starts for a game and class comes from `rule(game, class)` -> the game and class whose
--- prizes that match gives, false = it is known to give none, nil = the game's own row: a mod whose list mode plays
--- another match (VictoryRoadDeluxe's pachangas) sets it once.
function FM.set_match_rule(owner, rule)
  FM.match_rule = { owner = owner, fn = rule }
end

--- Advanced: The game and class whose prizes the match shown gives (FM.set_match_rule); nil when it gives none.
function FM.match_row(game, class)
  local r = FM.match_rule
  if r ~= nil then
    local ok, its_game, its_class = pcall(r.fn, game, class)
    if not ok then
      Log("match rule of", r.owner, tostring(its_game))
    elseif its_game == false then
      return nil
    elseif its_game ~= nil then
      return its_game, its_class
    end
  end
  return game, class
end

--- Advanced: The class marks a list row of `game` shows now (its orbs, or their rank hexagons), lowest class first:
--- { { class, atlas, sprite }, ... } (crc32); empty while another list uses the screen (FM.off).
function FM.class_marks(game)
  local out = {}
  if FM.off() then
    return out
  end
  for d, hexagon in pairs(marks_of(game, row_cleared())) do
    out[#out + 1] = { class = d, atlas = K.ORB_ATLAS,
      sprite = hexagon or VRFW.match_difficulty.class_orb(game, d) or K.ORB_SPRITE[d] }
  end
  table.sort(out, function(a, b) return a.class < b.class end)
  return out
end

--- Internal: text for a text id; answers the string.
function FM.text(id)
  local s = VRFW.host.command(K.TEXT_GET, id)
  if type(s) == "string" and s ~= "" then
    return s
  end
  return nil
end

--- Advanced: Answers true when the difficulty is locked for game and story.
function FM.locked(game, story)
  local t = FM.diffs(game) or {9}
  return VRFW.free_match_lock.retail_locked(game, story, t[#t] - 6) and VRFW.free_match_lock.retail_locked(game, story, t[1] - 6)
end

-- Internal: the opponent `game` decided on the list; true = handled here (locked, or the one-class match)
function FM.decide(game, story)
  local R = FM.rules()
  if R.together and FM.locked(game, story) then
    local locked = FM.text(K.TXT_LOCKED)
    if locked ~= nil then
      funcLuaMenuCommand(1558704558, K.MENU, false)
      funcLuaCommand(2599933690, 0, VRFW.name_ids.sy0003)
      VRFW.question.notice(locked)
      funcLuaMenuCommand(1558704558, K.MENU, true)
    else
      funcLuaCommand(VRFW.commands.SND_PLAY_SE, VRFW.name_ids.sy0003)
    end
    return true
  end
  local diffs = FM.diffs(game)
  if not R.direct or diffs == nil or #diffs ~= 1 then
    return false
  end
  local text = 2509321689 --[[¿Empezar partido?]]
  local ok, team = funcLuaCommand(VRFW.commands.GAME_RIVAL_TEAM, game)
  if ok then
    local ok2, name = funcLuaCommand(VRFW.commands.TEAM_INFO, team, 2)
    local ask = FM.text(K.TXT_ASK)
    if ok2 and name ~= nil and name ~= "" and ask ~= nil and string.find(ask, "{1}", 1, true) then
      text = VRFW.text_fold.fill_template(ask, name)
    end
  end
  funcLuaMenuCommand(1558704558, K.MENU, false)
  if not VRFW.question.ask(text, {on_open = function() funcLuaCommand(VRFW.commands.QUESTION_OPEN_CUE, 0, 1, 0) end}) then
    funcLuaMenuCommand(1558704558, K.MENU, true)
    return true
  end
  -- the steps of soccer_vs_cpu_class_select_menu OnDecideFocus, at the opponent's only class
  local diff = diffs[1]
  if funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, VRFW.name_ids.soccer_top_menu) then
    if VRFW.param.has(VRFW.menu_keys.TOP_MENU_MATCH) then
      VRFW.param.clear(VRFW.menu_keys.TOP_MENU_MATCH)
    end
    VRFW.param.set(VRFW.menu_keys.TOP_MENU_MATCH, 1)
  end
  BrightFadeAllMenu(VRFW.name_ids.fade_menu_encount, true)
  local ret, ret2 = funcLuaCommand(VRFW.commands.GAME_INFO, game, 4)
  if not ret then
    ret2 = 3468355528 --[[s90g001]]
  end
  funcLuaCommand(VRFW.commands.SET_PRE_MATCH_SOCCER_GAME_ID, game)
  funcLuaCommand(VRFW.commands.DIFFICULTY_HELPER, diff)
  VRFW.free_match_rank.arm(game, diff)
  local okr = funcLuaCommand(VRFW.commands.RESERVE_SOCCER, game, ret2, diff)
  Log("reserve", game, ret2, diff, okr)
  funcLuaCommand(VRFW.commands.CLOSE_MENU_OBJECT, K.MENU)
  return true
end

-- the focused opponent's game (0 = none)
local function Focused()
  local ok, g = funcLuaMenuCommand(VRFW.commands.LIST_FOCUS_DATA, 0)
  if ok and type(g) == "number" then
    return g
  end
  return 0
end

-- Advanced: the team of `game`'s row of class `d` (nil = no answer)
function FM.team(game, d)
  local has, team = VRFW.host.command(VRFW.commands.GAME_RIVAL_TEAM, game, d)
  if has and type(team) == "number" and team ~= 0 then
    return team
  end
  return nil
end

-- the retail chunk's locals (the host's map; nil without VRFW.debug)
local function HostL()
  return VRFW.host ~= nil and VRFW.host.locals("soccer_vs_cpu_list_menu") or nil
end

-- the preview's team name and emblem for `team` (the retail OnChangeFocus steps)
local function TeamHeader(team)
  local has, name = VRFW.host.command(VRFW.commands.TEAM_INFO, team, 2)
  if has then
    funcLuaMenuCommand(VRFW.commands.SET_MENU_TEXT_STRING, VRFW.name_ids.mainmenu90_34_cpu_team_formation, VRFW.name_ids._text_team_name01, name or "", 0)
  end
  local has2, emblem = VRFW.host.command(VRFW.commands.TEAM_INFO, team, 6, 0)
  if has2 then
    funcLuaMenuCommand(VRFW.commands.SET_ICON_TEXTURE, VRFW.name_ids.mainmenu90_34_cpu_team_formation, 0, VRFW.name_ids._cpu_icon_emblem_dmy01, VRFW.name_ids.cpu_icon_emblem_dmy01, emblem)
    local L = HostL()
    if L ~= nil then
      pcall(function() L.n10 = emblem end)
    end
  end
end

local function RePreview()
  local g = Focused()
  local d = g ~= 0 and FM.preview(g) or nil
  if d == nil or UpdateDifficult == nil then
    return
  end
  local team = FM.team(g, d)
  local L = HostL()
  local set = false
  if team ~= nil and L ~= nil then
    local ok, cur = pcall(function() return L.n2 end)
    if ok and cur ~= team then
      set = pcall(function() L.n2 = team end)
      if set then
        TeamHeader(team)
      end
    elseif ok then
      set = true
    end
  end
  UpdateDifficult(d)
  if team ~= nil and not set and UpdateFormation ~= nil then
    TeamHeader(team)
    UpdateFormation(team, g)             -- no access to the chunk's locals: draw the class's team once
  end
end

--- Advanced: Listeners called when the shown team changes.
FM.shown_team_listeners = FM.shown_team_listeners or {}
--- Internal: key of the shown team, or nil.
FM.shown = nil
--- Internal: handles a shown-team change for game, d, team.
function FM.shown_team_changed(game, d, team)
  local key = tostring(game) .. ":" .. tostring(d) .. ":" .. tostring(team)
  if FM.shown == key then
    return
  end
  FM.shown = key
  for id, fn in pairs(FM.shown_team_listeners) do
    local ok, why = pcall(fn, game, d, team)
    if not ok then
      Log("shown team listener", id, tostring(why))
    end
  end
end

-- PreviewClass = false: the preview's "Lv." label, level number and class badge hidden
local function HideClass()
  local R = FM.rules()
  if R == nil or R.cls or FM.off() then
    return
  end
  funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, VRFW.name_ids.mainmenu90_34_cpu_team_formation, VRFW.name_ids._chronicle_gtxt_lv01, false, 0)
  funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, VRFW.name_ids.mainmenu90_34_cpu_team_formation, VRFW.name_ids._chronicle_lv_num_dmy01, false, 0)
  funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, VRFW.name_ids.mainmenu90_34_cpu_team_formation, VRFW.name_ids._cpu_icon_class_dmy01, false, 0)
  funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, VRFW.name_ids.mainmenu90_34_cpu_team_formation, 0, VRFW.name_ids.num_chronicle_lv --[[the "Nv." number]], false)
end

-- the preview's "Lv." number: the level of the shown class's row, as its class card (retail: the average of the team's players)
local function RowLevel(game)
  local L = HostL()
  local read, d = pcall(function() return L.n8 end)
  if not read or type(d) ~= "number" or type(game) ~= "number" then
    return
  end
  local has, level = VRFW.host.command(VRFW.commands.VRFW_TEAM_ROW_LEVEL, game, d)
  local prim = has == true and funcLuaMenuCommand(VRFW.commands.PRIM_INDEX, VRFW.name_ids.mainmenu90_34_cpu_team_formation, 0, VRFW.name_ids.num_chronicle_lv)
  if prim then
    funcLuaMenuCommand(VRFW.commands.PRIM_VALUE, VRFW.name_ids.mainmenu90_34_cpu_team_formation, 0, prim, level)
  end
end

if VRFW.host ~= nil then
  VRFW.host.on("soccer_vs_cpu_list_menu", "OnInit", {
    id = "menu_engine.free_match_difficulty", phase = "before",
    fn = function()
      FM.cache = nil                 -- the table may change between opens (a reload), a gate between two opens
      FM.shown = nil
      FM.badged = nil
      FM.drawn = nil                 -- the rows draw whole again at their first UpdateItem (ranks recorded at the match result)
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "UpdateDifficult", {
    id = "menu_engine.free_match_difficulty.shown_team", phase = "around",
    fn = function(nxt, d, ...)
      local L = HostL()
      local game, team = nil, nil
      if L ~= nil and type(d) == "number" and not FM.off() then
        local ok, g = pcall(function() return L.n5 end)
        if ok and type(g) == "number" and g ~= 0 then
          game = g
          team = FM.team(g, d)
        end
      end
      if team ~= nil then
        local ok, cur = pcall(function() return L.n2 end)
        if ok and cur ~= team and pcall(function() L.n2 = team end) then
          local n = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM --[[created instances]], VRFW.name_ids.mainmenu90_34_cpu_team_formation)
          if type(n) == "number" and n >= 1 then
            TeamHeader(team)
          end
        end
      end
      local r = table.pack(nxt(d, ...))
      if team ~= nil then
        FM.shown_team_changed(game, d, team)
      end
      return table.unpack(r, 1, r.n)
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "OnDecideFocus", {
    id = "menu_engine.free_match_difficulty", phase = "around",
    fn = function(nxt, a1, a2, ...)
      local R = FM.rules()
      if a1 ~= K.LIST or R == nil or not (R.together or R.direct) or FM.off() then
        return nxt(a1, a2, ...)
      end
      local game = Focused()
      if game == 0 then
        return nxt(a1, a2, ...)
      end
      local ok, ret5 = funcLuaMenuCommand(VRFW.commands.LIST_FOCUS_DATA, 3)
      if not ok then
        ret5 = 0
      end
      local tab = funcLuaCommand(VRFW.commands.GET_TEMP_BYTE_FLAG, K.SAVED_TAB)
      local story = 1
      if IsStory ~= nil and IsStory(tab) and ret5 == 0 then
        story = 0
      end
      if FM.decide(game, story) then
        return
      end
      return nxt(a1, a2, ...)
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "UpdateItem", {
    id = "menu_engine.free_match_difficulty", phase = "after",
    fn = function(r, a1, a2, a3)
      if a2 == nil or a3 == nil or a3 == 0 or FM.off() then
        return
      end
      local R, cleared = FM.rules(), row_cleared()
      if cleared == nil and (R == nil or not R.best) then
        return
      end
      FM.draw_orb(a2, a3, cleared)
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "OnChangeFocus", {
    id = "menu_engine.free_match_difficulty.first_draw", phase = "around",
    fn = function(nxt, a1, ...)
      if a1 ~= K.ITEM or FM.rules() == nil or FM.off() then
        return nxt(a1, ...)
      end
      return VRFW.host.with_function("funcLuaCommand", function(raw)
        return function(id, ...)
          if id == VRFW.commands.GAME_RIVAL_TEAM and select("#", ...) == 1 then
            local game = ...
            local d = type(game) == "number" and game ~= 0 and FM.preview(game) or nil
            local team = d ~= nil and FM.team(game, d) or nil
            if team ~= nil then
              local L = HostL()
              if L ~= nil then
                pcall(function() L.n8 = d end)
              end
              return true, team
            end
          end
          return raw(id, ...)
        end
      end, nxt, a1, ...)
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "OnChangeFocus", {
    id = "menu_engine.free_match_difficulty", phase = "after",
    fn = function(r, a1)
      if a1 == K.ITEM and FM.rules() ~= nil and not FM.off() then
        RePreview()
      end
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "UpdateFormation", {
    id = "menu_engine.free_match_difficulty", phase = "after",
    fn = function(r, a1, a2)
      if a1 ~= nil and a1 ~= 0 then
        if not FM.off() then
          RowLevel(a2)
        end
        HideClass()
      end
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "OpenClassSelect", {
    id = "menu_engine.free_match_difficulty", phase = "around",
    fn = function(nxt, ...)
      local r = table.pack(nxt(...))
      if FM.rules() ~= nil and not FM.off() then
        RePreview()                  -- the retail code put the preview back on class 6
      end
      return table.unpack(r, 1, r.n)
    end,
  })
end
