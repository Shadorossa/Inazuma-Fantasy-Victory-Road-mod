-- lua_patch.scope: used
-- BasicQOL's team templates as the source of VRFW.team_templates (any menu that lists or plays teams) and of
-- VRFW.team_loadout (each template is a team with a stable key). The menus that switch teams are named here so the loader
-- runs this file in them: "soccer_team_dock_menu", "soccer_battle_setting_flow_formation_menu", "vrfw_skill_slot_menu",
-- "soccer_vs_mydock_menu", "sub_window_group", "victoryroaddeluxe_skill_board_menu" (its Builds screen lists the teams).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.template_source == nil then
  local Crc = VRFW.crc32
  local C = {
    INFO = Crc("CMND_BASICQOL_TEMPLATE_INFO"),
    OF_DOCK = Crc("CMND_BASICQOL_TEMPLATE_OF_DOCK"),
    LIST = Crc("CMND_BASICQOL_TEMPLATE_LIST"),
    USE = Crc("CMND_BASICQOL_TEMPLATE_USE"),
    LET_GO = Crc("CMND_BASICQOL_TEMPLATE_LET_GO"),
    RIVAL_FREE = Crc("CMND_BASICQOL_TEMPLATE_RIVAL_FREE"),
    RIVAL = Crc("CMND_BASICQOL_TEMPLATE_RIVAL"),
    PLANNED = Crc("CMND_BASICQOL_TP_TEMPLATE_LIST"),
    LOADOUT_KEY = Crc("CMND_BASICQOL_TEMPLATE_LOADOUT_KEY"),
    LOADOUT_TEAMS = Crc("CMND_BASICQOL_TEMPLATE_LOADOUT_TEAMS"),
    LOADOUT_PREFIX = Crc("CMND_BASICQOL_TEMPLATE_LOADOUT_PREFIX"),
  }
  local S = {}
  -- The other menus that list or play the templates, named here so the loader runs this file in them: the Estadio BB grids
  -- and top menus, whose Personal Teams tiles offer them.
  S.MENUS = { "enjoy_team_select_menu_campaign", "enjoy_team_select_menu_offline", "bb_stadium_top_menu", "soccer_top_menu" }
  -- The menus that place members into a team (the formation screen's swap, the bank's move to the team), named so the
  -- loader runs this file there too: VRFW.team_loadout reads the same team keys there and follows a swap at once.
  S.PLACEMENT_MENUS = { "team_dock_formation_menu", "chara_bank_menu" }
  --- The functions BasicQOL gives VRFW.team_templates and VRFW.team_loadout.
  BasicQOL.template_source = S

  local function command(id, ...)
    return VRFW.host.command(id, ...)
  end

  local function log(...)
    S.logger = S.logger or VRFW.logger.new("BasicQOL team templates")
    S.logger(...)
  end

  --- True and the template count when the stored templates can be used now.
  function S.info()
    local usable, count = command(C.INFO)
    return usable == true, type(count) == "number" and count or 0
  end

  --- The template number team set `set` holds; nil when it is no dock.
  function S.of_dock(set)
    local template = command(C.OF_DOCK, set)
    return type(template) == "number" and template or nil
  end

  --- The numbers of the templates that hold a team.
  function S.list()
    local out = {}
    local numbers = command(C.LIST)
    for number in tostring(numbers or ""):gmatch("%d+") do
      out[#out + 1] = tonumber(number)
    end
    return out
  end

  --- The card of `template` (BasicQOL.template_cards), the planned players who play in its empty places in its line-up; nil
  --- when it is empty.
  function S.card(template)
    local card = BasicQOL.template_cards.read(template)
    if card == nil then
      return nil
    end
    local slots = VRFW.team_slots()
    for place, planned in tostring(command(C.PLANNED, template) or ""):gmatch("(%d+):(%d+)") do
      place = tonumber(place)
      if place <= slots.LAST_MANAGER_SLOT and card.lineup[place] == nil then
        card.lineup[place] = tonumber(planned)
      end
    end
    return card
  end

  --- Puts `template` into a dock for `owner`: the team set; nil and the refusal code.
  function S.use(template, owner)
    return command(C.USE, template, owner, 0)
  end

  --- The template `owner` kept may leave its dock again.
  function S.let_go(owner)
    return command(C.LET_GO, owner)
  end

  --- True when the rival team set is free for a match against a stored template.
  function S.rival_free()
    return command(C.RIVAL_FREE) == true
  end

  --- Copies `template` into the rival team set for one match: the team set; nil when refused.
  function S.rival(template)
    local set = command(C.RIVAL, template)
    return type(set) == "number" and set or nil
  end

  --- The stable key of the template in team set `set` (VRFW.team_loadout); nil when that set is no dock.
  function S.key(set)
    local key = command(C.LOADOUT_KEY, set)
    return (type(key) == "string" and key ~= "") and key or nil
  end

  --- Every template that has players: { { key, number, handles } } (VRFW.team_loadout; number = the template's number).
  function S.teams()
    local text = command(C.LOADOUT_TEAMS)
    if type(text) ~= "string" then
      return nil
    end
    local out = {}
    for line in text:gmatch("[^\n]+") do
      local number, key, list = line:match("^(%d+)\t([^\t]+)\t(.*)$")
      if key ~= nil then
        local handles = {}
        for h in list:gmatch("[^,]+") do
          handles[#handles + 1] = tonumber(h, 16)
        end
        out[#out + 1] = { key = key, number = tonumber(number), handles = handles }
      end
    end
    return out
  end

  --- How many templates the save keeps (the slots of a player's dock builds); nil when not ready.
  function S.capacity()
    local usable, count = S.info()
    return usable and count > 0 and count or nil
  end

  --- The name of template `number`; nil when it is empty or has none.
  function S.name(number)
    local card = S.card(number)
    return card ~= nil and type(card.name) == "string" and card.name ~= "" and card.name or nil
  end

  --- The crest (emblem id) of template `number`; nil when it is empty or has none.
  function S.emblem(number)
    local card = S.card(number)
    return card ~= nil and type(card.emblem) == "number" and card.emblem ~= 0 and card.emblem or nil
  end

  --- The text every template's key starts with: a kept team whose key starts with it and is no template now is gone.
  function S.prefix()
    local prefix = command(C.LOADOUT_PREFIX)
    return type(prefix) == "string" and prefix ~= "" and prefix or nil
  end

  local function register_templates(TT)
    local ok, why = TT.set_source({ info = S.info, of_dock = S.of_dock, list = S.list, card = S.card, use = S.use,
      let_go = S.let_go, rival_free = S.rival_free, rival = S.rival })
    if not ok then log("team templates source not set:", tostring(why)) end
  end

  local function register_loadouts(TL)
    local ok, why = TL.set_source({ key = S.key, teams = S.teams, capacity = S.capacity, name = S.name,
      emblem = S.emblem, prefix = S.prefix })
    if not ok then log("team loadout source not set:", tostring(why)) end
  end

  -- VRFW's own menu files run first in every menu, so the service is there.
  if VRFW.team_templates ~= nil then
    register_templates(VRFW.team_templates)
  end
  if VRFW.team_loadout_setup ~= nil then
    register_loadouts(VRFW.team_loadout_setup)
  else
    VRFW.team_loadout_queue = VRFW.team_loadout_queue or {}
    table.insert(VRFW.team_loadout_queue, register_loadouts)
  end
end
