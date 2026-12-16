-- vrfw: after = "kit_picker.lua"
-- Emblem picker data: the team and series names of an emblem and the emblems of a series, read on the first use.
-- Emblem picker data (docs/mods/basicqol.md, B3): the team and series names the picker's info line shows for an
-- emblem, and the emblems of a series tab, both from the game tables (belong_team, item_config, chara_series).
BasicQOL = BasicQOL or {}

local T = require "lib/original_names_tables"
local Catalogue = VRFW.catalogue
local u32 = VRFW.ids.unsigned
local log, warn = VRFW.logger("emblem_picker")

local team_text_of = nil
-- Emblem -> the name text of the first belong_team row that wears it in any era, read once.
local function emblem_teams()
  if team_text_of then
    return team_text_of
  end
  team_text_of = {}
  local found = 0
  for _, row in ipairs(Catalogue.teams() or {}) do
    for _, emblem in pairs(row.emblems or {}) do
      if emblem ~= 0 and row.name_text ~= 0 and team_text_of[emblem] == nil then
        team_text_of[emblem] = row.name_text
        found = found + 1
      end
    end
  end
  log(string.format("%d emblem(s) named after their team", found))
  return team_text_of
end

local series_text_of = nil
-- Series type -> its name text, read once.
local function series_texts()
  if series_text_of then
    return series_text_of
  end
  series_text_of = {}
  for _, series in ipairs(Catalogue.series()) do
    if series_text_of[series.ty] == nil then
      series_text_of[series.ty] = series.name_text
    end
  end
  return series_text_of
end

-- The text `id` of game text table `tbl` in the game's language (English when the language lacks the table); nil
-- when there is none.
local function game_text(tbl, id)
  local ok, s = pcall(VRFW.names.text, tbl, id)
  return ok and s or nil
end

-- The first series type of `emblem` in item_config's series rows; nil when it has none.
local function series_of(emblem)
  local types = Catalogue.item_series()[emblem]
  local first = nil
  for ty in pairs(types or {}) do
    if first == nil or ty < first then
      first = ty
    end
  end
  return first
end

--- CMND_BASICQOL_EMBLEM_NAMES (emblem[, team text, series text]) -> { team, series }: texts in the game's language,
--- "" for one the tables do not give (the picker then shows the emblem item's own name). A team or series name text
--- given (not 0: the names a series' emblem tab gives, CMND_VRFW_EMBLEM_TAB_NAMES) is read in place of the one the
--- tables give.
function BasicQOL.EmblemNames(emblem, team_text, series_text)
  if type(emblem) ~= "number" then
    return { team = "", series = "" }
  end
  emblem = u32(emblem)
  team_text = type(team_text) == "number" and u32(team_text) or 0
  series_text = type(series_text) == "number" and u32(series_text) or 0
  local ok, team = pcall(function()
    return game_text(T.TEAM, team_text ~= 0 and team_text or emblem_teams()[emblem])
  end)
  if not ok then
    warn("team name of emblem " .. tostring(emblem) .. " not read (" .. tostring(team) .. ")")
    team = nil
  end
  local ok_series, series = pcall(function()
    if series_text ~= 0 then
      return game_text(T.SERIES_TEXT, series_text)
    end
    local ty = series_of(emblem)
    return ty and game_text(T.SERIES_TEXT, series_texts()[ty]) or nil
  end)
  if not ok_series then
    warn("series name of emblem " .. tostring(emblem) .. " not read (" .. tostring(series) .. ")")
    series = nil
  end
  return { team = team or "", series = series or "" }
end

-- Emblem -> true for the game's emblems nothing gives, read once (nil until read).
local unobtainable = nil

--- The game's emblems the player cannot obtain, as a set (emblem -> true): an emblem of the game's own emblem table that
--- no item table of [config.emblem_picker] givers lists (shop goods, match prizes, tournament rewards, the common prize
--- table; read with the mods' changes, so a mod that sells or awards one makes it obtainable). Empty when a table cannot
--- be read: then nothing is hidden. Mod emblems are never in it.
function BasicQOL.unobtainable_emblems()
  if unobtainable ~= nil then
    return unobtainable
  end
  unobtainable = {}
  local given = {}
  for _, source in ipairs(VRFW.config("emblem_picker.givers", {})) do
    local ok, rows = pcall(VRFW.table.rows, source.table, { source.column })
    if not ok or type(rows) ~= "table" then
      warn("giver table " .. tostring(source.table) .. " not readable (" .. tostring(rows) .. "): no emblem hidden")
      return unobtainable
    end
    for _, row in ipairs(rows) do
      local id = u32(row[source.column] or 0)
      if id ~= 0 then
        given[id] = true
      end
    end
  end
  local ok, rows = pcall(VRFW.table.game_rows, "item/item_emblem", { "id" })
  if not ok or type(rows) ~= "table" then
    warn("the game's emblem table not readable (" .. tostring(rows) .. "): no emblem hidden")
    return unobtainable
  end
  local n = 0
  for _, row in ipairs(rows) do
    local id = u32(row.id or 0)
    if id ~= 0 and not given[id] then
      unobtainable[id] = true
      n = n + 1
    end
  end
  log(string.format("%d game emblem(s) nothing gives: no missing tile, not in the totals", n))
  return unobtainable
end

-- Series type -> the number of emblems item_config gives it (0 = every emblem of the emblem table), the unobtainable
-- ones left out, read once.
local totals = nil

--- CMND_BASICQOL_EMBLEM_TOTAL (series type, 0 = every series) -> the emblems the game has in that series that the player
--- can obtain.
function BasicQOL.EmblemTotal(series_type)
  if totals == nil then
    totals = { [0] = 0 }
    local series = Catalogue.item_series()
    local hidden = BasicQOL.unobtainable_emblems()
    for emblem in pairs(Catalogue.emblem_ids() or {}) do
      if not hidden[emblem] then
        totals[0] = totals[0] + 1
        for ty in pairs(series[emblem] or {}) do
          totals[ty] = (totals[ty] or 0) + 1
        end
      end
    end
    log(string.format("%d emblem(s) the player can obtain in the emblem table", totals[0]))
  end
  return totals[type(series_type) == "number" and series_type or 0] or 0
end
