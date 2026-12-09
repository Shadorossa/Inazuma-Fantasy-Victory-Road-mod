-- BasicQOL match HUD, move price (soccer_command_action_menu, soccer_battle_command_action_menu): on each move row, what
-- using the move now costs as a number left of its tension squares. Orange when it is the game's price, green when
-- cheaper, red when dearer, grey when the player cannot pay it now; when a pool pays instead of the tension, the pool's
-- short name and what it takes, in the pool's colour. The answer is CMND_VRFW_MOVE_PRICE (VRFW, the price asked like
-- the payment without paying). Drawn only when the game draws a row (its UpdateSkillCmdDrawMesh); no command per frame.
-- Price instance i hangs on row instance i (attach row, so it moves with the row) and is shown exactly while that row
-- is: every way the game shows, hides, suspends or resumes a row (one row or the whole layer) is passed on to the price,
-- and a hide of the whole layer (the game resets every row) forgets every price, so an old number never comes back
-- over a new row.
-- The number's right end sits `gap` left of the squares the game shows (centred on their joint, plate_cost.toml).
-- Names, colours and places: plate_cost.toml.
local PlateCost = @PLATE_COST@

local log = VRFW.logger.new("BasicQOL plate cost:")

local function menu(...)
  return VRFW.host.menu_command(...)
end

-- Runs fn once guarded; logs the first error of this graft.
local function guarded(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok and not PlateCost.failed then
    PlateCost.failed = true
    log("error", tostring(err))
  end
end

-- Per row instance: whether its price is drawn for what the row shows now (kept while the layer is closed, applied
-- when it opens).
PlateCost.shown = PlateCost.shown or {}

-- The 0xRRGGBB of an rgb 0..1 colour.
local function hex(rgb)
  local function byte(v)
    return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5)
  end
  return byte(rgb[1]) * 0x10000 + byte(rgb[2]) * 0x100 + byte(rgb[3])
end

local function pool_of(kind)
  for _, pool in ipairs(PlateCost.pools) do
    if pool.kind == kind then
      return pool
    end
  end
  return nil
end

local function show(inst, on)
  PlateCost.shown[inst] = on
  menu(VRFW.commands.SET_LAYER_VISIBLE, PlateCost.layer, inst, on)
end

-- The colour of a price: grey when it cannot be paid, the pool's when a pool pays, else by the game's price.
local function colour_of(cost, base, affordable, pool)
  local c = PlateCost.colours
  if not affordable then
    return c.unaffordable
  end
  if pool ~= nil then
    return pool.colour
  end
  if cost < base then
    return c.cheaper
  end
  if cost > base then
    return c.dearer
  end
  return c.base
end

-- The number's right end on row instance `inst`: `gap` left of the left end of the squares the game shows there. The
-- game shows the first n squares, laid out from the middle outwards, and centres them on their joint (its «offset»
-- animation), so n squares start half their width left of the joint.
local function place_number(inst)
  local sq = PlateCost.squares
  local n = 0
  for _, mesh in ipairs(sq.meshes) do
    if menu(VRFW.commands.IS_MESH_VISIBLE, PlateCost.rows, mesh, inst) == true then
      n = n + 1
    end
  end
  local width = n > 0 and sq.size + sq.step * (n - 1) or 0
  local x = sq.centre_x - width / 2 - PlateCost.gap
  menu(VRFW.commands.NODE_POSITION, PlateCost.layer, inst, PlateCost.number_joint, 0, x)
end

-- Writes row `inst`'s price for player `hdl` and move `skill`; hides it when the game has no price for them.
local function draw(inst, hdl, skill)
  local ok, cost, base, affordable, kind, amount = VRFW.host.command(PlateCost.price, hdl, skill)
  if ok ~= true or type(cost) ~= "number" or type(base) ~= "number" then
    show(inst, false)
    return
  end
  local pool = type(kind) == "number" and kind > 0 and pool_of(kind) or nil
  local value = pool ~= nil and type(amount) == "number" and amount or cost
  local rgb = colour_of(cost, base, affordable == true, pool)
  local layer, number, label = PlateCost.layer, PlateCost.number, PlateCost.label
  local index = menu(VRFW.commands.SEARCH_PRIM_INDEX, layer, inst, number)
  menu(VRFW.commands.PRIM_VALUE, layer, inst, index, math.floor(value + 0.5))
  menu(VRFW.commands.SET_PRIM_COLOR, layer, inst, number, rgb[1], rgb[2], rgb[3])
  menu(VRFW.commands.PRIM_VISIBLE, layer, inst, number, true)
  place_number(inst)
  if pool ~= nil then
    menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, label, VRFW.host.text(pool.text), inst)
    menu(VRFW.commands.TEXT_COLOUR, layer, inst, label, true, VRFW.text_colour(hex(rgb)))
  end
  menu(VRFW.commands.TEXT_VISIBLE, layer, label, pool ~= nil, inst)
  show(inst, true)
end

-- After the game draws a row's squares: the price shows exactly when the squares do (a tension move, not recasting,
-- the row in use; retail UpdateSkillCmdDrawMesh). The aura slot (aura) has no squares and no price layer.
VRFW.host.wrap_once("UpdateSkillCmdDrawMesh", "BasicQOL.plate_cost", function(previous, inst, hdl, skill, category,
                                                                                state, compat, used, aura, ...)
  local result = table.pack(previous(inst, hdl, skill, category, state, compat, used, aura, ...))
  if aura == false then
    guarded(function()
      if used == true and IsRecastSkill(state) == false and IsSkillCategoryAura(category) == false then
        draw(inst, hdl, skill)
      else
        show(inst, false)
      end
    end)
  end
  return table.unpack(result, 1, result.n)
end)

-- The price layer opened with the rows: each instance shown as last drawn (hidden until its row is drawn).
VRFW.host.wrap_once("OnOpenLayer", "BasicQOL.plate_cost", function(previous, layer, ...)
  local result = table.pack(previous(layer, ...))
  if layer == PlateCost.layer then
    guarded(function()
      for inst = 0, VRFW.host.layers.count(layer) - 1 do
        show(inst, PlateCost.shown[inst] == true)
      end
    end)
  end
  return table.unpack(result, 1, result.n)
end)

-- Every price instance of the layer (the count the game made).
local function each_price(fn)
  for inst = 0, VRFW.host.layers.count(PlateCost.layer) - 1 do
    fn(inst)
  end
end

-- The game shows, hides, suspends or resumes a row, or shows or hides every row: the price follows the same way.
-- A price is shown again only if it was drawn for what the row shows; a hide of the whole layer (the game resets every
-- row: ResetSkillCmdInfo) forgets every price until the game draws its row again.
VRFW.host.hook_command(VRFW.commands.SET_LAYER_VISIBLE, function(nxt, id, layer, inst, on, ...)
  local r = table.pack(nxt(id, layer, inst, on, ...))
  if layer == PlateCost.rows and type(inst) == "number" then
    guarded(menu, id, PlateCost.layer, inst, on == true and PlateCost.shown[inst] == true)
  end
  return table.unpack(r, 1, r.n)
end, "BasicQOL.plate_cost", { menu = true })

VRFW.host.hook_command(VRFW.commands.LAYER_VISIBLE_ALL, function(nxt, id, layer, on, ...)
  local r = table.pack(nxt(id, layer, on, ...))
  if layer == PlateCost.rows then
    guarded(each_price, function(inst)
      if on ~= true then
        PlateCost.shown[inst] = false
      end
      menu(VRFW.commands.SET_LAYER_VISIBLE, PlateCost.layer, inst, on == true and PlateCost.shown[inst] == true)
    end)
  end
  return table.unpack(r, 1, r.n)
end, "BasicQOL.plate_cost", { menu = true })

VRFW.host.hook_command({ VRFW.commands.SUSPEND_LAYER, VRFW.commands.RESUME_LAYER }, function(nxt, id, layer, inst, ...)
  local r = table.pack(nxt(id, layer, inst, ...))
  if layer == PlateCost.rows and type(inst) == "number" then
    guarded(menu, id, PlateCost.layer, inst)
  end
  return table.unpack(r, 1, r.n)
end, "BasicQOL.plate_cost", { menu = true })
