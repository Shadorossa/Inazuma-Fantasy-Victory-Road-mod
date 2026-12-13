-- The level-up banner of a move title (graft victoryroaddeluxe_hissatsu_level_banner): the title of a move whose level-up
-- waits gains the «levels up to Lv.N» text.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.hissatsu_level_banner = VictoryRoadDeluxe.hissatsu_level_banner or {}
do
  local Banner = VictoryRoadDeluxe.hissatsu_level_banner
  local BANNER = @crc:CMND_VICTORYROADDELUXE_HISSATSU_BANNER@ -- (move) -> waiting, grade: answers once per level-up
  local SUFFIX = @crc:VictoryRoadDeluxe.HissatsuLevelUpSuffix@

  --- The title of move `move`: `name` followed by the level-up text while a level-up of the move waits, else `name`.
  function Banner.title(name, move)
    local waiting, grade = VRFW.host.command(BANNER, move)
    if waiting ~= true or type(name) ~= "string" or type(grade) ~= "number" then
      return name
    end
    local suffix = VRFW.host.text(SUFFIX)
    if suffix == "" then
      return name
    end
    return name .. VRFW.text_fold.fill_template(suffix, grade + 1)
  end
end
