-- Avatar editor: the «Save as player» entry of the avatar attribute screen's button guide
-- (docs/mods/victoryroaddeluxe-avatar-players.md). The editor's script sets that guide while it opens the screen, so the
-- entry joins every guide of the script that holds the screen's «Código de avatar» entry.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VRFW.host ~= nil and VRFW.footer_prompts ~= nil and VictoryRoadDeluxe.avatar_player_prompt == nil then
  VictoryRoadDeluxe.avatar_player_prompt = true
  VRFW.footer_prompts.add({
    name = "VictoryRoadDeluxe.AvatarPlayer",
    menu = "chara_edit_menu",
    text = VRFW.crc32("victoryroaddeluxe_avatar_player_save"),
    icon = VRFW.menu_keys.GLYPH_FUNC1,
    command = VRFW.name_ids.CMD_FUNC1,
    order = 90,
    only_with = VRFW.name_ids.AVATAR_CODE_PROMPT,
  })
  VRFW.footer_prompts.attach_guide("chara_edit_menu")
end
