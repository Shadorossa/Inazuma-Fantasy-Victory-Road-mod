-- A piece of the player page block (player_page.lua).
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins

  -- The chart's ink with a served theme: the theme's [chart_numbers] ink colour (0..1), nil without a theme (the game's
  -- own dark blue labels and numbers stay).
  function G.chart_ink_rgb()
    local r, g, b = VRFW.host.command(@crc:CMND_VRFW_THEME_COLOR@, G.CHART_NUMBERS.ink)
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
      return nil
    end
    return {r / 255, g / 255, b / 255}
  end

  -- After the game's chart fill (it tints the labels dark blue every time): the labels and the numbers take the theme's
  -- ink, so they read on the theme's dark rows.
  function G.chart_ink()
    local ink = G.chart_ink_rgb()
    if ink == nil then
      return
    end
    local N = G.CHART_NUMBERS
    for _, l in ipairs({G.GRAPH, G.EXTRA}) do
      if Exists(l) and Cmd(C.IS_OPEN, l, 0) == true then
        VRFW.host.menu_command(VRFW.commands.MATERIAL_COLOR, l, 0, N.label_group, ink[1], ink[2], ink[3])
      end
    end
    if Exists(G.NUM) then
      for k = 0, 7 do
        if Cmd(C.IS_OPEN, G.NUM, k) == true then
          for _, style in ipairs({N.style, N.gain_style}) do
            VRFW.host.menu_command(@crc:CMND_SET_PRIM_COLOR@, G.NUM, k, style, ink[1], ink[2], ink[3])
          end
        end
      end
    end
  end

  -- Draws the chart for a host without pages.
  function G.host_chart()
    local x, y = G.CHART_AT[1], -G.CHART_AT[2]
    if G.H.chart == false and G.override == nil then
      for _, l in ipairs({G.GRAPH, G.EXTRA, G.NUM}) do
        if Exists(l) then
          for k = 0, 7 do
            if Cmd(C.IS_OPEN, l, k) == true then
              Cmd(C.VIS, l, k, false)
            end
          end
        end
      end
    else
      local up = G.vals ~= nil
      for _, l in ipairs({G.GRAPH, G.EXTRA}) do
        if Exists(l) and Ready(l, 0) then
          Cmd(C.POS, l, x, y, 0, 0)
          Cmd(C.VIS, l, 0, up)
        end
      end
      if Exists(G.NUM) then
        for k = 0, 7 do
          if Ready(G.NUM, k) then
            Cmd(C.VIS, G.NUM, k, up)
          end
        end
      end
    end
    if G.keep_radar() then
      return                                -- a host panel draws on the retail radar: left to it
    end
    for _, l in ipairs({G.RETAIL_GRAPH, G.RETAIL_NUM, G.RADAR}) do        -- the retail radar pieces off
      if Exists(l) then
        for k = 0, 7 do
          if Cmd(C.IS_OPEN, l, k) == true then
            Cmd(C.VIS, l, k, false)
          end
        end
      end
    end
  end

  -- A host whose panels draw on the retail radar answers G.H.keep_radar() = true.
  function G.keep_radar()
    if G.H.pages or type(G.H.keep_radar) ~= "function" then
      return false
    end
    local ok, keep = pcall(G.H.keep_radar)
    return ok and keep == true
  end

  -- Shows values for a host panel that previews another build of the player (the skill table's set preview, graft pset_preview).
  function G.show_values(vals, hdl)
    G.override = vals
    G.overrideDrawn = false
    G.vals = vals
    if vals ~= nil and hdl ~= nil and type(UpdateCharaParameterGraphByCharaStHdl) == "function" then
      pcall(UpdateCharaParameterGraphByCharaStHdl, G.RADAR, G.RETAIL_NUM or G.NUM, hdl, G.RETAIL_GRAPH or G.GRAPH)
    end
  end

  function G.override_numbers()
    if G.override == nil or G.overrideDrawn or not Exists(G.NUM) then
      return
    end
    local style = G.CHART_NUMBERS.style
    for k = 0, 7 do
      if Cmd(C.IS_OPEN, G.NUM, k) ~= true then
        return
      end
    end
    for k = 0, 7 do
      local prim = Cmd(@crc:CMND_SEARCH_PRIM_INDEX@, G.NUM, k, style)
      Cmd(VRFW.commands.PRIM_VALUE, G.NUM, k, prim, G.override[k + 1] or 0)
      Cmd(1233047821, G.NUM, k, style, true)
    end
    G.overrideDrawn = true
  end

  G.HOST_CHART = true
  function G.host_numbers()
    if G.HOST_CHART then
      pcall(G.host_chart)
    end
    pcall(G.override_numbers)
    G.try("luck_axis")
  end

  -- Draws the Luck axis the game never draws: its label and number show with the chart, the number without arrows.
  function G.luck_axis()
    local N = G.CHART_NUMBERS
    local shown = G.vals ~= nil and Exists(G.GRAPH) and Cmd(C.IS_OPEN, G.GRAPH, 0) == true and Cmd(C.IS_VIS, G.GRAPH, 0) == true
    local label = Exists(G.EXTRA) and Cmd(C.IS_OPEN, G.EXTRA, 0) == true
    local number = Exists(G.NUM) and Cmd(C.IS_OPEN, G.NUM, N.luck) == true
    if label then
      Cmd(C.VIS, G.EXTRA, 0, shown)
    end
    if number then
      Cmd(C.VIS, G.NUM, N.luck, shown)
    end
    -- a form's Luck gain (ATRIBUTOS' Miximax chart, parts/stat_radar.lua) shows as the total in the raised style
    local gain = G.rowShown == nil and G.gain(8) or 0
    local value = shown and (label or number) and (G.rowShown ~= nil and G.rowShown[8] or (G.vals[8] or 0) + gain) or nil
    local style = gain > 0 and N.gain_style or N.style
    local drawn = value ~= nil and (tostring(value) .. "/" .. tostring(style)) or nil
    if drawn == G.luckDrawn then
      return
    end
    G.luckDrawn = drawn
    if value == nil then
      return
    end
    if number then
      for _, m in ipairs(N.luck_arrows) do
        Cmd(C.MESH, G.NUM, m, false, N.luck)
      end
      Cmd(VRFW.commands.PRIM_VISIBLE, G.NUM, N.luck, style == N.style and N.gain_style or N.style, false)
      local prim = Cmd(@crc:CMND_SEARCH_PRIM_INDEX@, G.NUM, N.luck, style)
      Cmd(VRFW.commands.PRIM_VALUE, G.NUM, N.luck, prim, value)
      Cmd(VRFW.commands.PRIM_VISIBLE, G.NUM, N.luck, style, true)
    end
    if label then
      local c = G.chart_ink_rgb() or N.label_colour
      VRFW.host.menu_command(VRFW.commands.MATERIAL_COLOR, G.EXTRA, 0, N.label_group, c[1], c[2], c[3])
    end
  end
