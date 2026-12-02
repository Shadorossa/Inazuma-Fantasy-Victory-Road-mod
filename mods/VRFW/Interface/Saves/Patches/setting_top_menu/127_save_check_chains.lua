-- Internal: VRFW > save check, Taisen Routes (docs/framework/save-check.md §3.2, §3.3): the passes and the rewards a
-- won route already proves, on every chain board (VRFW.chain). Each fix is the chain's own idempotent step: a value
-- already there is left alone and a reward already paid is never paid again. Runs from the «Revisar errores» row only.
-- No engine call at load time.

VRFW.save_check = VRFW.save_check or {}
local S = VRFW.save_check

--- Internal: command hashes of the chain checks.
S.CHAIN = {
  GET_BIT = VRFW.commands.GET_GLOBAL_BIT_FLAG,
  SET_BIT = VRFW.commands.SET_GLOBAL_BIT_FLAG,
  GET_GAME = VRFW.commands.GET_SOCCER_GAME_CLEAR_FLAG,      -- (game, difficulty) -> won
  SET_GAME = VRFW.commands.SET_SOCCER_GAME_CLEAR_BIT_FLAG,  -- (game, difficulty, on)
}

-- Every chain board of the loaded mods.
local function boards()
  local CH = VRFW.chain
  local out = {}
  local n = VRFW.host.command(CH.CMD.COUNT)
  for i = 0, (type(n) == "number" and n or 0) - 1 do
    local b = CH.board(i)
    if b ~= nil then
      out[#out + 1] = b
    end
  end
  return out
end

-- A won match tile's proofs the passes read: its win flag and its game's clear flag; answers how many were set.
local function won_tile_proofs(b, tile)
  local C = S.CHAIN
  local n = 0
  if tile.win_flag ~= 0 and VRFW.host.command(C.GET_BIT, tile.win_flag) ~= true then
    funcLuaCommand(C.SET_BIT, tile.win_flag, true)
    n = n + 1
  end
  if tile.game ~= 0 and VRFW.host.command(C.GET_GAME, tile.game, tile.difficulty) ~= true then
    funcLuaCommand(C.SET_GAME, tile.game, tile.difficulty, true)
    n = n + 1
  end
  if n > 0 then
    S.log("chain passes:", b.key, tile.id, n, "proof(s) of the win set")
  end
  return n
end

--- Internal: the Taisen Route passes: every won match tile's win flag and game clear flag (what a pass's `owned_when`
--- reads), then the locks the passes now open (VRFW.chain.sync); answers { count, log }.
function S.chain_passes()
  local CH = VRFW.chain
  local proofs, opened = 0, 0
  for _, b in ipairs(boards()) do
    for t, tile in ipairs(b.tiles) do
      if tile.kind == "match" and CH.rank(b, t) > 0 then
        proofs = proofs + won_tile_proofs(b, tile)
      end
    end
    opened = opened + #CH.sync(b)
  end
  return {count = proofs + opened, log = string.format("%d win proof(s) set, %d tile(s) opened", proofs, opened)}
end

local CHEST = {chest = true, schest = true, dchest = true}

-- Opens every chest of a finished board that the route reaches and the player never opened; answers how many.
local function open_finished_chests(b)
  local CH = VRFW.chain
  local n, again = 0, true
  while again do
    again = false
    for t, tile in ipairs(b.tiles) do
      local ready
      if tile.kind == "dchest" then
        ready = CH.d_chest_ready(b, t)
      elseif CHEST[tile.kind] then
        ready = not CH.done(b, t) and CH.open(b, t)
      end
      if ready then
        CH.open_chest(b, t)
        n, again = n + 1, true
      end
    end
  end
  return n
end

--- Internal: the Taisen Route rewards never received: the chests of every finished route are opened, then every opened
--- chest and every earned rank reward not paid yet is paid once (VRFW.chain.pay / pay_rank: a one-copy item or a
--- player already held counts as given); answers { count, log } (count = the rewards given).
function S.chain_rewards()
  local CH = VRFW.chain
  local given, opened, waiting = 0, 0, 0
  for _, b in ipairs(boards()) do
    if CH.complete(b) then
      opened = opened + open_finished_chests(b)
    end
    for _, t in ipairs(CH.unpaid(b)) do
      local got, why = CH.pay(b, t)
      if got == nil then
        waiting = waiting + 1
        S.log("chain rewards:", b.key, b.tiles[t].id, "waits:", tostring(why))
      else
        given = given + #got
      end
    end
    for _, t in ipairs(CH.rank_unpaid(b)) do
      local got, why = CH.pay_rank(b, t, false)
      if got == nil then
        waiting = waiting + 1
        S.log("chain rank rewards:", b.key, b.tiles[t].id, "waits:", tostring(why))
      else
        given = given + #got
      end
    end
  end
  return {count = given, log = string.format("%d chest(s) of finished routes opened, %d reward(s) given, %d waiting (bag or bank full)",
    opened, given, waiting)}
end
