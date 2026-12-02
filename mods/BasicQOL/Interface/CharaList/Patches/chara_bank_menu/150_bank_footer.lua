-- BasicQOL player bank: no sort entry in the footer, and no switch between the list and the formation view while no
-- player page is open (the view switch key and its guide go away).
BasicQOL = BasicQOL or {}
if BasicQOL.bank_footer == nil then
  local C = VRFW.commands
  local STEM = "chara_bank_menu"
  local F = {
    GUIDE = VRFW.crc32("mainmenu01_06_base_button_guide"),
    SWITCH_GUIDE = VRFW.crc32("team14_06_active_ui_change_guide"),
    -- The retail OnFunction id of the view switch.
    SWITCH_FUNCTION = 3959000859,
  }
  BasicQOL.bank_footer = F

  VRFW.footer_prompts.hide({ name = "BasicQOL.BankSortGuide", icon = BasicQOL.page.GLYPH.FUNC2, layer = F.GUIDE })

  -- True while a player page is open over the bank (the bank script's local `flag`).
  local function page_open()
    local h = VRFW.host.hosts[STEM]
    if h == nil or h.L == nil then
      return false
    end
    -- The locals are read through the debug library; a build without it answers an error, read as closed.
    local ok, flag = pcall(function() return h.L.flag end)
    return ok and flag == true
  end

  VRFW.host.on(STEM, "OnFunction", {
    id = "BasicQOL.bank_footer.switch", phase = "around",
    fn = function(nxt, a1, ...)
      if a1 == F.SWITCH_FUNCTION and not page_open() then
        return
      end
      return nxt(a1, ...)
    end,
  })

  -- Hides the view switch's guide whenever the retail sets it up or opens it.
  local function hide(_, a1, a2)
    if a1 == F.SWITCH_GUIDE then
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, F.SWITCH_GUIDE, a2 or 0, false)
    end
  end
  VRFW.host.on(STEM, "OnSetupLayer", { id = "BasicQOL.bank_footer.setup", phase = "after", fn = hide })
  VRFW.host.on(STEM, "OnOpenLayer", { id = "BasicQOL.bank_footer.open", phase = "after", fn = hide })
end
