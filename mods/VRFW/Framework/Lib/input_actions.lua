-- Advanced: Library: the input actions the mods declare (VRFW.Menu.Input `[[VRFW.Menu.InputAction]]`), read once per VM.
-- The controllers (`ctrl`) are left to the build (vrfw_content game_rules::input::ActionDecl::ctrls), their one reader:
-- a match poll reads the controller the game selected (VRFW.ai.input.on), a menu poll names its menu's controller.

local M = {}

local INPUT_TYPE = "VRFW.Menu.Input"
local ACTION_ENTRY = "Action"

local PAD = { SELECT = 0, BACK = 0, VIEW = 0, LS = 1, L3 = 1, RS = 2, R3 = 2, START = 3, MENU = 3, UP = 4, RIGHT = 5,
  DOWN = 6, LEFT = 7, LT = 8, L2 = 8, ZL = 8, RT = 9, R2 = 9, ZR = 9, LB = 10, L1 = 10, L = 10, RB = 11, R1 = 11, R = 11,
  Y = 12, TRIANGLE = 12, B = 13, CIRCLE = 13, A = 14, CROSS = 14, X = 15, SQUARE = 15 }

local cache = nil

local function pad_index(v)
  if type(v) == "number" then
    return (v >= 0 and v <= 15) and math.floor(v) or nil
  end
  if type(v) == "string" then
    return PAD[string.upper(v)]
  end
  return nil
end

local function key_index(v)
  if type(v) == "number" then
    return (v >= 0 and v <= 255) and math.floor(v) or nil
  end
  if type(v) == "string" and string.match(v, "^%a$") then
    return string.byte(string.upper(v)) - string.byte("A")
  end
  return nil
end

-- One action record as { id, name (the command), command (its crc32), category, pad, key, pad_mask, vk, focus ("" when
-- none: the focused thing it acts on in its screens, VRFW.focus.acts), mod }.
local function entry_of(a, mod)
  local pad, key = pad_index(a.pad), key_index(a.keyboard)
  return {
    id = a.id, name = a.command, command = VRFW.crc32(a.command), category = tostring(a.category or ""),
    pad = pad or -1, key = key or -1,
    pad_mask = pad and math.floor(2 ^ pad) or 0,
    vk = (key ~= nil and key <= 25) and (string.byte("A") + key) or 0,
    focus = type(a.focus) == "string" and a.focus or "",
    mod = mod,
  }
end

-- Every declared action by id and by command name (later mods in load order win); read on the first call.
local function load_all()
  if cache ~= nil then
    return cache
  end
  cache = { by_id = {}, by_command = {} }
  local schema, why = VRFW.declarations.schema(INPUT_TYPE)
  local ok, list = pcall(VRFW.files.declarations, INPUT_TYPE)
  if not schema or not ok or type(list) ~= "table" then
    VRFW.warn("input actions: the mods' input files could not be read: " .. tostring(schema and list or why))
    return cache
  end
  for _, f in ipairs(list) do
    local acts = VRFW.declarations.records(schema, f.data, ACTION_ENTRY)
    for _, a in ipairs(type(acts) == "table" and acts or {}) do
      if type(a.id) == "string" and type(a.command) == "string" then
        local e = entry_of(a, f.mod)
        cache.by_id[a.id] = e
        cache.by_command[a.command] = e
      end
    end
  end
  return cache
end

--- Advanced: The action of id or command name `name` ({ id, name, command, category, pad, key, pad_mask, vk, mod }); nil = none declared. Call only from a handler (it reads the mods' files on its first call).
function M.binding(name)
  if type(name) ~= "string" then
    return nil
  end
  local c = load_all()
  return c.by_id[name] or c.by_command[name]
end

return M
