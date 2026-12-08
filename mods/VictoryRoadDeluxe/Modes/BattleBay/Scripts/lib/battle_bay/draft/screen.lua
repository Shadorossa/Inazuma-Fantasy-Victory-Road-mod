-- The Draft screen's pack, pitch, mouse and sync commands and the team panel's avatar model.
local Shared = require "lib/battle_bay/draft/context"
local Grid = require "lib/battle_bay/grid"
local D = Shared.D
local floor = math.floor
local NONE = Shared.NONE
local COMPLETE = Shared.COMPLETE
local CAMPAIGN = Shared.CAMPAIGN
local OBJ_SIZE = Shared.OBJ_SIZE
local info = Shared.info
local warn = Shared.warn
local err = Shared.err
local draft_roster = Shared.draft_roster
local save_roster = Shared.save_roster
local drop_roster = Shared.drop_roster
local with = Shared.with
local apply = Shared.apply
local restore = Shared.restore
local campaign_started = Shared.campaign_started
local sync_leader = Shared.sync_leader
local restore_run = Shared.restore_run
local ensure_slot = Shared.ensure_slot

local PACK = nil
-- [config.draft.pack], in four parts (a command answers at most about 20 values): the keys the graft reads, in its
-- order, with their defaults (screen_pack.lua)
local PACK_KEYS = {
  { "intro", 0.25 }, { "deal", 0.22 }, { "deal_stagger", 0.07 }, { "flip", 0.22 }, { "settle", 0.12 },
  { "flash", 0.30 }, { "gap", 0.45 }, { "suspense", 0.40 }, { "outro", 0.28 }, { "dim", 0.72 }, { "scale", 1.6 },
  { "spacing", 330 },
}
local PACK_FX_KEYS = {
  { "panel_alpha", 0.82 }, { "panel_margin", 90 }, { "header_height", 64 }, { "glow_alpha", 0.32 }, { "gold_alpha", 0.55 },
  { "shine", 0.40 }, { "shine_alpha", 0.6 }, { "holo_alpha", 0.85 }, { "stars", 5 }, { "stars_best", 10 },
  { "star_life", 0.37 }, { "star_size", 18 }, { "star_reach", 190 },
}
local PACK_SE = { { "se_open", "sy0000" }, { "se_deal", "sy0009" }, { "se_reveal", "sy0010" }, { "se_best", "sy0080" } }
-- the glow colour of each rarity (index 0 first): swatches of Images/battle_bay_draft_pack
local PACK_RARITY = { "glow", "glow", "sel", "frame", "violet", "gold" }
local PACK_RARITY_MAX = 12
-- the pick kinds (graft screen_pack.lua Kinds) whose cards show their name under them when the section names none
local PACK_CAPTIONS = { "player" }
local SWATCH_PREFIX = "victoryroaddeluxe_battle_bay_draft_pack_"
local SIDE = nil
-- [config.draft.side]: the left panel of the Draft screen (screen_loadout.lua), in two parts (an answer's values are
-- capped): 0 the kit unit and the tactic plates, 1 the panel, its section headers, lines and bands, the bench / managers
-- headers and the pitch labels.
local SIDE_KEYS = {
  [0] = {
    { "kit_x", 86 }, { "kit_y", 206 }, { "kit_scale", 1.0 }, { "kit_name_y", 206 }, { "tactics_x", 232 },
    { "tactics_y", 507 }, { "tactics_dy", 88 }, { "tactics_scale", 0.873 }, { "header_x", 38 }, { "header_y", 431 },
  },
  {
    { "panel_w", 460 }, { "panel_top", 70 }, { "panel_bottom", 990 }, { "line_x1", 432 }, { "line_dy", 20 },
    { "band_x0", 23 }, { "band_x1", 442 }, { "kit_header_y", 124 }, { "kit_band_h", 100 }, { "kit_name_x", 154 },
    { "form_header_y", 296 }, { "form_band_y", 359 }, { "form_band_h", 62 }, { "form_name_x", 46 },
    { "staff_header_dy", 80 }, { "label_dy", 66 }, { "label_h", 29 },
  },
}

-- The table of config section `section` ({} when it has none).
local function section_of(section)
  local t = VRFW.config(section, nil)
  return type(t) == "table" and t or {}
end

-- The numbers of `section` for `keys` ({ name, default }), in order; a missing or negative value takes its default.
local function numbers(section, keys, out)
  local t = section_of(section)
  for _, kv in ipairs(keys) do
    local v = tonumber(t[kv[1]])
    if v == nil or v < 0 then
      if t[kv[1]] ~= nil then
        warn("[" .. section .. "] " .. kv[1] .. ": not a number >= 0, " .. tostring(kv[2]) .. " used")
      end
      v = kv[2]
    end
    out[#out + 1] = v
  end
  return out
end

local function crc_of(value, default)
  if type(value) ~= "string" or VRFW.strings.trim(value) == "" then
    value = default
  end
  return VRFW.crc32(VRFW.strings.trim(value))
end

-- The four parts of the look: 0 timings and sizes, then the sounds; 1 the effects; 2 the rarity glows (count, swatches);
-- 3 the crc32 of each pick kind that shows its names under the cards.
local function pack_look()
  if PACK then
    return PACK
  end
  local t = section_of("draft.pack")
  local base = numbers("draft.pack", PACK_KEYS, {})
  for _, kv in ipairs(PACK_SE) do
    base[#base + 1] = crc_of(t[kv[1]], kv[2])
  end
  local rarity = t.rarity_glow
  if type(rarity) ~= "table" or #rarity == 0 then
    rarity = PACK_RARITY
  end
  local glows = { math.min(#rarity, PACK_RARITY_MAX) }
  for i = 1, glows[1] do
    glows[#glows + 1] = crc_of(SWATCH_PREFIX .. tostring(rarity[i]), SWATCH_PREFIX .. PACK_RARITY[1])
  end
  local kinds = t.captions
  if type(kinds) ~= "table" then
    kinds = PACK_CAPTIONS
  end
  local captions = {}
  for _, k in ipairs(kinds) do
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

-- The state key the Tournament script keeps its running run's player team in (Features/battle_bay_tournament.toml).
local TOURNAMENT_TEAM_KEY = require("lib/battle_bay/state_keys").TOURNAMENT_PLAYER_TEAM

-- Whether a running Tournament or League plays `team`.
local function tournament_owns(team)
  local ok, value = pcall(VRFW.state.get, TOURNAMENT_TEAM_KEY)
  return ok and type(value) == "number" and value ~= 0 and VRFW.ids.unsigned(value) == team
end

function D.sync(active, player)
  ensure_slot()
  local team0 = D.team()
  local owned = (active and player ~= 0 and player == team0) or (team0 ~= 0 and tournament_owns(team0))
  if Shared.RT == nil and not Shared.FAILED and not owned then
    if D.team() == 0 then
      return -1, false
    end
    drop_roster(string.format("top menu sync: no campaign with the Draft team (campaign %s, player team %s)", tostring(active), VRFW.ids.hex_text(player)))
    sync_leader("sync")
    return NONE, false
  end
  local r = with()
  local phase = -1
  local lost = false
  if r then
    local was = r.phase
    local team = r.pool.team
    local ours = team ~= 0 and ((active and player == team) or tournament_owns(team))
    if ours and (was == COMPLETE or was == CAMPAIGN) then
      local want = r.draft and draft_roster(r.draft, r.pool) or {}
      campaign_started(r)
      local ok, why = apply(r, want)
      if ok then
        if was == COMPLETE then
          save_roster(r)
        end
      else
        err("campaign running but the roster was not written again: " .. tostring(why))
      end
    elseif ours then
      local _, _, gone = restore_run(r, "top menu sync")
      lost = gone == true
    else
      local ok, why = true, nil
      local n = 0
      if was ~= NONE then
        n, why = restore(r)
        ok = n ~= nil
      end
      if ok then
        if was ~= NONE then
          info("discarded (campaign over or another team): placeholders back (" .. n .. " rows)")
        end
      else
        err("discarded, placeholders NOT written back (" .. tostring(why) .. ")")
      end
      drop_roster(string.format("top menu sync: campaign over or another team (campaign %s, player team %s, phase %d)", tostring(active), VRFW.ids.hex_text(player), was))
    end
    phase = r.phase
  end
  sync_leader("sync")
  return phase, lost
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
