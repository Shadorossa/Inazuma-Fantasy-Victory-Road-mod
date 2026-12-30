-- The character texts the game holds in memory: read and write the ones a mod declared with room for it. Call: in a handler.
--- Library: character texts changed while the game runs (a name the player types). A mod declares such a text as a
--- filling: `<live>`, any letters that no other text has, and a `>` as its byte 64. A row is written in place, in those bytes.
local LiveText = {}

local Memory = VRFW.memory
local Bytes = VRFW.bytes
local _, warn = VRFW.logger("live_text")

-- the game's character texts (a member of the game root) and its lookup of one row (shared.toml)
local GAME_ROOT, ROOT_TEXTS, FIND = "game_root", "Game.RootCharacterTexts", "Text.FindRow"
-- the form of a row the game shows as the name itself
local FORM = 0
-- a filling: its first letters, its size in bytes and its last byte
local MARK, SIZE, LAST = "<live>", 64, ">"

-- The address of the text of row `id`; nil while the texts are not loaded or hold no such row.
local function address(id)
  local root, member = VRFW.game.global(GAME_ROOT), VRFW.game.field(ROOT_TEXTS)
  local texts = root and type(member) == "number" and Memory.read_pointer(root + member) or nil
  if not texts or not VRFW.is_on(FIND) then return nil end
  local ok, row = pcall(VRFW.call, FIND, texts, VRFW.ids.unsigned(id), FORM)
  if not ok or not Memory.is_pointer(row) then return nil end
  return Memory.read_pointer(row)
end

-- Text row `id`: its address and its bytes, when it was declared as a filling (its last byte stays through every write);
-- else nil and why.
local function live_row(id)
  local at = address(id)
  if not at then return nil, "the character texts hold no such row" end
  local bytes = Memory.read_bytes(at, SIZE + 1)
  if not bytes or bytes:sub(SIZE) ~= LAST .. "\0" then return nil, "the row is not declared as a filling" end
  return at, bytes
end

--- VRFW.live_text.is_filling(text): whether `text` is a filling (in capitals too), not a text to show. Call: any time.
function LiveText.is_filling(text)
  return type(text) == "string" and #text == SIZE and text:sub(1, #MARK):lower() == MARK and text:sub(SIZE) == LAST
end

--- VRFW.live_text.get(id): live character text `id` as it was last written; nil when none was, or the texts are not loaded. Call: in a handler.
function LiveText.get(id)
  local at, bytes = live_row(id)
  if not at then return nil end
  local text = Bytes.before_zero(bytes)
  if LiveText.is_filling(text) then return nil end
  return text
end

--- VRFW.live_text.ready(id): whether the game's texts are loaded and `id` is a live one. Call: in a handler.
function LiveText.ready(id)
  return live_row(id) ~= nil
end

--- VRFW.live_text.set(id, text): writes `text` as live character text `id`. true, or false and why. Call: in a handler.
function LiveText.set(id, text)
  if #text > SIZE - 2 then return false, "the text is longer than its row" end
  local at, why = live_row(id)
  if not at then return false, why end
  if not Memory.write_bytes(at, Bytes.padded(text, SIZE - 1)) then
    warn(string.format("text %08X not written", id))
    return false, "not written"
  end
  return true
end

return LiveText
