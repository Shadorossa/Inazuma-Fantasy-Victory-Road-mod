-- Campaign / tournament grid
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_difficulty.START_RETRY_FRAMES = 30 -- frames the start is asked again while the scripts are busy
VictoryRoadDeluxe.battle_bay_difficulty.DECIDE_HOLD_FRAMES = 120 -- frames at 60 fps (real time) a started difficulty ignores decides

do
  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_campaign", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    local D = VictoryRoadDeluxe.battle_bay_difficulty
    if a1 == D.GRID then
      local ok, owned = pcall(VictoryRoadDeluxe.battle_bay_difficulty_owned)
      if ok and owned ~= nil then
        if D.pending ~= nil or (D.hold ~= nil and not D.hold:over()) then
          return
        end
        D.pending = { args = table.pack(a1, a2, ...), tries = D.START_RETRY_FRAMES }
        VictoryRoadDeluxe.battle_bay_difficulty_log("team decided (tile " .. tostring(a2) .. "): no difficulty window, the start follows")
        return
      end
    end
    return decide(a1, a2, ...)
  end })

  -- frame-calls: asks the start only while a start is pending (at most START_RETRY_FRAMES tries); idle frames call nothing
  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_campaign", "Step", { around = function(step, ...)
    local r = table.pack(step(...))
    local D = VictoryRoadDeluxe.battle_bay_difficulty
    local p = D.pending
    if p ~= nil then
      local ok, done = VRFW.host.try_command(D.START)
      if ok and done == true then
        D.pending = nil
        D.hold = VRFW.key_repeat.wait(D.DECIDE_HOLD_FRAMES)
        D.hold:start()
        VictoryRoadDeluxe.battle_bay_difficulty_log("started without the difficulty window")
      elseif ok and done == nil and p.tries > 0 then
        p.tries = p.tries - 1 -- the scripts were busy: asked again next frame
      else
        D.pending = nil
        VictoryRoadDeluxe.battle_bay_difficulty_log("the start without the difficulty window failed (" .. tostring(done) ..
          "): the difficulty window opens")
        local okd, err = pcall(decide, table.unpack(p.args, 1, p.args.n))
        if not okd then
          VictoryRoadDeluxe.battle_bay_difficulty_log("difficulty window error", tostring(err))
        end
      end
    end
    return table.unpack(r, 1, r.n)
  end })
end
