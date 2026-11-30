-- The skill board screen is a framework host: other files hook its callbacks with VRFW.host.on("victoryroaddeluxe_skill_board_menu", ...).
VRFW.host.host("victoryroaddeluxe_skill_board_menu", {functions = {"OnInit", "OnSetupLayer", "OnOpenLayer", "OnChangeFocus",
  "OnDecideFocus", "OnFunction", "OnBack", "Step"}})
