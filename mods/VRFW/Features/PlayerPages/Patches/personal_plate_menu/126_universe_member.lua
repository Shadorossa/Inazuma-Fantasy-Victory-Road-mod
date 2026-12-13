-- The players-universe plate (the album's plate, any screen that shows a player by param id) re-creates its temporary
-- member for each player it shows (retail SetPersonalPlateUniverseCharaParamId ->
-- CreateAndSetupMemberUniverseTempCharaParamId), and the new member often gets the handle the last one freed. What
-- this VM keeps per handle must then be asked again: VRFW.card_style kept the first player's card for that handle
-- until a menu opened or closed, so every later player took his staff role (owner 2026-12-09: after the album's
-- filter window, each player wore the coach clothes or the outfit of the first player seen). Event-driven: runs only
-- when the plate makes a member. Definitions only at load.
if VRFW.host ~= nil and VRFW.host.stem() ~= nil then
  VRFW.host.wrap("CreateAndSetupMemberUniverseTempCharaParamId", function(game_create)
    return function(...)
      local style = rawget(VRFW, "card_style")
      local r = table.pack(game_create(...))
      if type(style) == "table" and type(style.forget_facts) == "function" then
        style.forget_facts()
      end
      return table.unpack(r, 1, r.n)
    end
  end, {id = "VRFW.plate_universe_member"})
end
