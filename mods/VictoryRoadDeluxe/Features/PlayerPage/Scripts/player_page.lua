-- vrfw: budget = 2000000, memory_kb = 32768
-- The player page's script: its settings, the Luck it shows and the match model's capture binding (player_page.lua).
-- player_page.lua reads the own stats of every card at load (VRFW.character.stats): more than the default 8 MB.
-- The player page's script commands (Features/PlayerPage/player_page.toml): the page settings of the mod's options.toml
-- [config.player_page], the Luck the ATRIBUTOS page shows and the binding of the match model's capture quad.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.PlayerPage = VictoryRoadDeluxe.PlayerPage or {}
local P = VictoryRoadDeluxe.PlayerPage

-- The match model modes the page graft reads: none, in a match only, on every screen.
local MODES = {off = 0, match = 1, always = 2}
-- The capture cameras by setting name: the VS screen's full body view and the keeper gauge's bust view.
local CAMERAS = {vs = 0xB7EE99E6, bust = 0x059B5FFD}
-- The answers of CaptureDrawn: no draw yet (hide the quad), drawn (show it), still waiting.
local DRAWN = {none = 0, shown = 1, waiting = 2}
-- A disabled command's answer for the graft (the framework piece it needs is not there).
local UNAVAILABLE = -1

local info = VRFW.logger("player_page")
local setting = VRFW.config
local Stats = VRFW.character.stats
local Id = VRFW.ids

-- The framework's menu capture probe ([debug] capture_pause_probe), or nil when it is not running.
local function probe()
  if type(VRFW.render) ~= "table" or type(VRFW.render.capture_pause) ~= "function" then return nil end
  local ok, s = pcall(VRFW.render.capture_pause)
  if ok and type(s) == "table" and s.installed then return s end
  return nil
end

--- The match model's settings: mode, capture camera, bust view (1/0), live pause (1/0), quad hidden until drawn (1/0).
function P.CaptureConfig()
  local name = setting("player_page.match_model", "auto")
  local has_probe = probe() ~= nil
  local mode = MODES[name] or MODES.off
  if name == "auto" then mode = has_probe and MODES.match or MODES.off end
  local camera_name = setting("player_page.match_camera", "vs")
  local camera = CAMERAS[camera_name] or CAMERAS.vs
  local live = setting("player_page.match_live_pause", false) == true and 1 or 0
  local gate = (has_probe and setting("player_page.match_quad_until_drawn", true) == true) and 1 or 0
  info(string.format("capture: match_model %s -> mode %d, capture probe %s, quad until drawn %d", tostring(name), mode,
    has_probe and "running" or "off", gate))
  return mode, camera, camera == CAMERAS.bust and 1 or 0, live, gate
end

--- The 3D model's fit: tallest and shortest shown height (m), reference height (m), fit exponent, height of a medium body (m).
function P.ModelConfig()
  return setting("player_page.fit_tallest", 1.85, 0.5, 4), setting("player_page.fit_shortest", 1.45, 0.5, 4),
    setting("player_page.fit_reference", 1.7, 0.5, 4), setting("player_page.fit_exponent", 0.35, 0, 1),
    setting("player_page.medium_body_height", 1.6, 0.5, 4)
end

--- The model's stick zoom: closest metres from the head, farthest metres behind the page framing, metres per frame at full tilt, the head's share of the body height for a model without a head joint, the face's place between the head and the fringe joints.
function P.ZoomConfig()
  return setting("player_page.zoom_near", 1.8, 0.5, 20), setting("player_page.zoom_far", 4.0, 0, 30),
    setting("player_page.zoom_speed", 0.12, 0.01, 2), setting("player_page.zoom_head", 0.9, 0, 1),
    setting("player_page.zoom_face", 0.6, 0, 2)
end

--- The size factor of the player page's type tag.
function P.TypeTagScale()
  return setting("player_page.type_tag_scale", 1.5, 0.5, 4)
end

--- The Luck of card `card` at `level`: his own stat on the stat curve, else the average of the seven shown stats.
function P.Luck(card, level, ...)
  -- the framework's published tables, not a copy of every card kept in this script (6130 cards, 1.7 MB; a Luck call
  -- took 19 ms in the owner log of 2026-12-01)
  local own = Stats.published_at(Id.unsigned(card), Stats.INDEX.luck, level)
  if own ~= nil then return own end
  local values = {}
  for i = Stats.INDEX.kick, Stats.INDEX.agility do
    values[i] = select(i + 1, ...)
  end
  return Stats.derived_luck(values) or 0
end

-- The capture wait of the shown quad (CaptureDrawn), nil before the first call.
local wait = nil

local function probe_line(s, why)
  info(string.format("capture probe %s: session %d frames %d drawn %d since draw %d", why, s.session, s.frames,
    s.drawn_frames, s.frames_since_draw))
end

--- Whether the model was drawn into its render texture since the wait started (reset = 1 starts it): a DRAWN answer.
function P.CaptureDrawn(reset)
  local s = probe()
  if not s then return UNAVAILABLE end
  if reset == 1 or wait == nil then
    wait = {session = s.session, drawn = s.drawn_frames, polls = 0, answer = DRAWN.waiting}
    probe_line(s, "wait start")
    return DRAWN.waiting
  end
  wait.polls = wait.polls + 1
  local drawn = s.session ~= wait.session and s.drawn_frames or (s.drawn_frames - wait.drawn)
  local answer = DRAWN.waiting
  if drawn > 0 and s.frames_since_draw <= setting("player_page.match_lost_frames", 30) then
    answer = DRAWN.shown
  elseif drawn > 0 or wait.polls >= setting("player_page.match_no_draw_polls", 24) then
    answer = DRAWN.none
  end
  if answer ~= wait.answer then
    wait.answer = answer
    probe_line(s, answer == DRAWN.shown and "drawn: quad shown" or (answer == DRAWN.none and "no draw: quad hidden" or "waiting"))
  end
  return answer
end

--- Keeps the capture drawn while the game is paused (on = 1) or stops it (0); 1 = done.
function P.CaptureLive(on)
  local live = VRFW.render and VRFW.render.capture_live
  if type(live) ~= "function" then return UNAVAILABLE end
  local was, why = live(on == 1)
  if was == nil then
    info("live capture not available: " .. tostring(why))
    return UNAVAILABLE
  end
  return 1
end

--- Binds the quad `mesh` to the capture cell of the model `key` (0, 0 = unbind); 1 = done.
function P.CaptureBind(key, mesh)
  local bind = VRFW.render and VRFW.render.capture_bind
  if type(bind) ~= "function" then return UNAVAILABLE end
  local ok, why = bind(Id.unsigned(key), Id.unsigned(mesh))
  if not ok then
    info("quad binding not available: " .. tostring(why))
    return UNAVAILABLE
  end
  return 1
end

-- The last binding state logged by CaptureBound.
local bound_seen = nil

--- Whether the quad's active list holds the bound capture cell: 1 yes, 0 not yet.
function P.CaptureBound()
  local bound = VRFW.render and VRFW.render.capture_bound
  if type(bound) ~= "function" then return UNAVAILABLE end
  local ok, s = pcall(bound)
  if not ok or type(s) ~= "table" then return UNAVAILABLE end
  local seen = tostring(s.bound) .. " " .. tostring(s.reason)
  if seen ~= bound_seen then
    bound_seen = seen
    info("capture bound " .. tostring(s.bound) .. " key " .. Id.hex_text(s.key or 0) .. " mesh " .. Id.hex_text(s.mesh or 0)
      .. " reason " .. tostring(s.reason))
  end
  return s.bound and 1 or 0
end
