-- lua_patch.scope: lazy

-- Victory Road Deluxe, Chronicle part: the names the free match list and its class menu share for a pachanga (both menus' patches read them at load).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.FreeMatchPachanga = VictoryRoadDeluxe.FreeMatchPachanga or {}

-- The menu parameter the class menu answers the chosen class in.
VictoryRoadDeluxe.FreeMatchPachanga.CLASS_PARAM = "VictoryRoadDeluxe.FreeMatchPachangaClass"
