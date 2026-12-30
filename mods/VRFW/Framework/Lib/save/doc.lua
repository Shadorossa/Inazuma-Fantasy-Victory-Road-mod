-- Save documents: a text kept per save slot (or "global", or a game mode's folder "mode:<Mode>"), with backups. Call: in a handler (not while the script loads).
--- Library: save slot text documents and their stores.

local Doc = {}

local stores = {}

--- Internal: True when the save slots are ready.
function Doc.ready()
  local ok, r = pcall(VRFW.slots.ready)
  return ok and r == true
end

--- VRFW.save.doc.slot(): the active save slot (1 when none). Call: in a handler (not while the script loads).
function Doc.slot()
  local ok, s = pcall(VRFW.slots.active)
  s = ok and tonumber(s) or nil
  if not s or s == 0 then return 1 end
  return s
end

--- VRFW.save.doc.read_text(name[, scope]): the text kept under `name` (scope: a slot, "global" or "mode:<Mode>"). Returns the text, nil when none, or nil and the error. Call: in a handler (not while the script loads).
function Doc.read_text(name, scope)
  local ok, text, why = pcall(VRFW.save.blob, name, scope)
  if not ok then return nil, tostring(text) end
  return text, why
end

--- VRFW.save.doc.print(name[, scope]): the fingerprint of the text kept under `name`, { size, crc } (crc = VRFW.crc32 of the text), read without bringing the text into the script; any write changes it. Returns the fingerprint, nil when there is no text, or nil and the error. Call: in a handler (not while the script loads).
function Doc.print(name, scope)
  local ok, size, crc, why = pcall(VRFW.save.blob_print, name, scope)
  if not ok then return nil, tostring(size) end
  if size == nil then return nil, why end
  return { size = size, crc = crc }
end

--- VRFW.save.doc.write_text(name, text[, scope]): keeps text under `name`. Returns true and where it went, or false and the error. Needs the `save` permission. Call: in a handler (not while the script loads).
function Doc.write_text(name, text, scope)
  local ok, written, where = pcall(VRFW.save.blob_write, name, text, scope)
  if not ok then return false, tostring(written) end
  return written and true or false, where
end

--- VRFW.save.doc.keep_old(name, version[, scope]): keeps a copy of document `name` before migrating it from format `version` (`<stem>.v<version>.<ext>` beside it, written once, never replaced). Returns true and where (nil = no document), or false and the error. Call: in a handler (not while the script loads).
function Doc.keep_old(name, version, scope)
  local ok, kept, where = pcall(VRFW.save.blob_keep_old, name, version, scope)
  if not ok then return false, tostring(kept) end
  return kept == true, where
end

--- VRFW.save.doc.set_aside(name[, scope]): takes a document and its backups out of use. Returns true, or false and the error. Call: in a handler (not while the script loads).
function Doc.set_aside(name, scope)
  local ok, done, where = pcall(VRFW.save.blob_aside, name, scope)
  if not ok then return false, tostring(done) end
  return done == true, where
end

--- VRFW.save.doc.from_older(name, older[, scope, card_of]): makes document `name` once from its older file: older = { file, format, version } (format: one of VRFW.save.older_store; version: the number its kept copy is named with), card_of as VRFW.save.older_store takes it. The older file is kept as a copy (`<stem>.v<version>.<ext>`) and set aside. Returns the document text; nil when there is no older file; nil and why when the document was not made (the older file stays), plus true when the older file is damaged. Call: in a handler (not while the script loads).
function Doc.from_older(name, older, scope, card_of)
  local file = older.file
  local bytes, why = Doc.read_text(file, scope)
  if bytes == nil then
    if why then return nil, "the older " .. file .. " cannot be read (" .. tostring(why) .. ")" end
    return nil
  end
  local ok, text, bad = pcall(VRFW.save.older_store, older.format, bytes, card_of or function() return nil end)
  if not ok then return nil, "the older " .. file .. " was not read: " .. tostring(text) end
  if not text then return nil, "the older " .. file .. " is unusable: " .. tostring(bad), true end
  local written, where = Doc.write_text(name, text, scope)
  if not written then return nil, name .. " not written: " .. tostring(where) end
  local kept, copy = Doc.keep_old(file, older.version, scope)
  if not kept then
    VRFW.warn(string.format("%s: no copy of the older %s kept (%s): it stays where it is", name, file, tostring(copy)))
  else
    local aside, at = Doc.set_aside(file, scope)
    if not aside then VRFW.warn(string.format("%s: the older %s stays where it is: %s", name, file, tostring(at))) end
  end
  VRFW.log(string.format("%s: made from the older %s (a copy of it is kept)", name, file))
  return text
end

local Store = {}
Store.__index = Store

local function scope_of(self, slot)
  if self.global then return self.fixed end
  return slot
end

--- Logs an error with the tag of this store.
function Store:log_error(...)
  VRFW.error(self.tag .. ":", ...)
end

--- Logs a warning with the tag of this store.
function Store:log_warn(...)
  VRFW.warn(self.tag .. ":", ...)
end

--- A new document for `slot`.
function Store:new_doc(slot)
  if self.opts.default then return self.opts.default(slot) end
  return { version = self.opts.version }
end

--- Sets the file aside and logs `why`; answers where it went, or why it stayed.
function Store:aside(why, slot)
  local _, note = Doc.set_aside(self.name, scope_of(self, slot))
  self:log_error(string.format("%s%s: %s; set aside: %s", self.global and "" or ("slot " .. tostring(slot) .. ": "),
    self.name, tostring(why), tostring(note)))
  return note
end

--- could not be read: the file stays as it is, a new document meanwhile (said once until it reads)
function Store:unread(why, slot)
  self.waiting = self.global and "global" or slot
  if not self.said_unread then
    self.said_unread = true
    self:log_error(string.format("%s%s: could not be read (%s): left as it is and not written over until it reads",
      self.global and "" or ("slot " .. tostring(slot) .. ": "), self.name, tostring(why)))
  end
  return self:new_doc(slot), "unreadable"
end

--- unusable: set aside (or left there with aside = false), a new document
function Store:reject(why, slot)
  if self.opts.aside == false then
    self:log_warn(string.format("%s%s: %s; left as it is, a new document used", self.global and "" or ("slot " .. tostring(slot) .. ": "),
      self.name, tostring(why)))
  else
    self:aside(why, slot)
  end
  return self:new_doc(slot), "bad"
end

-- A store keyed by card id (opts.card_keys) migrates its old format only once the active slot's cards are in memory:
-- before, a handle names no card of that slot.
local function cards_ready()
  local ok, ready = pcall(VRFW.character.card_ids_ready)
  return ok and ready == true
end

--- Runs the migration of document `j` (read from `text`) of `slot`: document, "migrated"; or the result of reject /
--- wait. A card-keyed store keeps the old file beside it first (`<stem>.v<N>.<ext>`, once) and writes the migrated
--- document at once, so its handle keys are read against the cards of this load only.
function Store:migrate(j, slot)
  local from = j.version
  if self.opts.card_keys then
    if not cards_ready() then return self:new_doc(slot), "waiting" end
    local kept, where = Doc.keep_old(self.name, tonumber(from) or 0, scope_of(self, slot))
    if not kept then
      self:log_error(string.format("%s%s: version %s not migrated: the old file could not be kept (%s)",
        self.global and "" or ("slot " .. tostring(slot) .. ": "), self.name, tostring(from), tostring(where)))
      return self:new_doc(slot), "waiting"
    end
  end
  local okm, m, merr = pcall(self.opts.migrate, j, slot)
  if not okm then return self:reject(m, slot) end
  if m == nil and merr == "waiting" then return self:new_doc(slot), "waiting" end
  if type(m) ~= "table" then return self:reject(merr or ("version " .. tostring(from) .. " cannot be migrated"), slot) end
  return m, "migrated"
end

--- Gives back the orphans a card-keyed store keeps under a handle that names its card for the save's whole life (a
--- personal avatar's: VRFW.save.card_keys.fixed): `opts.orphans(doc)` lists the document's pairs, `{ map, orphans[,
--- convert] }` or `{ list = ids, orphans = words }`. Run at every read, so an orphan a migration could not resolve
--- then comes back once the framework names its card (the read answers "migrated" then). Answers how many moved.
function Store:reclaim(doc)
  if not (self.opts.card_keys and self.opts.orphans) or not cards_ready() then return 0 end
  local Keys = VRFW.save.card_keys
  local fixed = Keys.fixed()
  if next(fixed) == nil then return 0 end
  local ok, spots = pcall(self.opts.orphans, doc)
  if not ok or type(spots) ~= "table" then
    if not ok then self:log_warn("orphans not read: " .. tostring(spots)) end
    return 0
  end
  local moved = 0
  for _, spot in ipairs(spots) do
    if spot.list ~= nil then
      moved = moved + Keys.reclaim_list(spot.list, spot.orphans, fixed)
    else
      moved = moved + Keys.reclaim(spot[1], spot[2], fixed, spot[3])
    end
  end
  return moved
end

--- Reads the document of `slot`: document, "ok" / "new" / "migrated" / "bad" / "waiting" (a card-keyed store whose
--- migration waits for the slot's cards: a new document, never cached nor written) / "unreadable" (the file is there and
--- could not be read, or the save engine does not answer yet: the same, read again at the next use; never set aside, since
--- nothing says it is damaged).
--- `read` (optional): the answer of VRFW.save.blob already asked ({ ok, text, why }). A third value on "ok": the text
--- the document was decoded from.
function Store:load(slot, read)
  if not self.global then slot = slot or Doc.slot() end
  local ok, text, why
  if read ~= nil then ok, text, why = read[1], read[2], read[3] else ok, text, why = pcall(VRFW.save.blob, self.name, scope_of(self, slot)) end
  if not ok or (text == nil and why ~= nil) then return self:unread(ok and why or text, slot) end
  if self.said_unread then self.said_unread, self.waiting = nil, nil end
  if (text == nil or text == "") and self.opts.older then
    local older_why
    text, older_why = Doc.from_older(self.name, self.opts.older, scope_of(self, slot))
    if older_why then self:log_warn(older_why) end
  end
  if text == nil or text == "" then return self:new_doc(slot), "new" end
  if self.opts.text then
    local okd, d, derr = pcall(self.opts.decode, text, slot)
    if not okd then return self:reject(d, slot) end
    if d == nil then return self:reject(derr or "unusable", slot) end
    return d, "ok", text
  end
  local okj, j, jerr = pcall(VRFW.json.decode, text)
  if not okj then return self:reject(j, slot) end
  if type(j) ~= "table" then return self:reject(j == nil and ("bad JSON: " .. tostring(jerr)) or "not an object", slot) end
  local state = "ok"
  local want = self.opts.version
  if want ~= nil and tonumber(j.version) ~= want then
    if not self.opts.migrate then return self:reject("version " .. tostring(j.version) .. " (expected " .. tostring(want) .. ")", slot) end
    j, state = self:migrate(j, slot)
    if state ~= "migrated" then return j, state end
  end
  if self.opts.decode then
    local okd, d, derr = pcall(self.opts.decode, j, slot)
    if not okd then return self:reject(d, slot) end
    if d == nil then return self:reject(derr or "unusable", slot) end
    j = d
  end
  -- orphans given back change the file as a migration does: "migrated", written at once by the caller
  local reclaimed = self:reclaim(j)
  if reclaimed > 0 then
    VRFW.log(string.format("%s: %s%s: %d orphan entr(y/ies) given back to their card (a personal avatar)", self.tag,
      self.global and "" or ("slot " .. tostring(slot) .. ": "), self.name, reclaimed))
    state = "migrated"
  end
  return j, state, state == "ok" and text or nil
end

--- The text form of `doc`.
function Store:text_of(doc, slot)
  local v = doc
  if self.opts.encode then v = self.opts.encode(doc, slot) end
  if type(v) == "string" then return v end
  return VRFW.json.encode(v, self.opts.pretty == true)
end

--- Writes `doc` to `slot` (staged unless `now`): true, where, staged; false, why.
function Store:write(doc, slot, now)
  if not self.global then slot = slot or Doc.slot() end
  -- a file whose migration waits for the slot's cards, or that could not be read, is never replaced by the new document
  -- used meanwhile
  if self.waiting ~= nil and self.waiting == (self.global and "global" or slot) then
    return false, self.name .. (self.said_unread and ": it could not be read" or ": its migration waits for the slot's cards")
  end
  -- a store whose owner refuses writes for now (a game mode's folder of a later build: VRFW.save.mode)
  local refused = self.opts.refuse and self.opts.refuse()
  if refused then return false, self.name .. ": " .. tostring(refused) end
  -- the locked slot (the untouched original save) needs no case here: the save engine keeps its blobs in memory for the session
  local ok, text = pcall(self.text_of, self, doc, slot)
  if not ok then return false, "cannot encode: " .. tostring(text) end
  self.text = nil
  if self.opts.stage and not now and not self.global and Doc.ready() then
    local oks, staged, where = pcall(VRFW.save.blob_stage, self.name, text, slot)
    if oks and staged then
      self.text = text
      return true, where, true
    end
    self:log_warn("stage failed (" .. tostring(oks and where or staged) .. "): written now")
  end
  local okw, written, where = pcall(VRFW.save.blob_write, self.name, text, scope_of(self, slot))
  if not okw then return false, tostring(written) end
  if written == true then self.text = text end
  return written == true, where, false
end

local event_seen = nil

local function check_events()
  local ok, seq = pcall(VRFW.slots.event_seq)
  if not ok or type(seq) ~= "number" then return end
  if event_seen == nil or seq == event_seen then
    event_seen = seq
    return
  end
  for n = math.max(event_seen + 1, seq - 63), seq do
    local okk, kind, a, b = pcall(VRFW.slots.event, n)
    local slot = nil
    if okk and (kind == "switched" or kind == "deleted" or kind == "new_game" or kind == "reset") then slot = a end
    if okk and kind == "copied" then slot = b end
    if slot ~= nil then
      for _, s in ipairs(stores) do
        if not s.global and s.key == slot then s:forget() end
      end
    end
  end
  event_seen = seq
end

--- The document of `slot`, read once: document, key.
function Store:get(slot)
  if not self.global then check_events() end
  local key = self.global and "global" or (slot or Doc.slot())
  local read = nil
  if self.doc ~= nil and self.key == key then
    if not self.recheck then return self.doc, key end
    -- a slot load of a store that keeps its document (opts.keep_unchanged): the file the load holds is the text the
    -- kept document was read from or last written as, so the document is that file already and is not decoded again
    self.recheck = false
    read = { pcall(VRFW.save.blob, self.name, scope_of(self, key ~= "global" and key or nil)) }
    if read[1] and self.text ~= nil and read[2] == self.text then return self.doc, key end
    self.doc, self.key, self.state, self.text = nil, nil, nil, nil
  end
  -- a file waiting for the slot's cards is read again only once they are in memory, one that could not be read at each use
  if self.waiting == key and not self.said_unread and not cards_ready() then return self:new_doc(key ~= "global" and key or nil), key end
  local doc, state, text = self:load(key ~= "global" and key or nil, read)
  if state == "waiting" or state == "unreadable" then
    self.waiting = key
    return doc, key
  end
  self.waiting = nil
  if state == "migrated" and self.opts.card_keys then
    local ok, where = self:write(doc, key ~= "global" and key or nil, true)
    if not ok then self:log_warn(string.format("%s: migrated document not written yet (%s)", self.name, tostring(where))) end
  end
  self.doc, self.key, self.state, self.text = doc, key, state, text
  if self.opts.loaded then self.opts.loaded(doc, key, state) end
  return doc, key
end

--- Keeps `doc` as the document of `slot` and writes it.
function Store:put(doc, slot, now)
  local key = self.global and "global" or (slot or Doc.slot())
  -- a file that waits or could not be read keeps its document: this one is not kept in its place either
  if self.waiting ~= key then self.doc, self.key = doc, key end
  return self:write(doc, key ~= "global" and key or nil, now)
end

--- Drops the kept document.
function Store:forget()
  self.doc, self.key, self.state, self.waiting, self.said_unread, self.text, self.recheck = nil, nil, nil, nil, nil, nil, false
end

--- True while the document of `slot` (the active one when nil) waits for the slot's cards to be migrated, or could not be
--- read.
function Store:is_waiting(slot)
  local key = self.global and "global" or (slot or Doc.slot())
  return self.waiting ~= nil and self.waiting == key
end

--- VRFW.save.doc.new(name, opts): a store for document `name`; opts gives its version, codec and scope, `older = { file, format, version }` when it is made once from an older file (VRFW.save.doc.from_older), `keep_unchanged = true` for a store whose every change of its document goes through put (a slot load then keeps the decoded document when the slot's file is the text it was read from or last written as), and `card_keys = true` for a store keyed by card id whose migration reads the slot's cards, with `orphans = function(doc)` naming where it keeps its orphans so each read gives back those a personal avatar now names (docs/framework/card-id.md). Call: at load or in a handler.
function Doc.new(name, opts)
  opts = opts or {}
  -- a store of no slot: "global", or a game mode's folder ("mode:<Mode>", VRFW.save.mode)
  local fixed = (opts.scope == "global" or VRFW.save.mode.is_scope(opts.scope)) and opts.scope or nil
  local self = setmetatable({ name = name, opts = opts, global = fixed ~= nil, fixed = fixed, tag = opts.log or name }, Store)
  stores[#stores + 1] = self
  return self
end

--- Internal: drops the kept documents of the stores of scope `scope` (a game mode's folder taken out of use).
function Doc.forget_scope(scope)
  for _, s in ipairs(stores) do
    if s.fixed == scope then s:forget() end
  end
end

-- a slot the game loads from its file: the cached documents are read again (writes staged and not saved are gone)
local function forget_slot_documents()
  for _, s in ipairs(stores) do
    if not s.global then s:forget() end
  end
  return nil
end

pcall(VRFW.on, "save:slot_load", function(ev)
  if ev and ev.after_load then return nil end
  for _, s in ipairs(stores) do
    if not s.global then
      if s.opts.keep_unchanged and s.doc ~= nil and s.text ~= nil then s.recheck = true else s:forget() end
    end
  end
  return nil
end)

-- a game reset: the cached documents are read again (the stage keeps what a reset that keeps the game in memory
-- staged, and drops it on a reset that leaves the session: docs/framework/save-slots.md §2.3)
pcall(VRFW.on, "game:reset", forget_slot_documents)

return Doc
