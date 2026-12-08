-- The sellers of the school hub's market stalls ([[VRFW.Menu.ScenePeopleSource]] people of
-- Menus/school_stalls.toml), asked by setting_top_menu before the school's map loads: one seller per open stall
-- of stalls.toml, on the stall's own spot behind its counter. A stall is closed (its props stand, nobody
-- sells) when no mod puts a shop in it (the shop's mod is off), when its shop does not resolve or when the menus
-- redirect its shop to another one (the Atrium of the Untamed with VictoryRoadDeluxe opens the General Store).
local S = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.SchoolStalls or nil   -- common/100_school_stalls.lua

if S ~= nil and S.people == nil then
  --- The seller's card: a card key (c11807240) by its crc32, or a 0x… id.
  function S.card(seller)
    return VRFW.ids.unsigned_or(seller, nil) or VRFW.ids.crc32(tostring(seller))
  end

  --- The people source of the stalls (a text of CMND_VRFW_MENU_SCENE_PEOPLE): <stall>:0:<card>@<map>;<x>;<z>, one per
  --- open stall; the scene puts each on the free spot of the map nearest the stall (its seller's spot). Call: in a handler.
  function S.people()
    local stalls = VRFW.host.command(S.STALLS)
    if type(stalls) ~= "table" then
      S.log("people: the stalls are not readable")
      return ""
    end
    local redirected = VRFW.shop_redirect ~= nil and VRFW.shop_redirect.targets(VRFW.host.command) or {}
    local items = {}
    for _, stall in ipairs(stalls) do
      local shop = VRFW.shop_redirect.shop_id(stall.shop)
      if shop == nil then
        S.log("stall", stall.id, "closed: its shop", tostring(stall.shop), "does not resolve")
      elseif redirected[shop] ~= nil then
        S.log("stall", stall.id, "closed: its shop", VRFW.ids.hex_text(shop), "opens", VRFW.ids.hex_text(redirected[shop]))
      else
        items[#items + 1] = VRFW.menu_scene_people.item(stall.id, VRFW.menu_scene_people.OWN_LOOK,
          S.card(stall.seller), stall.map, stall.x, stall.z)
        S.log("stall", stall.id, "placed: seller", tostring(stall.seller), "sells shop", VRFW.ids.hex_text(shop),
          "(" .. tostring(stall.shop) .. ") on", tostring(stall.map))
      end
    end
    return table.concat(items, ",")
  end
end
