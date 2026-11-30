-- The level-up banner of a move title (graft victoryroaddeluxe_hissatsu_level_banner): the title of a move whose level-up
-- waits gains the «levels up to Lv.N» text, and a save's stock of the retired raise item becomes the raise item.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.hissatsu_level_banner = VictoryRoadDeluxe.hissatsu_level_banner or {}
do
  local Banner = VictoryRoadDeluxe.hissatsu_level_banner
  local COMMAND = {
    BANNER = @crc:CMND_VICTORYROADDELUXE_HISSATSU_BANNER@,           -- (move) -> waiting, grade: answers once per level-up
    LEVEL_ITEMS = @crc:CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_ITEMS@, -- () -> raise item, ..., retired raise item (5th)
    TEXT = @crc:CMND_TEXT_GET@,
    STOCK = @crc:CMND_GET_ITEM_NUM@,                                 -- (item, false) -> how many the bag holds
    TAKE = @crc:CMND_DELETE_ITEM@,                                   -- (item, count)
    GIVE = @crc:CMND_ADD_ITEM_ONLY@,                                 -- (item, count), no window
  }
  local SUFFIX = @crc:VictoryRoadDeluxe.HissatsuLevelUpSuffix@
  local RETIRED_ITEM_ANSWER = 5

  -- The retired raise item's stock becomes the raise item; with none left there is nothing to do.
  local function move_retired_stock()
    local answer = table.pack(VRFW.host.command(COMMAND.LEVEL_ITEMS))
    local raise, retired = answer[1], answer[RETIRED_ITEM_ANSWER]
    if type(raise) ~= "number" or type(retired) ~= "number" or raise == 0 or retired == 0 then
      return
    end
    local stock = VRFW.host.command(COMMAND.STOCK, retired, false)
    if type(stock) == "number" and stock > 0 then
      VRFW.host.command(COMMAND.TAKE, retired, stock)
      VRFW.host.command(COMMAND.GIVE, raise, stock)
    end
  end

  --- The title of move `move`: `name` followed by the level-up text while a level-up of the move waits, else `name`.
  function Banner.title(name, move)
    move_retired_stock()
    local waiting, grade = VRFW.host.command(COMMAND.BANNER, move)
    if waiting ~= true or type(name) ~= "string" or type(grade) ~= "number" then
      return name
    end
    local suffix = VRFW.host.command(COMMAND.TEXT, SUFFIX)
    if type(suffix) ~= "string" or suffix == "" then
      return name
    end
    return name .. suffix:gsub("{n}", tostring(grade + 1))
  end
end
