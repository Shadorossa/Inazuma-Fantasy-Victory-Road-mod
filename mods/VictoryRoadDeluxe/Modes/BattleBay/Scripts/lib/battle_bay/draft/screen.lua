-- The Draft screen's pack, pitch, mouse and sync commands and the team panel's avatar model.
local Shared = require "lib/battle_bay/draft/context"
local Grid = require "lib/battle_bay/grid"
local D = Shared.D
local floor = math.floor
local NONE = Shared.NONE
local COMPLETE = Shared.COMPLETE
local CAMPAIGN = Shared.CAMPAIGN
local Keys = require "lib/battle_bay/state_keys"
local OBJ_SIZE = Shared.OBJ_SIZE
local info = Shared.info
local warn = Shared.warn
local err = Shared.err
local squad_of = Shared.squad_of
local drop_squad = Shared.drop_squad
local with = Shared.with
local restore = Shared.restore
local run_started = Shared.run_started
local sync_leader = Shared.sync_leader
local restore_run = Shared.restore_run
local ensure_slot = Shared.ensure_slot

local PACK = nil
-- [config.draft.pack], in four parts (a command answers at most about 20 values): the keys the graft reads, in its
-- order. The values are options.toml's; one it does not give is answered false and the graft keeps its own.
local PACK_KEYS = { "intro", "deal", "deal_stagger", "flip", "settle", "flash", "gap", "suspense", "outro", "dim", "scale",
  "spacing" }
local PACK_FX_KEYS = { "panel_alpha", "panel_margin", "header_height", "glow_alpha", "gold_alpha", "shine", "shine_alpha",
  "holo_alpha", "stars", "stars_best", "star_life", "star_size", "star_reach" }
local PACK_SE = { "se_open", "se_deal", "se_reveal", "se_best" }
-- the most rarities whose glow swatch (Images/battle_bay_draft_pack, index 0 first) one answer carries
local PACK_RARITY_MAX = 12
local SWATCH_PREFIX = "victoryroaddeluxe_battle_bay_draft_pack_"
local SIDE = nil
-- [config.draft.side]: the left panel of the Draft screen (screen_loadout.lua), in two parts (an answer's values are
-- capped): 0 the kit unit and the tactic plates, 1 the panel, its section headers, lines and bands, the bench / managers
-- headers and the pitch labels.
local SIDE_KEYS = {
  [0] = { "kit_x", "kit_y", "kit_scale", "kit_name_y", "tactics_x", "tactics_y", "tactics_dy", "tactics_scale", "header_x",
    "header_y" },
  { "panel_w", "panel_top", "panel_bottom", "line_x1", "line_dy", "band_x0", "band_x1", "kit_header_y", "kit_band_h",
    "kit_name_x", "form_header_y", "form_band_y", "form_band_h", "form_name_x", "staff_header_dy", "label_dy", "label_h" },
}

-- The table of config section `section` ({} when it has none).
local function section_of(section)
  local t = VRFW.config(section, nil)
  return type(t) == "table" and t or {}
end

-- The numbers of `section` for `keys`, in order; false for a value that is no number >= 0.
local function numbers(section, keys, out)
  local t = section_of(section)
  for _, key in ipairs(keys) do
    local v = tonumber(t[key])
    if v == nil or v < 0 then
      warn("[" .. section .. "] " .. key .. ": not a number >= 0")
      v = false
    end
    out[#out + 1] = v
  end
  return out
end

-- The crc32 of a name; false for anything else.
local function crc_of(value)
  local name = type(value) == "string" and VRFW.strings.trim(value) or ""
  return name ~= "" and VRFW.crc32(name)
end

-- The four parts of the look: 0 timings and sizes, then the sounds; 1 the effects; 2 the rarity glows (count, swatches);
-- 3 the crc32 of each pick kind that shows its names under the cards.
local function pack_look()
  if PACK then
    return PACK
  end
  local t = section_of("draft.pack")
  local base = numbers("draft.pack", PACK_KEYS, {})
  for _, key in ipairs(PACK_SE) do
    base[#base + 1] = crc_of(t[key])
  end
  local rarity = type(t.rarity_glow) == "table" and t.rarity_glow or {}
  local glows = { math.min(#rarity, PACK_RARITY_MAX) }
  for i = 1, glows[1] do
    glows[#glows + 1] = VRFW.crc32(SWATCH_PREFIX .. tostring(rarity[i]))
  end
  local captions = {}
  for _, k in ipairs(type(t.captions) == "table" and t.captions or {}) do
    captions[#captions + 1] = VRFW.crc32(tostring(k))
  end
  PACK = { [0] = base, numbers("draft.pack", PACK_FX_KEYS, {}), glows, captions }
  info("pack opening look read from [draft.pack]")
  return PACK
end

-- (part 0-3) -> ok, the values of that part of the look
function VictoryRoadDeluxe.BattleBayDraftPack(part)
  local ok, p = pcall(pack_look)
  if not ok then
    err("[draft.pack] unreadable: " .. tostring(p))
    return false
  end
  local values = p[Shared.int(part, 0)]
  if not values then
    return false
  end
  return true, table.unpack(values)
end

-- (part 0 / 1) -> ok, the values of that part of the left panel's layout ([config.draft.side]), asked once per menu
function VictoryRoadDeluxe.BattleBayDraftSide(part)
  part = Shared.int(part, 0)
  if not SIDE_KEYS[part] then
    return false
  end
  SIDE = SIDE or {}
  if not SIDE[part] then
    local ok, out = pcall(numbers, "draft.side", SIDE_KEYS[part], {})
    if not ok then
      err("[draft.side] unreadable: " .. tostring(out))
      return false
    end
    SIDE[part] = out
  end
  return true, table.unpack(SIDE[part])
end

-- how the starters' cards fit the Draft's pitch ([config.draft.pitch]), asked once per menu by the graft
function VictoryRoadDeluxe.BattleBayDraftPitch()
  local t = VRFW.config("draft.pitch", nil)
  if type(t) ~= "table" then
    return false
  end
  local out = {}
  for i, key in ipairs({ "card_scale", "card_width", "card_height", "card_gap", "edge_margin", "same_row_distance",
                         "symmetry_tolerance" }) do
    if type(t[key]) ~= "number" then
      err("[draft.pitch] " .. key .. " is not a number")
      return false
    end
    out[i] = t[key]
  end
  return true, table.unpack(out)
end

function VictoryRoadDeluxe.BattleBayDraftMouse()
  local v = VRFW.config("draft.mouse", true)
  return true, v ~= false
end

-- The top menu sync with the runs that play the Draft team: `runs` = mode -> true, false when not known now. A run keeps its drafted squad, the
-- squads of the modes without such a run go, an open draft waits in the save slot; the squad of one run is on the rows
-- (the one that was there while it still runs) -> the phase, the modes whose run has no stored squad it can play.
function D.sync(runs)
  ensure_slot()
  if D.team() == 0 then
    return -1, {}
  end
  local r = Shared.RT
  -- a Campaign that started unseen by the Decide hook takes the complete draft
  if r and r.phase == COMPLETE and runs.campaign and not squad_of("campaign") then
    run_started(r, "campaign")
  end
  local lost, show = {}, nil
  for _, mode in ipairs(Keys.MODES) do
    if runs[mode] == false then
      info("top menu sync: the run of the " .. mode .. " is not readable now: its squad stays")
    elseif not runs[mode] then
      drop_squad(mode, "top menu sync: no such run with the Draft team")
    elseif squad_of(mode) then
      show = show or mode
    else
      lost[#lost + 1] = mode
    end
  end
  if r == nil and show == nil then
    sync_leader("sync")
    return NONE, lost
  end
  r = with()
  if not r then
    return -1, lost
  end
  if Shared.is_open(r) then
    Shared.park(r)
  end
  if r.phase == CAMPAIGN and runs[r.mode] and squad_of(r.mode) then
    show = r.mode
  end
  if show then
    local _, _, unusable = restore_run(r, "top menu sync", show)
    if unusable then
      drop_squad(show, "it cannot be played any more")
      lost[#lost + 1] = show
    end
  elseif r.phase ~= NONE then
    local n, why = restore(r)
    if n then
      info("discarded (the run is over): placeholders back (" .. n .. " rows)")
    else
      err("discarded, placeholders NOT written back (" .. tostring(why) .. ")")
    end
  end
  sync_leader("sync")
  return r.phase, lost
end

-- The team panel shows the hovered slot's leader as its 3D model.

local AVATAR_LOGGED = nil

local function record_object(hdl)
  if not VRFW.is_on("Board.FindCharaRecord") or hdl == 0 or hdl % 65536 >= 0xD000 then
    return nil
  end
  local kind = floor(hdl / 4096) % 16
  local conts = VRFW.game.global("battle_bay_chara_containers")
  local cont = conts and VRFW.memory.read_pointer(conts + 8 + kind * 8)
  if not cont then
    return nil
  end
  local hb = VRFW.memory.buffer("VictoryRoadDeluxe.battle_bay_draft_avatar_handle", 4)
  local okb = hb ~= nil
  if not okb or not VRFW.memory.write("u32", hb, hdl) then
    return nil
  end
  local ok, rec = pcall(VRFW.call, "Board.FindCharaRecord", cont, hb)
  if ok and type(rec) == "number" and VRFW.memory.is_pointer(rec) then
    return rec
  end
  return nil
end

local function avatar_param()
  local kz = VRFW.memory.struct("BattleBayKizuna", VRFW.game.global("battle_bay_kizuna"))
  local hdl, idx = kz and kz.Avatar, kz and kz.AvatarIndex
  if not hdl or idx ~= 0 or hdl == 0 or hdl % 65536 >= 0xD000 then
    return nil
  end
  local obj = record_object(hdl)
  local rec8 = obj and VRFW.memory.read_pointer(obj + 8)
  if not rec8 or VRFW.memory.read("u32", rec8) ~= hdl then
    return nil
  end
  local p = VRFW.memory.read("u32", rec8 + 4)
  if p and p ~= 0 then
    return p
  end
  return nil
end

VRFW.on("hook:VRFW.BattleBayRecord", function(ev)
  local img, len = ev.args[1], ev.args[2]
  if type(img) ~= "number" or not VRFW.memory.is_pointer(img) or type(len) ~= "number" or len < OBJ_SIZE then
    return nil
  end
  local team = D.team()
  if team == 0 then
    return nil
  end
  local avatar = avatar_param()
  local key = avatar or 0
  if AVATAR_LOGGED ~= key then
    AVATAR_LOGGED = key
    if avatar then
      info("the Draft tile's panel model = the player's avatar " .. VRFW.ids.hex_text(avatar))
    else
      warn("no usable Kizuna avatar in this save: the Draft tile keeps its placeholder model")
    end
  end
  if not avatar then
    return nil
  end
  -- the grid object image holds the grid's slots as the menu does: the Draft tile's slot shows the avatar
  for i = 0, Grid.SLOTS - 1 do
    local slot = Grid.slot(img, i)
    if not slot then
      return nil
    end
    if slot.Team == team and slot.Leader ~= avatar then
      pcall(function() slot.Leader = avatar end)
    end
  end
  return nil
end)
