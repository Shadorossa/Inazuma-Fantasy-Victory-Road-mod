-- Free-match list rows of a mod's tab (docs/framework/free-match-tabs.md §4.1): a `Teams` entry's `Rank` draws the tab's
-- rank badge on the row's left end, its `Author` follows the team's name as «[@author]». The badge layer hangs on the row
-- (Features/MenuEngine/Menus/free_match_rank_badge.toml: row instance i carries badge instance i), so it scrolls and fades with it; rows are
-- reused, so every row redraw sets or hides its badge. The list opens and closes the badge layer (its layer group); each
-- badge is hidden at its setup and drawn by its row's next UpdateItem.
if VRFW.host ~= nil then
  local R = {
    ROW = VRFW.commands.VRFW_FM_ROW,   -- CMND_VRFW_FM_ROW (game) -> rank, badge atlas, badge sprite, credit; nothing = plain row
    ITEM = VRFW.crc32("mainmenu90_19_vs_cpu_list_item"),   -- the list row layer
    BADGE = 1430706683,                -- vrfw_fm_rank_badge (the badge layer)
    PLACEHOLDER = 8407428,             -- icon_trophy01: the sprite the badge quad shows in its layout
    TEXT_MESHES = {VRFW.name_ids._text_list01_on, VRFW.name_ids._text_list01_off},
    GAME_TEAM = VRFW.commands.GAME_RIVAL_TEAM,   -- (game) -> ok, its rival team
    TEAM_NAME = VRFW.commands.TEAM_INFO,         -- (team, 2) -> ok, its name
    SPRITE = VRFW.commands.SET_SPRITE,           -- (layer, atlas, sprite, placeholder, 0, instance)
    EXIST_LAYER = VRFW.commands.IS_EXIST_LAYER,
    IS_OPEN = VRFW.commands.IS_OPEN_LAYER,
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    CREDIT = "%s [@%s]",
  }

  local log = VRFW.logger.new("VRFW.free_match_rows")

  -- Badge instance `instance` shows sprite `sprite` of atlas `atlas`, or is hidden when atlas is nil; false while the
  -- list has not opened that badge yet (the row is drawn again at its next UpdateItem).
  local function badge(instance, atlas, sprite)
    if funcLuaMenuCommand(R.EXIST_LAYER, R.BADGE) ~= true then
      return false
    end
    if funcLuaMenuCommand(R.IS_OPEN, R.BADGE, instance) ~= true then
      return false
    end
    if atlas == nil then
      funcLuaMenuCommand(R.VISIBLE, R.BADGE, instance, false)
      return true
    end
    funcLuaMenuCommand(R.SPRITE, R.BADGE, atlas, sprite, R.PLACEHOLDER, 0, instance)
    funcLuaMenuCommand(R.VISIBLE, R.BADGE, instance, true)
    return true
  end

  -- The engine calls UpdateItem for every row on every frame. Per list open: each game's row answer (ROWS) and credit
  -- text (CREDITS, false = none) are read once, each row instance's badge is drawn when its game changes (BADGED);
  -- the credit is written on every call, because the retail UpdateItem has just written the plain name again.
  local ROWS, CREDITS, BADGED = {}, {}, {}

  -- The row's name followed by its credit: the text for `game`, false when its team or name cannot be read.
  local function credit_text(game, author)
    local ok, team = funcLuaCommand(R.GAME_TEAM, game)
    if not ok then
      return false
    end
    local ok2, name = funcLuaCommand(R.TEAM_NAME, team, 2)
    if not ok2 or type(name) ~= "string" or name == "" then
      return false
    end
    return string.format(R.CREDIT, name, author)
  end

  local function credit(instance, game, author)
    if CREDITS[game] == nil then
      CREDITS[game] = credit_text(game, author)
    end
    local text = CREDITS[game]
    if text == false then
      return
    end
    for _, mesh in ipairs(R.TEXT_MESHES) do
      VRFW.host.menu_command(R.SET_TEXT, R.ITEM, mesh, text, instance)
    end
  end

  -- The row answer of `game` ({ rank, atlas, sprite, author }), read once per list open; a plain row for game 0.
  local function row_of(game)
    if type(game) ~= "number" or game == 0 then
      return {}
    end
    if ROWS[game] == nil then
      ROWS[game] = { VRFW.host.command(R.ROW, game) }
    end
    return ROWS[game]
  end

  VRFW.host.on("soccer_vs_cpu_list_menu", "OnInit", {
    id = "menu_engine.free_match_rows", phase = "before",
    fn = function()
      ROWS, CREDITS, BADGED = {}, {}, {}
    end,
  })

  -- A badge the list opens is hidden until its row draws it.
  VRFW.host.on("soccer_vs_cpu_list_menu", "OnSetupLayer", {
    id = "menu_engine.free_match_rows", phase = "after",
    fn = function(_, a1, a2)
      if a1 == R.BADGE and type(a2) == "number" then
        funcLuaMenuCommand(R.VISIBLE, R.BADGE, a2, false)
        BADGED[a2] = nil
      end
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "UpdateItem", {
    id = "menu_engine.free_match_rows", phase = "after",
    fn = function(r, a1, a2, a3)
      if type(a2) ~= "number" then
        return
      end
      local game = type(a3) == "number" and a3 or 0
      local rank, atlas, sprite, author = table.unpack(row_of(game), 1, 4)
      if BADGED[a2] ~= game then
        local ok, drawn = pcall(badge, a2, (type(rank) == "number" and rank > 0 and atlas ~= 0) and atlas or nil, sprite)
        if not ok then
          log("badge", a2, tostring(drawn))
        elseif drawn then
          BADGED[a2] = game
        end
      end
      if type(author) == "string" and author ~= "" then
        pcall(credit, a2, a3, author)
      end
    end,
  })
end
