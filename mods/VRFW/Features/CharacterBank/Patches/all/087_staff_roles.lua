-- lua_patch.scope: lazy

-- VRFW.staff_roles: the staff role of a card or a character in a menu VM, the one copy of the answers. A menu VM has no
-- VRFW.character: the scripts VM answers (CMND_VRFW_CARD_STAFF_ROLE). The roles come from the game's chara_param staff
-- flags, read once at start (the character index): static for the session, so each card or character is asked at most
-- once per VM and never forgotten when a menu opens or closes.
if VRFW.staff_roles == nil then
  local R = {
    kept = {},   -- "card:chara" -> "coach", "manager" or false
  }
  --- Advanced: Namespace: the staff role of a card or a character in a menu VM, asked once per VM.
  VRFW.staff_roles = R

  --- Advanced: The staff role of card `card` (a chara param id): "coach" (chara_param flag_37), "manager" (flag_38),
  --- nil for a player card or no such card. With `chara` (a character id) and no card `card`, the role of the
  --- character's main card (the first of its cards). Call only from a menu callback.
  function R.of(card, chara)
    card, chara = card or 0, chara or 0
    local key = tostring(card) .. ":" .. tostring(chara)
    local role = R.kept[key]
    if role == nil then
      role = VRFW.host.command(VRFW.commands.VRFW_CARD_STAFF_ROLE, card, chara) or false
      R.kept[key] = role
    end
    return role or nil
  end
end
