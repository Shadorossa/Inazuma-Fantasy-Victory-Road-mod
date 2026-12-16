-- lua_patch.scope: menus (registers its host.on handlers at load, in the menu a menu scene may be drawn under)
-- menu_scene (VRFW, docs/framework/menu-scene.md "Scene actors"): a scene's people as scene characters, made and kept by
-- the menu the scene is drawn under: the main menu (title_menu_2) or a root menu that opens over the scene
-- ([[VRFW.Menu.SceneRootMenu]]); CMND_VRFW_MENU_SCENE_HOSTS tells a menu whether it is one.
-- The service lives in the lazy library 072_menu_scene_actors_body.lua (VRFW.menu_scene_actors): this file only asks,
-- at each OnInit, whether a scene may be drawn under the menu, and loads it there.
do
  local ID = "VRFW.menu_scene.actors"
  local HOSTS = VRFW.commands.VRFW_MENU_SCENE_HOSTS -- CMND_VRFW_MENU_SCENE_HOSTS (menu) -> a scene may be drawn under it, it comes at every open

  VRFW.menu_scene = VRFW.menu_scene or {}
  --- Internal: whether the first set of scene `key`'s people stands: true in a menu no scene is drawn under (the
  --- service, once loaded, answers for the menus that host one).
  function VRFW.menu_scene.people_ready(key)
    return true
  end

  -- The handlers go to the host's queue, which the host runs once this menu's patches are loaded (host.settle): the
  -- chunk itself only defines.
  local HERE = VRFW.host ~= nil and VRFW.host.script() or nil
  if HERE ~= nil then
    local actors = nil -- the service of this menu, made at the first OnInit that hosts a scene
    VRFW.host_queue = type(VRFW.host_queue) == "table" and VRFW.host_queue or {}
    table.insert(VRFW.host_queue, { "on", HERE, "OnInit", { hosted_only = true, id = ID .. ".init", phase = "after", fn = function()
      local ok, hosts = pcall(funcLuaCommand, HOSTS, HERE)
      local hosting = ok and hosts == true
      if hosting and actors == nil then
        actors = VRFW.menu_scene_actors.new(HERE)
      end
      if actors ~= nil then
        actors.init(hosting)
      end
    end } })
    table.insert(VRFW.host_queue, { "on", HERE, "Step", { hosted_only = true, id = ID, phase = "after", fn = function()
      if actors ~= nil then
        actors.step()
      end
    end } })
  end
end
