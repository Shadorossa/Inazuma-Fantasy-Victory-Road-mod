-- lua_patch.scope: used

-- The players the achievements give (`reward_cards`) in VRFW.album_locks (docs/framework/album.md): nobody signs one from
-- the player album before he earns the achievement (docs/framework/achievements.md §2d).
if VRFW.achievement_players == nil then
  local LOCKED = "vrfw_achievement_player_locked"   -- {1} = the player, {2} = the achievement
  local HIDDEN_TITLE = "???"
  local given

  -- The set of the cards the achievements give: fixed after start, so it is asked once.
  local function given_cards()
    if given == nil then
      given = {}
      local cards = VRFW.host.command(VRFW.commands.VRFW_ACHIEVEMENT_CARDS)
      for _, card in ipairs(type(cards) == "table" and cards or {}) do given[card] = true end
    end
    return given
  end

  -- Why `card`, called `name`, cannot be signed yet; nil when no achievement keeps him or one that gives him is earned.
  local function locked(card, name)
    if not given_cards()[VRFW.ids.unsigned(card)] then return nil end
    local title, hidden = VRFW.host.command(VRFW.commands.VRFW_ACHIEVEMENT_CARD_LOCK, card)
    if type(title) ~= "string" then return nil end
    return VRFW.text_fold.fill_template(VRFW.host.text(LOCKED), name, hidden and HIDDEN_TITLE or VRFW.host.text(title))
  end

  --- Internal: The album lock of the players the achievements give.
  VRFW.achievement_players = { locked = locked }
  VRFW.album_locks = VRFW.album_locks or {}
  table.insert(VRFW.album_locks, locked)
end
