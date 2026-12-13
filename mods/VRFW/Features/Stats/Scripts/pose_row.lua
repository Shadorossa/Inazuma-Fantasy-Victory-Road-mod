-- vrfw: order = 700

PoseRow = PoseRow or {}

local D = VRFW.declarations

local GameText = VRFW.names
local info, warn = VRFW.logger("pose_row")

local crc = VRFW.crc32

local ROWS = nil         -- key crc -> declaration served
-- the defaults table of this mod's options file that holds the layout
local LAYOUT_DEFAULTS = "pose_row"
local LAYOUT = nil       -- [defaults.pose_row] of the options file

local function text_id(s)
  if type(s) ~= "string" or s == "" then return 0 end
  return crc(s)
end

local function layout()
  if LAYOUT ~= nil then return LAYOUT end
  local own = VRFW.declarations.defaults(LAYOUT_DEFAULTS, VRFW.mod)
  if not own[#own] then warn("[defaults." .. LAYOUT_DEFAULTS .. "] not read: no pose row layout") end
  LAYOUT = own[#own] and own[#own].data or {}
  return LAYOUT
end

local function load_rows()
  if ROWS ~= nil then return ROWS end
  ROWS = {}
  local schema, why = D.schema("VRFW.Character.PoseRow")
  if not schema then
    warn(why .. ": no pose row")
    return ROWS
  end
  local L = layout()
  for _, d in ipairs(D.load(schema, warn)) do
    local v = d.v
    local id = crc(d.key)
    ROWS[id] = { key = d.key, source = crc(tostring(v.source)), pose = D.id_of(v.pose) or 0, models = v.models,
                 title = text_id(v.title), decide = text_id(v.decide), owned = text_id(v.owned),
                 new = text_id(v.new), label = text_id(v.label), hint = text_id(v.hint),
                 style = v.style, banner = text_id(v.banner), icon_atlas = v.icon_atlas, icon_sprite = v.icon_sprite,
                 panel_title = text_id(v.panel_title), team = text_id(v.team), page = text_id(v.page), turn = v.turn == true,
                 module = VRFW.ids.model_body(v.module), module_width = v.module_width, module_places = v.module_places,
                 module_rows = v.module_rows, module_row_height = v.module_row_height, module_floor = v.module_floor,
                 layout = L.layout, camera = L.camera }
    info(string.format("%s: source %s, %d model(s)", d.key, tostring(v.source), v.models))
  end
  return ROWS
end

-- CMND_VRFW_POSE_ROW(key crc) -> the declaration
function PoseRow.Get(key)
  return load_rows()[math.floor(tonumber(key) or 0) % 4294967296]
end

-- CMND_VRFW_POSE_ROW_CARDS(language code, card…) -> { { name, position } … }
function PoseRow.Cards(code, ...)
  local cards, texts, out = { ... }, {}, {}
  for i, c in ipairs(cards) do
    local card = VRFW.character.card(math.floor(tonumber(c) or 0) % 4294967296)
    local ch = card and VRFW.character.character(card.base)
    out[i] = { name = "", position = card and card.position or 0, text = ch and ch.name_text or 0 }
    if out[i].text ~= 0 then texts[#texts + 1] = out[i].text end
  end
  local of = GameText.chara_names(texts, GameText.language(code))
  for _, o in ipairs(out) do
    o.name = of[o.text] or ""
    o.text = nil
  end
  return out
end

pcall(load_rows)
