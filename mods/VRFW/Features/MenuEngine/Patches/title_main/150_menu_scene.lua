
local MT = {
  SET = VRFW.commands.VRFW_MENU_SCENE_SET,          -- CMND_VRFW_MENU_SCENE_SET (state, arg) -> 1 | 0, state
  STATE = VRFW.commands.VRFW_MENU_SCENE_STATE,        -- CMND_VRFW_MENU_SCENE_STATE () -> state, key, …
  GO = VRFW.name_ids.vrfw_menu_scene_go,           -- param vrfw_menu_scene_go
  OPTIONS = VRFW.name_ids.vrfw_menu_scene_options,      -- param vrfw_menu_scene_options
  HUD_OFF = VRFW.name_ids.vrfw_menu_scene_hud_off,      -- param vrfw_menu_scene_hud_off
  TITLE_READY = VRFW.name_ids.vrfw_menu_scene_title_ready,
  STORY_GO = VRFW.name_ids.vrfw_menu_scene_story_continue,
  STORY_KIND = VRFW.name_ids.vrfw_menu_scene_story_kind,
  STORY_PICK = VRFW.name_ids.vrfw_menu_scene_story_pick,
  STORY_WAIT = VRFW.name_ids.vrfw_menu_scene_story_wait,
  NEW_GAME = 953037506,      -- the title's next state for a new story
  STORY_INFO = VRFW.commands.STORY_SAVE_INFO,   -- () -> ok, story saves, …
  CONTINUE = 3935651977,     -- the title's next state "Continue"
  READ_REQUEST = 3391522747, -- the title menu's request: ok, item
  ITEM_OPTIONS = 1518731440, -- the retail "Opciones" item
  WHITE_FADE = VRFW.commands.WHITE_FADE,
  BLACK_FADE = VRFW.commands.FADE,
  FADE_DONE = 2259183189,
  CHRONICLE_WAIT = VRFW.name_ids.vrfw_menu_scene_chronicle_wait,
  CHRONICLE_ITEM = 130186018,
  PICK_WAIT = VRFW.name_ids.vrfw_menu_scene_pick_wait,
  PENDING = VRFW.commands.VRFW_MENU_SCENE_PENDING,
  LEAVE_WHITE = VRFW.name_ids.vrfw_menu_scene_leave_white,
  ID = "VRFW.menu_scene",
  STILL_HERE = 900,
  RESUME = VRFW.crc32("vrfw_menu_scene_resume"),  -- param: Back walks on, the title ends without the reset
  REWALK = VRFW.commands.VRFW_MENU_SCENE_REWALK,  -- CMND_VRFW_MENU_SCENE_REWALK (key) -> 1 | 0, why
  ITEM_STORY = 296576821,    -- the retail "Modo historia" item: the request that leaves the title's input loop
  STATE_END = 9,             -- title_main's state SwitchCaseTitleEnd (n16): the title menus close, the title ends
  STATE_OPEN = 1,            -- title_main's state SwitchCaseTitleOpen (n16): the title opens its menu
  -- a root menu over the scene (docs/framework/menu-scene.md «A root menu over the kept map»): the title opens it as its
  -- top menu, as it opens the Story mode top menu (SwitchCaseTitleWaitOpenStoryModeTopMenu)
  ROOT_OPEN = VRFW.name_ids.vrfw_menu_scene_root_open,  -- param: title_menu_2 asked for a root menu over the scene
  -- a title row `top_menu` button (no scene): the crc32 of the menu the title opens as its top menu (VRFW.param.set_u32)
  TOP_MENU = "vrfw_title_top_menu",
  ROOT_PENDING = VRFW.commands.VRFW_MENU_SCENE_ROOT_PENDING,  -- CMND_VRFW_MENU_SCENE_ROOT_PENDING () -> menu | ""
  ROOT_CLOSED = VRFW.commands.VRFW_MENU_SCENE_ROOT_CLOSED,    -- CMND_VRFW_MENU_SCENE_ROOT_CLOSED (menu)
  OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT,       -- CMND_OPEN_MENU_OBJECT (menu)
  CLOSE_MENU = VRFW.commands.CLOSE_MENU_OBJECT,     -- CMND_CLOSE_MENU_OBJECT (menu, at once)
  IS_CLOSED = VRFW.commands.IS_CLOSE_MENU_OBJECT,   -- CMND_IS_CLOSE_MENU_OBJECT (menu) -> the menu is closed
  IS_OPEN = VRFW.commands.IS_EXIST_MENU,            -- CMND_IS_EXIST_MENU (menu) -> the menu is open
  MENU_OPENING = VRFW.commands.IS_OPENING_MENU_OBJECT,  -- (menu) -> true while it opens (the retail title's wait for a top menu)
  MAIN_MENU = VRFW.name_ids.title_menu_2,
  -- the bright-fade layer the title's start fades in with layer 0 (retail SwitchCaseTitleLoad: 609722083(0, t) and
  -- 609722083(0, t, 2)); a root menu opened in SwitchCaseTitleOpen comes before that start, so the open of that menu runs that fade first
  TITLE_START_LAYER = 2,
}

local mt_leaving = false
local mt_hand = nil              -- a card's hand-over the title's leave resets into: { menu = crc32, vs = bool }
local mt_white_logged = false    -- the white leave logged once per visit
local mt_chronicle_ms = nil

local MT_Log = VRFW.logger.new("menu_scene, title_main")

-- a param cleared only when it is set (the retail way)
local function MT_Clear(k)
  if VRFW.param.has(k) then
    VRFW.param.clear(k)
  end
end

local function MT_Has(k)
  return VRFW.param.has(k)
end

-- title_menu_2's requests (Options, Back walks on, a root menu, a chronicle or menu pick tile) are read only after it
-- sent one (menu event MT_EVENT) and while one waits for the tile's press, not at every read of the input (5-7 param
-- reads a frame on the title, audit 2026-11-29 item 10). Until the event is subscribed, every read looks.
local MT_EVENT = "VRFW.menu_scene.title_request"
local mt_requests = true
local mt_listening = nil
local function MT_Listen()
  if mt_listening == nil then
    -- menu 0: title_main is the title's state script, no menu object. Subscribed with crc32("title_main") until
    -- 2026-11-29, it was dropped at the first event sent anywhere (no menu of that name is open), so the title never
    -- heard a request again: «Modos de juego», Options and the scene's tiles did nothing (loader_modes.log 17:46:09).
    mt_listening = VRFW.menu_event ~= nil and VRFW.menu_event.on(MT_EVENT, 0, MT.ID .. ".requests",
      function() mt_requests = true end) == true
  end
end

-- title_main's locals (its state n16, its end request n25), nil when not reachable
local function MT_Locals()
  local h = VRFW.host.hosts and VRFW.host.hosts.title_main
  local L = h and h.L
  if L == nil or not pcall(function() return L.n16 end) then return nil end
  return L
end

local function MT_SceneUp()
  return VRFW.host.command(MT.STATE) == "up"
end

local function MT_Leave()
  MT_Clear(MT.LEAVE_WHITE)
  if VRFW.param.has(MT.HUD_OFF) then
    MT_Clear(MT.HUD_OFF)          -- the picked mode's field HUD is the game's
    VRFW.menu_event.emit("VRFW.menu_scene.hud")   -- the field HUD menus ask the hide param again (087_field_hud.lua)
  end
  VRFW.host.command(MT.SET, "leaving", "a mode was picked: reset straight into it, the map goes with the old rpg scene")
  -- the state the title wrote kept; no carry = the reset to the retail title (VRFW.reset, _all/004_reset.lua). A card's
  -- hand-over resets as the title's own buttons do: into the VS root (both VS menu flags, the way back of its matches)
  -- or into the named root menu with the flags clear, never with the hand-over's first flag alone (InitState would
  -- take it for the VS root)
  local hand = mt_hand
  mt_hand = nil
  local spec = { log = function(text) MT_Log("leave:", text) end }
  if hand ~= nil then
    spec.vs = hand.vs
    spec.menu = not hand.vs and hand.menu or nil
    MT_Log("leave: the hand-over to root menu", VRFW.ids.hex_text(hand.menu), hand.vs and "resets into the VS root" or "resets into it")
  end
  local how = VRFW.reset.straight(spec)
  if how ~= "straight" then
    VRFW.host.command(MT.SET, "failed", "title_main: no straight reset (the retail title after the reset, the map is gone)")
  end
  for _ = 1, MT.STILL_HERE do coroutine.yield() end
  MT_Log("leave: still here", MT.STILL_HERE, "frames after the reset: the retail hand-over runs (the map stays loaded)")
  return false
end

-- A title row `top_menu` button's menu (docs/framework/title-row.md §3): opened as the title's top menu in place of the
-- main menu, with no scene, no reset and no carry (the screen is black: title_menu_2 faded it out, the menu fades itself
-- in). Its way out is closing itself: the title then opens its main menu again (nxt, the retail SwitchCaseTitleOpen),
-- which focuses the button that opened it.
local function MT_TopMenu(id, nxt, ...)
  MT_Clear(MT.TOP_MENU .. "_hi")
  MT_Clear(MT.TOP_MENU .. "_lo")
  if VRFW.host.command(MT.IS_OPEN, MT.MAIN_MENU) == true then
    VRFW.host.command(MT.CLOSE_MENU, MT.MAIN_MENU, true)
  end
  VRFW.host.command(MT.OPEN_MENU, id)
  MT_Log("top menu", VRFW.ids.hex_text(id), "opened in place of the main menu (no reset)")
  while VRFW.host.command(MT.IS_CLOSED, id) ~= false or VRFW.host.command(MT.MENU_OPENING, id) ~= false do
    coroutine.yield()
  end
  while VRFW.host.command(MT.IS_CLOSED, id) ~= true do
    coroutine.yield()
  end
  MT_Log("top menu", VRFW.ids.hex_text(id), "closed: the title opens its main menu again")
  return nxt(...)
end

if VRFW.host ~= nil then
  -- the scene's request read as a press of Options, inside the retail loop (every read of the request this call makes)
  VRFW.host.on("title_main", "SwitchCaseTitleInputWait", {
    id = MT.ID .. ".request",
    phase = "around",
    fn = function(nxt, ...)
      mt_leaving = false
      mt_white_logged = false
      mt_chronicle_ms = nil
      local reads = 0
      local resume = false
      local root_open = false
      local function read_request(menu, id, ...)
        reads = reads + 1
        if reads % 60 == 1 then VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_STATE) end
        if reads == 1 then
          VRFW.param.set(MT.TITLE_READY, 1)
        end
        MT_Listen()
        if not mt_requests then
          return menu(id, ...)
        end
        if MT_Has(MT.RESUME) then
          -- Back walks on (title_menu_2): the input loop is left as by a mode's press (no side effect of its own) and,
          -- once it returns, the title ends with Continue; the framework sends the rpg state machine back to the field
          MT_Clear(MT.RESUME)
          if MT_Locals() then
            resume = true
            MT_Log("Back walks on: the title ends (no reset), the field state comes back")
            return true, MT.ITEM_STORY
          end
          local _, state_key = VRFW.host.command(MT.STATE)
          local ok, why = VRFW.host.command(MT.REWALK, state_key)
          MT_Log("Back walks on: title_main's locals not reachable: the reset walks again (", tostring(ok), tostring(why), ")")
        end
        if MT_Has(MT.ROOT_OPEN) then
          -- a root menu over the scene (title_menu_2's root_menu button): the input loop is left as by a mode's press
          -- and the title opens its menu again, the root menu in place of the main menu (SwitchCaseTitleOpen below)
          MT_Clear(MT.ROOT_OPEN)
          if MT_Locals() then
            root_open = true
            MT_Log("root menu: the main menu closes, the title opens the root menu as its top menu (no reset)")
            return true, MT.ITEM_STORY
          end
          local menu = VRFW.host.command(MT.ROOT_PENDING)
          VRFW.host.command(MT.ROOT_CLOSED, menu)
          MT_Clear(MT.TOP_MENU .. "_hi")
          MT_Clear(MT.TOP_MENU .. "_lo")
          MT_Log.warn("root menu", tostring(menu), ": title_main's locals not reachable: not opened")
        end
        if not MT_Has(MT.GO) and MT_Has(MT.CHRONICLE_WAIT) then
          local r = table.pack(menu(id, ...))
          if r[1] == true and r[2] == MT.CHRONICLE_ITEM then
            mt_chronicle_ms = tonumber(VRFW.param.get(MT.CHRONICLE_WAIT)) or 0
            MT_Clear(MT.CHRONICLE_WAIT)
            if MT_SceneUp() then
              VRFW.host.command(MT.PENDING, "chronicle_map")
              MT_Log("chronicle map: Modo Crónica pressed, the title ends after", math.floor(mt_chronicle_ms),
                "ms; the Chronicle top menu goes straight to the map")
            else
              mt_chronicle_ms = nil
            end
          end
          return table.unpack(r, 1, r.n)
        end
        if not MT_Has(MT.GO) and MT_Has(MT.PICK_WAIT) then
          local r = table.pack(menu(id, ...))
          if r[1] == true then
            -- a menu_pick hotspot: the tile's own request, the title ends after the push-in (the next menu picks)
            mt_chronicle_ms = MT_SceneUp() and (tonumber(VRFW.param.get(MT.PICK_WAIT)) or 0) or nil
            MT_Clear(MT.PICK_WAIT)
            MT_Log("menu pick: tile", tostring(r[2]), "pressed, the title ends after", tostring(mt_chronicle_ms), "ms")
          end
          return table.unpack(r, 1, r.n)
        end
        if MT_Has(MT.GO) then
          MT_Clear(MT.GO)
          VRFW.param.set(MT.OPTIONS, 1)
          VRFW.host.command(MT.SET, "options", "the title pressed Options: the save loads, setting_top_menu opens")
          MT_Log("request: Options pressed for the scene")
          return true, MT.ITEM_OPTIONS
        end
        mt_requests = not mt_listening   -- none waits: the next one comes with the event
        return menu(id, ...)
      end
      local r = table.pack(VRFW.host.with_commands({ menu = { [MT.READ_REQUEST] = read_request } }, nxt, ...))
      if resume then
        local L = MT_Locals()
        L.n25 = MT.CONTINUE
        L.n16 = MT.STATE_END
      elseif root_open then
        MT_Locals().n16 = MT.STATE_OPEN
      end
      return table.unpack(r, 1, r.n)
    end,
  })

  -- A root menu over the scene opens as the title's top menu, as the retail title opens its Story mode top menu: the
  -- main menu closed, the root menu opened and waited for while the title state and its map stay (the rpg scene's
  -- MenuState would end the map's drawing). The root menu's own way out resets the game; should it close with the title
  -- up, the main menu opens again as the retail title does after its Story mode top menu.
  VRFW.host.on("title_main", "SwitchCaseTitleOpen", {
    id = MT.ID .. ".root_menu",
    phase = "around",
    fn = function(nxt, ...)
      local menu = VRFW.host.command(MT.ROOT_PENDING)
      if type(menu) ~= "string" or menu == "" then
        local top = VRFW.param.get_u32(MT.TOP_MENU)
        if top == nil then
          return nxt(...)
        end
        return MT_TopMenu(top, nxt, ...)
      end
      local id = VRFW.crc32(menu)
      if VRFW.host.command(MT.IS_OPEN, MT.MAIN_MENU) == true then
        VRFW.host.command(MT.CLOSE_MENU, MT.MAIN_MENU, true)
      end
      -- The title's start (SwitchCaseTitleLoad, the state after this one) never runs while the root menu is up: its
      -- fade-in of the scene's layer 2 is made here, at once, under the scene's black cover (layer 1, released when the
      -- root menu is up). Without it the map stayed black under the root menu (the owner's «Game modes» of 2026-11-26).
      VRFW.host.command(MT.BLACK_FADE, 0, 0, MT.TITLE_START_LAYER)
      VRFW.host.command(MT.OPEN_MENU, id)
      MT_Log("root menu", menu, "opened as the title's top menu over the scene's map (title start layer",
        MT.TITLE_START_LAYER, "faded in)")
      while VRFW.host.command(MT.IS_CLOSED, id) ~= false or VRFW.host.command(MT.MENU_OPENING, id) ~= false do
        coroutine.yield()
      end
      while VRFW.host.command(MT.IS_CLOSED, id) ~= true do
        coroutine.yield()
      end
      local closed = VRFW.host.command(MT.ROOT_CLOSED, menu)
      -- a card's hand-over (VRFW.reset.hand_over: the next root menu written, the screen black, the root menu closed):
      -- the title state never ends in InitState by a menu's close, so the title ends as after a mode's press and
      -- SwitchCaseTitleEnd (below) resets straight into the written menu; the scene's map goes with the old rpg scene
      local hand = VRFW.reset ~= nil and VRFW.reset.HAND_OVER or nil
      local target = hand ~= nil and VRFW.param.get_u32(hand.menu) or nil
      local L = MT_Locals()
      if target ~= nil and L ~= nil then
        L.n25 = MT.CONTINUE        -- the decision the title hands on (as Back walking on); the reset replaces it
        L.n16 = MT.STATE_END
        -- the reset (MT_Leave) sets the VS menu state itself: the target's landing (006_hand_over.lua) has none to do
        mt_hand = { menu = target, vs = VRFW.param.has(hand.vs) }
        VRFW.param.clear(hand.menu .. "_hi")
        VRFW.param.clear(hand.menu .. "_lo")
        VRFW.param.clear(hand.vs)
        MT_Log("root menu", menu, "closed for the hand-over to root menu", VRFW.ids.hex_text(target),
          ": the title ends, the straight reset opens it (the scene's map goes)")
        return false
      end
      if closed == 2 then
        -- the scene was loaded for the root menu only: the main menu never shows over it (the 3D main menu is off)
        MT_Log("root menu", menu, "closed: the scene was its own only: the reset to the game's title (no main menu over the map)")
        VRFW.reset.to_title()
        for _ = 1, MT.STILL_HERE do coroutine.yield() end
        return false
      end
      MT_Log("root menu", menu, "closed: the title opens its main menu again")
      return nxt(...)
    end,
  })

  VRFW.host.on("title_main", "SwitchCaseTitleLoad", {
    id = MT.ID .. ".instant_fade_in",
    phase = "around",
    fn = function(nxt, ...)
      local state = VRFW.host.command(MT.STATE)
      if state ~= "switching" then
        return nxt(...)
      end
      local made = 0
      local function instant(cmd, id, a1, a2, ...)
        if a1 == 0 and type(a2) == "number" and a2 > 0 then
          made = made + 1
          return cmd(id, a1, 0, ...)
        end
        return cmd(id, a1, a2, ...)
      end
      local r = table.pack(VRFW.host.with_commands({ [MT.BLACK_FADE] = instant }, nxt, ...))
      if made > 0 then
        MT_Log("title start over the scene's map: its fade-in made instant (", made, "fade(s)), the cover hides it")
      end
      return table.unpack(r, 1, r.n)
    end,
  })

  -- the scene's opening and its leaving stay black (the retail white fade would flash)
  VRFW.host.on("title_main", "SwitchCaseTitleFade", {
    id = MT.ID .. ".fade",
    phase = "around",
    fn = function(nxt, ...)
      if not MT_Has(MT.OPTIONS) and not MT_SceneUp() then
        return nxt(...)
      end
      local opening = MT_Has(MT.OPTIONS)
      local white = not opening and MT_Has(MT.LEAVE_WHITE)
      local function fade(cmd, id, a1, ...)
        if white then
          if not mt_white_logged then
            mt_white_logged = true
            MT_Log("leave: the action ends in white: the title's fade is the white one (", tostring(a1), ")")
          end
          return cmd(MT.WHITE_FADE, a1, ...)
        end
        if id == MT.WHITE_FADE or (opening and id == MT.BLACK_FADE) then
          if opening then
            return cmd(MT.BLACK_FADE, a1, 0)     -- the screen is black already: no fade time
          end
          return cmd(MT.BLACK_FADE, a1, ...)
        end
        return cmd(id, a1, ...)
      end
      return VRFW.host.with_commands({ [MT.WHITE_FADE] = fade, [MT.BLACK_FADE] = fade }, nxt, ...)
    end,
  })

  -- the scene's opening: the production wait after the press (n22) skipped, straight to the fade (title_main's state n16)
  VRFW.host.on("title_main", "SwitchCaseTitleEndFadeInit", {
    id = MT.ID .. ".no_wait",
    phase = "around",
    fn = function(nxt, ...)
      if not MT_Has(MT.OPTIONS) then
        if mt_chronicle_ms ~= nil then
          local wait = mt_chronicle_ms
          mt_chronicle_ms = nil
          local t = 0
          while t < wait / 1000 do
            t = t + (VRFW.host.command(VRFW.commands.FRAME_SECONDS) or 0.016)
            coroutine.yield()
          end
        end
        return nxt(...)
      end
      local h = VRFW.host.hosts and VRFW.host.hosts.title_main
      local L = h and h.L
      local ok = L ~= nil and pcall(function()
        if L.n16 ~= 7 then error("state " .. tostring(L.n16)) end
        L.n16 = 8
      end)
      if not ok then
        return nxt(...)
      end
      return false
    end,
  })

  VRFW.host.on("title_main", "SwitchCaseTitleWaitOpenStoryModeTopMenu", {
    id = MT.ID .. ".story_continue",
    phase = "around",
    fn = function(nxt, ...)
      if not MT_Has(MT.STORY_GO) then
        if MT_Has(MT.STORY_PICK) and MT_Has(MT.STORY_WAIT) then
          -- a submenu entry picked in the scene: the push-in first, then the game's submenu (it picks the entry)
          local w = tonumber(VRFW.param.get(MT.STORY_WAIT)) or 0
          MT_Clear(MT.STORY_WAIT)
          local t = 0
          while t < w / 1000 do
            t = t + (VRFW.host.command(VRFW.commands.FRAME_SECONDS) or 0.016)
            coroutine.yield()
          end
          MT_Log("story submenu: entry", tostring(VRFW.param.get(MT.STORY_PICK)), "- 1 picked by the scene after", math.floor(w), "ms")
        end
        return nxt(...)
      end
      local wait = tonumber(VRFW.param.get(MT.STORY_GO)) or 800
      local kind = MT_Has(MT.STORY_KIND) and tonumber(VRFW.param.get(MT.STORY_KIND)) or 1
      MT_Clear(MT.STORY_GO)
      MT_Clear(MT.STORY_KIND)
      local has, saves = VRFW.host.command(MT.STORY_INFO)
      local h = VRFW.host.hosts and VRFW.host.hosts.title_main
      local L = h and h.L
      local new_game = kind == 2
      -- the submenu offers "Continue" only with a story save and "New game" only without one
      if type(saves) ~= "number" or (new_game and saves > 0) or (not new_game and saves <= 0) or L == nil then
        MT_Log("story", new_game and "new game" or "continue", ": not possible (saves", tostring(saves), ", locals",
          tostring(L ~= nil), "): the story submenu")
        return nxt(...)
      end
      local t = 0
      while t < wait / 1000 do
        t = t + (VRFW.host.command(VRFW.commands.FRAME_SECONDS) or 0.016)
        coroutine.yield()
      end
      if new_game then
        -- story_mode_top_menu "New game": the new game's data, its start chapter param
        local START_NEW_GAME, START_CHAPTER = 2583455227, 501194956   -- a command and a menu parameter of the retail menu
        VRFW.host.command(START_NEW_GAME)
        MT_Clear(START_CHAPTER)
        VRFW.param.set(START_CHAPTER, VRFW.name_ids.story_mode)
      end
      -- story_mode_top_menu "Continue" / "New game": not the Story+ start, the story start step, the board bit cleared
      local STORY_PLUS_BIT, BACK_TO_BOARD_BIT, STORY_START_STEP = 1554597423, 1255964678, 1665212515
      VRFW.host.command(VRFW.commands.SET_TEMP_BIT_FLAG, STORY_PLUS_BIT, false)
      VRFW.host.command(STORY_START_STEP)
      VRFW.host.command(VRFW.commands.SET_TEMP_BIT_FLAG, BACK_TO_BOARD_BIT, false)
      VRFW.host.menu_command(VRFW.commands.NEXT_ROOT_MENU, 0)
      VRFW.host.command(VRFW.commands.VS_MENU_STATE, false)
      VRFW.host.command(VRFW.commands.VS_MENU_STATE_2, false)
      MT_Clear(VRFW.menu_keys.HELP_TABS)
      if not new_game then g_isExistSaveData = true end
      local ok = pcall(function()
        L.n25 = new_game and MT.NEW_GAME or MT.CONTINUE
        L.n16 = 7
      end)
      MT_Log("story", new_game and "new game" or "continue", ": no submenu, the story starts (", tostring(ok), ") after",
        math.floor(wait), "ms")
      if not ok then
        return nxt(...)
      end
      return false
    end,
  })

  VRFW.host.on("title_main", "SwitchCaseTitleEnd", {
    id = MT.ID .. ".leave",
    phase = "around",
    fn = function(nxt, ...)
      if mt_leaving or not MT_SceneUp() then
        return nxt(...)
      end
      if VRFW.host.command(MT.FADE_DONE) ~= true then
        return false
      end
      mt_leaving = true
      local done = nxt(...)        -- the retail closing of the title menus
      local ok, left = pcall(MT_Leave)
      if not ok then
        MT_Log("leave: error", tostring(left), ": the retail hand-over runs")
        VRFW.host.command(MT.SET, "failed", "title_main: leave error " .. tostring(left))
      end
      return done
    end,
  })
end
