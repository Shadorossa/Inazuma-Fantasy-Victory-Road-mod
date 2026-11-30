-- BasicQOL extra formations: the picker's lists get the formations the game never offers, ordered by their names'
-- numbers; the picker's row count follows the rows added (CMND_VRFW_LIST_ROWS, docs/framework/limits.md section 4).
@UPV@
@EARLY_WRAP@
BasicQOL = BasicQOL or {}
BasicQOL.formation_picker = BasicQOL.formation_picker or {}
local picker = BasicQOL.formation_picker
picker.OWNER = "BasicQOL.formations"
-- The command names of the picker. This block runs when the menu script loads the include, before the menu's own
-- framework patches made VRFW.commands, so the names are turned into ids only when a command is sent.
picker.LIST = "BASICQOL_FORMATION_LIST"
picker.GROUP = "BASICQOL_FORMATION_GROUP"
picker.LANGUAGE = "GET_LANGUAGE_CODE"
-- VRFW's native list row count (CMND_VRFW_LIST_ROWS): a command sent by id like the others, not a Lua global.
picker.ROWS = "VRFW_LIST_ROWS"
-- The framework's name of the formation picker's row count (VRFW options.toml [limits.lists]).
picker.ROW_COUNT = "formation_picker"
-- The retail functions whose upvalues hold the picker's lists.
picker.FUNCTIONS = { "OnInitFormationCommon", "UpdateListItem", "OnMoveListItem" }
picker.filled = false

function picker.log(...)
  picker.logger = picker.logger or VRFW.logger.new("BasicQOL formations:")
  picker.logger(...)
end

-- Script list `name` as a list of formation ids, in one command (the script answers "id,id,..."; empty when it does not
-- answer).
function picker.ids(name)
  local text = VRFW.host.command(VRFW.commands[picker.LIST], name)
  local out = {}
  if type(text) == "string" then
    for id in text:gmatch("%d+") do
      out[#out + 1] = tonumber(id)
    end
  end
  return out
end

-- The ids of script list `name` as a set.
function picker.set_of(name)
  local set = {}
  for _, id in ipairs(picker.ids(name)) do
    set[id] = true
  end
  return set
end

-- The retail picker list whose every id is in `allowed`.
function picker.find(allowed)
  return upvalue_find(picker.FUNCTIONS, function(list)
    if #list == 0 then
      return false
    end
    for i = 1, #list do
      if not allowed[list[i]] then
        return false
      end
    end
    return true
  end)
end

-- Appends the ids of script list `name` to `list` (each once); answers the rows added.
function picker.append(list, name)
  local have, added = {}, 0
  for i = 1, #list do
    have[list[i]] = true
  end
  for _, id in ipairs(picker.ids(name)) do
    if id ~= 0 and not have[id] then
      list[#list + 1] = id
      have[id] = true
      added = added + 1
    end
  end
  return added
end

-- The sort groups of `language` (formation id -> group), in one command (the script answers "id=group,...").
function picker.groups(language)
  local text = VRFW.host.command(VRFW.commands[picker.GROUP], language)
  local out = {}
  if type(text) == "string" then
    for id, group in text:gmatch("(%d+)=(%d+)") do
      out[tonumber(id)] = tonumber(group)
    end
  end
  return out
end

-- Orders `list` by the sort groups `groups`; rows of one group keep their order, unknown rows go last.
function picker.sort(list, groups)
  local keyed = {}
  for i = 1, #list do
    local group = groups[list[i]]
    keyed[i] = { id = list[i], group = (group and group > 0) and group or math.huge, position = i }
  end
  table.sort(keyed, function(a, b)
    if a.group ~= b.group then
      return a.group < b.group
    end
    return a.position < b.position
  end)
  for i = 1, #list do
    list[i] = keyed[i].id
  end
end

-- Fills both pickers' lists once per menu: the 11-a-side list with the extra 11-a-side formations, the 5-a-side list
-- with the offered and the extra 5-a-side ones.
function picker.fill()
  if picker.filled then
    return
  end
  picker.filled = true
  local game = picker.set_of("game")
  if next(game) == nil then
    return
  end
  local five_game, five_extra = picker.set_of("five_game"), picker.set_of("five_extra")
  local any_five, eleven_game = {}, {}
  for id in pairs(five_game) do
    any_five[id] = true
  end
  for id in pairs(five_extra) do
    any_five[id] = true
  end
  for id in pairs(game) do
    if not five_game[id] then
      eleven_game[id] = true
    end
  end
  picker.eleven, picker.five = picker.find(eleven_game), picker.find(any_five)
  picker.eleven_added = picker.eleven and picker.append(picker.eleven, "eleven_extra") or 0
  picker.five_added = picker.five and (picker.append(picker.five, "five_game") + picker.append(picker.five, "five_extra")) or 0
  local language = VRFW.host.command(VRFW.commands[picker.LANGUAGE])
  language = type(language) == "number" and language or -1
  local groups = picker.groups(language)
  for _, list in ipairs({ picker.eleven, picker.five }) do
    picker.sort(list, groups)
  end
  picker.log("rows added: 11-a-side", picker.eleven_added, "5-a-side", picker.five_added)
end

-- The picker opens on the current formation's size: its row count follows the rows this graft added to that list.
function picker.open()
  picker.fill()
  local current = type(GetApplyFormationId) == "function" and GetApplyFormationId() or nil
  local added = VRFW.formation.is_five_a_side(current) and picker.five_added or picker.eleven_added
  added = added or 0
  local answered = VRFW.host.command(VRFW.commands[picker.ROWS], picker.ROW_COUNT, added)
  if answered ~= added then
    picker.log("picker rows: asked", added, "answered", answered, "(the picker shows the game's rows plus the answered ones)")
  end
end

-- Runs `before` ahead of the game's function; a failure of `before` is logged and the game's function still runs.
function picker.before(before)
  return function(game_function)
    return function(...)
      local ok, err = pcall(before, ...)
      if not ok then
        picker.log("error:", tostring(err))
      end
      return game_function(...)
    end
  end
end

-- The include runs before the menu's framework library made VRFW.host, so the wraps wait in VRFW.host_queue until it loads.
for _, name in ipairs(picker.FUNCTIONS) do
  wrap_when_hosted(name, picker.before(picker.fill), { id = picker.OWNER .. "." .. name })
end
wrap_when_hosted("OnOpenGeneralSubListLayer", picker.before(picker.open), { id = picker.OWNER .. ".OnOpenGeneralSubListLayer" })
