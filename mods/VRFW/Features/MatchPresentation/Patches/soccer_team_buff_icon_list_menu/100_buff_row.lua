--- Internal: the team buff row's one question a frame (soccer_team_buff_icon_list_menu).
VRFW.buff_row = type(VRFW.buff_row) == "table" and VRFW.buff_row or {}
do
  local B = VRFW.buff_row
  -- Retail Step asks the game about every icon of the row on every frame (29 players and their aura, the special
  -- tactics, the technical combo and each of the 39 buff types) and places every shown tile again, about 100 commands
  -- a frame. The four functions that do it depend on those answers alone and end in the same state for the same
  -- answers, so the loader asks them all in one native pass (CMND_VRFW_ANSWERS_CHANGED, docs/framework/menu-event.md
  -- «Answer watches») and the four run only in a frame where one changed, after a callback of a layer of the menu, or
  -- after VRFW.buff_row.redraw(). Step itself, and the build charge effect it advances, run on every frame.
  local WATCH = VRFW.crc32("VRFW.buff_row")
  local TILE = 1516973567               -- soccer00_51_team_buff_icon, one instance per buff type
  local CONTROLLED = 3714366395         -- () -> ok, the controlled player's handle
  local TEAM_PLAYER = 66484325          -- (team, place, true) -> ok, handle
  local AURA = 26                       -- the field of SOCCER_CHARA_INFO with the aura's attribute
  local PLAYERS = 29
  local SUPER_TACTICS = 2188810356      -- (team, 0 / 1) -> ok, id / seconds left (shown rounded up: «^»)
  local TECHNICAL_COMBO = 705898086     -- (0 / 1) -> ok, team / count
  local TEAM_BUFF = 4018353732          -- (handle, type, 1) -> ok, amount, buff or not: no amount = the icon is off
  local NO_TEAM = 255
  -- The per-frame functions, in Step's order: the first asks, the others follow its answer.
  local UPDATES = { "UpdateAuraBuffCharaIcon", "UpdateSuperTacticsBuffIcon", "UpdateTechnicalComboBuffIcon", "UpdateTeamBuffIconListIcon" }

  local watching = false   -- the loader keeps this menu's questions
  local due = true         -- the row must be drawn at the next Step whatever the answers
  local run = true         -- this frame draws the row

  --- VRFW.buff_row.redraw(): the game draws its team buff row again at the next Step (a script that places its tiles moved the row). Safe at load.
  function B.redraw()
    due = true
  end

  -- The questions, one per line, with the team and the types that retail's OnInit just read.
  local function questions()
    local ok, team = GetSoccerTeamInfo(0)
    team = ok and team or NO_TEAM
    local rows = { CONTROLLED .. "" }
    local function add(...)
      rows[#rows + 1] = table.concat({ ... }, " ")
      return #rows
    end
    for place = 0, PLAYERS - 1 do
      local player = add(TEAM_PLAYER, team, place, "true")
      add(VRFW.commands.SOCCER_CHARA_INFO, "@" .. player .. ".2", AURA)
    end
    add(SUPER_TACTICS, team, 0)
    add("^" .. SUPER_TACTICS, team, 1)
    add(TECHNICAL_COMBO, 0)
    add(TECHNICAL_COMBO, 1)
    for kind = 0, (tonumber(VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, TILE)) or 0) - 1 do
      if MENU_DEF.IsVisibleTeamBuffIconType(kind) then
        add(TEAM_BUFF, "@1.2", kind, 1)
      end
    end
    return table.concat(rows, "\n")
  end

  if not B.wrapped then
    --- Internal: true once this script tried to wrap the row's functions.
    B.wrapped = true
    local log = VRFW.logger.new("VRFW buff row")
    -- the callbacks first: without them a tile set up again could stay as the setup left it, so nothing is left out
    local missing = nil
    for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnCloseLayer" }) do
      local ok, why = VRFW.host.wrap_once(point, "VRFW.buff_row", function(previous, ...)
        due = true
        return previous(...)
      end, { create = true })
      if not ok then
        missing = point .. " (" .. tostring(why) .. ")"
      end
    end
    for _, name in ipairs(UPDATES) do
      if type(rawget(_ENV, name)) ~= "function" then
        missing = name
      end
    end
    if missing == nil then
      local ok, why = VRFW.host.wrap_once("OnInit", "VRFW.buff_row", function(previous, ...)
        previous(...)
        due = true
        -- a refused list is logged by the loader with its reason; the game then asks everything itself
        watching = VRFW.host.command(VRFW.commands.VRFW_ANSWERS_WATCH, WATCH, questions()) == true
      end)
      if not ok then
        missing = "OnInit (" .. tostring(why) .. ")"
      end
    end
    if missing ~= nil then
      log("no " .. missing .. " to wrap in this script: the game asks for every icon on every frame")
    else
      for i, name in ipairs(UPDATES) do
        local retail = rawget(_ENV, name)
        _ENV[name] = function(...)
          if i == 1 then
            -- frame-calls: one command in place of about 100 retail ones; asked on a due frame too: the answers the row is drawn from are the ones the next frame is compared with
            run = not watching or VRFW.host.command(VRFW.commands.VRFW_ANSWERS_CHANGED, WATCH) ~= false or due
            due = false
          end
          if run then
            return retail(...)
          end
        end
      end
    end
  end
end
