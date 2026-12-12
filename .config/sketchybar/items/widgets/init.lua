-- Right items (R to L): each one lands left of the previous
require("items.widgets.battery")
require("items.widgets.wifi")
require("items.widgets.volume")
require("items.widgets.control_center")
require("items.widgets.keyboard")
require("items.widgets.agents")
if require("settings").t3_activity then require("items.widgets.t3_activity") end
require("items.widgets.next_event") -- leftmost: the next meeting, when one is near
