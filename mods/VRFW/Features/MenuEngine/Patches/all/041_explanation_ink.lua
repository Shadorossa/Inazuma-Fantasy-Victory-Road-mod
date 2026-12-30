-- lua_patch.scope: menus (wraps OnOpenLayer at load, making it where the menu has none)
-- The explanation window's text follows the UI palette: its plate is themed (light in light mode, dark in dark mode)
-- but its ink was the game's fixed white, unreadable on the light plate. At each opening the text node takes the
-- palette's `text` role (dark on the light plate, light on the dark one). Owner report 2026-12-19 (team orders help).
-- The window (layer win05_91_explanation_window of win05_91_explanation_popup) is a layer shared by several scripts
-- (chara_bank_menu, the team menus, ...), not a script of its own, so every script wraps its OnOpenLayer here.
if VRFW.ui_palette ~= nil then
  local W = {
    LAYER = VRFW.crc32("win05_91_explanation_window"),
    TEXT = VRFW.crc32("_text_flavor01"),
  }
  VRFW.host.wrap_once("OnOpenLayer", "VRFW.explanation_ink", function(open, layer, instance, ...)
    local r1, r2, r3 = open(layer, instance, ...)
    if layer == W.LAYER then
      VRFW.ui_palette.ink(layer, instance or 0, W.TEXT, "text")
    end
    return r1, r2, r3
  end, { create = true })
end
