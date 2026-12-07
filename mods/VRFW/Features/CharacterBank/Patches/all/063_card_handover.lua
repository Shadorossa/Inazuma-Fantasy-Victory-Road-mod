-- lua_patch.scope: every (wraps Step at load: the first Step of a [config.recruit] obtained_menus menu hands the cards over; that menu list is data, no menu names it in its own patches)
-- menu_engine: the CARD HAND-OVER (docs/framework/card-handover.md): an owned copy of a card a mod's card replaces hands its record to that card, once per card.
if VRFW.card_handover == nil then
  local H = {
    PENDING = VRFW.commands.VRFW_CARD_HANDOVER_PENDING,   -- () -> the owned cards to hand over {handle, identity, substitute, level, owner, note, blocked}
    PROTECT = VRFW.commands.VRFW_CARD_HANDOVER_PROTECT,   -- () -> true once the slot's save is in the backup store, else why not
    CARRY = VRFW.commands.VRFW_CARD_HANDOVER_CARRY,       -- (source, successor or 0) -> true when the record fields were carried, else why not
    TEXT_GET = VRFW.commands.TEXT_GET,
    OWNER = "VRFW.card_handover",
  }
  --- Advanced: Namespace: the hand-over of owned cards to the cards that replace them.
  VRFW.card_handover = H

  local script = type(VRFW.patch) == "table" and VRFW.patch.script or nil
  local stem = type(script) == "string" and script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "") or nil

  -- Lists the candidates that can go now and logs the reason of each one that waits.
  local function ready_candidates(where)
    local pending = VRFW.host.command(H.PENDING)
    local ready = {}
    for _, candidate in ipairs(type(pending) == "table" and pending or {}) do
      if candidate.blocked == nil then
        ready[#ready + 1] = candidate
      else
        VRFW.recruit.log(where, "card hand-over waits:", candidate.identity, candidate.blocked)
      end
    end
    return ready
  end

  -- signs the substitute at the owned card's level and carries the record; answers handed over, stop (the bank is full)
  local function hand_over(where, candidate)
    local successor, why = VRFW.recruit.sign_successor(candidate.substitute, candidate.level)
    if successor == nil then
      VRFW.recruit.log(where, "card hand-over waits:", candidate.identity, tostring(why))
      return false, why == "bank_full"
    end
    local carried = VRFW.host.command(H.CARRY, candidate.handle, successor)
    VRFW.recruit.log(where, "card hand-over:", candidate.identity, "to", candidate.substitute, carried == true and "record carried" or ("record not carried: " .. tostring(carried)))
    return true, false
  end

  --- Advanced: Hands over every owned card that waits (not online, not in story play); answers how many were handed over.
  function H.run(where)
    if VRFW.online_play() or VRFW.host.command(VRFW.recruit.C.IN_STORY) == true then
      return 0
    end
    local ready = ready_candidates(where)
    if #ready == 0 then
      return 0
    end
    local protected = VRFW.host.command(H.PROTECT)
    if protected ~= true then
      VRFW.recruit.log(where, "card hand-over not run: the save has no backup:", tostring(protected))
      return 0
    end
    local handed, note = 0, nil
    for _, candidate in ipairs(ready) do
      local done, stop = hand_over(where, candidate)
      if done then
        handed = handed + 1
        note = note or (candidate.note ~= "" and candidate.note or nil)
      end
      if stop then
        break
      end
    end
    if handed > 0 then
      VRFW.host.command(VRFW.recruit.C.AUTO_SAVE)
      local text = note and VRFW.host.command(H.TEXT_GET, VRFW.crc32(note)) or nil
      if type(text) == "string" and text ~= "" then
        VRFW.question.notice(text)
      end
    end
    return handed
  end

  -- the first step of a menu of VRFW's [config.recruit] obtained_menus hands the waiting cards over
  local checked = false
  -- frame-calls: runs once, at the first step of the menu (checked); every later frame calls nothing
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if not checked then
        checked = true
        if stem ~= nil and VRFW.obtained_menus.has(stem) then
          local ok, err = pcall(H.run, stem)
          if not ok then
            VRFW.recruit.log(stem, "the card hand-over failed:", tostring(err))
          end
        end
      end
      return game_step(...)
    end
  end, { id = H.OWNER .. ".run" })
end
