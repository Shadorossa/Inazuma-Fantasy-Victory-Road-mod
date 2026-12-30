-- vrfw: read_order = "Spirit", budget = 5000000
-- The scripts of the Spirit and Mix slots (docs/plans/mods/victoryroaddeluxe-spirit-port.md); the souls' levels and reel
-- run from Features/Souls/Scripts, right after these.
-- spirit.lua loads the slot, pairing, change and miximax scripts into one VM, since they call each other's tables.
-- The create row's check and the partner bank walk every saved card (thousands of players) in one call: the widest budget.
-- The Spirit and Mix slot scripts share one VM: each script has its own VM, and these call each other's tables
-- (VictoryRoadDeluxe.SpiritSlots, .Pairing, .PartnerLock, .ChangeMode, .Miximax), so they load here in dependency order.
require "spirit_slots"
require "pairing"
require "partner_lock"
require "change_mode"
require "aura_users"
require "miximax"
require "miximax_cleanup"
require "ideal_miximax"
require "partner_gone"
