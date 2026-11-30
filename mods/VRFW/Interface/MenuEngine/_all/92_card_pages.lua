-- lua_patch.scope: lazy
-- VRFW card pages: the paging of a row of cards shown a few at a time (`< card | card | card >`), for any number of cards.
-- It holds only numbers: which page is shown, which card of it has the focus and where a move or a page turn leads.
-- Cards may come in groups: each group starts a page of its own (a group longer than a page takes several). Cards next
-- to each other in a group may share one place of the row as a column (a stack, top to bottom in card order); a page
-- holds `page_size` places and at most `card_limit` cards. The screen draws the cards (the «Game modes» scene:
-- docs/framework/modes-hub.md). No engine call anywhere.
if VRFW.card_pages == nil then
  local K = {}
  --- Internal: metatable index of the card pages.
  K.__index = K
  --- Advanced: Class of the card pages.
  VRFW.card_pages = K

  --- Advanced: The paging of rows of `page_size` places (at least 1), empty until `open`. `card_limit` (default and at
  --- least `page_size`) caps the cards of one page, the stacked ones included; `stack_limit` (default `card_limit`)
  --- caps the stacked cards of one page (a longer column is cut there, a second column goes to the next page when it
  --- would pass it), so a screen with a fixed set of stacked card instances never runs out of them.
  function K.new(page_size, card_limit, stack_limit)
    local p = setmetatable({}, K)
    p.page_size = math.max(1, math.floor(page_size))
    p.card_limit = math.max(p.page_size, math.floor(card_limit or p.page_size))
    p.stack_limit = math.max(1, math.min(p.card_limit, math.floor(stack_limit or p.card_limit)))
    p.count, p.focus = 0, 0
    p.starts, p.groups = {}, {}
    p.slots, p.first_slot = {}, {}
    return p
  end

  -- the places of cards `first` .. `last` - 1 (one group): each run of cards with the same stack key is one place, a card
  -- with no key a place alone; a run longer than a page's stacked cards is cut there
  local function Places(p, first, last, stacks)
    local out, card = {}, first
    while card < last do
      local key, size = stacks ~= nil and stacks[card + 1] or nil, 1
      local stacked = key ~= nil and key ~= ""
      if stacked then
        while card + size < last and size < p.stack_limit and stacks[card + size + 1] == key do
          size = size + 1
        end
      end
      out[#out + 1] = {first = card, size = size, stacked = stacked}
      card = card + size
    end
    return out
  end

  -- the first card, the group and the first place of every page: groups of `sizes` cards, each from a new page (nil =
  -- one group of all); a page is full at `page_size` places or `card_limit` cards
  local function Lay(p, sizes, stacks)
    p.starts, p.groups, p.slots, p.first_slot = {}, {}, {}, {}
    local first = 0
    for group, size in ipairs(sizes or {p.count}) do
      local last = first + math.max(0, math.floor(size))
      local places, k = Places(p, first, last, stacks), 1
      while k <= #places do
        local page = #p.starts + 1
        p.starts[page], p.groups[page], p.first_slot[page] = places[k].first, group - 1, #p.slots + 1
        local taken, cards, stacked = 0, 0, 0
        local function Fits(place)
          return cards + place.size <= p.card_limit and (not place.stacked or stacked + place.size <= p.stack_limit)
        end
        while k <= #places and taken < p.page_size and (taken == 0 or Fits(places[k])) do
          p.slots[#p.slots + 1] = places[k]
          stacked = stacked + (places[k].stacked and places[k].size or 0)
          taken, cards, k = taken + 1, cards + places[k].size, k + 1
        end
      end
      first = last
    end
    p.starts[#p.starts + 1] = first   -- the end of the last page
    p.first_slot[#p.starts] = #p.slots + 1
  end

  --- Advanced: Sets `count` cards with card `item` (0-based) focused; an item past the ends takes the nearest card.
  --- `sizes` (optional) splits the cards into groups of those sizes, in order; each group starts a page.
  --- `stacks` (optional) gives each card (1-based, in order) a stack key: cards next to each other in a group with the
  --- same key ("" or nil = none) share one place of the row, top to bottom.
  function K:open(count, item, sizes, stacks)
    self.count = math.max(0, math.floor(count))
    self.focus = math.max(0, math.min(self.count - 1, math.floor(item or 0)))
    Lay(self, sizes, stacks)
  end

  -- the place (index into the places) that holds card `item`, or nil
  local function SlotOf(p, item)
    for s, slot in ipairs(p.slots) do
      if item >= slot.first and item < slot.first + slot.size then
        return s
      end
    end
    return nil
  end

  --- Advanced: The number of places of `page` (0-based, default: the shown page).
  function K:places(page)
    page = page or self:page()
    local first, after = self.first_slot[page + 1], self.first_slot[page + 2]
    return (first ~= nil and after ~= nil) and after - first or 0
  end

  --- Advanced: Where card `item` (0-based, default: the focused one) is on its page: its place (0-based, from the left),
  --- its row in that place (0-based, from the top), how many cards the place stacks (1 for a card alone) and whether
  --- the place is a column (a card with a stack key: true even for a column of one).
  function K:spot(item)
    item = item or self.focus
    local s = SlotOf(self, item)
    if s == nil then
      return 0, 0, 1, false
    end
    local slot = self.slots[s]
    return s - self.first_slot[self:page_of(item) + 1], item - slot.first, slot.size, slot.stacked == true
  end

  --- Advanced: The number of pages (0 without cards).
  function K:pages()
    return #self.starts - 1
  end

  --- Advanced: The focused card (0-based).
  function K:item()
    return self.focus
  end

  --- Advanced: The page (0-based) that holds card `item`.
  function K:page_of(item)
    for page = #self.starts - 1, 1, -1 do
      if item >= self.starts[page] then
        return page - 1
      end
    end
    return 0
  end

  --- Advanced: The shown page (0-based).
  function K:page()
    return self:page_of(self.focus)
  end

  --- Advanced: The group (0-based) of `page` (default: the shown page).
  function K:group(page)
    return self.groups[(page or self:page()) + 1] or 0
  end

  --- Advanced: The first page (0-based) of group `group`, or nil when it has no card.
  function K:first_page_of(group)
    for page, g in ipairs(self.groups) do
      if g == group then
        return page - 1
      end
    end
    return nil
  end

  --- Advanced: The place of the focused card in its page (0-based, from the left).
  function K:place()
    return self.focus - (self.starts[self:page() + 1] or 0)
  end

  --- Advanced: The first card of `page` (0-based) and how many cards the page holds (the last page may hold fewer).
  function K:cards_of(page)
    local first, after = self.starts[page + 1], self.starts[page + 2]
    if first == nil or after == nil then
      return page * self.page_size, 0
    end
    return first, after - first
  end

  --- Advanced: The page `direction` (1 = next, -1 = previous) away from the shown one; the last page leads to the first.
  function K:page_near(direction)
    return (self:page() + (direction < 0 and -1 or 1)) % self:pages()
  end

  --- Advanced: Moves the focus one card to the right (1) or to the left (-1). Past the last card of the page it goes to the
  --- next page's first card, past the first one to the previous page's last card; the ends lead to each other.
  --- Answers nil when no other card exists, else true when the page changed and false when it did not.
  function K:move(direction)
    if self.count <= 1 then
      return nil
    end
    local page = self:page()
    self.focus = (self.focus + (direction < 0 and -1 or 1)) % self.count
    return self:page() ~= page
  end

  --- Advanced: The first card (0-based) of group `group` (default: the shown page's group) and how many cards it has.
  function K:group_cards(group)
    group = group or self:group()
    local first, count = nil, 0
    for page, g in ipairs(self.groups) do
      if g == group then
        local start, size = self:cards_of(page - 1)
        first, count = first or start, count + size
      end
    end
    return first or 0, count
  end

  -- the focused place's slot and the first and last slots of its group (nil when the focus is on no slot)
  local function GroupSlots(p)
    local first, count = p:group_cards()
    local s = SlotOf(p, p.focus)
    if s == nil then
      return nil
    end
    local low, high = s, s
    while low > 1 and p.slots[low - 1].first >= first do
      low = low - 1
    end
    while high < #p.slots and p.slots[high + 1].first < first + count do
      high = high + 1
    end
    return s, low, high, count
  end

  --- Advanced: True when the focus is on its group's last place (`direction` 1) or first place (-1), so a move that way
  --- leaves the group; a group of one place is at both ends.
  function K:group_edge(direction)
    local s, low, high = GroupSlots(self)
    if s == nil then
      return false
    end
    return s == (direction < 0 and low or high)
  end

  --- Advanced: Moves the focus one place to the right (1) or to the left (-1) inside the shown page's group only: past
  --- the group's last place it goes to the group's first one, and the other way round; into a stack it goes to the same
  --- row (or the stack's last one). Answers nil when the group has no other place, else true when the page changed and
  --- false when it did not.
  function K:move_in_group(direction)
    local s, low, high, count = GroupSlots(self)
    if s == nil or count <= 1 then
      return nil
    end
    if low == high then
      return nil
    end
    local page, row = self:page(), self.focus - self.slots[s].first
    local to = self.slots[low + (s - low + (direction < 0 and -1 or 1)) % (high - low + 1)]
    self.focus = to.first + math.min(row, to.size - 1)
    return self:page() ~= page
  end

  --- Advanced: Moves the focus one row down (1) or up (-1) inside the focused card's stack, stopping at its ends.
  --- Answers nil when the card is alone in its place, else true when it moved and false at an end.
  function K:move_in_stack(direction)
    local _, row, rows = self:spot()
    if rows <= 1 then
      return nil
    end
    local to = row + (direction < 0 and -1 or 1)
    if to < 0 or to >= rows then
      return false
    end
    self.focus = self.focus + to - row
    return true
  end

  --- Advanced: Shows `page` (0-based), the focus on `place` of it (or on its last card). Answers false when it is no page.
  function K:show(page, place)
    local first, size = self:cards_of(page)
    if size == 0 then
      return false
    end
    self.focus = first + math.max(0, math.min(place or 0, size - 1))
    return true
  end

  --- Advanced: Turns to the next (1) or the previous (-1) page, the focus on the same place (or on the page's last card).
  --- Answers false when there is only one page.
  function K:turn(direction)
    if self:pages() <= 1 then
      return false
    end
    return self:show(self:page_near(direction), self:place())
  end

  --- Advanced: The distance of card `place` (0-based) from the centre of a page that shows `size` cards `pitch` apart.
  function K.centred(place, size, pitch)
    return (place - (size - 1) / 2) * pitch
  end
end
