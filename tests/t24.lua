-- Battlegrounds (and other chat-ruled places) protect the emote call: an add-on calling
-- PerformEmote/DoEmote there is blocked and the emote does nothing. The real wheel's slots
-- are secure buttons, so a click on the icon runs the slot's macro as the player's own
-- macro, which the game allows there.
dofile("tests/common.lua")
local W = ns.Wheel
local db = ns.db

-- macro text per slot kind
assert(ns.SlotMacroText({ t = "emote", key = "wave" }) == "/wave", "emote slot macro")
assert(ns.SlotMacroText({ t = "custom", name = "x", cmd = "hello\n/cheer" }) == "/s hello\n/cheer", "custom slot macro")
assert(ns.SlotMacroText({ t = "page", page = 2 }) == nil, "page slot has no macro")
assert(ns.SlotMacroText(nil) == nil, "empty slot has no macro")

-- open the wheel: slot 1 of page 1 is a secure macro button for /wave
db.mode = "click"
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen, "wheel open")
local s1 = W.view.slots[1]
assert(s1._template == "InsecureActionButtonTemplate", "real wheel slots are secure buttons")
assert(s1:GetAttribute("*type1") == "macro", "left click runs a macro")
assert(s1:GetAttribute("*macrotext1") == "/wave", "macro is the slot's emote, got " .. tostring(s1:GetAttribute("*macrotext1")))
assert(s1:GetAttribute("*type2") == nil, "right click runs no macro")

-- clicking the icon: the game runs the macro itself, so the add-on must not also call the
-- (blocked) emote API, and the wheel closes like a normal choice
local before = #PERFORMED
s1:_fire("PostClick", "LeftButton")
assert(not W.isOpen, "closed after choosing")
assert(#PERFORMED == before, "emote API not called on the secure path")
ASSERT_NO_ERRORS("secure click")

-- page change re-points the macros at the new page
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen)
W:SetPage(2)
local first = db.pages[2].slots[1]
assert(W.view.slots[1]:GetAttribute("*macrotext1") == ns.SlotMacroText(first), "macro follows the page")
W:Close()

-- in combat the macros cannot be re-pointed; a click then falls back to the normal path
-- instead of running the previous page's macro bookkeeping
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen)
IN_COMBAT = true
W:SetPage(1)
assert(W.view.slots[1].macroFor ~= db.pages[1].slots[1], "macro not re-pointed in combat")
before = #PERFORMED
NOW = NOW + 1
W.view.slots[1]:_fire("PostClick", "LeftButton")
assert(#PERFORMED == before + 1, "stale macro falls back to the emote call")
IN_COMBAT = false
ASSERT_NO_ERRORS("combat fallback")

print("t24 ok")
