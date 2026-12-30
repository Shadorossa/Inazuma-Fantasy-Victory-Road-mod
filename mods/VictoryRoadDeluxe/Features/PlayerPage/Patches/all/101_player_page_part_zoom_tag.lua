-- lua_patch.scope: lazy

-- The player page piece «zoom_tag» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_zoom_tag(E)
  local C, Log, On, Exists, Opened, Ready, Cmd = E.C, E.Log, E.On, E.Exists, E.Opened, E.Ready, E.Cmd
-- Zooming PERFIL's model slides the description box out to the right and leaves a small tag there; back at the page
-- framing the tag goes and the box comes out again (owner 2026-12-25, option B). One clock runs both ways:
-- G.ztAt = 0 the box in its place .. box_ms the box out, the tag not yet in .. box_ms + tag_ms the tag in its place.
-- At rest (either end) a frame makes no engine call. Numbers: player_page_layout.toml [plate.zoom_tag]; layers:
-- Menus/zoom_tag.toml.
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  local PLATE, TEXT = VRFW.name_ids.victoryroaddeluxe_page_zoom_tag, VRFW.name_ids.victoryroaddeluxe_page_zoom_tag_text
  G.ztAt = 0
  G.ztPlaced = false      -- the tag's layers hold their art, colours and text
  G.ztShown = false       -- the tag's layers made visible

  local function Spec()
    return G.H.zoom_tag
  end

  -- 0..1 along a move, fast first and settling at the end.
  local function Ease(t)
    t = 1 - math.max(0, math.min(1, t))
    return 1 - t * t * t
  end

  --- G.description_out() -> true while the description box is out of the page (its tag stands for it).
  function G.description_out()
    local Z = Spec()
    return Z ~= nil and G.ztAt >= Z.box_ms
  end

  -- The box and its text `dx` px right of their place.
  local function PlaceBox(dx)
    local Z = Spec()
    G.ztMoved = true
    Cmd(C.NODE_POS, G.PLATE, 0, G.N_EXPLAIN, 0, Z.text_x + dx)
    if Opened(G.BAND, 0) == true then
      Cmd(C.NODE_POS, G.BAND, 0, G.M_FLAVOR, 0, Z.box_x + dx)
      G.ztMoved = dx ~= 0
    end
  end
  --- G.description_home(): a box left out by a page that closed goes back to its place (when the page shows it again).
  function G.description_home()
    if G.ztMoved and G.ztAt == 0 then
      PlaceBox(0)
    end
  end

  -- The tag `dx` px right of its place; false while a layer of it is not up yet.
  local function PlaceTag(dx)
    if not Exists(PLATE) or not Exists(TEXT) then
      return true                                 -- no tag layers on this screen: the box alone moves
    end
    if not Ready(PLATE, 0) or not Ready(PLATE, 1) or not Ready(TEXT, 0) then
      return false
    end
    local Z = Spec()
    local left, top, w, h = Z.at[1] + dx, Z.at[2], Z.at[3], Z.at[4]
    if not G.ztPlaced then
      local fill, ink = G.own_passive_traits_colours(G.hdl)
      for i, rgb in ipairs({ink, fill}) do
        local first = not G.ready[PLATE * 16 + i - 1]
        if first then
          G.ready[PLATE * 16 + i - 1] = true
          Cmd(C.TRACE, G.PAGE, 0, PLATE, true)
        end
        G.gauge_tile(PLATE, i - 1, G.TX_T1101, PLATE, left + (i - 1) * Z.edge, top, w, h, first)
        Cmd(VRFW.commands.SET_PRIM_COLOR, PLATE, i - 1, G.OPT.FRAME_MESH, rgb[1] / 255, rgb[2] / 255, rgb[3] / 255)
      end
      if not G.ready[TEXT * 16] then
        G.ready[TEXT * 16] = true
        Cmd(C.TRACE, G.PAGE, 0, TEXT, true)
      end
      G.own_passive_text_cell(TEXT, 0, {text = VRFW.host.text(Z.text), style = Z.style, left = left + Z.edge + Z.pad,
        cy = top + h / 2, w = w - 2 * Z.pad})
      Cmd(VRFW.commands.TEXT_COLOUR, TEXT, 0, G.OPC.VALUE_TEXT, true,
        VRFW.text_colour(ink[1] * 65536 + ink[2] * 256 + ink[3]))
      G.ztPlaced = true
      Log("PlayerPage zoom tag", Z.text)
    else
      G.gauge_tile_place(PLATE, 0, left, top, w, h)
      G.gauge_tile_place(PLATE, 1, left + Z.edge, top, w, h)
      G.own_passive_text_cell_place(TEXT, 0, left + Z.edge + Z.pad, top + h / 2)
    end
    if not G.ztShown then
      G.ztShown = true
      Cmd(C.VIS, PLATE, 0, true)
      Cmd(C.VIS, PLATE, 1, true)
      Cmd(C.VIS, TEXT, 0, true)
    end
    return true
  end

  local function HideTag()
    if not G.ztShown then
      return
    end
    G.ztShown = false
    for i = 0, 1 do
      if Exists(PLATE) and Opened(PLATE, i) == true then
        Cmd(C.VIS, PLATE, i, false)
      end
    end
    if Exists(TEXT) and Opened(TEXT, 0) == true then
      Cmd(C.VIS, TEXT, 0, false)
    end
  end

  --- G.zoom_tag_reset(): the box in its place and no tag, at once (another page, the page closed, no player).
  function G.zoom_tag_reset()
    HideTag()
    if G.ztAt ~= 0 then
      G.ztAt, G.ztMs, G.ztWait = 0, nil, false
      if Spec() ~= nil and Exists(G.PLATE) and Opened(G.PLATE, 0) == true then
        PlaceBox(0)
      end
    end
  end

  --- G.zoom_tag_step(): every frame of the page, after the zoom: the clock goes toward the end the zoom asks for.
  function G.zoom_tag_step()
    local Z = Spec()
    if Z == nil then
      return
    end
    if G.ptype ~= VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE or G.pageUp ~= true or not On() or G.in_office() then
      G.zoom_tag_reset()
      return
    end
    local all = Z.box_ms + Z.tag_ms
    local goal = G.model_zoomed() and all or 0
    if G.ztAt == goal and not G.ztWait then
      G.ztMs = nil
      return
    end
    if G.ztMs == nil then                         -- a move starts: past the edge of a wide screen too
      G.ztOut = Z.box_out + VRFW.screen_space.side()
    end
    local ms = VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)
    if type(ms) ~= "number" then
      G.ztAt = goal                               -- no clock: straight to the end
    else
      local went = ms - (G.ztMs or ms)
      G.ztMs = ms
      G.ztAt = goal > G.ztAt and math.min(goal, G.ztAt + went) or math.max(goal, G.ztAt - went)
    end
    local out = G.description_out()
    if not out then
      PlaceBox(G.ztOut * (1 - Ease(1 - G.ztAt / Z.box_ms)))
    end
    if out ~= G.ztBoxOut then
      G.ztBoxOut = out
      G.description(true)
    end
    G.ztWait = false
    if out then
      G.ztWait = not PlaceTag(Z.tag_out * (1 - Ease((G.ztAt - Z.box_ms) / Z.tag_ms)))
    else
      HideTag()
    end
  end

  -- A setup of a layer puts its defaults back: the tag is made again; the box back in its place goes where the clock says.
  G.on_screen_setup.zoom_tag = function(layer)
    if layer == PLATE or layer == TEXT then
      G.ztPlaced, G.ztShown, G.ztWait = false, false, G.ztAt > 0
    end
  end
end
