-- Internal: VRFW > save check, shop unlocks and achievements (docs/framework/save-check.md §3.4, §3.5): the earned
-- record the shop row locks read (owned = earned) and the achievements the save already proves, each through its own
-- script's idempotent step. Runs from the «Revisar errores» row only. No engine call at load time.

VRFW.save_check = VRFW.save_check or {}
local S = VRFW.save_check

--- Internal: command hashes of the shop and achievement checks.
S.PROGRESS = {
  MARK_OWNED = VRFW.commands.VRFW_SHOP_LOCK_MARK_OWNED,      -- () -> items and moves new in the earned record
  RECHECK = VRFW.commands.VRFW_ACHIEVEMENT_RECHECK,          -- () -> achievements earned now
}

--- Internal: the shop unlocks: every lockable item and move the save owns joins the earned record; answers { count, log }.
function S.shop_unlocks()
  local n = tonumber((VRFW.host.command(S.PROGRESS.MARK_OWNED))) or 0
  return {count = n, log = string.format("%d owned item(s) / move(s) new in the earned record", n)}
end

--- Internal: the achievements the save already proves (their rewards wait for the player's claim, as any save scan's),
--- then the flags the earned achievements unlock; answers { count, log }.
function S.achievements()
  local earned = tonumber((VRFW.host.command(S.PROGRESS.RECHECK))) or 0
  local flags = VRFW.achievement_rewards ~= nil and VRFW.achievement_rewards.unlock() or 0
  return {count = earned + flags, log = string.format("%d achievement(s) earned, %d unlock flag(s) turned on", earned, flags)}
end
