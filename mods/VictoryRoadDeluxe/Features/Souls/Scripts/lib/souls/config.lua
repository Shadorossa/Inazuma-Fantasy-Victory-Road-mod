-- The totem tunables ([config.totems], [config.totem_reel], [config.totem_level_pop] of options.toml) and the
-- part's option rows.

local M = {}

local _, warn = VRFW.logger("totems")
local Value = VRFW.value

local COLOUR_CHANNEL_MAX = 255

-- The keys each section must give as numbers; a missing one turns the totem levels off with one warning.
local NUMBERS = {
  totems = { "points_per_second", "points_per_duel_won", "points_per_goal", "points_per_own_move", "time_scale",
    "mode_decide_frames", "scan_s" },
  totem_reel = { "open_s", "spin_s", "settle_s", "hold_s", "close_s", "late_s", "stale_s", "loops", "settle_cards",
    "center_x", "center_y", "spacing", "card_width", "card_height", "side_scale", "side_alpha", "icon_size", "icon_gap",
    "name_size", "level_size", "diamond_size", "diamond_spacing", "line_gap", "rival_label_size", "rival_label_gap",
    "cutin_window_s" },
  totem_level_pop = { "appear_s", "hold_s", "out_s", "max_age_s", "queue_size", "body_height", "tail_height", "lift",
    "text_scale", "pad_x", "text_offset_y", "rise" },
}

-- The carousel layout keys the reel screen reads, in its own short names.
local LAYOUT = {
  { "cx", "center_x" }, { "cy", "center_y" }, { "gap", "spacing" }, { "w", "card_width" }, { "h", "card_height" },
  { "side_scale", "side_scale" }, { "side_alpha", "side_alpha" }, { "loops", "loops" }, { "settle", "settle_cards" },
  { "icon", "icon_size" }, { "icon_gap", "icon_gap" }, { "name_px", "name_size" }, { "level_px", "level_size" },
  { "dia", "diamond_size" }, { "dia_gap", "diamond_spacing" }, { "line_gap", "line_gap" }, { "open", "open_s" },
  { "spin", "spin_s" }, { "settle_s", "settle_s" }, { "hold", "hold_s" }, { "close", "close_s" }, { "atlas", "icon_atlas" },
  { "rival_px", "rival_label_size" }, { "rival_gap", "rival_label_gap" }, { "hit_se", "hit_sound" },
  { "miss_se", "miss_sound" },
}

-- "#RRGGBB" -> { r, g, b } in 0..1; nil when it is not a colour.
local function colour(v)
  if type(v) ~= "string" then return nil end
  local r, g, b = v:match("^#(%x%x)(%x%x)(%x%x)$")
  if not r then return nil end
  return { tonumber(r, 16) / COLOUR_CHANNEL_MAX, tonumber(g, 16) / COLOUR_CHANNEL_MAX, tonumber(b, 16) / COLOUR_CHANNEL_MAX }
end

-- Section `name` of the tunables; nil and the missing key when one of its numbers is not given.
local function section(name)
  local t = VRFW.config(name)
  if type(t) ~= "table" then return nil, "[config." .. name .. "]" end
  for _, key in ipairs(NUMBERS[name]) do
    if type(t[key]) ~= "number" then return nil, "[config." .. name .. "] " .. key end
  end
  return t
end

-- The layout text the reel screen parses: "key=value;..." of the carousel's tunables.
local function layout_text(reel)
  local parts = {}
  for _, k in ipairs(LAYOUT) do parts[#parts + 1] = string.format("%s=%s", k[1], tostring(reel[k[2]] or "")) end
  return table.concat(parts, ";")
end

-- Reads the tunables once; nil when one is missing (logged): the totem levels stay off.
function M.read()
  local levels, why = section("totems")
  local reel, why_reel = section("totem_reel")
  local pop, why_pop = section("totem_level_pop")
  if not (levels and reel and pop) then
    warn(tostring(why or why_reel or why_pop) .. " is missing: the totem levels stay off")
    return nil
  end
  reel.element_rgb = {}
  for i, v in ipairs(Value.list(reel.element_colors, {})) do reel.element_rgb[i] = colour(v) end
  reel.neutral_rgb = colour(reel.neutral_color) or { 1, 1, 1 }
  reel.miss_rgb = colour(reel.miss_color) or reel.neutral_rgb
  reel.show_rival = reel.show_rival == true
  reel.layout = layout_text(reel)
  local widths = {}
  for _, w in ipairs(Value.list(pop.bubble_widths, {})) do
    if type(w) == "number" and w > 0 then widths[#widths + 1] = math.floor(w) end
  end
  table.sort(widths)
  pop.widths = widths
  pop.aura_types = {}
  for _, t in ipairs(VRFW.aura_types(Value.list(pop.bubble_aura_types, {}))) do pop.aura_types[t] = true end
  pop.fallback_aura_type = VRFW.aura_type(pop.fallback_aura_type)
  pop.passive_aura_type = VRFW.aura_type(pop.passive_aura_type)
  if type(pop.text_markup) ~= "string" or not pop.text_markup:find("{1}", 1, true) then pop.text_markup = "{1}" end
  return { levels = levels, reel = reel, pop = pop }
end

-- The part's option rows, read again at every kick-off.
function M.options()
  return {
    on = VRFW.option("totem_levels") ~= 0,
    top_level = VRFW.option("totem_top_level") == 1,
    reel = VRFW.option("totem_reel") ~= 0,
  }
end

return M
