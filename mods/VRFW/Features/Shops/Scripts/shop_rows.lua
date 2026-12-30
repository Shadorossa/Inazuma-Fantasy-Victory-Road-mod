-- vrfw: order = 820
-- Locked shop rows.

ShopRows = ShopRows or {}

local D = VRFW.declarations
local GameText = VRFW.names

local band = bit32.band
local KEY_RESETS = "VRFW.game_resets"

local info, warn = VRFW.logger("shop_rows")

-- SHOP_INFO_ITEM row layout (stride 0xB8) and SHOP_INFO row fields.
local ROW_STRIDE, ROW_ITEM, ROW_COND, ROW_LINEUP = 0xB8, 0x4, 0x58, 0x60
local SHOP_ROWS, SHOP_COUNT = 0x38, 0x40
local LAYER_INST = 0x110
local ROW_STOCK = VRFW.game.field("ShopRow.Stock")
local MAX_BLOB, MAX_INST = 4096, 64

local KIND_UNKNOWN, KIND_PHASE, KIND_CHRONICLE, KIND_FLAG, KIND_GAME = 0, 1, 2, 3, 4
-- a row lock ([[VRFW.Shop.RowLock]]): a = the text id of its lock text
local KIND_TEXT = 5
-- a row whose `unlock` asks for a match rank: a = the match (its game id), b = the rank Id
local KIND_RANK = 6
local RowLocks = VRFW.shop_row_locks
-- Condition functions the decoder names (crc32 of their names)
local FN_GET_PHASE, FN_CHRONICLE_CLEAR, FN_GLOBAL_BIT, FN_GAME_CLEAR = VRFW.crc32("GetPhase"), VRFW.crc32("GetChronicleClearStatusFlag"), VRFW.crc32("GetGlobalBitFlag"), VRFW.crc32("GetSoccerGameClearFlag")

local DECLARED = {}      -- shop id -> { items = set | nil, keep = { flag … }, key }
local DECLARED_ALL = nil
local shops = {}
local all_rule = nil
local FLAG_TEXT = {}
local HIDE_FLAG = nil    -- crc32 of the framework's hide flag
local LIVE = false
-- some mod declares a [[VRFW.Shop.UnlockAll]]: every row that is no hide reaches the condition hook
local LIFTABLE = false

-- row id -> cond, item -> cond, layer instance -> row id, layer instance -> item
local locked_rows, locked_items, inst_row, inst_item = {}, {}, {}, {}
-- layer instance -> the row it shows is bought once at most (its stock, or its item's max_stack, is 1)
local inst_once = {}
local hits = 0

local rd = VRFW.memory.read

-- After a title return: nothing listed yet, recorded rows are dropped, declared shops apply again.
local seen_epoch = nil
local reset_by_event = false
local row_verdicts, shop_lists = {}, {}
-- The hook's answer for each row in the open menu, by the row's address: { blob, passed, ret }. The game asks every
-- row's condition again many times a second while a shop list shows (181 calls a second, owner log 2026-12-11); the
-- answer of a row with the same condition blob and the same answer of the game is given again without reading the
-- row, its twins' conditions or the locks. Forgotten at every menu opening, purchase and item added, and with the rows
-- (reset_rows).
local answers = {}
-- shop id -> item -> the row an unlock-all switch lists for that item (one row per item, the first the builder asks)
local opened_rows = {}
local SKIP = "ShopRows.Skip"
local skipped_by_item, candidate_items = {}, {}
local shops_replaced = false   -- the shops are CMND_VRFW_SHOP_LOCK_SHOPS's, not the declared ones
local function forget_skips()
  pcall(VRFW.native.table_clear, SKIP)
  skipped_by_item, candidate_items = {}, {}
end
local function reset_rows()
  locked_rows, locked_items, inst_row, inst_item = {}, {}, {}, {}
  row_verdicts, shop_lists, opened_rows, answers = {}, {}, {}, {}
  -- a skipped row can never be listed under the declared shops, whatever the save: the skips outlive the reset
  if shops_replaced then
    forget_skips()
    shops_replaced = false
  end
  shops = {}
  for id, r in pairs(DECLARED) do shops[id] = r end
  all_rule = DECLARED_ALL
end
local function check_reset()
  if reset_by_event then return end
  local ok, e = pcall(VRFW.state.get, KEY_RESETS)
  if not ok then e = nil end
  if e ~= seen_epoch then
    if seen_epoch ~= nil then reset_rows() end
    seen_epoch = e
  end
end
reset_by_event = pcall(VRFW.on, "game:reset", function()
  reset_rows()
  return nil
end)

-- Payload bytes of a compiled condition blob (format: u8 0, u16 LE payload length, payload); nil when not compiled
local function payload_of(blob)
  if rd("u8", blob) ~= 0 then return nil end
  local n = rd("u16", blob + 1) or 0
  if n == 0 or n > MAX_BLOB then return nil end
  -- the bytes in one guarded read (one read per byte when the block is not readable at once)
  local arr = VRFW.memory.read_array("u8", blob + 3, n)
  local ok = arr ~= nil
  if ok and type(arr) == "table" and #arr == n then return arr end
  local p = {}
  for i = 1, n do
    local b = rd("u8", blob + 2 + i)
    if not b then return nil end
    p[i] = b
  end
  return p
end

local function be32(p, i)
  local a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
  if not (a and b and c and d) then return nil end
  return ((a * 256 + b) * 256 + c) * 256 + d
end

-- The payload references `flag` as a hash literal (34 <crc32 big-endian>)
local mentions = VRFW.shop.mentions

-- A literal (32 int / 34 hash, big-endian) at i
local function lit(p, i)
  local t = p[i]
  if t ~= 0x32 and t ~= 0x34 then return nil end
  return be32(p, i + 1)
end

local function token_start(p)
  if #p >= 4 then
    local be = p[1] * 256 + p[2]
    if be > 0 and be + 2 <= #p and (p[4] == 0x35 or p[4] == 0x8F or p[4] == 0x90) then return 4 end
  end
  return 2
end

-- First group whose function is a known gate gives kind, a, b
local function decode(p)
  local i = token_start(p)
  while i <= #p do
    local t = p[i]
    if t == 0x8F or t == 0x90 then
      i = i + 1
    elseif t == 0x35 then
      local f = be32(p, i + 1)
      local nargs = p[i + 7]
      if not f or not nargs then break end
      i = i + 8
      local args, ok = {}, true
      for k = 1, nargs do
        if p[i] ~= 0x28 or p[i + 1] ~= 0x00 or p[i + 2] ~= 0x06 or p[i + 3] ~= 0x02 then ok = false break end
        local v = lit(p, i + 4)
        if not v then ok = false break end
        if k <= 4 then args[k] = v end
        i = i + 9
      end
      if not ok then break end
      local value = lit(p, i)
      if not value then break end
      i = i + 6
      if f == FN_GET_PHASE and nargs == 0 then return { KIND_PHASE, value, 0 } end
      if f == FN_CHRONICLE_CLEAR and nargs == 2 then return { KIND_CHRONICLE, args[1], args[2] } end
      if f == FN_GLOBAL_BIT and nargs == 1 then return { KIND_FLAG, args[1], 0 } end
      if f == FN_GAME_CLEAR and nargs == 2 then return { KIND_GAME, args[1], args[2] } end
    else
      break
    end
  end
  return { KIND_UNKNOWN, 0, 0 }
end

-- The game's own answer for a compiled condition
local function eval(c)
  local ok, r = pcall(VRFW.hook.original, "ShopRows.Condition", c)
  return ok and r ~= nil and r ~= 0 and r ~= false
end

-- Another row of the shop sells `item` with lineup flag 0 and a holding condition (or none)
local function twin_visible(shop, row, item)
  local rows, n = rd("ptr", shop + SHOP_ROWS), rd("u32", shop + SHOP_COUNT)
  if not rows or not n then return false end
  n = math.min(n, 4096)
  -- every row's item and lineup flag in two reads, kept per rows block (one read per row when not readable at once)
  local items, lineups
  local list = shop_lists[rows]
  if list and list.n == n then
    items, lineups = list.items, list.lineups
  elseif n > 0 then
    local a = VRFW.memory.read_array("u32", rows + ROW_ITEM, n, ROW_STRIDE)
    local oki = a ~= nil
    local b = VRFW.memory.read_array("u8", rows + ROW_LINEUP, n, ROW_STRIDE)
    local okl = b ~= nil
    if oki and okl and type(a) == "table" and type(b) == "table" then
      items, lineups = a, b
      shop_lists[rows] = { n = n, items = a, lineups = b }
    end
  end
  for i = 0, n - 1 do
    local r = rows + i * ROW_STRIDE
    local it, lu
    if items then
      it, lu = items[i + 1], lineups[i + 1]
    else
      it = r ~= row and rd("u32", r + ROW_ITEM) or nil
      lu = it == item and rd("u8", r + ROW_LINEUP) or nil
    end
    if r ~= row and it == item and lu == 0 then
      local c = rd("ptr", r + ROW_COND)
      if not c or c == 0 then return true end
      if eval(c) then return true end
    end
  end
  return false
end

-- A row's static verdict: its decoded lock when a progress lock lists it locked (else false), and whether an unlock-all
-- switch may open it (every row but a hide: the framework's hide flag or a lock's kept flags).
local function row_verdict(blob, shop_id, item)
  local rule = shops[shop_id] or all_rule
  if not rule and not LIFTABLE then return false, false end
  local p = payload_of(blob)
  if not p then return false, false end
  if HIDE_FLAG and mentions(p, HIDE_FLAG) then return false, false end
  for _, f in ipairs(rule and rule.keep or {}) do
    if mentions(p, f) then return false, false end
  end
  if not rule or (rule.items and not rule.items[item]) then return false, LIFTABLE end
  return decode(p), LIFTABLE
end

-- True when an unlock-all switch lists `row` for `item`: the first row the builder asks for that item in this shop.
local function first_opened(shop_id, item, row)
  if item == 0 then return true end
  local per = opened_rows[shop_id]
  if not per then
    per = {}
    opened_rows[shop_id] = per
  end
  local first = per[item]
  if first and first ~= row then return false end
  per[item] = row
  return true
end

-- The hook's answer for row `row` (condition `blob`, the game's answer `passed`) of shop `shop` (see row_cond_post)
local function decide(passed, blob, row, shop)
  local row_id = rd("u32", row) or 0
  local item = rd("u32", row and row + ROW_ITEM) or 0
  local shop_id = rd("u32", shop) or 0
  -- the row's static verdict (once per row): a row that can never be listed goes to SKIP
  local v = row and row_verdicts[row]
  if not v or v.blob ~= blob or v.row_id ~= row_id or v.item ~= item or v.shop_id ~= shop_id then
    local cond, lift = false, false
    if row_id ~= 0 then cond, lift = row_verdict(blob, shop_id, item) end
    v = { blob = blob, row_id = row_id, item = item, shop_id = shop_id, cond = cond, lift = lift }
    if row then row_verdicts[row] = v end
  end
  if v.cond or v.lift then
    if item ~= 0 and not candidate_items[item] then
      candidate_items[item] = true
      for _, r in ipairs(skipped_by_item[item] or {}) do pcall(VRFW.native.table_clear, SKIP, r) end
      skipped_by_item[item] = nil
    end
  elseif not v.skipped and (item == 0 or not candidate_items[item]) then
    v.skipped = true
    if pcall(VRFW.native.table_set, SKIP, row_id, 1) and item ~= 0 then
      local l = skipped_by_item[item]
      if not l then l = {}; skipped_by_item[item] = l end
      l[#l + 1] = row_id
    end
  end
  -- a holding condition only clears recorded rows: nothing recorded, nothing to do
  if passed and next(locked_rows) == nil and next(locked_items) == nil then return nil end
  if passed then
    if row_id ~= 0 then
      locked_rows[row_id] = nil
      locked_items[item] = nil
    end
    return nil
  end
  if row_id == 0 then return nil end
  -- an unlock-all switch on: the row is listed and buyable whatever its condition waits for
  local open = v.lift and RowLocks.unlock_all() ~= nil
  if not v.cond and not open then return nil end
  if item ~= 0 and twin_visible(shop, row, item) then return nil end
  if open then
    if not first_opened(shop_id, item, row) then return nil end
    locked_rows[row_id] = nil
    if item ~= 0 then locked_items[item] = nil end
    return { ret = 1 }
  end
  local cond = v.cond
  locked_rows[row_id] = cond
  if item ~= 0 then locked_items[item] = cond end
  hits = hits + 1
  if hits == 1 then
    info(string.format("shop 0x%08X row 0x%08X (item 0x%08X) listed as locked (first hit; %s)", shop_id, row_id, item, (shops[shop_id] or all_rule).key))
  end
  return { ret = 1 }
end

-- EvalCondition of a shop row (r14 = the row, rbx = SHOP_INFO), after the game's answer: decided once per row and
-- menu (answers)
local function row_cond_post(ev)
  check_reset()
  local passed = ev.ret ~= 0 and ev.ret ~= false
  local blob, row = ev.args[1], ev.regs.r14
  local a = row and answers[row]
  if a and a.blob == blob and a.passed == passed then return a.ret end
  local ret = decide(passed, blob, row, ev.regs.rbx)
  if row then answers[row] = { blob = blob, passed = passed, ret = ret } end
  return ret
end

-- List item fill (layerItem, &args, &row): layer instance -> row id
local function row_fill_pre(ev)
  local inst = rd("u32", ev.args[1] and ev.args[1] + LAYER_INST)
  local row = rd("ptr", ev.args[3])
  if inst and row and inst < MAX_INST then
    inst_row[inst] = rd("u32", row) or 0
    inst_item[inst] = rd("u32", row + ROW_ITEM) or 0
    local most = VRFW.shop.max_stack(inst_item[inst]) or (ROW_STOCK and rd("u16", row + ROW_STOCK))
    inst_once[inst] = most == 1
  end
  return nil
end

local function start()
  local schema, why = D.schema("VRFW.Shop.Lock")
  if not schema then
    warn(why .. ": the shops list their rows as the game does")
    return
  end
  local decls, skipped = D.load(schema, warn)
  local okh, h = pcall(D.id_of, "VRFW_ROW_HIDDEN")
  HIDE_FLAG = okh and h or nil
  local n_shops, parts = 0, {}
  local function join(r, d, items)
    -- a second declaration of the shop: item filters join (none = every row), kept flags add up
    r.key = r.key .. "+" .. d.key
    if r.items and items then
      for x in pairs(items) do r.items[x] = true end
    else
      r.items = nil
    end
  end
  for _, d in ipairs(decls) do
    -- the row locks (until earned), the modes without them and the unlock-all switches are read by VRFW.shop_row_locks
    if d.entry == "ShopRowLock" or d.entry == "ShopRowLockOffMode" or d.entry == "ShopUnlockAll" then goto next_decl end
    if d.entry == "ShopLockText" then
      local tid = D.id_of(d.v.text)
      for _, f in ipairs(d.v.flags) do FLAG_TEXT[f] = tid end
      goto next_decl
    end
    if #(d.v.shops or {}) == 0 and not d.v.all_shops then
      warn(string.format("%s: neither `shops` nor `all_shops = true`: left out", d.where or d.key))
      goto next_decl
    end
    local items
    if d.v.items and #d.v.items > 0 then
      items = {}
      for _, x in ipairs(d.v.items) do items[x] = true end
    end
    if d.v.all_shops then
      if not DECLARED_ALL then
        DECLARED_ALL = { key = d.key, keep = {}, items = items }
      else
        join(DECLARED_ALL, d, items)
      end
      for _, f in ipairs(d.v.keep_hidden or {}) do DECLARED_ALL.keep[#DECLARED_ALL.keep + 1] = f end
    end
    for _, id in ipairs(d.v.shops or {}) do
      local r = DECLARED[id]
      if not r then
        r = { key = d.key, keep = {}, items = items }
        DECLARED[id] = r
        n_shops = n_shops + 1
      else
        join(r, d, items)
      end
      for _, f in ipairs(d.v.keep_hidden or {}) do r.keep[#r.keep + 1] = f end
    end
    parts[#parts + 1] = string.format("%s (%s%s)", d.key, d.v.all_shops and "all shops" or string.format("%d shop(s)", #d.v.shops),
      items and string.format(", %d item(s)", #d.v.items) or "")
    ::next_decl::
  end
  for id, r in pairs(DECLARED) do shops[id] = r end
  all_rule = DECLARED_ALL
  local row_locks = RowLocks.any()
  if row_locks then parts[#parts + 1] = string.format("%d row lock(s) until earned, the rows that ask for a match rank", #RowLocks.rules()) end
  LIFTABLE = RowLocks.unlock_all_declared()
  if LIFTABLE then parts[#parts + 1] = "every requirement skipped while an unlock-all switch is on" end
  if n_shops == 0 and not DECLARED_ALL and not row_locks and not LIFTABLE then
    if #decls > 0 or (skipped or 0) > 0 then
      info(string.format("off: %d declaration(s) (%d left out by `when`), no shop: the shops list their rows as the game does", #decls, skipped or 0))
    else
      info("off: no mod declares locked shop rows: the shops list their rows as the game does")
    end
    return
  end
  local okc, rc, ec = pcall(VRFW.hook.apply, "ShopRows.Condition")
  local okf, rf, ef = pcall(VRFW.hook.apply, "ShopRows.Fill")
  LIVE = okc and rc == true and okf and rf == true
  if LIVE then
    info(string.format("on: rows with an unmet progress condition listed as locked in %s: %s",
      DECLARED_ALL and "every shop" or string.format("%d shop(s)", n_shops), table.concat(parts, ", ")))
  else
    warn(string.format("detours not installed (condition: %s, fill: %s): the shops list their rows as the game does",
      tostring(okc and (rc == true and "ok" or ec) or rc), tostring(okf and (rf == true and "ok" or ef) or rf)))
  end
end

-- CMND_VRFW_SHOP_LOCK_SHOPS(ids...) -> live
function ShopRows.Shops(...)
  check_reset()
  local ids = {}
  for _, v in ipairs({ ... }) do
    v = tonumber(v)
    if v and v ~= 0 then ids[#ids + 1] = band(v, 0xFFFFFFFF) end
  end
  if #ids > 0 then
    shops = {}
    all_rule = nil
    row_verdicts, answers = {}, {}
    forget_skips()
    shops_replaced = true
    for _, id in ipairs(ids) do shops[id] = DECLARED[id] or { key = "CMND_VRFW_SHOP_LOCK_SHOPS", keep = {}, items = nil } end
    info(string.format("CMND_VRFW_SHOP_LOCK_SHOPS: %d shop(s) until the title (live %s)", #ids, tostring(LIVE)))
  end
  return LIVE
end

-- The lock of a row selling `item` in shop `shop`: its unmet progress condition (recorded when the game listed it), else a
-- row lock that holds now ({ KIND_TEXT, text id, 0 }), else nil.
local function lock_of(recorded, shop, item)
  if recorded then return recorded end
  if not LIVE or shop == 0 or item == 0 then return nil end
  if shop then
    shop = band(shop, 0xFFFFFFFF)
    local text = RowLocks.locked(shop, item)
    if text then return { KIND_TEXT, text, 0 } end
  end
  local game, rank = RowLocks.missing_rank(shop, item)
  return game and { KIND_RANK, game, rank } or nil
end

-- CMND_VRFW_SHOP_LOCKED(inst[, shop]) -> locked, row_id, kind, a, b, item
function ShopRows.Locked(inst, shop)
  check_reset()
  inst = tonumber(inst) or -1
  local i = math.floor(inst)
  local listed = inst >= 0 and inst < MAX_INST
  local row = listed and (inst_row[i] or 0) or 0
  local item = listed and inst_item[i] or 0
  local c = row ~= 0 and lock_of(locked_rows[row], tonumber(shop), item) or nil
  local k = c or { 0, 0, 0 }
  return c ~= nil, row, k[1], k[2], k[3], item
end

-- CMND_VRFW_SHOP_ONCE(inst) -> true when the row the instance shows sells one copy at most
function ShopRows.Once(inst)
  inst = tonumber(inst)
  return inst ~= nil and inst_once[math.floor(inst)] == true
end

-- CMND_VRFW_SHOP_LOCKED_ITEM(item[, shop]) -> locked, kind, a, b (without a shop: the match rank a row of any shop waits for)
function ShopRows.LockedItem(item, shop)
  check_reset()
  item = tonumber(item) or 0
  if item ~= 0 then item = band(item, 0xFFFFFFFF) end
  local c = item ~= 0 and lock_of(locked_items[item], tonumber(shop), item) or nil
  local k = c or { 0, 0, 0 }
  return c ~= nil, k[1], k[2], k[3]
end

-- CMND_VRFW_SHOP_LOCK_ON(shop id) -> whether rows of this shop are listed as locked
function ShopRows.On(shop)
  check_reset()
  shop = tonumber(shop) or 0
  if shop ~= 0 then shop = band(shop, 0xFFFFFFFF) end
  return LIVE and (shops[shop] ~= nil or all_rule ~= nil or RowLocks.covers(shop))
end

-- CMND_VRFW_SHOP_LOCK_MARK_OWNED() -> how many lockable items and moves the save owns were new in the earned record
-- (the save check «Revisar errores», docs/framework/save-check.md)
function ShopRows.MarkOwned()
  if #RowLocks.rules() == 0 then return 0 end
  return RowLocks.mark_owned()
end

local Id = VRFW.ids
local u32 = Id.unsigned

-- Games, pieces and chapters as text ids (the prebuilt table `shop_sources`, built in Rust from the game tables), read
-- once on the first locked row that is named
local SOURCES = nil
local function sources()
  if SOURCES then return SOURCES end
  local t0 = VRFW.now_ms()
  local S = VRFW.prebuilt("shop_sources")
  SOURCES = S
  local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
  info(string.format("sources: %d game(s), %d Chronicle piece(s) with games, %d chapter(s), read in %d ms",
    count(S.game), count(S.piece), count(S.chapter), math.floor(VRFW.now_ms() - t0)))
  return S
end

-- A game text in a language (English when that language has no such file), kept per file and language
local TEXTS = {}
-- The text file of the series' names (chara_series_config name_text).
local SERIES_TEXT_FILE = "chara_add_info_text"
-- The game texts every source name is read from, and the names of the shops and series (ShopRows.Text, .Match).
local SOURCE_TEXT_FILES = { "soccer_game_title", "team_text", "quest_title_text", "shop_text", SERIES_TEXT_FILE }

-- The rows of game text file `file` in `lang` (English when that language has no such file), read once.
local function text_table(file, lang)
  local key = file .. "/" .. lang
  local t = TEXTS[key]
  if t == nil then
    local ok, rows = pcall(VRFW.files.text_rows, "data/common/text/" .. lang .. "/" .. file .. ".cfg.bin")
    if (not ok or type(rows) ~= "table") and lang ~= "en" then
      ok, rows = pcall(VRFW.files.text_rows, "data/common/text/en/" .. file .. ".cfg.bin")
    end
    t = (ok and type(rows) == "table") and rows or {}
    TEXTS[key] = t
  end
  return t
end

local function text_of(file, lang, id)
  if not id or id == 0 then return nil end
  local r = text_table(file, lang)[id]
  local s = r and r[0]
  if type(s) ~= "string" then return nil end
  s = s:gsub("\n", " "):gsub("\n", " ")
  if s == "" then return nil end
  return s
end

local function game_title(S, g, lang)
  local e = S.game[g]
  return e and text_of("soccer_game_title", lang, e.title) or nil
end

local function game_team(S, g, d, lang)
  local e = S.game[g]
  if not e then return nil end
  local team = e.teams[tonumber(d) or -1] or e.teams[2] or e.teams[1] or e.first
  return text_of("team_text", lang, S.team[team]) or nil
end

local SOURCE_CACHE = {}

function ShopRows.Source(kind, a, b, code)
  kind, a, b = tonumber(kind) or 0, u32(a), tonumber(b) or 0  -- the rank of a KIND_RANK is the menu's own: it writes it
  local lang = GameText.language(code)
  local ck = string.format("%d/%d/%d/%s", kind, a, b, lang)
  local c = SOURCE_CACHE[ck]
  if c then return c[1], c[2], c[3], c[4] end
  local form, name, number, text = "later", nil, 0, 0
  local ok, err = pcall(function()
    if kind == KIND_TEXT then
      form, text = "text", a
    elseif kind == KIND_FLAG then
      if FLAG_TEXT[a] then form, text = "text", FLAG_TEXT[a] end
    elseif kind == KIND_PHASE then
      local ch = math.floor(a / 10000)
      if ch >= 1 then
        form, number = "chapter", ch
        name = text_of("quest_title_text", lang, sources().chapter[ch])
      end
    elseif kind == KIND_CHRONICLE then
      local S = sources()
      local list = S.piece[a] or {}
      for _, g in ipairs(list) do
        name = game_title(S, g, lang)
        if name then form = "match" break end
      end
      if not name and list[1] then
        name = game_team(S, list[1], b, lang)
        if name then form = "beat_chronicle" end
      end
      if not name then form = "chronicle" end
    elseif kind == KIND_RANK then
      local S = sources()
      name = game_title(S, a, lang) or game_team(S, a, b, lang)
      if name then form = "rank" end
    elseif kind == KIND_GAME then
      local S = sources()
      name = game_title(S, a, lang)
      if name then
        form = "match"
      else
        name = game_team(S, a, b, lang)
        if name then form = "beat" end
      end
    end
  end)
  if not ok then
    warn("source: " .. tostring(err))
    form, name, number, text = "later", nil, 0, 0
  end
  SOURCE_CACHE[ck] = { form, name or "", number, text }
  return form, name or "", number, text
end

-- The name in `lang` of the saga whose route holds game `g`: the series of the route's tab ([defaults.game_series] is in
-- tab order); nil for a game no route of the game's own sagas holds.
local function game_saga(S, g, lang)
  local tab = tonumber(S.tab[g])
  local series = tab ~= nil and VRFW.character.game_series()[tab + 1] or nil
  if series == nil then return nil end
  for _, s in ipairs(VRFW.catalogue.series()) do
    if s.ty == series.type then
      local name = text_of(SERIES_TEXT_FILE, lang, s.name_text)
      if name then return name end
    end
  end
  return nil
end

--- The names of Chronicle match `game` at `difficulty` in the game's language `code`: { team, title, saga, crest }, "" for
--- what it has none of; `crest` = the rival's crest key (for VRFW.how_to_get, docs/framework/how-to-get.md).
function ShopRows.Match(game, difficulty, code)
  local S, lang = sources(), GameText.language(code)
  local e = S.game[game] or { teams = {} }
  return { team = game_team(S, game, difficulty, lang) or "", title = game_title(S, game, lang) or "",
    saga = game_saga(S, game, lang) or "",
    crest = VRFW.catalogue.emblem_key(VRFW.catalogue.match_team_crest(e.teams[difficulty] or e.first or 0)) or "" }
end

--- Text `id` of game text file `file` in the game's language `code`; "" when there is none.
function ShopRows.Text(file, id, code)
  return text_of(file, GameText.language(code), id) or ""
end

--- The match (its game id) and the rank Id the row of shop `shop` selling `item` still waits for; nil for none.
function ShopRows.MissingRank(shop, item)
  return RowLocks.missing_rank(shop, item)
end

-- The bytes a table's condition cell starts with before its payload.
local CONDITION_HEADER = 3

--- What the row of shop `shop` selling `item` asks for, from its condition cell `cell` (base64, "" = none): { locked, needs },
--- `needs` = { kind, a, b } or nil; nil for a row the framework hides. A row is `locked` when that is sure: a row lock, a match
--- rank, or a Chronicle match not won; what the game alone can tell (a chapter, a flag) is only named.
function ShopRows.RowState(shop, item, cell)
  check_reset()
  local own = lock_of(nil, shop, item)
  if own ~= nil then return { locked = true, needs = own } end
  if cell == "" then return { locked = false } end
  local payload = { table.unpack(VRFW.shop.base64_bytes(cell), CONDITION_HEADER + 1) }
  if mentions(payload, D.id_of("VRFW_ROW_HIDDEN")) then return nil end
  local needs = decode(payload)
  local kind, won = needs[1], nil
  if kind == KIND_CHRONICLE then
    won = VRFW.call_script("Chronicle.PieceCleared", needs[2], needs[3])
  elseif kind == KIND_GAME then
    won = VRFW.call_script("Chronicle.GameCleared", needs[2], needs[3])
  end
  if won == true or kind == KIND_UNKNOWN or (kind == KIND_FLAG and FLAG_TEXT[needs[2]] == nil) then return { locked = false } end
  return { locked = kind == KIND_CHRONICLE, needs = needs }
end

start()

-- The script load (off the game thread) reads the sources and the game language's texts, so the shop's first locked
-- row, and the window «How to get it», read no team table and no text file on the game thread (404 ms, 2026-11-23).
local function warm_sources()
  sources()
  local ok, lang = pcall(VRFW.files.game_language)
  if not ok or type(lang) ~= "string" or lang == "" then return end
  for _, file in ipairs(SOURCE_TEXT_FILES) do text_table(file, lang) end
end

local warmed, unread = pcall(warm_sources)
if not warmed then warn("sources not read at the load: " .. tostring(unread)) end

if LIVE then
  VRFW.on("hook:ShopRows.Condition:post", row_cond_post)
  -- the kept answers go when what decides them may have changed: a menu that opens (progress, the unlock-all setting),
  -- a purchase or an item added to the bag (a twin row's holding condition, an earned row) in the shop itself
  local function forget_answers()
    answers = {}
    return nil
  end
  VRFW.on("menu:open:post", forget_answers)
  VRFW.on("shop:purchase:post", forget_answers)
  VRFW.on("item:added:post", forget_answers)
  VRFW.on("hook:ShopRows.Fill", row_fill_pre)
end

-- The first load of a slot without an earned record: what the save already owns counts as earned (once).
-- At the game's load of the slot (save:loaded) and at the slot load that follows it (the players' lists are held then).
if RowLocks.any() then
  local function seed(slot)
    local ok, why = pcall(RowLocks.seed_owned, slot)
    if not ok then warn("earned record seed: " .. tostring(why)) end
    return nil
  end
  VRFW.on("save:loaded", function() return seed(nil) end)
  VRFW.on("save:slot_load", function(ev)
    RowLocks.forget_wins()
    if ev and ev.after_load == true then return seed(tonumber(ev.slot)) end
    return nil
  end)
  -- a menu that opens may follow a won match: the won sources of the rows are read again
  VRFW.on("menu:open:post", function()
    RowLocks.forget_wins()
    return nil
  end)
end
