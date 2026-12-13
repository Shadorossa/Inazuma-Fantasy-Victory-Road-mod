-- lua_patch.scope: used
-- The locked Mix partners (Features/Spirit/Scripts: CMND_VICTORYROADDELUXE_PARTNER_LOCKS) by card, read the same way by
-- the bank badge (bank_badge/950_partner_badge.lua) and the bank's lock (chara_bank_menu/950_partner_lock_bank.lua).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.partner_locks == nil then
  local P = {}
  VictoryRoadDeluxe.partner_locks = P

  --- card -> { base, sprite, text_id, text, set } of every locked partner (`set`: the build slot of his card the pair
  --- locks, 0 = his own card); nil while the command does not answer yet. Answers the count of locks too.
  function P.read()
    local list = VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_PARTNER_LOCKS)
    if type(list) ~= "table" then
      return nil, 0
    end
    local map, count = {}, 0
    for _, e in pairs(list) do
      if type(e) == "table" and type(e[1]) == "number" and e[1] ~= 0 then
        map[e[1]] = { base = e[2] or 0, sprite = e[3] or 0, text_id = e[4] or 0, text = e[5],
          set = type(e[6]) == "number" and e[6] or 0 }
        count = count + 1
      end
    end
    return map, count
  end
end
