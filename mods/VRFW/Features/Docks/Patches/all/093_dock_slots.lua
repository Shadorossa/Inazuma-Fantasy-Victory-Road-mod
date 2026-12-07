-- lua_patch.scope: lazy
-- VRFW dock slots: the numbered slots of one player across the team docks, slot N = dock N, one per appearance of him in
-- the dock (docs/framework/team-loadout.md section 6c). It holds only numbers and texts: which docks hold the player, which docks share the same value, and how
-- the slots fall into pages. The team loadout reads the docks and their records; a screen draws the slots. No engine
-- call anywhere.
if VRFW.dock_slots == nil then
  local D = {}
  --- Advanced: The dock slot helpers (pure functions).
  VRFW.dock_slots = D

  local function count(list, value)
    local n = 0
    for _, v in ipairs(list or {}) do
      if v == value then
        n = n + 1
      end
    end
    return n
  end

  --- Advanced: The team slots of player `handle` in the docks of `teams` ({ { key, number, handles } }), from the lowest
  --- number: { { number, appearance, key } }, one per time the dock lists him (appearance k = the k-th time). A team
  --- without a whole number >= 1 is no dock and is left out; a number listed twice keeps its first team.
  function D.of_player(teams, handle)
    local out, seen = {}, {}
    for _, team in ipairs(teams or {}) do
      local n = type(team) == "table" and tonumber(team.number) or nil
      local times = n ~= nil and count(team.handles, handle) or 0
      if n ~= nil and n >= 1 and n == math.floor(n) and not seen[n] and times > 0 then
        seen[n] = true
        for k = 1, times do
          out[#out + 1] = { number = n, appearance = k, key = team.key }
        end
      end
    end
    table.sort(out, function(a, b)
      if a.number ~= b.number then return a.number < b.number end
      return a.appearance < b.appearance
    end)
    return out
  end

  --- Advanced: For each slot of `values` ({ [number] = text }, nil or "" = no value) the slots that hold the very same
  --- text, from the lowest, itself included: { [number] = { n, ... } }. A slot without a value gets none.
  function D.shared(values)
    local groups, out = {}, {}
    for n, text in pairs(values or {}) do
      if type(text) == "string" and text ~= "" then
        local group = groups[text] or {}
        groups[text] = group
        group[#group + 1] = n
      end
    end
    for _, group in pairs(groups) do
      table.sort(group)
      for _, n in ipairs(group) do
        out[n] = group
      end
    end
    return out
  end

  --- Advanced: How many pages `count` slots take at `per_page` a page (at least one page).
  function D.pages(count, per_page)
    per_page = math.max(1, math.floor(per_page or 1))
    return math.max(1, math.ceil(math.max(0, math.floor(count or 0)) / per_page))
  end

  --- Advanced: The page (from 1) slot `number` (from 1) is on at `per_page` a page.
  function D.page_of(number, per_page)
    per_page = math.max(1, math.floor(per_page or 1))
    return math.floor((math.max(1, math.floor(number or 1)) - 1) / per_page) + 1
  end

  --- Advanced: The first and last slot number of page `page` (from 1) of `count` slots at `per_page` a page; the last is
  --- below the first on a page past the slots.
  function D.page_range(page, per_page, count)
    per_page = math.max(1, math.floor(per_page or 1))
    local first = (math.max(1, math.floor(page or 1)) - 1) * per_page + 1
    return first, math.min(first + per_page - 1, math.max(0, math.floor(count or 0)))
  end
end
