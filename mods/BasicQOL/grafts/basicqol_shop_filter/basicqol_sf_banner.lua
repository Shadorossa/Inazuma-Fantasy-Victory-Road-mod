-- BasicQOL shop filter: the shop staff banner (shop01_11_view_staff) stays hidden in both shops that show it, the buy
-- list (shop_menu_buy, included by basicqol_sf_shop.lua) and the Basara shop top (shop_menu_basara_top, its hook file).
-- It is hidden at its set-up, open and open end, and every show the shop's script sends (SET_LAYER_VISIBLE of the
-- layer, SET_MESH_VISIBLE of its two meshes) becomes a hide, so nothing checks it every frame.
BasicQOL = BasicQOL or {}
BasicQOL.shop_filter_banner = BasicQOL.shop_filter_banner or {}
do
  local B = BasicQOL.shop_filter_banner
  local OWNER = "BasicQOL.shop_filter_banner"
  B.LAYER = @crc:shop01_11_view_staff@
  -- the staff cut-in and its parts, which the shop's set-up shows
  B.MESHES = {[@crc:_shop_cut_chr_dmy01@] = true, [@crc:_shop_cut_parts01@] = true}

  function B.log(...)
    B.logger = B.logger or VRFW.logger.new("BasicQOL shop banner")
    B.logger(...)
  end

  function B.hide(inst)
    local i = inst or 0
    for mesh in pairs(B.MESHES) do
      funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.LAYER, mesh, false, i)
    end
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.LAYER, i, false)
  end

  local function layer_hook(prev, layer, inst, ...)
    local r = table.pack(prev(layer, inst, ...))
    if layer == B.LAYER then
      local ok, err = pcall(B.hide, inst)
      if not ok then
        B.log("hide failed", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end

  for _, name in ipairs({"OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer"}) do
    VRFW.host.wrap_once(name, OWNER, layer_hook, {create = true})
  end

  VRFW.host.hook_command(@crc:CMND_SET_LAYER_VISIBLE@, function(nxt, id, layer, inst, on, ...)
    if on == true and layer == B.LAYER then
      return nxt(id, layer, inst, false, ...)
    end
    return nxt(id, layer, inst, on, ...)
  end, OWNER .. ".layer", {menu = true})

  VRFW.host.hook_command(@crc:CMND_SET_MESH_VISIBLE@, function(nxt, id, layer, mesh, on, ...)
    if on == true and layer == B.LAYER and B.MESHES[mesh] then
      return nxt(id, layer, mesh, false, ...)
    end
    return nxt(id, layer, mesh, on, ...)
  end, OWNER .. ".mesh", {menu = true})
end
