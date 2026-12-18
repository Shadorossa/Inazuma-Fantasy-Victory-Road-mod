-- version_label (VRFW base feature): the title screen's version label reads "ver.7.2.1  VRFW 0.4.0f".
-- This handler sets the A.B.C numbers; the suffix ("f", "-beta1") is a sprite on its own quad, placed at pack time
-- (vrfw art title-word, lua-hosts.md §6.1): nothing to draw here, and a version without a suffix gets no quad.

-- The retail commands with no CMND_ name, as the framework names them once (002_commands.lua).
local Cmd = VRFW.commands
local VL = {
  VERSION = VRFW.commands.VRFW_VERSION,   -- CMND_VRFW_VERSION () -> mod.toml `version` ("0.4.0f": the numbers are read)
  WORD_LAYER = VRFW.crc32("vrfw_title_word"),  -- the word layer of mods/VRFW/Features/MenuEngine/Menus/title_version.toml
  PRIM_INDEX = VRFW.commands.SEARCH_PRIM_INDEX, -- (layer, instance, primitive) -> its index
  PRIM_NUMBER = Cmd.PRIM_VALUE,            -- (layer, instance, index, number)
  -- the A.B.C number primitives of title02_04_version (and _ps), A first, as title_menu_2's OnOpenLayer fills them
  -- from the game version getter (3113844068); the word layer copies that object, so it has the same primitives,
  -- each widened at pack time to the digits of its part (vrfw art title-word, lua-hosts.md §6.1)
  PARTS_PRIMS = { 3038734324, 3256375138, 1527842520 },
  parts = nil,                             -- {major, minor, patch} once read; false = no framework version
}

local function VL_Parts()
  if VL.parts == nil then
    local v = VRFW.host.command(VL.VERSION)
    local major, minor, patch = string.match(type(v) == "string" and v or "", "^%s*(%d+)%.(%d+)%.(%d+)")
    VL.parts = major ~= nil and { tonumber(major), tonumber(minor), tonumber(patch) } or false
  end
  return VL.parts
end

if VRFW.host ~= nil and type(OnOpenLayer) == "function" then
  VRFW.host.on("title_menu_2", "OnOpenLayer", {
    id = "menu_engine.version_label", phase = "after",
    fn = function(_, layer, instance)
      if layer ~= VL.WORD_LAYER then
        return
      end
      local parts = VL_Parts()
      if not parts then
        return
      end
      instance = instance or 0
      for k, prim in ipairs(VL.PARTS_PRIMS) do
        local index = VRFW.host.menu_command(VL.PRIM_INDEX, layer, instance, prim)
        if type(index) == "number" and index >= 0 then
          VRFW.host.menu_command(VL.PRIM_NUMBER, layer, instance, index, parts[k])
        end
      end
    end,
  })
end
