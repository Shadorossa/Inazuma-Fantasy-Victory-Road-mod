-- The skip guide of a game event played over the menus (VRFW.event_scene option `hold_skip`; menu.toml beside this
-- file): the game's own «hold to skip» guide with its ring, as event_menu draws it. It shows when the event starts and
-- at every key of the player, SHOW_SECONDS each time; the ring follows the hold that VRFW.event_scene times and sends
-- (event HOLD). Display only: it takes no input and skips nothing.
local TEXT_SKIP, TEXT_KEY = 211384220, 1807388758   -- the game's rows: the words and the skip key's glyph
local SHOW_SECONDS = 3                              -- as event_menu shows it
local shown, wait, news = true, nil, nil

local function cmd(...)
  return VRFW.host.menu_command(...)
end

-- plays the guide's open animation again (true) or ends it, which takes the guide off the screen (false)
local function Show(on)
  if on then
    wait = VRFW.key_repeat.wait_seconds(SHOW_SECONDS)
    wait:start()
  end
  if on == shown then return end
  shown = on
  cmd(on and VRFW.commands.PLAY_ANIME or VRFW.commands.END_ANIME, VRFW.name_ids.soccer01_32_replay_button_guide,
    cmd(VRFW.commands.ANIME_INDEX, VRFW.name_ids.soccer01_32_replay_button_guide, VRFW.name_ids.Open), VRFW.name_ids.Default)
end

function OnInit()
  Show(true)
  news = VRFW.input_news.keys_version()
  local menu = VRFW.name_ids.vrfw_event_skip_menu
  VRFW.menu_event.on(VRFW.event_scene.HOLD, menu, "vrfw_event_skip_menu", function(rate)
    Show(true)
    cmd(VRFW.commands.GROUP_RATE, VRFW.name_ids.soccer01_32_replay_button_guide, VRFW.name_ids.bar, 0, tonumber(rate) or 0, 0)
  end)
end

function OnSetupLayer(layer, instance)
  if layer ~= VRFW.name_ids.soccer01_32_replay_button_guide then return end
  cmd(VRFW.commands.SET_MENU_TEXT_STRING, layer, VRFW.name_ids._text_guide01, VRFW.host.text(TEXT_SKIP), instance)
  cmd(VRFW.commands.SET_MENU_TEXT_STRING, layer, VRFW.name_ids._text_btn01, VRFW.host.text(TEXT_KEY), instance)
  cmd(VRFW.commands.GROUP_RESET, layer, VRFW.name_ids.bar, 0, instance)
  cmd(VRFW.commands.GROUP_RATE, layer, VRFW.name_ids.bar, 0, 0, instance)
end

-- frame-calls: none to the game in a quiet frame (the clock is read only while the guide is up)
function Step()
  local now = VRFW.input_news.keys_version()
  if now ~= news then
    news = now
    Show(true)
  elseif shown and wait:over() then
    Show(false)
  end
end
