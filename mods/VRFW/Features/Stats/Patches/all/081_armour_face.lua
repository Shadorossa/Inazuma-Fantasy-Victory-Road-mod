-- lua_patch.scope: every (wraps the retail match face drawers of soccer_common, which every match HUD menu includes, at load)

-- The match HUD face of a player in an armour that is not his own (docs/framework/armour-face.md). The game draws a
-- transformed player's face icon from his armour record: for a synthetic armour (a non-native wearer) that record
-- draws an empty square. Every retail HUD face goes through soccer_common's SwapLayerFaceIconTexBySoccerCharaHdl (the
-- in-play balloon draws an armed player's armour art through SwapLayerFaceIconTex, art 10, from UpdateCharaFaceIcon);
-- for such a wearer both draw his character's face icon by key (chara_base id) instead, and the framework's kit path site puts the armour's
-- kit bust under his face. Native wearers and everyone else are drawn as the game does.
if VRFW.armour_face == nil then
  local A = {
    ICON = VRFW.commands.VRFW_ARMOUR_ICON,   -- (soccer handle) -> the character key to draw his face by, 0 = as the game does
    FACE = VRFW.commands.FACE_ICON,
    TOP = VRFW.commands.VRFW_ARMOUR_TOP,     -- (character key) -> texture path, sprite name of his armour bust's top layer
    TOP_FEED = "VRFW.feed:VRFW.armour_bust", -- menu feed: a face icon drew another armour kit bust (pairs: card key, part)
    ART_ARMOUR = 10,                           -- SwapLayerFaceIconTex art type of an armour (aura_armed)
    balloon = nil,                             -- the player UpdateCharaFaceIcon draws, while it runs
  }
  VRFW.armour_face = A

  --- VRFW.armour_face.key(hdl): the character key (chara_base id) match player `hdl`'s HUD face is drawn by while he wears an armour that is not his own; nil otherwise. Call only from OnInit, Step or another callback.
  function A.key(hdl)
    if type(hdl) ~= "number" or hdl == 0 then
      return nil
    end
    local key = VRFW.host.command(A.ICON, hdl)
    if type(key) ~= "number" or key == 0 then
      return nil
    end
    return key
  end

  --- VRFW.armour_face.draw(key, layer, idx, mesh, slot): draws character `key`'s face icon (bound to no player) on (mesh, slot); returns the game's answer, nil when the call failed. Call only from OnInit, Step or another callback.
  function A.draw(key, layer, idx, mesh, slot)
    return VRFW.host.menu_command(A.FACE, layer, idx, false, mesh, slot, 0, 0, key)
  end

  --- VRFW.armour_face.top(hdl): the top layer of the armour kit bust match player `hdl`'s HUD face shows (the armour's crown, horns or helmet rim, which the face icon draws under his hair): texture path, sprite name; nil when he wears no armour that is not his own, his face was not drawn with its bust yet (listen to VRFW.armour_face.TOP_FEED) or the bust has no top file. Call only from OnInit, Step or another callback.
  function A.top(hdl)
    local key = A.key(hdl)
    if key == nil then
      return nil
    end
    local path, sprite = VRFW.host.command(A.TOP, key)
    if type(path) ~= "string" or path == "" or type(sprite) ~= "string" then
      return nil
    end
    return path, sprite
  end

  VRFW.host.wrap_once("SwapLayerFaceIconTexBySoccerCharaHdl", "VRFW.armour_face", function(prev, hdl, layer, idx, mesh, slot, ...)
    local key = A.key(hdl)
    if key == nil then
      return prev(hdl, layer, idx, mesh, slot, ...)
    end
    return A.draw(key, layer, idx, mesh, slot)
  end)

  VRFW.host.wrap_once("UpdateCharaFaceIcon", "VRFW.armour_face", function(prev, layer, hdl, ...)
    local before = A.balloon
    A.balloon = hdl
    local r = table.pack(pcall(prev, layer, hdl, ...))
    A.balloon = before
    if not r[1] then
      error(r[2], 0)
    end
    return table.unpack(r, 2, r.n)
  end)

  VRFW.host.wrap_once("SwapLayerFaceIconTex", "VRFW.armour_face", function(prev, chara, layer, idx, mesh, slot, a6, art, ...)
    local key = art == A.ART_ARMOUR and A.key(A.balloon) or nil
    if key == nil then
      return prev(chara, layer, idx, mesh, slot, a6, art, ...)
    end
    return A.draw(key, layer, idx, mesh, slot)
  end)
end
