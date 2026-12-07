-- Photo bank (docs/framework/photo-bank.md): «Gestión de fotos» opened from here turns its pages
-- (../all/093_photo_bank_turn.lua).
if VRFW.host ~= nil and VRFW.photo_bank_turn ~= nil then
  VRFW.photo_bank_turn.reopen("savedata_management_menu", "WaitExecPhotoManageMenu")
end
