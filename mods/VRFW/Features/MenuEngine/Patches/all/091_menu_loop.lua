-- lua_patch.scope: lazy
-- VRFW › menu loops (VRFW.Menu.Loop), menu side: the loop a menu plays on a keshin or soul model (docs/framework/menu-loop.md).
-- Defines functions only: no engine call at load time.
if VRFW.menu_loop == nil then
  --- Advanced: Namespace: the declared menu loops of keshin and soul models, for menu scripts.
  VRFW.menu_loop = {}

  --- Advanced: VRFW.menu_loop.find(move, chara): the loop declared for aura move `move`, else for model character
  --- `chara`: its clip crc32 and its motion pack's game path; nil when none is declared. The heights `chara`'s model
  --- reaches playing it are computed off the game thread from here on (CMND_VRFW_MODEL_CLIP_BOUNDS answers from
  --- them once its model is built). Call from a callback.
  function VRFW.menu_loop.find(move, chara)
    local clip, pack = VRFW.host.command(VRFW.commands.VRFW_MENU_LOOP, move or 0, chara or 0)
    if type(clip) ~= "number" or clip == 0 or type(pack) ~= "string" or pack == "" then
      return nil
    end
    if type(chara) == "number" and chara ~= 0 then
      VRFW.host.command(VRFW.commands.VRFW_MODEL_CLIP_BOUNDS_PREFETCH, chara, pack, clip)
    end
    return clip, pack
  end
end
