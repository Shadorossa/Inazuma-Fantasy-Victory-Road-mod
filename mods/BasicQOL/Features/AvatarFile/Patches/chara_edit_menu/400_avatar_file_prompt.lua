-- Avatar editor: the «Export» entry of the avatar attribute screen's button guide (docs/mods/basicqol.md «Avatar file»).
-- The editor's script sets that guide inline while it opens the screen (retail UpdateOpenRecipeMenuCoroutine), so the
-- entry joins every guide of the script that holds the screen's «Código de avatar» entry. A click sends Select, which the
-- screen's key row (../../menus.toml) turns into the export (../chara_edit_recipe_menu/400_avatar_file.lua).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and VRFW.footer_prompts ~= nil and BasicQOL.avatar_file_prompt == nil then
  local STEM = "chara_edit_menu"
  -- menu_text of the attribute screen guide's «Código de avatar» entry (only that guide holds it)
  local CODE_ENTRY_TEXT = 844041385
  BasicQOL.avatar_file_prompt = true
  VRFW.footer_prompts.add({
    name = "BasicQOL.AvatarFile",
    menu = STEM,
    text = VRFW.crc32("basicqol_avatar_file_export"),
    icon = VRFW.menu_keys.GLYPH_FUNC2,
    command = VRFW.name_ids.CMD_FUNC2,
    order = 100,
    only_with = CODE_ENTRY_TEXT,
  })
  VRFW.footer_prompts.attach_guide(STEM)
end
