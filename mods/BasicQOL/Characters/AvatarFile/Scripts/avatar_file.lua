-- Avatar files: an avatar written to a shared player file (VRFW.share kind "player") with everything the game keeps for
-- him, so the owner can turn him into a mod character (docs/framework/share-files.md «Player files»,
-- docs/guides/community-character.md). The game's records travel byte for byte beside their decoded fields; nothing is
-- re-derived. Information only: no import writes a player file into a save.

BasicQOL = BasicQOL or {}
BasicQOL.AvatarFile = BasicQOL.AvatarFile or {}
local AvatarFile = BasicQOL.AvatarFile

local Files = VRFW.share
local Bytes = VRFW.bytes
local Memory = VRFW.memory
local u32 = VRFW.ids.unsigned
local _, warn = VRFW.logger("avatar file")

local FILE_KIND = "player"
-- the layout of the body (docs/framework/share-files.md «Player files»)
local BODY_VERSION = 1
-- the declared global of the avatar editor's store (avatar_file.toml)
local STORE = "basicqol_avatar_edit_store"
-- the bytes of one colour (R, G, B, A) of a part or a face layer
local COLOUR_BYTES = 4
-- the stat arrays of a status object's param block (struct CharaStatusParams), written under their own names
local STAT_ARRAYS = { base = "CharaStatusParams.Base", bonus1 = "CharaStatusParams.Bonus1", bonus2 = "CharaStatusParams.Bonus2",
  bonus3 = "CharaStatusParams.Bonus3", beans = "CharaStatusParams.Beans" }

-- The profile offsets, counts and sizes the export reads, once; nil (and one warning) when one is missing on this build.
local P = nil
local function profile()
  if P == nil then
    local names = {
      store_entries = "Kizuna.Entries", entries = "CharaEdit.Entries", entry_size = "CharaEditEntry",
      entry_model = "CharaEditEntry.ModelId", entry_name = "CharaEditEntry.Name", entry_nickname = "CharaEditEntry.NickName",
      entry_uniform_name = "CharaEditEntry.UniformName", entry_parts = "CharaEditEntry.Parts",
      entry_layers = "CharaEditEntry.Layers", entry_settings = "CharaEditEntry.Settings", entry_recipe = "CharaEditEntry.Recipe",
      name_bytes = "CharaEdit.NameBytes", recipe_fields = "AvatarCode.RecipeFields",
      parts = "CharaEdit.Parts", part_size = "CharaEditPart", part_colour = "CharaEditPart.Colour",
      layers = "CharaEdit.Layers", layer_size = "CharaEditLayer", layer_colours = "CharaEditLayer.Colours",
      layer_unused = "CharaEditLayer.Unused", colours = "CharaEdit.LayerColours",
      settings = "CharaEdit.Settings", setting_size = "CharaEditSetting",
      record_size = "EditCharaData", record_name = "EditCharaData.Name", record_nickname = "EditCharaData.NickName",
      record_uniform_name = "EditCharaData.UniformName",
      list = "CharaData.TechniqueList", list_slots = "Chara.SkillListSlots", list_stride = "SkillListEntry",
      list_skill = "SkillListEntry.Skill", list_rank = "SkillListEntry.Rank", params = "CharaStatus.Params",
    }
    for key, name in pairs(STAT_ARRAYS) do names["stats_" .. key] = name end
    local found, missing = VRFW.game.fields(names)
    if not found then warn("the game profile has no " .. tostring(missing) .. ": avatars cannot be exported") end
    P = found or false
  end
  return P or nil
end

-- The bytes at `at` as hex digits; nil when they cannot be read.
local function hex_at(at, count)
  local bytes = Memory.read_bytes(at, count)
  return bytes and (bytes:gsub(".", function(c) return string.format("%02X", c:byte()) end)) or nil
end

-- The zero-terminated name text at `at`.
local function name_at(p, at)
  local bytes = Memory.read_bytes(at, p.name_bytes)
  return bytes and Bytes.before_zero(bytes) or ""
end

-- The colour (R, G, B, A bytes) at `at` as "#RRGGBBAA".
local function colour_at(at)
  local hex = hex_at(at, COLOUR_BYTES)
  return hex and ("#" .. hex) or nil
end

-- The address of the saved editor entry of model `model` in the avatar editor's store; nil when there is none.
local function entry_of(p, model)
  local store = VRFW.game.global(STORE)
  if not store then return nil end
  for i = 0, p.entries - 1 do
    local at = store + p.store_entries + i * p.entry_size
    if Memory.read("u32", at + p.entry_model) == model then return at end
  end
  return nil
end

-- The decoded fields of the saved editor entry at `at` (struct CharaEditEntry and its parts, layers and settings).
local function editor_entry(p, at)
  local e = Memory.read_struct("BasicQOL.AvatarEditEntry", at)
  if not e then return nil end
  local parts = {}
  for i = 0, p.parts - 1 do
    local base = at + p.entry_parts + i * p.part_size
    local part = Memory.read_struct("BasicQOL.AvatarEditPart", base)
    parts[#parts + 1] = { id = u32(part.Id), kind = part.Kind, colour = colour_at(base + p.part_colour) }
  end
  local layers = {}
  for i = 0, p.layers - 1 do
    local base = at + p.entry_layers + i * p.layer_size
    local colours = {}
    for k = 0, p.colours - 1 do colours[k + 1] = colour_at(base + p.layer_colours + k * COLOUR_BYTES) end
    layers[#layers + 1] = {
      slot = Memory.read_struct("BasicQOL.AvatarEditLayer", base).Slot, colours = colours,
      unused = Memory.read_array("u8", base + p.layer_unused, p.colours),
    }
  end
  local settings = {}
  for i = 0, p.settings - 1 do
    local s = Memory.read_struct("BasicQOL.AvatarEditSetting", at + p.entry_settings + i * p.setting_size)
    settings[#settings + 1] = { value = s.Value, on = s.On }
  end
  return {
    model = u32(e.ModelId), voice = u32(e.VoiceId), texture_hash = u32(e.TexHash),
    name = name_at(p, at + p.entry_name), nickname = name_at(p, at + p.entry_nickname),
    uniform_name = name_at(p, at + p.entry_uniform_name),
    status = { element = e.Element, main_position = e.MainPosition, sub_position = e.SubPosition, build_type = e.BuildType,
      personality = e.Personality, gender = e.GenderType },
    dress = { kizuna_trans_chara = u32(e.KizunaTransChara), uniform = u32(e.UniformId), uniform_build_type = e.UniformBuildType,
      uniform_number = e.UniformNo },
    recipe = Memory.read_array("u8", at + p.entry_recipe, p.recipe_fields),
    parts = parts, layers = layers, settings = settings,
  }
end

-- The decoded avatar tail of the character record at `rec` (struct EditCharaData).
local function avatar_record(p, rec)
  local r = Memory.read_struct("BasicQOL.AvatarRecord", rec)
  if not r then return nil end
  return {
    model = u32(r.ModelId), voice = u32(r.VoiceId), texture_hash = u32(r.TexHash),
    name = name_at(p, rec + p.record_name), nickname = name_at(p, rec + p.record_nickname),
    uniform_name = name_at(p, rec + p.record_uniform_name),
    element = r.Element, main_position = r.MainPosition, sub_position = r.SubPosition, build_type = r.BuildType,
    personality = r.Personality, gender = r.GenderType, build_type_number = r.BuildTypeNumber,
    growth_pattern = r.GrowthPattern, rank = r.CharaRank, play_style = r.PlayStyle, dress_chara = u32(r.DressCharaId),
    uniform = u32(r.UniformId), uniform_build_type = r.UniformBuildType, uniform_number = r.UniformNo,
  }
end

-- The match moves of the record at `rec` (its skill_list), each a reference with its slot and grade; nil when none.
local function moves_of(p, needed, rec)
  local out = {}
  for k = 0, p.list_slots - 1 do
    local at = rec + p.list + k * p.list_stride
    local skill = Memory.read("u32", at + p.list_skill)
    if skill and skill ~= 0 then
      local move = Files.reference(needed, "move", "moves", skill)
      move.slot, move.grade = k + 1, Memory.read("u8", at + p.list_rank)
      out[#out + 1] = move
    end
  end
  return #out > 0 and out or nil
end

-- The stat arrays of the status object `status` (one value per game stat, engine order); nil when unreadable.
local function stats_of(p, status)
  local params = Memory.read_pointer(status + p.params)
  if not params then return nil end
  local count = VRFW.character.stats.INDEX.speed + 1
  local out = {}
  for key in pairs(STAT_ARRAYS) do out[key] = Memory.read_array("i32", params + p["stats_" .. key], count) end
  return out
end

-- The internal name of the character of card `param`.
local function character_name(param)
  local ok, base = pcall(VRFW.character.base_of, param)
  if ok and base ~= nil then
    local ok_character, character = pcall(VRFW.character.character, base)
    if ok_character and type(character) == "table" and type(character.name) == "string" then return character.name end
  end
  return string.format("%08X", param)
end

local function own_version()
  local ok, manifest = pcall(VRFW.files.toml, "mod.toml")
  return ok and type(manifest) == "table" and type(manifest.version) == "string" and manifest.version or "?"
end

--- CMND_BASICQOL_AVATAR_FILE_EXPORT (avatar handle, editor mode id, avatar code text): true, file, area and the folder
--- the player sees; false and why.
function AvatarFile.Export(handle, mode, code)
  local p = profile()
  if not p then return false, "game profile" end
  handle, mode = u32(handle or 0), u32(mode or 0)
  local ok, rec = pcall(VRFW.character.record, handle)
  if not ok or type(rec) ~= "table" or not rec.addr then return false, "no record of avatar " .. string.format("%08X", handle) end
  local entry = entry_of(p, mode)
  if not entry then return false, "no saved editor entry of model " .. string.format("%08X", mode) end
  local avatar = avatar_record(p, rec.addr)
  local editor = editor_entry(p, entry)
  local character_bytes, entry_bytes = hex_at(rec.addr, p.record_size), hex_at(entry, p.entry_size)
  if not avatar or not editor or not character_bytes or not entry_bytes then return false, "the avatar's records cannot be read" end
  if avatar.model ~= mode then
    warn(string.format("avatar %08X: record model %08X, editor model %08X (the file carries both)", handle, avatar.model, mode))
  end
  local needed = {}
  local chara = Files.reference(needed, "chara", "characters", rec.param)
  chara.name = character_name(rec.param)
  local name = avatar.name ~= "" and avatar.name or editor.name
  local body = {
    version = BODY_VERSION,
    name = name,
    nickname = avatar.nickname ~= "" and avatar.nickname or editor.nickname,
    code = { text = tostring(code), compact = (tostring(code):gsub("%s", "")) },
    card = { chara = chara, order = rec.get_order, level = rec.level, rarity = rec.rarity },
    avatar = avatar,
    editor = editor,
    moves = moves_of(p, needed, rec.addr),
    stats = rec.status and stats_of(p, rec.status) or nil,
    -- what the mods add to the player ([[VRFW.Share.MemberInfo]] of kind "player": card progress and gear, passives,
    -- look, board, Spirit / Mix ...); information only
    info = Files.member_info(FILE_KIND, handle, { needed = needed }),
    -- the game's records byte for byte (the build names their layout: Profiles/<build>/structs.toml)
    raw = { build = VRFW.game.build().label, character_record = character_bytes, editor_entry = entry_bytes },
  }
  local written, file, area = Files.write({
    kind = FILE_KIND, body = body, name = name, file_stem = "avatar", needed = needed,
    exporter = "BasicQOL@" .. own_version(),
  })
  if not written then return false, file end
  return true, file, area, Files.shown_folder(area)
end
