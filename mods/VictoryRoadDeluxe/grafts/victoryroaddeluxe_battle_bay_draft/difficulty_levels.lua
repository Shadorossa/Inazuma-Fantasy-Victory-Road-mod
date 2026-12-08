-- The mod's rival levels on the Estadio BB settings (Ajustes): the levels of [config.battle_bay_difficulty] (Novato …
-- Destin Must Lose) instead of the game's four, the level picked kept per save slot and scope ("free" = the free match's
-- settings, "run" = the Campaign grid's) by the script battle_bay_difficulty.lua, and a match asked to play a level on
-- the row «Rival difficulty» (CMND_VRFW_MATCH_OPTION_NEXT: the CPU teams only, whatever the row holds). Shared by
-- difficulty_free.lua, run_settings.lua and run_match.lua.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_difficulty = {
  LEVEL = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY@,
  SET = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY_SET@,
  OPTION_NEXT = @crc:CMND_VRFW_MATCH_OPTION_NEXT@,
  RIVAL_ROW = "VictoryRoadDeluxe.rival_difficulty", -- the row the level is a value of (options.toml)
  SIZE_BY_ROWS = { [1] = 0, [2] = 0, [3] = 1, [4] = 2, [5] = 6, [6] = 3 }, -- the window's size code per row count (sub_window_group getMaxParamNum)
}

function VictoryRoadDeluxe.battle_bay_difficulty_log(...)
  VictoryRoadDeluxe.battle_bay_logger(VictoryRoadDeluxe.battle_bay_difficulty, "VictoryRoadDeluxe.battle_bay_difficulty")(...)
end

-- The levels of scope `scope`: { index = chosen level (0-based), game = its game AI index (-1 = none), names = the value
-- name of each level on the row «Rival difficulty» }.
function VictoryRoadDeluxe.battle_bay_difficulty_levels(scope)
  local r = table.pack(VRFW.host.try_command(VictoryRoadDeluxe.battle_bay_difficulty.LEVEL, scope))
  if not r[1] or type(r[2]) ~= "number" or type(r[3]) ~= "number" then
    error("the levels were not answered (" .. tostring(r[2]) .. ")")
  end
  local names = {}
  for i = 4, r.n do
    names[#names + 1] = r[i]
  end
  if #names == 0 or names[r[2] + 1] == nil then
    error("no level offered ([config.battle_bay_difficulty] levels)")
  end
  return { index = r[2], game = r[3], names = names }
end

-- Keeps level `index` (0-based) for scope `scope`; logs when it is not kept.
function VictoryRoadDeluxe.battle_bay_difficulty_keep(index, scope)
  local ok, stored = VRFW.host.try_command(VictoryRoadDeluxe.battle_bay_difficulty.SET, index, scope)
  if not ok or stored ~= true then
    VictoryRoadDeluxe.battle_bay_difficulty_log("level " .. tostring(index) .. " not kept (" .. tostring(stored) .. ")")
  end
end

-- The text key of value `name` of the row «Rival difficulty» (a value's text is a text name of the row's mod).
function VictoryRoadDeluxe.battle_bay_difficulty_text_key(name)
  return string.match(VictoryRoadDeluxe.battle_bay_difficulty.RIVAL_ROW, "^[^.]+") .. "." .. name
end

-- The text of the chosen level of scope `scope`.
function VictoryRoadDeluxe.battle_bay_difficulty_text(scope)
  local L = VictoryRoadDeluxe.battle_bay_difficulty_levels(scope)
  return VRFW.host.text(VictoryRoadDeluxe.battle_bay_difficulty_text_key(L.names[L.index + 1]))
end

-- The level window's arguments with the mod's levels of scope `scope`: count, texts, size code and focus / check row.
function VictoryRoadDeluxe.battle_bay_difficulty_window(scope)
  local D = VictoryRoadDeluxe.battle_bay_difficulty
  local L = VictoryRoadDeluxe.battle_bay_difficulty_levels(scope)
  local ids = {}
  for i, name in ipairs(L.names) do
    local key = VictoryRoadDeluxe.battle_bay_difficulty_text_key(name)
    local id = VRFW.host.command(VRFW.commands.VRFW_TEXT_ID, key)
    if type(id) ~= "number" or id == 0 then
      error("no text " .. tostring(key))
    end
    ids[i] = id
  end
  local code = D.SIZE_BY_ROWS[#ids]
  if code == nil then
    error(#ids .. " levels: no window size for that many rows")
  end
  return #ids, ids, code, L.index, L.index
end

-- The next match plays level `name` on the row «Rival difficulty» (false / nil: the row's stored value again).
function VictoryRoadDeluxe.battle_bay_difficulty_play(name)
  local D = VictoryRoadDeluxe.battle_bay_difficulty
  local asked, queued = VRFW.host.try_command(D.OPTION_NEXT, D.RIVAL_ROW, name or false)
  if not asked or queued ~= true then
    VictoryRoadDeluxe.battle_bay_difficulty_log("level " .. tostring(name) .. " not asked for the next match (" .. tostring(queued) .. ")")
  end
end
