-- lua_patch.scope: lazy
-- VRFW.player_head: where a match player's head is on the match HUD (docs/framework/local-multiplayer.md «The labels»),
-- as the game places its own face bubbles. Defines functions only: no engine call at load time.
if VRFW.player_head == nil then
  local HEAD_POSITION = 10                   -- the field of SOCCER_CHARA_INFO

  --- VRFW.player_head(handle): the layer position (y up, from the screen's top left) of match player `handle`'s head, for
  --- a layer of the match play HUD whose object is anchored at the top left (MenuAnchorComponent points 17, as the
  --- game's face bubbles); nil off the pitch or off camera. Call per
  --- frame only for a player something is drawn over.
  function VRFW.player_head(handle)
    local has, x, y, z = VRFW.host.command(VRFW.commands.SOCCER_CHARA_INFO, handle, HEAD_POSITION)
    if has ~= true or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
      return nil
    end
    local sx, sy = VRFW.host.command(VRFW.commands.WORLD_TO_SCREEN, x, y, z, true)
    if type(sx) ~= "number" or type(sy) ~= "number" or (sx == x and sy == y) or (sx == 0 and sy == 0) then
      return nil
    end
    return sx, -sy
  end
end
