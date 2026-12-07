-- The header facts BasicQOL's shared files carry: the mod version that wrote them and a card's character name.
--- Library: the writer version and character names of BasicQOL's exported files (avatar file, team file).

local M = {}

--- The file's writer: "BasicQOL@<version of its mod.toml>" ("?" for an unreadable version).
function M.exporter()
  local ok, manifest = pcall(VRFW.files.toml, "mod.toml")
  return "BasicQOL@" .. (ok and type(manifest) == "table" and type(manifest.version) == "string" and manifest.version or "?")
end

--- The internal name of the character of card `param`; its id as 8 hex digits when the game has no such character.
function M.character_name(param)
  local ok, base = pcall(VRFW.character.base_of, param)
  if ok and base ~= nil then
    local ok_character, character = pcall(VRFW.character.character, base)
    if ok_character and type(character) == "table" and type(character.name) == "string" then return character.name end
  end
  return string.format("%08X", param)
end

return M
