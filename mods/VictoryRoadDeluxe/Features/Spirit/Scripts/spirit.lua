-- The Spirit and Mix slot scripts share one VM: each script has its own VM, and these call each other's tables
-- (VictoryRoadDeluxe.SpiritSlots, .Pairing, .PartnerLock, .ChangeMode, .Miximax), so they load here in dependency order.
require "spirit_slots"
require "pairing"
require "partner_lock"
require "change_mode"
require "miximax"
require "ideal_miximax"
require "partner_gone"
