-- The level pops: every totem level-up queues a speech bubble in the aura type's colours with «+Nv.N» over the player's
-- head, taken by the match HUD graft victoryroaddeluxe_totem_level_pop through CMND_VICTORYROADDELUXE_TOTEM_LEVEL_POP. A
-- levels passive's change (VRFW's passive engine) pops the same bubble: «+Nv.N» up, «Nv.N» down.
-- The HUD asks that command only when the menu feed VictoryRoadDeluxe.totem_level_pop (newest queued seq, scene 1 / 0;
-- no numbers outside a match) says a pop newer than its last one is queued, or the scene changed.

local M = {}

local State = require "lib/souls/state"

local Auras = VRFW.auras
local Ids = VRFW.ids

local C = nil
local queue, seq = {}, 0
local FEED = "VictoryRoadDeluxe.totem_level_pop"
local FEED_OUT = {}
local bubbles_of_type = {}   -- aura type -> "crc:width;crc:width;..." narrowest first

-- Binds the tunables.
function M.setup(config)
  C = config.pop
end

-- Forgets every queued pop.
function M.reset()
  queue = {}
end

-- Publishes the HUD's feed: the newest queued pop's seq and the scene flag while a match runs, no numbers otherwise.
function M.publish()
  local out = FEED_OUT
  out[1], out[2] = nil, nil
  if State.match.running then
    out[1] = #queue > 0 and queue[#queue].seq or 0
    out[2] = State.match.scene and 1 or 0
  end
  pcall(VRFW.menu_feed.set, FEED, out)
end

-- The bubble sprites of an aura type (Menus/soul_level_pop: victoryroaddeluxe_totem_bubble_<type>_<width>) as
-- "crc:width;...", narrowest first; a type without bubbles shows the fallback type's.
local function bubbles(aura_type)
  local key = tonumber(aura_type)
  if key == nil or not C.aura_types[key] then key = C.fallback_aura_type end
  if bubbles_of_type[key] == nil then
    local list = {}
    for _, w in ipairs(C.widths) do
      local crc = Ids.unsigned(VRFW.crc32(string.format("victoryroaddeluxe_totem_bubble_%d_%d", key, w)))
      list[#list + 1] = string.format("%d:%d", crc, w)
    end
    bubbles_of_type[key] = table.concat(list, ";")
  end
  return bubbles_of_type[key]
end

-- Queues a pop of `label` over player `hdl` in the bubbles of `aura_type`; `user` = he plays for the user's team.
local function push(hdl, user, label, aura_type)
  if not C.show or (not C.rival and not user) then return end
  while #queue >= C.queue_size do table.remove(queue, 1) end
  seq = seq + 1
  queue[#queue + 1] = { seq = seq, at = State.now(), hdl = hdl,
    text = VRFW.text_fold.fill_template(C.text_markup, label), bubbles = bubbles(aura_type) }
  M.publish()
end

-- Queues the pop of player `p`'s totem `aura` reaching `level`; `text` gives a text key's text.
function M.queue(p, aura, level, text)
  push(p.hdl, State.is_user(p), text("VictoryRoadDeluxe.totem_level_pop", level), Auras.type(aura))
end

-- Queues the pop of a levels passive of player `hdl` going from level `from` to `to`: «+Nv.N» up, «Nv.N» down, in the
-- bubbles of passive_aura_type; `user` = he plays for the user's team; `text` gives a text key's text.
function M.queue_passive(hdl, user, from, to, text)
  local key = to > from and "VictoryRoadDeluxe.totem_level_pop" or "VictoryRoadDeluxe.totem_level"
  push(hdl, user, text(key, to), C.passive_aura_type)
end

-- The oldest pop newer than `seen` and at most max_age_s old: seq, scene, hdl, text, bubbles, appear, hold, out, body,
-- tail, lift, rise, text scale, side room, char width, text offset; seq 0 and the scene flag alone when none.
function M.next(seen)
  seen = tonumber(seen) or 0
  if seen > seq then seen = 0 end
  local scene = State.match.scene and 1 or 0
  local now = State.now()
  for _, q in ipairs(queue) do
    if q.seq > seen and now - q.at <= C.max_age_s then
      return q.seq, scene, q.hdl, q.text, q.bubbles, C.appear_s, C.hold_s, C.out_s, C.body_height, C.tail_height, C.lift,
        C.rise, C.text_scale, C.pad_x, C.char_width, C.text_offset_y
    end
  end
  return 0, scene
end

return M
