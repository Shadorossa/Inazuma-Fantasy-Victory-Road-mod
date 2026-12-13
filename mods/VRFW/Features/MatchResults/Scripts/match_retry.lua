-- vrfw: order = 495
-- A new match never inherits another match's retry snapshot (Features/match_retry.toml, docs/framework/match-retry.md).
-- The game copies the team blocks of its retry snapshot (Match.RetryBuffer) into the match it sets up while the snapshot
-- is saved and kept, subbed-off flags of both teams included, and clears the snapshot only on one exit path of the match
-- scene. A match request that is not one of the game's two restarts from the snapshot clears it first, as the game does.
local info, warn = VRFW.logger("match_retry")
local field = VRFW.game.field

local SNAPSHOT_SAVED, SNAPSHOT_KEPT = field("MatchRetrySnapshot.Saved"), field("MatchRetrySnapshot.Kept")
local SNAPSHOT_ENABLED, CLEAR_SIZE = field("MatchRetrySnapshot.Enabled"), field("Match.RetrySnapshotClearSize")
local SETUP_FROM_SNAPSHOT = field("PhaseStatus.MatchSetupFromSnapshot")
local TEAMS, TEAM_SIZE, MEMBERS = field("MatchInfo.Teams"), field("MatchTeam"), field("MatchTeam.Members")
local MEMBER_COUNT, MEMBER_SIZE = field("Match.TeamMemberSlots"), field("MatchTeamMember")
local MEMBER_CHARA, MEMBER_FLAGS = field("MatchTeamMember.Chara"), field("MatchTeamMember.Flags")
local LAYOUT_KNOWN = SNAPSHOT_SAVED and SNAPSHOT_KEPT and SNAPSHOT_ENABLED and CLEAR_SIZE and SETUP_FROM_SNAPSHOT
  and TEAMS and TEAM_SIZE and MEMBERS and MEMBER_COUNT and MEMBER_SIZE and MEMBER_CHARA and MEMBER_FLAGS
if not LAYOUT_KNOWN then
  warn("the game profile lacks a retry snapshot or match team field: a new match may inherit another match's snapshot")
end

-- MatchTeamMember.Flags bit 0: the player was taken off.
local SUBBED_OFF = 1
local SIDES = { 0, 1 }

-- The request of the game's restart from the snapshot, between its call site and Match.StartRequest.
local retry_request = nil
-- What the last match request saw and did, logged at that match's first kick-off (nil once logged).
local pending = nil

local function u8(address)
  return tonumber(VRFW.memory.read("u8", address)) or 0
end

local function snapshot_state(buffer)
  return { saved = u8(buffer + SNAPSHOT_SAVED), kept = u8(buffer + SNAPSHOT_KEPT), enabled = u8(buffer + SNAPSHOT_ENABLED) }
end

-- The team build the match setup takes: «snapshot copy» (the snapshot's team blocks), «request» or «own request».
local function setup_path(state)
  local phase = VRFW.game.vrfw_phase_status()
  if phase == nil then
    return "unknown"
  end
  if u8(phase + SETUP_FROM_SNAPSHOT) == 0 then
    return "own request"
  end
  return (state.saved ~= 0 and state.kept ~= 0) and "snapshot copy" or "request"
end

-- The game's clear of the snapshot (the match scene's exit 0x126D150): memset, then its constructor.
local function clear_snapshot(buffer)
  local ok, why = pcall(function()
    VRFW.call("Crt.MemSet", buffer, 0, CLEAR_SIZE)
    VRFW.call("Match.RetryBufferInit", buffer)
  end)
  if not ok then
    warn("the retry snapshot could not be cleared (" .. tostring(why) .. "): this match may inherit it")
  end
  return ok
end

local function on_retry_call(ev)
  retry_request = ev.args[2]
  return nil
end
VRFW.on("hook:MatchRetry.FromExit", on_retry_call)
VRFW.on("hook:MatchRetry.FromResult", on_retry_call)

VRFW.on("match:start_request", function(ev)
  local request = ev.args and ev.args[2]
  local retry = request ~= nil and request == retry_request
  retry_request = nil
  local buffer = LAYOUT_KNOWN and VRFW.game["Match.RetryBuffer"]() or nil
  if buffer == nil then
    pending = nil
    return nil
  end
  local before = snapshot_state(buffer)
  local cleared = false
  if not retry and before.saved ~= 0 then
    cleared = clear_snapshot(buffer)
    if cleared then
      info(string.format("a new match (not a restart): the previous match's retry snapshot cleared (saved %d, kept %d)", before.saved, before.kept))
    end
  end
  pending = { before = before, retry = retry, cleared = cleared, path = setup_path(snapshot_state(buffer)) }
  return nil
end)

-- Players of a side marked as taken off.
local function subbed_off(match_info, side)
  local first = match_info + TEAMS + side * TEAM_SIZE + MEMBERS
  local charas = VRFW.memory.read_array("u32", first + MEMBER_CHARA, MEMBER_COUNT, MEMBER_SIZE)
  local flags = VRFW.memory.read_array("u16", first + MEMBER_FLAGS, MEMBER_COUNT, MEMBER_SIZE)
  if charas == nil or flags == nil then
    return "?"
  end
  local count = 0
  for i = 1, MEMBER_COUNT do
    if (tonumber(charas[i]) or 0) ~= 0 and bit32.band(tonumber(flags[i]) or 0, SUBBED_OFF) ~= 0 then
      count = count + 1
    end
  end
  return count
end

VRFW.on("match:kickoff", function()
  if pending == nil then
    return nil
  end
  local p = pending
  pending = nil
  local match_info = VRFW.game.vrfw_retry_match_info()
  local counts = {}
  for _, side in ipairs(SIDES) do
    counts[#counts + 1] = match_info and subbed_off(match_info, side) or "?"
  end
  info(string.format("match start: retry snapshot saved %d kept %d enabled %d, %s, %s; team build: %s; subbed off after it: %s / %s",
    p.before.saved, p.before.kept, p.before.enabled, p.retry and "a restart from it" or "a new match",
    p.cleared and "cleared" or "left as it is", p.path, tostring(counts[1]), tostring(counts[2])))
  return nil
end)
