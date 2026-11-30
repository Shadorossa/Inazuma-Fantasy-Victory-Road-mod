-- BasicQOL formation screen in a game mode without passives (CMND_VRFW_PASSIVES_OFF): the team bonus guide is hidden
-- and the team bonus screen does not open (docs/mods/basicqol.md, B13).
BasicQOL = BasicQOL or {}
if BasicQOL.passives_off == nil then
  local C = VRFW.commands
  local STEM = "soccer_formation_menu"
  local F = {
    MENU = VRFW.crc32("soccer_formation_menu"),
    BONUS_GUIDE = VRFW.crc32("mainmenu01_18_team_parameter_button_guide"),
    -- Whether the current mode has no passives; nil until it is asked.
    off = nil,
  }
  BasicQOL.passives_off = F

  local function ask()
    F.off = VRFW.host.command(C.VRFW_PASSIVES_OFF) == true
    return F.off
  end

  -- The layer answers the guide was last checked with (VRFW.host.layers.version): the guide is checked again only
  -- after a layer or a menu changed, and hidden only while it is shown (the hide itself drops the answers once).
  local checked = nil

  local function hide_bonus_guide()
    local version = VRFW.host.layers.version()
    if version ~= nil and version == checked then
      return
    end
    checked = version
    if VRFW.host.menu_command(C.IS_EXIST_LAYER, F.BONUS_GUIDE) == true
        and VRFW.host.layers.open(F.BONUS_GUIDE, 0) and VRFW.host.layers.shown(F.BONUS_GUIDE, 0) then
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, F.BONUS_GUIDE, 0, false, F.MENU)
    end
  end

  VRFW.host.on(STEM, "OnInit", { id = "BasicQOL.passives_off_init", phase = "after", create = true,
    fn = function()
      ask()
    end })

  -- frame-calls: checks the guide only after a layer or menu change (layers.version); idle frames call nothing
  VRFW.host.on(STEM, "PostStep", { id = "BasicQOL.passives_off_guide", phase = "after", create = true,
    fn = function()
      if F.off == nil then
        ask()
      end
      if F.off then
        hide_bonus_guide()
      end
    end })

  VRFW.host.on(STEM, "OpenAndWaitTeamSkillParameterMenu", { id = "BasicQOL.passives_off_bonus_screen", phase = "around",
    fn = function(open_bonus_screen, ...)
      if ask() then
        return
      end
      return open_bonus_screen(...)
    end })
end
