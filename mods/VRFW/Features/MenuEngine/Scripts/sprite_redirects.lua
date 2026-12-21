-- vrfw: order = 880
-- Sprite redirect.

SpriteRedirects = SpriteRedirects or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("sprite_redirects")

local TABLE = "VRFW.SpriteRedirect"
local LAYER_TABLE = "VRFW.SpriteRedirect.Layer"   -- key: layer name crc, atlas id, sprite crc
local HOOK = "SpriteRedirects.SetLayerSprite"
local ATLASES = {}   -- own atlas paths in the language served, declaration order
local GAME_IDS = {}
-- Own atlas path by its crc (the redirect rows hold crcs).
local PATH_OF = {}
-- The acting redirects as own atlas paths: "<atlas> <sprite>" and "<layer> <atlas> <sprite>" -> path (the menu
-- scripts wait on the atlas that holds a sprite they set).
local OWN_OF = {}
local OWN_OF_LAYER = {}
local handed_out = false
-- The game language the own atlas paths are written for.
local language = nil
-- Own atlases the framework holds with its own reference (CMND_VRFW_TEXTURE_PIN): kept for the whole process.
local pinned = 0
-- Menus that loaded own atlas copies the framework could not hold this game session, and the copies: every copy takes
-- entries of the game's menu texture list (2048), whose overflow drops later loads (the match HUD's digits and gauges,
-- 2026-12-04).
local copies = { menus = 0, atlases = 0, warned_at = 0 }

local crc = VRFW.crc32

local function atlas_path(s)
  if type(s) ~= "string" then return nil end
  local p = VRFW.strings.trim(s)
  if not p:match("^#/.+%.g4tx$") then return nil end
  return p
end

local function other_spelling(p)
  local without = p:gsub("/<LG>/", "/", 1)
  if without ~= p then return without end
  local dir, file = p:match("^(.*)/([^/]+)$")
  if not dir then return nil end
  return dir .. "/<LG>/" .. file
end

-- The own atlas `path` with its language folder written out for the game's language now. The game keys a texture record by
-- the path as asked, so a `<LG>` path keeps one record for every language, and a pinned one its first language for the whole
-- process (the class titles stayed Spanish after a change to English, 2026-12-21). A language without a file of its own
-- (Japanese) has the atlas outside the language folders, as the game resolves `<LG>`.
local function in_language(path)
  if language == nil or not path:find("/<LG>/", 1, true) then return path end
  for _, dir in ipairs({ "/" .. language .. "/", "/" }) do
    local p = path:gsub("/<LG>/", dir, 1)
    if VRFW.files.game_exists("data/dx11/" .. p:sub(3)) then return p end
  end
  return path
end

-- The checked declarations that redirect something, in load order (read once at start): `declared` = the own atlas as the
-- declaration names it, `own` = its path in the language served.
local DECLS = {}
-- Some declaration acts with a live switch (its file's `switch` row): the tables follow the switches.
local SWITCHED = false
-- The acting declarations the tables were last built from (their indexes in DECLS).
local built_for = nil

-- Writes the own atlas paths of the declarations for the game's language now, and the game texture ids they serve.
local function place_atlases()
  ATLASES, GAME_IDS, PATH_OF = {}, {}, {}
  for _, e in ipairs(DECLS) do
    local own = in_language(e.declared)
    e.own = own
    local ids = GAME_IDS[own]
    if ids == nil then
      ids = {}
      GAME_IDS[own] = ids
      ATLASES[#ATLASES + 1] = own
      PATH_OF[crc(own)] = own
    end
    local alt_game = other_spelling(e.game)
    for _, id in ipairs({ crc(e.game), alt_game and crc(alt_game) or nil }) do
      local known = false
      for _, v in ipairs(ids) do
        if v == id then known = true end
      end
      if not known then ids[#ids + 1] = id end
    end
  end
end

-- Reads the declarations once: the valid ones.
local function read()
  local schema, why = D.schema("VRFW.Game.SpriteRedirect")
  if not schema then
    warn(why .. ": no sprite is redirected")
    return
  end
  for _, d in ipairs(D.load(schema, warn)) do
    local game, own = atlas_path(d.v.atlas), atlas_path(d.v.own_atlas)
    if not game or not own then
      warn(string.format("%s: atlas / own_atlas must be #/…/<name>.g4tx: left out", d.key))
    elseif game == own then
      warn(string.format("%s: own_atlas is the game atlas: left out", d.key))
    else
      DECLS[#DECLS + 1] = { d = d, game = game, declared = own }
      if d.live ~= d.mod then SWITCHED = true end
    end
  end
end

-- The redirect rows of the declarations in `acting`: (atlas, sprite) -> own atlas, the per-layer rows, the log parts.
local function rows_of(acting)
  local pairs_out, parts, also, layer_rows = {}, {}, {}, {}
  for _, e in ipairs(acting) do
    local d, game, own = e.d, e.game, e.own
    local g, o = crc(game), crc(own)
    local alt_game = other_spelling(game)
    local layers = d.v.layers
    local limited = layers ~= nil and #layers > 0
    if limited then
      -- only on the named layers: another layer asking the same sprite keeps the game atlas's
      for _, layer in ipairs(layers) do
        for _, s in ipairs(d.v.sprites) do
          layer_rows[#layer_rows + 1] = { crc(layer), g, crc(s), o }
          if alt_game then layer_rows[#layer_rows + 1] = { crc(layer), crc(alt_game), crc(s), o } end
        end
      end
    end
    for _, s in ipairs(limited and {} or d.v.sprites) do
      local key = g .. " " .. crc(s)
      local cur = pairs_out[key]
      if cur and cur.own ~= o then
        warn(string.format("%s: sprite %s of %s was redirected by %s: the later declaration wins", d.key, s, game, cur.by))
      end
      pairs_out[key] = { atlas = g, sprite = crc(s), own = o, by = d.key }
      if alt_game then
        also[#also + 1] = { atlas = crc(alt_game), sprite = crc(s), own = o, by = d.key }
      end
    end
    parts[#parts + 1] = string.format("%s (%d sprite(s) of %s -> %s)", d.key, #d.v.sprites, game, own)
  end
  -- the same sprites asked under the atlas's other spelling; a declaration naming that spelling itself wins
  for _, p in ipairs(also) do
    local key = p.atlas .. " " .. p.sprite
    if pairs_out[key] == nil then pairs_out[key] = p end
  end
  return pairs_out, layer_rows, parts
end

-- Builds the hook's tables from the declarations whose switch acts now; nothing when the same ones acted last time.
local function apply()
  local acting, ids = {}, {}
  for i, e in ipairs(DECLS) do
    if VRFW.mod_is_on_now(e.d.live) then
      acting[#acting + 1] = e
      ids[#ids + 1] = i
    end
  end
  local key = table.concat(ids, ",")
  if key == built_for then return end
  built_for = key
  local pairs_out, layer_rows, parts = rows_of(acting)
  pcall(VRFW.native.table_clear, TABLE)
  for _, p in pairs(pairs_out) do VRFW.native.table_set(TABLE, { p.atlas, p.sprite }, p.own) end
  pcall(VRFW.native.table_clear, LAYER_TABLE)
  for _, r in ipairs(layer_rows) do VRFW.native.table_set(LAYER_TABLE, { r[1], r[2], r[3] }, r[4]) end
  OWN_OF, OWN_OF_LAYER = {}, {}
  for _, p in pairs(pairs_out) do OWN_OF[string.format("%.0f %.0f", p.atlas, p.sprite)] = PATH_OF[p.own] end
  for _, r in ipairs(layer_rows) do OWN_OF_LAYER[string.format("%.0f %.0f %.0f", r[1], r[2], r[3])] = PATH_OF[r[4]] end
  info(string.format("%d of %d sprite redirect rule(s) act", #parts, #DECLS))
  if #parts > 0 then VRFW.debug("sprite_redirects: on: " .. table.concat(parts, ", ")) end
end

-- Asked when a menu asks for the own atlases (its first command): after a change of the game's language the paths and the
-- hook's tables are written again for the new one.
local function follow_language()
  local now = VRFW.files.game_language()
  if now == language then return end
  language = now
  place_atlases()
  built_for = nil
  apply()
end

local function start()
  read()
  if #DECLS == 0 then
    info("off: no mod redirects a sprite")
    return
  end
  local ok, done, e = pcall(VRFW.hook.apply, HOOK)
  if not (ok and done == true) then
    DECLS = {}
    warn(string.format("detour %s not installed (%s): no sprite is redirected", HOOK, tostring(ok and e or done)))
    return
  end
  language = VRFW.files.game_language()
  place_atlases()
  apply()
  if SWITCHED then
    -- a declaration with a `switch` row follows it: the match setup re-reads the rows, a menu changes one
    VRFW.on("match:start", apply)
    VRFW.on("option:changed", apply)
  end
end

-- The first time a menu asks for the own atlases: one line that lists them.
local function log_handed_out()
  if not handed_out and #ATLASES > 0 then
    handed_out = true
    info(string.format("%d own atlas(es), each loaded by a menu script while a game atlas it serves is loaded: %s",
      #ATLASES, table.concat(ATLASES, ", ")))
  end
end

-- Asks the whole list in one call (a menu asked about 60 times, once per atlas and per game id, 2026-11-23).
local WHOLE_LIST = -2
-- (-3, count, menu): a menu loaded `count` own atlas copies the framework could not hold.
local COPIES = -3
-- (-4, count, menu): the framework took its own reference on `count` more own atlases a menu loaded.
local PINNED = -4
-- (-5, layer, atlas, sprite) -> the own atlas path the sprite is redirected to (the layer's rows first), or false.
local OWN_OF_SPRITE = -5

-- Counts a menu's own copies; warns when the number of such menus reaches 1, 2, 4, 8, ... (one line per doubling).
local function note_copies(count, menu)
  copies.menus = copies.menus + 1
  copies.atlases = copies.atlases + count
  if copies.menus >= copies.warned_at * 2 then
    copies.warned_at = copies.menus
    warn(string.format("own atlases loaded in %d menu(s) without the framework's reference this session (%d copies, "
      .. "the last %d in %s): each copy takes entries of the game's menu texture list; %d held by the framework, %d declared",
      copies.menus, copies.atlases, count, tostring(menu), pinned, #ATLASES))
  end
end

-- Counts the own atlases the framework holds; one line per menu that brought new ones in.
local function note_pinned(count, menu)
  pinned = pinned + count
  info(string.format("own atlases resident by the framework's own reference: %d (%d declared; %d more loaded by %s); "
    .. "later menus load no copy of them", pinned, #ATLASES, count, tostring(menu)))
end

-- Every own atlas as one text: a line per atlas, "<path>\t<game texture id>,<game texture id>,...".
local function whole_list()
  local lines = {}
  for n, own in ipairs(ATLASES) do
    local ids = {}
    for k, id in ipairs(GAME_IDS[own] or {}) do ids[k] = string.format("%d", id) end
    lines[n] = own .. "\t" .. table.concat(ids, ",")
  end
  return table.concat(lines, "\n")
end

function SpriteRedirects.Atlases(i, k, m, n)
  i = math.floor(tonumber(i) or 0)
  if i == OWN_OF_SPRITE then
    local layer, atlas, sprite = tonumber(k), tonumber(m), tonumber(n)
    if not (layer and atlas and sprite) then return false end
    return OWN_OF_LAYER[string.format("%.0f %.0f %.0f", layer, atlas, sprite)]
      or OWN_OF[string.format("%.0f %.0f", atlas, sprite)] or false
  end
  if i == PINNED then
    note_pinned(math.floor(tonumber(k) or 0), m)
    return true
  end
  if i == COPIES then
    note_copies(math.floor(tonumber(k) or 0), m)
    return true
  end
  if i == WHOLE_LIST then
    follow_language()
    log_handed_out()
    return whole_list()
  end
  if i <= 0 then
    log_handed_out()
    return #ATLASES
  end
  k = math.floor(tonumber(k) or 0)
  local ids = ATLASES[i] and GAME_IDS[ATLASES[i]] or {}
  if k < 0 then
    return #ids
  elseif k == 0 then
    return ATLASES[i]
  end
  return ids[k]
end

--- CMND_VRFW_ITEM_ICON_ATLASES(item): the atlases the icon of item `item` is drawn from: the game's sheet of its key
--- and the own atlas a mod redirects its sprite to (nil when none does); nil for an unknown item.
function SpriteRedirects.OfItem(item)
  local sheet, sprite = VRFW.item.icon(VRFW.ids.unsigned(item))
  if sheet == nil then return nil end
  return sheet, OWN_OF[string.format("%.0f %.0f", crc(sheet), crc(sprite))]
end

-- the copy warning counts per game session; the framework's references outlive a reset
VRFW.on("game:reset", function()
  copies.menus, copies.atlases, copies.warned_at = 0, 0, 0
end)

start()
