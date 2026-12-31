-- lua_patch.scope: lazy

-- The player page piece «stat_radar» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_stat_radar(E)
  local Log, Cmd = E.Log, E.Cmd
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  -- The chart data of this host (player_page_layout.toml [plate.stat_radar]); nil on a host without pages.
  G.RADAR_SPEC = G.H.stat_radar
  VictoryRoadDeluxe.stat_radar = VictoryRoadDeluxe.stat_radar or {}
  local R = VictoryRoadDeluxe.stat_radar
  R.mx = R.mx or false                     -- true while ATRIBUTOS shows the Miximax chart
  R.hint = R.hint or 0
  R.fusion = R.fusion or {}                -- status handle -> whether his Miximax chart may show

  -- The stats the running miximax of status handle `hdl` adds, by stat index + 1 (Luck 9), and the favoured mask;
  -- nil, 0 when no gain provider answers.
  function R.gains(hdl)
    local page = VictoryRoadDeluxe.page
    local r = (type(page) == "table" and type(page.gains_raw) == "function") and page.gains_raw(hdl) or {false}
    if not r[1] or not r[2] or type(r[4]) ~= "number" then
      return nil, 0
    end
    local g = {}
    for _, i in ipairs({1, 2, 3, 4, 5, 6, 7, 9}) do   -- the eight shown stats (index 8 unused)
      g[i] = tonumber(r[3 + i]) or 0
    end
    return g, tonumber(r[3]) or 0
  end

  -- True when the Miximax chart may show for status handle `hdl`: he has gains and his Mix slot is open.
  function R.available(hdl)
    if type(hdl) ~= "number" then
      return false
    end
    local f = R.fusion[hdl]
    if f == nil then
      local gains = R.gains(hdl) ~= nil
      local locked = G.slot_form_locked(hdl, "mix")
      f = gains and not locked
      R.fusion[hdl] = f
      Log("PlayerPage miximax chart available", tostring(hdl), tostring(f), "gains", tostring(gains), "mix locked",
        tostring(locked))
    end
    return f
  end

  -- True while the match player shown by status handle `hdl` wears his miximax.
  function R.running(hdl)
    return type(hdl) == "number" and VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_MIXIMAX_RUNNING, hdl) == true
  end

  -- The chart's last draw again (numbers, values, gains).
  function R.redraw()
    local a = R.args
    if type(a) == "table" and type(UpdateCharaParameterGraphByCharaStHdl) == "function" then
      pcall(UpdateCharaParameterGraphByCharaStHdl, table.unpack(a, 1, 8))
    end
  end

  function R.set(on, why)
    if R.mx == on then
      return
    end
    R.mx = on
    Log("PlayerPage miximax chart", tostring(why), tostring(on))
    R.redraw()
  end

  -- The parent menu's guide shows L3 while the flag is 1 ([plate.stat_radar] hint_flag).
  function R.set_hint(v)
    if v ~= R.hint then
      R.hint = v
      VRFW.host.command(VRFW.commands.VRFW_UI_FLAG_SET, G.RADAR_SPEC.hint_flag, v)
    end
  end

  -- The chosen form changed (101_player_page_part_forms.lua): the Miximax chart while the form wears the miximax, or while
  -- the player of a match wears it now and the change is not the form key's (a new player's list, the page's reset).
  function G.stat_radar_follow(fused, why)
    if G.RADAR_SPEC == nil then
      return
    end
    local hdl = type(R.args) == "table" and R.args[3] or nil
    local mx = hdl ~= nil and (fused == true or (why ~= "key" and R.running(hdl))) and R.available(hdl)
    if G.ptype == VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE and not G.in_office() then
      R.set(mx, why)
    else
      R.mx = mx                              -- drawn when ATRIBUTOS draws its chart
    end
  end

  -- Writes the seven chart numbers on number layer `layer` from G.vals, the values the gauges draw (talents, boosts and
  -- providers included), as totals with the gain, a raised stat in the raised style; the game's own fill writes the
  -- engine's raw stat. Luck is the Luck axis' (101_player_page_part_host_chart.lua).
  function G.stat_radar_numbers(layer, compare)
    local S, N = G.RADAR_SPEC, G.CHART_NUMBERS
    local base = compare and S.compare_style or N.style
    for g = 1, 7 do
      local inst = g - 1
      local gain = G.gain(g)
      local style = gain > 0 and N.gain_style or base
      for _, node in ipairs(S.arrow_nodes) do
        Cmd(S.node_visible, layer, node, false, inst)
      end
      for _, st in ipairs(S.styles) do
        if st ~= style then
          Cmd(VRFW.commands.PRIM_VISIBLE, layer, inst, st, false)
        end
      end
      local prim = Cmd(VRFW.commands.SEARCH_PRIM_INDEX, layer, inst, style)
      Cmd(VRFW.commands.PRIM_VALUE, layer, inst, prim, (G.vals[g] or 0) + gain)
      Cmd(S.number_anim_off, layer, inst, false)
      Cmd(VRFW.commands.PRIM_VISIBLE, layer, inst, style, true)
    end
  end

  -- Every chart draw (the graph wrap, after G.vals): the gains of the Miximax chart and the numbers, always from G.vals
  -- (one source for the gauges and the numbers). `rest` holds the draw's fourth to eighth arguments.
  function G.stat_radar_graph(a1, a2, a3, rest)
    G.gains = nil
    if G.RADAR_SPEC == nil then
      return
    end
    R.args = {a1, a2, a3, rest[1], rest[2], rest[3], rest[4], rest[5]}
    if a3 ~= R.shown then
      R.shown = a3
      R.mx = R.mx or R.running(a3)            -- a match player who wears his miximax starts on its chart
    end
    if R.mx then
      local g = R.gains(a3)
      if g == nil then
        R.mx = false
      else
        G.gains = g
      end
    end
    G.stat_radar_numbers(a2, rest[3] ~= nil and rest[3] ~= false)
  end

  -- The shown player while ATRIBUTOS is up on the plate, nil elsewhere.
  function R.page_player()
    local hdl = type(R.args) == "table" and R.args[3] or nil
    if G.ptype ~= VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE or G.pageUp ~= true or G.in_office() then
      return nil
    end
    return hdl
  end

  -- Every frame on the paged page: the guide flag says when L3 can toggle the Miximax chart.
  function G.stat_radar_step()
    if G.RADAR_SPEC == nil then
      return
    end
    local hdl = R.page_player()
    R.set_hint((hdl ~= nil and R.available(hdl)) and 1 or 0)
  end

  -- The relayed L3 (VictoryRoadDeluxe.on_plate_key): toggles the Miximax chart on ATRIBUTOS; true = the key is taken.
  function R.toggle_key()
    local hdl = R.page_player()
    if hdl == nil or not (R.mx or R.available(hdl)) then
      return false
    end
    R.set(not R.mx, "L3")
    return true
  end
  if G.RADAR_SPEC ~= nil and G.H.pages then
    VRFW.host.install_at_init(function()
      VictoryRoadDeluxe.on_plate_key("VictoryRoadDeluxe.stat_radar.l3", VictoryRoadDeluxe.PLATE_KEY_L3, R.toggle_key)
    end)
  end

  -- The page closed: no guide flag, the availability read again next time.
  function G.stat_radar_close()
    if G.RADAR_SPEC == nil then
      return
    end
    R.set_hint(0)
    R.fusion = {}
    R.shown = nil
  end
end
