-- The «Game modes» screen is a framework host: the framework's services for every menu (a menu over a menu scene, the
-- hand-over landing, the face icons) and other files hook its callbacks with VRFW.host.on("victoryroaddeluxe_modes_hub_menu", ...).
VRFW.host.host("victoryroaddeluxe_modes_hub_menu", {functions = {"OnInit", "OnSetupLayer", "OnOpenLayer", "OnChangeFocus",
  "OnDecideFocus", "OnFunction", "OnEnter", "OnBack", "Step"}})
