-- The Chronicle board's guide entry that stops the drops of Idols already obtained: gone while the loaded save obtains
-- no player spirit from any source ([VRFW.DropList.Spirits] ExcludeAll + AllSources), since no Idol drops then.
if VRFW.host ~= nil and type(VRFW.spirit_policy) == "table" then
  local function no_spirit_obtained()
    local ok, refused = pcall(VRFW.spirit_policy.refuses_every_spirit, 0)
    return ok and refused == true
  end

  -- The retail functions of the match window this patch goes around, and what it answers in their place.
  local around = {
    IsHeroDropControlActived = function(is_active, ...)
      if no_spirit_obtained() then
        return false
      end
      return is_active(...)
    end,
    SetupButtonGuide = function(setup_guide, row, ...)
      if type(row) == "table" and row.heroDropControlEnabled and no_spirit_obtained() then
        local without_toggle = {}
        for key, value in pairs(row) do
          without_toggle[key] = value
        end
        without_toggle.heroDropControlEnabled = false
        return setup_guide(without_toggle, ...)
      end
      return setup_guide(row, ...)
    end,
  }
  for point, handler in pairs(around) do
    VRFW.host.on("vs_route_town_command_select_menu", point, {
      id = "VictoryRoadDeluxe.idol_drop_toggle." .. point, phase = "around", fn = handler,
    })
  end
end
