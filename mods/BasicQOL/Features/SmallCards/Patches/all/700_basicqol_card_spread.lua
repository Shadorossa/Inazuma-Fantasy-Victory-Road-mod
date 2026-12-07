-- lua_patch.scope: every (wraps the retail formation card functions at load)

-- BasicQOL's formation card spread (docs/mods/basicqol.md, B6): on every screen that draws a formation, overlapping
-- pitch cards spread apart with the tunables of options.toml [config.formation_card_spread]. VRFW.card_layout.spread only
-- wraps the game's placement function (CalcFormationIconPosition) and hooks the pitch layers' commands: no engine call at
-- load. A script without that function draws no formation, so the card layout library is not loaded there.
if type(rawget(_ENV, "CalcFormationIconPosition")) == "function" and type(VRFW) == "table"
    and type(VRFW.card_layout) == "table" then
  VRFW.card_layout.spread("BasicQOL", "formation_card_spread")
end
