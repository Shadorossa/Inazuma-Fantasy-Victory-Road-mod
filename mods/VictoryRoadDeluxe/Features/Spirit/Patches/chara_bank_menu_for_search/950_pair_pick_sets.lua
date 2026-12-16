-- The partner pick's set grid (VRFW.bank_pick with a set step, the skill board's miximax): a set of a pair may not join another pair (owner 2026-12-15: a miximax belongs to a set on both sides, one player may be the partner of several bases, each with another set). The set a pair locks (Scripts/partner_lock.lua) and the set that holds a held miximax as its base (CMND_VICTORYROADDELUXE_MIXIMAX_SETS) are greyed; a press on one plays the refused sound and says why. His own card stays free: the pick gives him a new set. Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.pair_pick_sets == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()   -- this folder's menu: the bank of a pick
  local ID = "VictoryRoadDeluxe.pair_pick_sets"
  local SETS = VRFW.commands.VICTORYROADDELUXE_MIXIMAX_SETS   -- () -> { { base, baseSet, partner, partnerSet }, ... }
  local BASE_TEXT = VRFW.crc32("VictoryRoadDeluxe.pair_refused_partner_is_base")

  -- locks: card -> { [set] = lock } (VictoryRoadDeluxe.partner_locks.read); bases: card -> { [set] = true } of every
  -- set that holds a held miximax. Read once per bank open.
  local pick = { locks = nil, bases = nil }
  VictoryRoadDeluxe.pair_pick_sets = pick

  local log = VRFW.logger.new("VictoryRoadDeluxe pair pick sets")

  local function read()
    if pick.locks == nil then
      pick.locks = VictoryRoadDeluxe.partner_locks.read()
    end
    if pick.bases == nil then
      local list = VRFW.host.command(SETS)
      if type(list) == "table" then
        local bases = {}
        for _, row in pairs(list) do
          if type(row) == "table" and type(row[1]) == "number" and type(row[2]) == "number" then
            bases[row[1]] = bases[row[1]] or {}
            bases[row[1]][row[2]] = true
          end
        end
        pick.bases = bases
      end
    end
  end

  -- True while this bank is a pick with a set step.
  local function picking_sets()
    return VRFW.bank_pick.request() ~= nil and VRFW.param.has(VRFW.bank_pick.SETS)
  end

  -- Why set card `entry` may not join a pair: "lock" (a pair locks it), "base" (it holds a miximax), nil = free.
  local function taken(entry)
    if entry == nil or entry.set == nil or type(entry.handle) ~= "number" or not picking_sets() then
      return nil
    end
    read()
    if VictoryRoadDeluxe.partner_locks.of(pick.locks, entry.handle, entry) ~= nil then
      return "lock"
    end
    local sets = pick.bases ~= nil and pick.bases[entry.handle] or nil
    if sets ~= nil and sets[entry.set.slot] then
      return "base"
    end
    return nil
  end

  -- A revoke from the lock notice: the sets are read again and the grid drawn again.
  local function pair_undone()
    pick.locks, pick.bases = nil, nil
    VRFW.bank_set_grid.refresh()
  end

  -- A press on a refused set: a locked set shows the lock notice of every bank (Patches/all/100_partner_locks.lua
  -- show_notice: the pair panel, «Train», «Revoke»), a base set says it has its own partner.
  local function pressed(entry)
    local why = taken(entry)
    local card, set = entry.handle, entry.set.slot
    log("refused set", VRFW.ids.hex_text(card), "set", set, tostring(why))
    if why == "lock" then
      local n = VictoryRoadDeluxe.partner_locks.notice(card, set)
      if n ~= nil then
        VRFW.bank_set_grid.window(function()
          VictoryRoadDeluxe.partner_locks.show_notice(STEM, card, set, n, pair_undone)
        end)
      end
    elseif why == "base" then
      local text = VRFW.host.text(BASE_TEXT)
      if text ~= "" then
        VRFW.bank_set_grid.window(function()
          VRFW.question.notice(text)
        end)
      end
    end
  end

  VRFW.host.on(STEM, "OnInit", { id = ID .. ".init", phase = "before", fn = function()
    pick.locks, pick.bases = nil, nil
    VRFW.bank_set_grid.refuse(ID, { refused = function(entry) return taken(entry) ~= nil end, pressed = pressed })
  end })
end
