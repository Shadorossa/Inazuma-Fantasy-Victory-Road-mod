-- lua_patch.scope: lazy
-- VRFW.field_hud: a field HUD menu kept hidden under a menu scene (docs/framework/menu-scene.md).
if VRFW.field_hud == nil then
  local KEY = VRFW.name_ids.vrfw_menu_scene_hud_off
  local MINIMAP = VRFW.commands.FIELD_MINIMAP_VISIBLE       -- 0x6F6550CB: the field minimap shown / hidden
  local LAYER_CALLBACKS = { "OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer" }
  local STEP_CALLBACKS = { "PostStep", "Step" }
  local SCENE_STATE = VRFW.commands.VRFW_MENU_SCENE_STATE   -- CMND_VRFW_MENU_SCENE_STATE () -> state, key, ...
  --- Internal: The menu event the scene's writers of the hide param send (set or cleared): the HUD asks again.
  local HUD_EVENT = "VRFW.menu_scene.hud"
  -- the scene states with the field up under the scene (its HUD hidden); a failed or left scene is not one of them
  local FIELD_UP = { entering = true, loading = true, walking = true, switching = true, up = true }

  local F = {}

  --- Internal: Hides the field HUD while scene `tag` is up (keep(layer) = true leaves that layer as it is); answers whether it hides.
  function F.hide_under_menu_scene(tag, while_hidden, keep)
    local log = VRFW.logger.new("menu_scene")
    local seen, logged = {}, false
    local answer, stale, listening = false, true, false

    -- Whether a menu scene is up, asked once and again only after the hide param's writers sent HUD_EVENT or a menu
    -- opened or closed somewhere (owner rule 2026-11-29: no call loops; until then PARAM_HAS ran every frame of every
    -- field HUD menu, loader_fps.log 18:54). The game drops its params on a map jump (a door, a travel pick): with the
    -- param missing the scene's own state is asked, and a scene still up (FIELD_UP) sets the param again.
    local function ask()
      if VRFW.param.has(KEY) then return true end
      local state = VRFW.host.command(SCENE_STATE)
      if not FIELD_UP[state] then return false end
      VRFW.param.set(KEY, 1)
      log(tag, "field HUD hidden again: the scene is", state, "and its param was gone")
      return true
    end

    local function heard()
      stale = true
    end

    local function off()
      if not listening then
        listening = true
        local menu_event, presence = VRFW.menu_event, VRFW.menu.presence
        if menu_event ~= nil then
          menu_event.on(HUD_EVENT, 0, "VRFW.field_hud@" .. tag, heard)
        end
        if presence ~= nil and type(presence.on_change) == "function" then
          presence.on_change("VRFW.field_hud@" .. tag, heard)
        end
      end
      if stale then
        stale = false
        local was = answer
        answer = ask()
        if answer and not was then
          -- the scene came up again: the HUD layers seen before are hidden once (keep() ones stay as they are)
          for _, l in pairs(seen) do
            if keep == nil or not keep(l[1]) then
              VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, l[1], l[2], false)
            end
          end
        end
      end
      return answer
    end

    -- A seen HUD layer the game shows again while the scene is up is kept hidden at that show (a command hook: it was
    -- hidden again every frame before); a layer keep() answers for stays as the game sets it.
    local hooked = false
    local function hook_shows()
      if hooked then return end
      hooked = true
      VRFW.host.hook_command(VRFW.commands.SET_LAYER_VISIBLE, function(nxt, id, layer, inst, on, ...)
        if on == true and layer ~= nil and seen[layer .. ":" .. tostring(inst or 0)] ~= nil and off()
            and (keep == nil or not keep(layer)) then
          return nxt(id, layer, inst, false, ...)
        end
        return nxt(id, layer, inst, on, ...)
      end, "VRFW.field_hud@" .. tag, { menu = true })
    end

    local function hide(a1, a2)
      if a1 == nil or not off() or (keep ~= nil and keep(a1)) then
        return
      end
      seen[a1 .. ":" .. tostring(a2 or 0)] = { a1, a2 or 0 }
      hook_shows()
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, a1, a2 or 0, false)
      if not logged then
        logged = true
        VRFW.host.command(MINIMAP, false)
        log(tag, "field HUD hidden under the menu scene (first layer", a1, ")")
      end
    end

    for _, name in ipairs(LAYER_CALLBACKS) do
      local f = _G[name]
      if type(f) == "function" then
        _G[name] = function(a1, a2, ...)
          local r = table.pack(f(a1, a2, ...))
          hide(a1, a2)
          return table.unpack(r, 1, r.n)
        end
      end
    end

    for _, name in ipairs(STEP_CALLBACKS) do
      local f = _G[name]
      if type(f) == "function" then
        -- frame-calls: runs while_hidden (the walk's own step) only while the scene is up; the scene answer is kept
        _G[name] = function(...)
          local r = table.pack(f(...))
          if while_hidden ~= nil and off() then
            while_hidden()
          end
          return table.unpack(r, 1, r.n)
        end
        break
      end
    end
  end

  --- Internal: Namespace: the field HUD helpers of the menu VM.
  VRFW.field_hud = F
end
