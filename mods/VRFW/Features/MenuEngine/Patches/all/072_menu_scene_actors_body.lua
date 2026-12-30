-- lua_patch.scope: lazy
-- menu_scene (VRFW, docs/framework/menu-scene.md "Scene actors"): a scene's people as scene characters, made and kept by
-- the menu the scene is drawn under: the main menu (title_menu_2) or a root menu that opens over the scene
-- ([[VRFW.Menu.SceneRootMenu]]); CMND_VRFW_MENU_SCENE_HOSTS tells a menu whether it is one.
-- This is the service itself: 072_menu_scene_actors.lua (every menu) asks at OnInit whether a scene may be drawn under
-- the menu and loads it only there.
VRFW.menu_scene_actors = VRFW.menu_scene_actors or {}

--- Internal: the scene actors of menu `HERE`, made at its first OnInit that hosts a scene: answers { init(hosting) (its
--- OnInit), step() (its Step) }; defines VRFW.menu_scene.actor_*, people_ready and the reveal gate.
function VRFW.menu_scene_actors.new(HERE)
  local A = {
    ID = "VRFW.menu_scene.actors",
    STATE = VRFW.commands.VRFW_MENU_SCENE_STATE,          -- CMND_VRFW_MENU_SCENE_STATE () -> state, key
    ACTORS = VRFW.commands.VRFW_MENU_SCENE_ACTORS,
    CREATE = VRFW.commands.CREATE_SCN_CHARA,
    KIT_CREATE = 3201418067,
                                 -- CMND_CREATE_SCN_CHARA arguments, the name's identity (14), ..., the uniform (18)
    -- argument 15 of both creates: the chara_scale column (object +0x704, nie.exe 0x1813E40). Column 1 reads the row's
    -- first scale, as 6 (the party-join event's value) does, but a 0 there falls back to the body's row, then 1.0;
    -- column 6 keeps the 0, the model gets no size and the capsule build crashes (Romica Glimmerly's retail row)
    SCALE_COLUMN = 1,
    LOOK_ID = VRFW.commands.PARAM_TO_CHARA,
    BUILDING = 72150831,         -- (handle) -> true while the character is still being built
    FADE = 2558183053,
    FADE_KEY = 0x56524657,       -- «VRFW»: the key of the fader entry a fading actor keeps (Show, Unveil)
    SHOW = VRFW.commands.MODEL_VISIBLE,           -- (handle, true)
    ROOM_FADE = VRFW.commands.FADE,               -- (1 to black | 0 in, seconds, bright-fade layer)
    ROOM_LAYER = 1,              -- the bright-fade layer of the room under the menus (072_menu_scene_root_menu.lua)
    DUEL_CUT = VRFW.commands.VRFW_MENU_SCENE_DUEL_CUT,  -- () -> 1: the face-off that waited for the black stands now
    MOTION = 3429940381,
    FACE_HOLD = VRFW.commands.VRFW_SCN_CHARA_FACE_HOLD,
    EDGE = VRFW.commands.VRFW_SCN_CHARA_EDGE,
    EDGE_PIXEL = 4.0,            -- the selected actor's edge width (pixels)
    -- argument 20 of the kit create: the look flag byte the game's costume lookup reads (nie.exe 0xC89DF0 hands it to
    -- 0xE6C130 / 0xE69880): the keeper version 2, the captain's armband 8 (docs/framework/menu-scene.md "The captain's
    -- armband"), a coach 0x10 and a manager 0x20 (his own staff outfit, else the kit's coach / manager outfit), and the
    -- kit's away row 1 (vrfw_base::signatures::look::FLAGS_ALTERNATE: a face-off's rival in a kit clash)
    KIT_FLAGS = { away = 1, keeper = 2, captain = 8, coach = 16, manager = 32 },
    POSE_START = 0.5,
    DELETE = 2054212170,         -- (handle)
    MOTION_PACK = VRFW.commands.VRFW_SCN_CHARA_MOTION_PACK,
    ATTACH = VRFW.commands.VRFW_SCN_CHARA_ATTACH,  -- (child, parent, bone): a prop held on a bone of another actor
    FACIAL = VRFW.commands.VRFW_SCN_CHARA_FACIAL_DEFAULT,   -- (handle): the mouth at rest
    FACE_PROBE = VRFW.commands.VRFW_SCN_CHARA_FACE_PROBE,
    PROBE_DELAY = 90,
    PROBE_MAX = 6,               -- face probes per title opening
    HANDLES = VRFW.commands.VRFW_MENU_SCENE_ACTOR_HANDLES,
                                 -- the framework ("handle=id|...") for a title that opens again over the same run
    IS_PLAYING = VRFW.commands.GET_IS_PLAY_MOTION,     -- CMND_GET_IS_PLAY_MOTION (object, clip) -> playing
    OBJECT_OF = 117654406,
    BUILD_FRAMES = 600,          -- an actor not built after these frames is made again
    RETRIES = 3,                 -- makes again of an actor whose create or build failed
    RETRY_GAP = 30,
    CHECK_AT = { 5, 20, 60 },
    SHOW_AFTER = 10,
    UNVEIL_FRAMES = 3,
                                 -- it fades in: a hidden character's face is not updated, so its first visible frame showed the clip's open mouth
    GATE_FRAMES = 240,
    CLOCK_MS = VRFW.commands.VRFW_CLOCK_MS,       -- () -> the framework's monotonic real-time milliseconds (timing lines)
    -- menu event (payload: on): a screen over this menu draws its background in the background pass and asks the menus
    -- below to hide what they draw while it is up (docs/framework/model-card.md "Screens over a menu scene")
    COVER_EVENT = "VRFW.backdrop_cover",
  }
  local st = { key = nil, sig = nil, actors = {}, order = {}, leaving = {}, batch = {}, revealed = false, frames = 0, logged = 0,
    people = false, actor_type = 1, probe_in = nil, probe_why = nil, probes = 0, stagger = 0, room_waits = false,
    made_ms = nil,
    -- the menu hears the scene's state changes (VRFW.menu_scene.on_state) and its actor list's changes
    -- (VRFW.menu_scene.on_actors): it asks the state and the list (CMND_VRFW_MENU_SCENE_ACTORS, a whole table from the
    -- scripts VM) only after news (`stale`), and sleeps while no scene is up or once every actor stands (shown or given
    -- up): its Step then asks nothing until the next news (owner rule: no per-frame game calls in menus)
    listening = false, asleep = false, stale = true,
    -- a screen above asked for the actors to be hidden (A.COVER_EVENT): every actor stays hidden until it asks back
    covered = false }

  -- the results of a pcall without its status, or nil and the error (no table per call: F runs every frame)
  local function F_results(ok, ...)
    if not ok then return nil, (...) end
    return ...
  end
  local function F(...)
    return F_results(pcall(funcLuaCommand, ...))
  end
  local logger
  -- The service's log, made on its first line (a library only defines at load).
  local function capped_logger(...)
    logger = logger or VRFW.logger.new("menu_scene, actors")
    logger(...)
  end
  local function Log(...)
    if st.logged < 300 then
      st.logged = st.logged + 1
      capped_logger(...)
    end
  end
  local function Hex(v) return VRFW.ids.hex_text(v) end
  local function Now() return tonumber(F(A.CLOCK_MS)) end

  local function Keep()
    if not st.key then return end
    local parts = {}
    for _, a in pairs(st.actors) do
      if a.handle then parts[#parts + 1] = string.format("%.0f=%s", a.handle, a.id) end
    end
    for _, a in pairs(st.leaving) do
      if a.handle then parts[#parts + 1] = string.format("%.0f=%s", a.handle, a.id) end
    end
    F(A.HANDLES, st.key, table.concat(parts, "|"))
  end

  -- a title opened again over the same run: the actors the last one made are taken over (shown ones stay shown)
  local function Adopt(r)
    local text = F(A.HANDLES, st.key)
    if type(text) ~= "string" or text == "" then return end
    local entries = {}
    for i = 1, tonumber(r.n) or 0 do
      local g = r[i]
      if g.id then entries[g.id] = { g = g, index = i } end
    end
    local adopted, dropped = 0, 0
    for h, id in text:gmatch("(%d+)=([^|]+)") do
      local e = entries[id]
      if e and not st.actors[id] then
        st.actors[id] = { id = id, g = e.g, index = e.index, tries = 1, handle = tonumber(h), phase = "shown", age = 0 }
        adopted = adopted + 1
      else
        F(A.DELETE, tonumber(h))
        dropped = dropped + 1
      end
    end
    if adopted > 0 then st.revealed = true end
    Log("taken over from the last title:", adopted, "actor(s),", dropped, "deleted")
  end

  local function Delete(a, why)
    if a.handle and a.handle ~= 0 then
      F(A.DELETE, a.handle)
      Log("deleted", a.handle, a.id, "(" .. why .. ")")
    end
    a.handle = nil
  end

  local function DeleteAll(why)
    for _, a in pairs(st.actors) do Delete(a, why) end
    for _, a in pairs(st.leaving) do Delete(a, why) end
    st.actors, st.order, st.leaving, st.sig, st.dirty, st.batch = {}, {}, {}, nil, true, {}
  end

  local function Create(g, index)
    -- the spot's facing is in degrees; the create takes radians
    local rot = math.rad(tonumber(g.rot) or 0)
    local kit = tonumber(g.uniform) or 0
    local h, how
    if tonumber(g.uniform) ~= nil then
      -- the kit kind's flag (keeper, coach, manager; none for the outfield) plus the captain's armband and the away row
      local identity = tonumber(g.slot) or index
      local flags = (A.KIT_FLAGS[g.uniform_kind] or 0) + (g.captain == true and A.KIT_FLAGS.captain or 0)
        + (g.away == true and A.KIT_FLAGS.away or 0)
      -- argument 27: the chara's own costume first (nie.exe 0xC89DF0). With a uniform the handler asks the chara's
      -- soccer_costume_config rows (0xE696B0) only when this is true or the chara has a playerCharaId, so without it a
      -- staff member with his own outfit (Camellia Travis …) wore the kit's staff outfit (0xE69880). The match model
      -- (0x16AA740) and the look refresh (0x1570A10) always ask 0xE696B0 first: the staff kinds pass true to match them.
      local own_costume = g.uniform_kind == "coach" or g.uniform_kind == "manager"
      -- a player of the active team wears his card's look, as his menu models do (docs/framework/outfits.md §4.5):
      -- the outfit he wears (fitted to his body), else his card look, else the team kit. The actor names only its
      -- character, so the card comes from the active team set (VRFW.menu_scene_team_cards), never from a guess.
      local card = (g.role == "player" or g.role == "keeper") and st.cards and st.cards[VRFW.ids.unsigned(tonumber(g.base) or 0)] or nil
      if card ~= nil and kit ~= 0 then
        local worn, from = VRFW.worn_look(card, kit, flags)
        if type(worn) == "number" and worn ~= 0 and worn ~= kit then
          Log("card", card, "of", g.base, "wears", Hex(worn), "(" .. tostring(from) .. ") instead of the kit", Hex(kit))
          kit = worn
        end
      end
      h = F(A.KIT_CREATE, g.base, st.actor_type, g.x, g.y, g.z, 0, rot, 0, 9, true, false, 0, false, identity, A.SCALE_COLUMN, false, 255, kit,
        0xFFFF, flags, false, 0, 0, false, false, true, own_costume)
      how = "kit " .. Hex(kit) .. " flags " .. flags .. (own_costume and " own costume first" or "")
    end
    if type(h) ~= "number" or h == 0 then
      local tries = { { "chara_base", g.base } }
      local look = F(A.LOOK_ID, g.base, false)
      if look ~= nil and look ~= g.base then tries[#tries + 1] = { "look id", look } end
      for _, t in ipairs(tries) do
        h = F(A.CREATE, t[2], st.actor_type, g.x, g.y, g.z, 0, rot, 0, 9, true, false, 0, false, 0, A.SCALE_COLUMN)
        how = t[1] .. (kit ~= 0 and " (the kit create gave nothing)" or "")
        if type(h) == "number" and h ~= 0 then break end
      end
    end
    if type(h) ~= "number" or h == 0 then return nil, how end
    F(A.FADE, h, 0, 0, true)
    -- a prop (a team photo's trophy) plays no motion: it is held on its parent's bone once both are built
    if g.prop then return h, how end
    local okp, why = F(A.MOTION_PACK, h, g.set, g.pack)
    if okp ~= true then
      Log("motion pack", h, tostring(g.set), tostring(g.pack), "not attached:", tostring(why))
      return h, how
    end
    return h, how .. ", motion pack " .. tostring(why)     -- the actor's "create" line names its pack
  end

  local function Make(a)
    a.tries, st.dirty = a.tries + 1, true
    a.handle, a.how = Create(a.g, a.index)
    a.phase, a.age, a.built_at, a.posed, a.check, a.settled_at = "building", 0, nil, false, nil, nil
    a.object, a.replayed = nil, false
    Log("create", a.id, "try", a.tries, "->", tostring(a.handle), a.how or "")
    if not a.handle then a.phase, a.wait = "retry", A.RETRY_GAP end
    if not a.handle and a.tries > A.RETRIES then a.phase = "failed" end
  end

  local function Retry(a, why)
    Delete(a, why)
    if a.tries > A.RETRIES then
      a.phase = "failed"
      Log("gave up", a.id, "after", a.tries, "tries:", why)
    else
      a.phase, a.wait = "retry", A.RETRY_GAP
    end
  end

  -- The old actors whose spot nobody takes (none in the list, or his actor failed) leave with the change they belong to:
  -- not before the change stands (st.batch), so two sets of people are never on screen together.
  local function Sweep()
    if #st.batch > 0 then return end
    local taken = {}
    for _, a in pairs(st.actors) do
      if a.g.slot ~= nil and a.phase ~= "failed" then taken[a.g.slot] = true end
    end
    for slot, a in pairs(st.leaving) do
      if not taken[slot] then
        Delete(a, "its spot is empty now")
        st.leaving[slot] = nil
      end
    end
  end

  local function Sync(r)
    -- the active team's saved cards by character, read once per list: its players wear their own look (Create)
    local okc, cards = pcall(function() return VRFW.menu_scene_team_cards() end)
    st.cards = okc and type(cards) == "table" and cards or {}
    local want, order = {}, {}
    for i = 1, tonumber(r.n) or 0 do
      local g = r[i]
      local id = g.id or string.format("%d:%.0f:%.0f", i, tonumber(g.base) or 0, tonumber(g.kit) or 0)
      want[id] = { g = g, index = i }
      order[#order + 1] = id
    end
    local kept, made, gone = 0, 0, 0
    for id, a in pairs(st.actors) do
      if not want[id] then
        gone = gone + 1
        st.actors[id] = nil
        if a.phase == "shown" and a.g.slot ~= nil then
          local old = st.leaving[a.g.slot]
          if old then Delete(old, "replaced twice") end
          st.leaving[a.g.slot] = a
        else
          Delete(a, "no longer in the list")
        end
      end
    end
    for _, id in ipairs(order) do
      if st.actors[id] then
        kept = kept + 1
      else
        local w = want[id]
        local a = { id = id, g = w.g, index = w.index, tries = 0 }
        st.actors[id] = a
        Make(a)
        made = made + 1
        st.batch[#st.batch + 1] = id
      end
    end
    Sweep()
    st.order, st.sig = order, r.sig
    if made > 0 and not st.revealed and st.made_ms == nil then st.made_ms = Now() end
    Log("list:", #order, "actor(s):", kept, "kept,", made, "made,", gone, "gone")
  end

  -- the built actor of spot slot `slot` (nil while it is still being made)
  local function BuiltActor(slot)
    for _, a in pairs(st.actors) do
      if a.g and a.g.slot == slot and a.handle and a.phase ~= "building" and a.phase ~= "retry" and a.phase ~= "failed" then return a end
    end
  end

  -- one actor's steps: build, pose once, check, ready
  local function Advance(a)
    if a.phase == "retry" then
      a.wait = (a.wait or 0) - 1
      if a.wait <= 0 then Make(a) end
      return
    end
    if not a.handle or a.phase == "failed" then return end
    a.age = a.age + 1
    if a.phase == "building" then
      if F(A.BUILDING, a.handle) == true then
        if a.age >= A.BUILD_FRAMES then Retry(a, "not built after " .. a.age .. " frames") end
        return
      end
      a.phase, a.built_at = "posing", a.age
      return
    end
    if a.phase ~= "posing" then return end
    if a.g.prop then
      -- held on the parent's bone once the parent is built: the engine keeps it there (no copy of the bone per frame)
      local parent = BuiltActor(a.g.parent_slot)
      if not parent then return end
      local held, why = F(A.ATTACH, a.handle, parent.handle, a.g.bone)
      Log("prop", a.id, "on", parent.id, held == true and "held" or ("not held: " .. tostring(why)))
      a.settled_at, a.phase = a.age, "ready"
      return
    end
    -- the scene's actor_stagger_frames: people standing together do not move in sync
    local since = a.age - a.built_at - (st.stagger > 0 and (a.index * 13) % st.stagger or 0)
    local list = type(a.g.clip_list) == "table" and a.g.clip_list or { a.g.clip }
    local pose = list[1] or a.g.clip
    if not a.posed and since >= 1 then
      a.posed, a.check = true, 1
      F(A.MOTION, a.handle, pose, 0, 0, 0, 0, A.POSE_START)
    end
    local at = A.CHECK_AT[a.check or 1]
    if a.posed and not a.settled_at and at and since >= at then
      a.check = (a.check or 1) + 1
      if a.object == nil then
        local ok, object = F(A.OBJECT_OF, a.handle)
        a.object = (ok == true and type(object) == "number" and object ~= 0) and object or false
      end
      local playing = a.object and F(A.IS_PLAYING, a.object, pose) == true
      if playing then
        a.settled_at = a.age
        if a.g.face == "default" or a.g.hold_face == true then
          local lip, why, held, hwhy = nil, "not asked", nil, "not asked"
          if a.g.face == "default" then lip, why = F(A.FACIAL, a.handle) end
          if a.g.hold_face == true then held, hwhy = F(A.FACE_HOLD, a.handle, true) end
          Log("face", a.id, a.handle, "default ->", type(lip) == "number" and Hex(lip) or ("not set: " .. tostring(why)),
            held and "held" or ("not held: " .. tostring(hwhy)))
        end
      elseif not a.replayed then
        a.replayed = true
        F(A.MOTION, a.handle, pose, 0, 0, 0, 0, A.POSE_START)
        Log("pose", a.id, Hex(pose), "not playing at frame", since, "(object", tostring(a.object), "): played once more")
      elseif not A.CHECK_AT[a.check] then
        a.settled_at = a.age
        Log("pose", a.id, Hex(pose), "not confirmed after", since, "frames (object", tostring(a.object), "): kept")
      end
    end
    if a.settled_at and a.age - a.settled_at >= A.SHOW_AFTER then a.phase = "ready" end
  end

  -- whether actor `a` is drawn: no screen above covers the scene, and a face-off that hides the photo (`only`) keeps him
  local function Drawn(a)
    return not st.covered and (st.only == nil or st.only[a.g.slot] == true)
  end

  -- every standing actor shown or hidden again after `covered` or `only` changed; answers how many
  local function Redraw()
    local n = 0
    for _, a in pairs(st.actors) do
      if a.handle and (a.phase == "shown" or a.phase == "unveiling") then
        F(A.SHOW, a.handle, Drawn(a))
        n = n + 1
      end
    end
    return n
  end

  -- `instant`: the first set under a root menu that keeps its room black for it (the room's fade-in shows them)
  local function Show(a, instant)
    F(A.SHOW, a.handle, Drawn(a))
    -- a scene with actor_fade_seconds: the actor turns transparent at once and fades in from there when it is unveiled.
    -- CMND 0x987AC68D (handle, alpha, seconds, restart, start, key), nie.exe 0xC925B0: restart clears the model's
    -- faders; a key keeps one fader entry (0xBAAE80), so the fade-in starts from this one's 0 (without a key a second
    -- entry would be multiplied with the first one's 0)
    a.instant = instant == true
    if (st.fade_seconds or 0) > 0 or a.instant then F(A.FADE, a.handle, 0, 0, true, -1, A.FADE_KEY) end
    if a.g.face == "default" then F(A.FACIAL, a.handle) end
    a.phase, a.unveil_at = "unveiling", st.frames
  end

  local function Unveil()
    local unveiled = false
    for _, id in ipairs(st.order) do
      local a = st.actors[id]
      if a and a.phase == "unveiling" and st.frames - a.unveil_at >= A.UNVEIL_FRAMES then
        if a.instant then
          F(A.FADE, a.handle, 1, 0, false, -1, A.FADE_KEY)                 -- the same fader, at once
        elseif (st.fade_seconds or 0) > 0 then
          F(A.FADE, a.handle, 1, st.fade_seconds, false, -1, A.FADE_KEY)   -- the same fader, from Show's 0
        else
          F(A.FADE, a.handle, 1, 1, true)
        end
        a.phase, st.dirty, unveiled = "shown", true, true
        local old = a.g.slot ~= nil and st.leaving[a.g.slot]
        if old then
          Delete(old, "replaced by " .. a.id)
          st.leaving[a.g.slot] = nil
        end
      end
    end
    if unveiled then Sweep() end
  end

  local function Unveiling()
    for _, a in pairs(st.actors) do
      if a.phase == "unveiling" then return true end
    end
    return false
  end

  -- the face probe: one kit-created actor and one other, logged by the framework (shot changes and the reveal)
  local function Probe()
    local kit, other
    for _, id in ipairs(st.order) do
      local a = st.actors[id]
      if a and a.phase == "shown" and a.handle then
        if a.g.uniform ~= nil then kit = kit or a else other = other or a end
      end
    end
    for _, a in ipairs({ kit or false, other or false }) do
      if a then
        local text, why = F(A.FACE_PROBE, a.handle, st.probe_why)
        Log("face probe", st.probe_why, a.id, type(text) == "string" and "logged" or ("failed: " .. tostring(why)))
      end
    end
  end

  local function ArmProbe(why)
    if st.probes >= A.PROBE_MAX or not st.revealed then return end
    st.probes, st.probe_in, st.probe_why = st.probes + 1, A.PROBE_DELAY, why
    st.asleep = false
  end

  -- whether a step still has work: an actor being built, posed, retried or unveiled, a change set or the first set not
  -- shown yet, a face probe counting down
  local function Pending()
    if st.cut or st.probe_in or #st.batch > 0 or (st.has_list and not st.revealed) then return true end
    for _, a in pairs(st.actors) do
      if a.phase ~= "shown" and a.phase ~= "failed" then return true end
    end
    return false
  end

  -- the scene's state and actor list read again: the key, and the list's actors made, kept or deleted (Sync). Answers
  -- false when there is nothing to step (no scene up, no list).
  local function Refresh()
    local state, key = F(A.STATE)
    local live = (state == "up" or state == "switching") and type(key) == "string" and key ~= ""
    if not live or key ~= st.key then
      if next(st.actors) or next(st.leaving) then DeleteAll(live and "another scene" or "the scene is not up") end
      st.key, st.sig, st.revealed, st.frames, st.people, st.made_ms = live and key or nil, nil, false, 0, false, nil
      st.only = nil
      if st.cut then
        F(A.ROOM_FADE, 0, 0, A.ROOM_LAYER)   -- a cut whose scene ended under it leaves no black behind
        st.cut = nil
      end
      if not live then return false end
    end
    local r = F(A.ACTORS, key)
    if type(r) ~= "table" then
      if next(st.actors) or next(st.leaving) then DeleteAll("no actor list") end
      st.people = false
      return false
    end
    st.people = r.people == 1
    st.actor_type = r.actor_type == 2 and 2 or 1
    st.fade_seconds = tonumber(r.fade_seconds) or 0
    st.stagger, st.room_waits = math.floor(tonumber(r.stagger_frames) or 0), r.room_waits == 1
    if r.sig ~= st.sig then
      if st.sig == nil and not next(st.actors) then Adopt(r) end
      Sync(r)
      st.dirty = true
    end
    local only = nil
    if type(r.only) == "table" then
      only = {}
      for _, slot in ipairs(r.only) do only[slot] = true end
    end
    if only ~= nil or st.only ~= nil then
      st.only = only
      Redraw()
    end
    local seconds = tonumber(r.cut)
    if seconds then
      if st.cut == nil then
        st.cut = { phase = "out", at = Now() or 0, seconds = seconds, frames = 0 }
        F(A.ROOM_FADE, 1, seconds, A.ROOM_LAYER)
      elseif st.cut.phase == "black" then
        st.cut.phase, st.cut.at = "out", 0     -- asked again under the black: the next one stands at once
      end
    end
    return true
  end

  local function Tick()
    -- the state and the list only after news (every step when no news can reach this menu)
    if st.stale or not st.listening then
      st.stale = false
      st.has_list = Refresh()
    end
    if not st.has_list then return end
    st.frames = st.frames + 1
    if st.probe_in then
      st.probe_in = st.probe_in - 1
      if st.probe_in <= 0 then
        st.probe_in = nil
        Probe()
      end
    end
    for _, id in ipairs(st.order) do Advance(st.actors[id]) end
    Unveil()
    if st.revealed then
      if #st.batch == 0 then return end
      local ready, failed = {}, {}
      for _, id in ipairs(st.batch) do
        local a = st.actors[id]
        if a then
          if a.phase == "ready" then
            ready[#ready + 1] = a
          elseif a.phase == "failed" then
            failed[#failed + 1] = id
          else
            return
          end
        end
      end
      for _, a in ipairs(ready) do Show(a, st.cut ~= nil) end
      Log(string.format("change shown together: %d/%d", #ready, #st.batch),
        #failed > 0 and ("failed: " .. table.concat(failed, " ")) or "")
      st.batch = {}
      if #ready == 0 then Sweep() end   -- else as the new ones are unveiled
      return
    end
    -- the first set: all together, once each is ready or given up (or the gate's time is over)
    local ready, failed, waiting = 0, {}, 0
    local build, build_id, pose, pose_id = 0, "", 0, ""
    for _, id in ipairs(st.order) do
      local a = st.actors[id]
      if a.phase == "ready" then
        ready = ready + 1
        -- the timing line: the slowest build (create to built) and the slowest pose (built to ready: stagger, check,
        -- the face's frames)
        if (a.built_at or 0) > build then build, build_id = a.built_at, a.id end
        if a.age - (a.built_at or 0) > pose then pose, pose_id = a.age - (a.built_at or 0), a.id end
      elseif a.phase == "failed" then
        failed[#failed + 1] = a.id
      else
        waiting = waiting + 1
      end
    end
    if waiting > 0 and st.frames <= A.GATE_FRAMES then return end
    for _, id in ipairs(st.order) do
      local a = st.actors[id]
      if a.phase == "ready" then Show(a, st.room_waits) end
    end
    st.revealed, st.batch = true, {}
    ArmProbe("reveal")
    local now = Now()
    Log(string.format("shown: %d/%d after %d frames", ready, #st.order, st.frames),
      #failed > 0 and ("failed: " .. table.concat(failed, " ")) or "",
      waiting > 0 and (waiting .. " still loading (each shown when ready)") or "")
    Log(string.format("timing: first set ready %s ms after its creates; slowest build %d frame(s) (%s), slowest pose %d frame(s) (%s; stagger %d, checks %d + face %d); %s",
      (now and st.made_ms) and string.format("%.0f", now - st.made_ms) or "?", build, build_id, pose, pose_id, st.stagger,
      A.CHECK_AT[1], A.SHOW_AFTER, st.room_waits and "shown at once, the room fades in with them" or "shown with their own fade"))
  end

  -- A face-off's cut through black (MenuScene.Duel, cut_seconds): the room fades out, the camera and the people change
  -- under the black, and the room fades in once the people stand (at most GATE_FRAMES).
  local function CutStep()
    local c = st.cut
    if not c then return end
    if c.phase == "out" then
      if (Now() or math.huge) - c.at < c.seconds * 1000 then return end
      c.phase, c.frames = "black", 0
      F(A.DUEL_CUT)
      st.stale = true
      return
    end
    c.frames = c.frames + 1
    local waits = #st.batch > 0 or Unveiling() or c.frames <= A.UNVEIL_FRAMES
    if waits and c.frames <= A.GATE_FRAMES then return end
    F(A.ROOM_FADE, 0, c.seconds, A.ROOM_LAYER)
    st.cut = nil
    Log("cut through black:", c.frames, "frame(s) black", waits and "(its people still not all standing)" or "")
  end

  -- every shown actor hidden (on) or shown again (off) while a screen above draws its background in the background pass
  local function Cover(on)
    on = on == true
    if st.covered == on then return end
    st.covered = on
    Log("cover", on and "on" or "off", Redraw(), "actor(s)")
  end

  -- an actor by its spot slot, for the title's hotspots and the mods: the handle (nil = none shown), its edge, a clip
  local function ActorOf(slot)
    for _, a in pairs(st.actors) do
      if a.g and a.g.slot == slot and a.handle and a.phase == "shown" then return a end
    end
  end
  VRFW.menu_scene = VRFW.menu_scene or {}
  --- Internal: handle of the actor in slot; answers a handle or nil.
  function VRFW.menu_scene.actor_handle(slot)
    local a = ActorOf(slot)
    return a and a.handle or nil
  end
  -- Advanced: the actor's white edge on (the game's character outline: its CCharaEdgeProperty) or back to its own
  function VRFW.menu_scene.actor_edge(slot, on)
    local a = ActorOf(slot)
    if not a then return false end
    local text, why = F(A.EDGE, a.handle, on == true, 1, 1, 1, 1, A.EDGE_PIXEL)
    Log("edge", a.id, on and "on" or "off", tostring(text or why))
    return text ~= nil
  end

  --- Internal: whether the first set of scene `key`'s people stands (shown, or GATE_FRAMES over); false until this
  --- menu's service has asked for the scene's actors. A root menu keeps its room black until then.
  function VRFW.menu_scene.people_ready(key)
    if not st.hosting then return true end
    if st.key ~= key then return false end
    if not st.people then return true end
    return (st.revealed and not Unveiling()) or st.frames > A.GATE_FRAMES
  end
  VRFW.menu_scene.people_gate_frames = A.GATE_FRAMES

  -- the scene's reveal waits for the first set of people actors (at most GATE_FRAMES)
  local can_reveal_before = VRFW.menu_scene.can_reveal
  VRFW.menu_scene.can_reveal = function(key)
    if type(can_reveal_before) == "function" and can_reveal_before(key) ~= true then return false end
    if st.people and st.key == key and (not st.revealed or Unveiling()) and st.frames <= A.GATE_FRAMES then return false end
    return true
  end

  local M = {}

  --- Internal: the menu's OnInit: `hosting` = a scene may be drawn under it (CMND_VRFW_MENU_SCENE_HOSTS).
  function M.init(hosting)
    st.logged, st.probes = 0, 0
    st.hosting = hosting
    st.stale, st.asleep = true, false
    -- the scene's state news and its actor list's news wake the Step and have it read them again (no news reaching
    -- this menu: it keeps asking every frame)
    if st.hosting and not st.listening and VRFW.menu_scene and VRFW.menu_scene.on_state and VRFW.menu_scene.on_actors then
      local function Heard() st.stale, st.asleep = true, false end
      st.listening = VRFW.menu_scene.on_state(A.ID .. "@" .. HERE, Heard) == true
        and VRFW.menu_scene.on_actors(A.ID .. ".actors@" .. HERE, Heard) == true
    end
    -- a screen over this menu that draws its background in the background pass hides the actors while it is up
    if st.hosting then
      st.covered = false
      VRFW.menu_event.on(A.COVER_EVENT, VRFW.crc32(HERE), A.ID .. ".cover@" .. HERE, Cover)
    end
    -- a shot change (the main menu's mode focus event) arms the face probe
    if st.hosting and not st.probe_on and VRFW.menu_scene.on then
      st.probe_on = true
      VRFW.menu_scene.on("mode_focused", A.ID .. ".probe", function(index) ArmProbe("shot " .. tostring(index)) end)
    end
    -- the first step at once: a root menu handed over to a photo makes its team now, before its first frame (the
    -- scene answers the photo's list from the hand-over on), so the builds run while the menu itself loads
    if st.hosting then
      local ok, why = pcall(Tick)
      if not ok then capped_logger("error", tostring(why)) end
    end
  end

  -- frame-calls: only while an actor is being made, posed or unveiled (Pending) or after news of the scene's state or
  -- actor list; asleep otherwise (no scene up, every actor standing)
  --- Internal: the menu's Step.
  function M.step()
    if not st.hosting or st.asleep then return end
    local ok, why = pcall(Tick)
    if ok then ok, why = pcall(CutStep) end
    if not ok then capped_logger("error", tostring(why)) end
    if st.listening and not st.stale and not Pending() then st.asleep = true end
    if st.dirty then
      st.dirty = false
      pcall(Keep)
    end
  end
  return M
end
