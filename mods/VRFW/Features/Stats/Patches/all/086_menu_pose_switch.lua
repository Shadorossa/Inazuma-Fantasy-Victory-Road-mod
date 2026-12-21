-- lua_patch.scope: menus (hooks CMND_GET_CHARA_MENU_MOTION at load)

-- Menu pose switch (docs/framework/menu-pose.md §5): a menu pose declared with `when_option` shows only while its option
-- row is not 0. Every answer of the menu motion table goes through CMND_VRFW_MENU_POSE_ANSWER, which gives back the
-- game's own pose for a switched-off clip, so the row applies at the next menu that asks (no restart). In the story no
-- menu pose shows: the game's own pose is kept (the SD figure poses stood T-posed there, owner 2026-12-19). Safe at
-- load: the hook only runs inside the menus' own calls.
do
  local TABLE_MOTION = VRFW.commands.GET_CHARA_MENU_MOTION   -- CMND_GET_CHARA_MENU_MOTION(id, column[, personality]) -> motion hash
  local ANSWER = VRFW.commands.VRFW_MENU_POSE_ANSWER         -- CMND_VRFW_MENU_POSE_ANSWER(id, column, motion) -> motion to show
  local IN_STORY = VRFW.commands.IN_STORY                     -- () -> true in the story
  local OWNER = "VRFW.menu_pose_switch"
  local SLOTS = { { menu = true }, {} }                      -- the table is read through funcLuaMenuCommand; funcLuaCommand too, to be safe

  local function answer(nxt, cmd, chara, column, ...)
    local r = table.pack(nxt(cmd, chara, column, ...))
    local motion = r[1]
    if type(motion) ~= "number" or motion == 0 or type(chara) ~= "number" or type(column) ~= "number" then
      return table.unpack(r, 1, r.n)
    end
    -- no menu pose in the story (owner 2026-12-19): the SD figure poses stood T-posed there, so the game's own pose
    -- is kept for every character
    if VRFW.host.command(IN_STORY) == true then
      return table.unpack(r, 1, r.n)
    end
    local ok, shown = VRFW.host.try_command(ANSWER, chara, column, motion)
    if ok and type(shown) == "number" then
      r[1] = shown
    end
    return table.unpack(r, 1, r.n)
  end

  -- hook_command replaces the owner's earlier handler of each command, so a reload of this file never stacks two.
  for _, opts in ipairs(SLOTS) do
    VRFW.host.hook_command(TABLE_MOTION, answer, OWNER, opts)
  end
end
