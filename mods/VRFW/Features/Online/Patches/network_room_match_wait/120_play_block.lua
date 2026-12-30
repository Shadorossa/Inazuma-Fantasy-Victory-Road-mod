-- The room's «ready» button (docs/framework/online.md section 2): a guest whose settings that need a restart are not the
-- host's cannot start the match. The game checks the team with ValidateAndOpenWindow_SettingMemberInfo before every
-- «ready» (false = its window is open, the press does nothing); after that check passes, this one answers the same way.
if VRFW.host ~= nil and VRFW.native_online ~= nil then
  local STEM = "network_room_match_wait"
  local PLAY_BLOCK = VRFW.commands.VRFW_NATIVE_ONLINE_PLAY_BLOCK   -- -> rows that differ (0 = play), detail lines
  local log = VRFW.logger.new("VRFW native_online_play_block")

  VRFW.host.on(STEM, "ValidateAndOpenWindow_SettingMemberInfo", {
    id = "VRFW.native_online_play_block", phase = "around",
    fn = function(nxt, ...)
      local answer = nxt(...)
      if answer == false then
        return answer
      end
      local count, lines = funcLuaCommand(PLAY_BLOCK)
      if type(count) ~= "number" or count <= 0 then
        return answer
      end
      log("ready refused: " .. tostring(count) .. " restart row(s) are not the host's")
      VRFW.question.notice(VRFW.native_online.notice_text("restart_rows", count, lines))
      return false
    end,
  })
end
