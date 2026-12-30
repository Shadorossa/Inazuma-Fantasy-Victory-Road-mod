-- lua_patch.scope: lazy
-- VRFW.shop_lock_text: what a shop row waits for, as a sentence in the game's language: the name of a locked row and the
-- line of a shop in the window «How to get it» (docs/framework/shop-locks.md). Defines functions only: no engine call at load
-- time.
if VRFW.shop_lock_text == nil then
  local M = {}
  --- Advanced: Namespace of the sentences of the shop locks: phrase(kind, a, b).
  VRFW.shop_lock_text = M

  local TEXT = "vrfw_shop_lock_"
  -- The forms of CMND_VRFW_SHOP_LOCK_SOURCE whose text names a match or a rival.
  local NAMED = {match = true, beat = true, beat_chronicle = true}
  local phrases = {}         -- "kind:a:b" -> sentence

  -- Text `id` of the game; nil when it is missing.
  local function text(id)
    local s = VRFW.host.command(VRFW.commands.TEXT_GET, id)
    return type(s) == "string" and s ~= "" and s or nil
  end

  local function fill(name, ...)
    local s = text(VRFW.crc32(TEXT .. name))
    return s ~= nil and VRFW.text_fold.fill_template(s, ...) or nil
  end

  --- Advanced: The sentence of a row's requirement (`kind`, `a`, `b` of CMND_VRFW_SHOP_LOCKED). Call only from a callback.
  function M.phrase(kind, a, b)
    local key = tostring(kind) .. ":" .. tostring(a) .. ":" .. tostring(b)
    if phrases[key] ~= nil then
      return phrases[key]
    end
    local language = VRFW.host.command(VRFW.commands.GET_LANGUAGE_CODE)
    local form, name, number, id = VRFW.host.command(VRFW.commands.VRFW_SHOP_LOCK_SOURCE, kind or 0, a or 0, b or 0, language or -1)
    local named, s = type(name) == "string" and name ~= "", nil
    if form == "text" then
      s = text(id)
    elseif form == "chapter" then
      s = named and fill("chapter_title", number, name) or fill("chapter", number)
    elseif NAMED[form] and named then
      s = fill(form, number, name)
    elseif form == "rank" and named then
      s = fill("rank", VRFW.match_rank.label(b), name)
    elseif form == "chronicle" then
      s = fill("chronicle")
    end
    s = s or fill("later") or "???"
    phrases[key] = s
    return s
  end
end
