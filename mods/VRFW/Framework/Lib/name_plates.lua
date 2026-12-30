--- Advanced: The nameplates and the medals (titles) of the «Nameplate» screen: which exist, their order there and their pictures.
local M = {}

local u32 = VRFW.ids.unsigned
local warn = select(2, VRFW.logger("name_plates"))

-- The table of the screen's rows, and the item table of each of its two lists.
local SCREEN_TABLE = "user_name_plate/user_name_plate"
local ITEM_TABLES = { plates = "item/item_name_plate", titles = "item/item_user_title" }
-- A medal's own parts: one plate for all of them, with the symbol of its row at the left.
local TITLE_ATLAS, TITLE_PLATE = "#/menu/00_soccer/soccer00/soccer00_43/soccer00_43.g4tx", "usertitle_base01"
-- The pictures' sizes in their atlases, and where the middle of the symbol is from the left of the medal.
local WIDTH, PLATE_HEIGHT, TITLE_HEIGHT, SYMBOL, SYMBOL_X = 416, 104, 60, 40, 30

local LISTS = nil     -- { plates = { { item, sort, atlas, sprite } }, titles = … }, as the served tables have them
local LAYERS = {}     -- item id -> its pictures

local function read()
  local screen, out = {}, {}
  for _, row in ipairs(VRFW.table.rows(SCREEN_TABLE)) do screen[u32(row.user_name_plate_id)] = row end
  for kind, items in pairs(ITEM_TABLES) do
    out[kind] = {}
    for _, item in ipairs(VRFW.table.rows(items)) do
      local row = screen[u32(item.linked or 0)]
      local atlas = kind == "titles" and TITLE_ATLAS or row and row.texture_file_name_text
      local sprite = row ~= nil and u32(row.main_texture_name_crc or 0) or 0
      if u32(item.name_text or 0) ~= 0 and type(atlas) == "string" and atlas ~= "" and sprite ~= 0 then
        table.insert(out[kind], { item = u32(item.id), sort = row.sort_no, atlas = atlas, sprite = sprite })
      end
    end
  end
  return out
end

local function lists()
  if LISTS == nil then
    local ok, built = pcall(VRFW.derived, "name_plates", nil, read)
    if not ok or type(built) ~= "table" then
      warn("the tables of the nameplates are not readable: " .. tostring(built))
      built = { plates = {}, titles = {} }
    end
    LISTS = built
  end
  return LISTS
end

--- Advanced: The nameplates (`kind` "plates") or medals ("titles") a player can have, { { item, sort } } with `sort` = the
--- place in the game's order: those with a name and a picture that no mod takes out of the game. Call at the script's load.
function M.list(kind)
  local out, hidden = {}, VRFW.item.hidden_set()
  for _, entry in ipairs(lists()[kind]) do
    if not hidden[entry.item] then out[#out + 1] = { item = entry.item, sort = entry.sort } end
  end
  return out
end

--- Advanced: Reads the tables now, at the script's load and off the game thread, for a script that only asks `layers`.
function M.load() lists() end

--- Advanced: The pictures of nameplate or medal `item`, back to front: { atlas, sprite, width, height, x }, the last three as
--- shares of the whole picture's width (`x` = from its middle); nil for any other item.
function M.layers(item)
  if next(LAYERS) == nil then
    for _, entry in ipairs(lists().plates) do
      LAYERS[entry.item] = { { atlas = entry.atlas, sprite = entry.sprite, width = 1, height = PLATE_HEIGHT / WIDTH, x = 0 } }
    end
    for _, entry in ipairs(lists().titles) do
      LAYERS[entry.item] = {
        { atlas = entry.atlas, sprite = TITLE_PLATE, width = 1, height = TITLE_HEIGHT / WIDTH, x = 0 },
        { atlas = entry.atlas, sprite = entry.sprite, width = SYMBOL / WIDTH, height = SYMBOL / WIDTH, x = SYMBOL_X / WIDTH - 0.5 },
      }
    end
  end
  return LAYERS[item]
end

return M
