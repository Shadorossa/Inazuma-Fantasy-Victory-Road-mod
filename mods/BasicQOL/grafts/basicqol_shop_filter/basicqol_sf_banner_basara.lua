BasicQOL = BasicQOL or {}
BasicQOL.shop_filter_basara_banner = BasicQOL.shop_filter_basara_banner or {}
BasicQOL.shop_filter_basara_banner.LAYER = @crc:shop01_11_view_staff@
BasicQOL.shop_filter_basara_banner.TICK = 0

function BasicQOL.shop_filter_basara_banner.hide(inst)
  local i = inst or 0
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, BasicQOL.shop_filter_basara_banner.LAYER, @crc:_shop_cut_chr_dmy01@, false, i)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, BasicQOL.shop_filter_basara_banner.LAYER, @crc:_shop_cut_parts01@, false, i)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, BasicQOL.shop_filter_basara_banner.LAYER, i, false)
end

local OWNER = "BasicQOL.shop_filter_basara_banner"

local function layer_hook(prev, a1, a2, ...)
  local r = table.pack(prev(a1, a2, ...))
  if a1 == BasicQOL.shop_filter_basara_banner.LAYER then
    pcall(BasicQOL.shop_filter_basara_banner.hide, a2)
  end
  return table.unpack(r, 1, r.n)
end

VRFW.host.wrap_once("OnSetupLayer", OWNER, layer_hook, {create = true})
VRFW.host.wrap_once("OnOpenLayer", OWNER, layer_hook, {create = true})

-- frame-calls: loop left: every 20 Steps IS_EXIST_LAYER + IS_LAYER_VISIBLE of the staff banner, hidden again when
-- shown (the show that follows its open is not identified; set-up and open are hooked).
VRFW.host.wrap_once("Step", OWNER, function(prev, ...)
  local r = table.pack(prev(...))
  BasicQOL.shop_filter_basara_banner.TICK = BasicQOL.shop_filter_basara_banner.TICK + 1
  if BasicQOL.shop_filter_basara_banner.TICK >= 20 then
    BasicQOL.shop_filter_basara_banner.TICK = 0
    pcall(function()
      if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, BasicQOL.shop_filter_basara_banner.LAYER) == true
        and funcLuaMenuCommand(@crc:CMND_IS_LAYER_VISIBLE@, BasicQOL.shop_filter_basara_banner.LAYER, 0) == true then
        BasicQOL.shop_filter_basara_banner.hide(0)
      end
    end)
  end
  return table.unpack(r, 1, r.n)
end, {create = true})
