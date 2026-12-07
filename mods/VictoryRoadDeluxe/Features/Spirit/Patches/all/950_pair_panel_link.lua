-- lua_patch.scope: used
-- The miximax pair panel's link between the general window (general_window/950_pair_panel.lua) and the panel's own
-- screen "victoryroaddeluxe_pair_panel_menu" (Menus/pair_panel.toml, Menus/victoryroaddeluxe_pair_panel_menu.lua): the
-- screen, the bank question's panel id, the menu events they trade and the panel's draw priorities over the window.
-- Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.pair_panel_link == nil then
  local crc = VRFW.crc32
  VictoryRoadDeluxe.pair_panel_link = {
    SCREEN = crc("victoryroaddeluxe_pair_panel_menu"),
    PANEL = crc("VictoryRoadDeluxe.miximax_pair_panel"),     -- the bank question's panel id (skill board spirit.lua)
    -- menu events (VRFW.menu_event)
    PLACE = "VictoryRoadDeluxe.pair_panel.place",   -- window -> panel: dx, dy (window centre off the design one), window priority
    HIDE = "VictoryRoadDeluxe.pair_panel.hide",     -- window -> panel: the window closes
    READY = "VictoryRoadDeluxe.pair_panel.ready",   -- panel -> window: it listens (send PLACE when the window stands)
    DRAWN = "VictoryRoadDeluxe.pair_panel.drawn",   -- panel -> window: drawn (or nothing to draw): show the window whole
    -- the panel's draw priorities: the window's own (at least WINDOW_PRIO) plus these
    WINDOW_PRIO = 880,
    OVER_WINDOW = {BAND = 1, BACK = 3, FRONT = 4, CARD = 5, TEXT = 6, BTN = 10},
  }
end
