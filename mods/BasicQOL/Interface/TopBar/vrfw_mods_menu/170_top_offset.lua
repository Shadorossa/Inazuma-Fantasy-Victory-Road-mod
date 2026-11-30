-- BasicQOL Mods screen: the tab row, tools row and both panes move up under the compact header (value mods_screen.top_offset).
-- A menu VM has no VRFW.files (that is the script host's API): the value comes through the host's config command.
VRFW.mods_screen.set_top_offset(VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, "BasicQOL", "mods_screen.top_offset"))
