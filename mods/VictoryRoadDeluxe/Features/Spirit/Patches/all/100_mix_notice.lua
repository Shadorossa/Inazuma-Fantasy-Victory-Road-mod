-- lua_patch.scope: every (attaches its notice to the skill board at load)

-- The «Mix partner left the club» notices (Features/Spirit/Scripts/partner_gone.lua): an OK window per forgotten Mix pair, shown once by the skill board or the team dock.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.mix_notice == nil then
  local log = VRFW.logger.new("VictoryRoadDeluxe mix notice")

  -- What shows notice `number`: its text in an OK window (nil when the text row is missing).
  local function notice_window(number, text)
    if text == "" then
      log("notice", number, "has no text")
      return nil
    end
    log("notice", number, "shown")
    return function() VRFW.question.notice(text) end
  end

  local source = {
    pending = VRFW.commands.VICTORYROADDELUXE_MIX_NOTICE,        -- -> number (0 = none), text, base, partner character, system
    take = VRFW.commands.VICTORYROADDELUXE_MIX_NOTICE_TAKE,      -- (number) -> true for the one menu that shows it
    open = notice_window,
    log = log,
  }

  --- The menus that show the notices: VictoryRoadDeluxe.mix_notice.attach() in their VM.
  VictoryRoadDeluxe.mix_notice = {
    attach = function()
      VRFW.pending_notice.on_open("VictoryRoadDeluxe.mix_notice", source)
    end,
  }

  -- the skill board screen (its fingerprint function) shows them
  if type(rawget(_ENV, "VictoryRoadDeluxe_skill_board_menu_screen")) == "function" then
    VictoryRoadDeluxe.mix_notice.attach()
  end
end
