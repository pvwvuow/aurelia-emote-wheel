-- Battlegrounds (and other chat-ruled places) protect the emote call: an add-on calling
-- PerformEmote/DoEmote there is blocked and the emote does nothing. The real wheel's slots
-- use InsecureActionButtonTemplate (same untainted SecureActionButton_OnClick out of combat,
-- without tainting/protecting the wheel frame in combat), so a click on the icon runs the
-- slot's macro as the player's own macro.
dofile("tests/common.lua")
local W = ns.Wheel
local db = ns.db

local function hasClick(btn, name)
    for _, c in ipairs(btn._clicks or {}) do if c == name then return true end end
    return false
end

-- macro text per slot kind
assert(ns.SlotMacroText({ t = "emote", key = "wave" }) == "/wave", "emote slot macro")
assert(ns.SlotMacroText({ t = "custom", name = "x", cmd = "hello\n/cheer" }) == "/s hello\n/cheer", "custom slot macro")
assert(ns.SlotMacroText({ t = "custom", name = "long", cmd = "/" .. string.rep("a", 260) }) == nil, "over-255 custom slot falls back")
assert(ns.SlotMacroText({ t = "page", page = 2 }) == nil, "page slot has no macro")
assert(ns.SlotMacroText(nil) == nil, "empty slot has no macro")

-- open the wheel: slot 1 of page 1 is an action button for /wave
db.mode = "click"
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen, "wheel open")
local s1 = W.view.slots[1]
assert(s1._template == "InsecureActionButtonTemplate", "real wheel slots use InsecureActionButtonTemplate (no parent protection taint)")
assert(s1:GetAttribute("useOnKeyDown") == false, "useOnKeyDown = false so ActionButtonUseKeyDown=1 does not swallow mouse-up")
assert(hasClick(s1, "LeftButtonUp") and hasClick(s1, "LeftButtonDown"), "registers both left up and down")
assert(hasClick(s1, "RightButtonUp") and hasClick(s1, "RightButtonDown"), "registers both right up and down")
assert(s1:GetAttribute("*type1") == "macro", "any-modifier left click runs a macro")
assert(s1:GetAttribute("*macrotext1") == "/wave", "macro is the slot's emote, got " .. tostring(s1:GetAttribute("*macrotext1")))
assert(s1:GetAttribute("*type2") == nil, "right click runs no macro")

-- PostClick on mouse-down is ignored (no double fire, wheel stays open until mouse-up)
local before = #PERFORMED
s1:_fire("PostClick", "LeftButton", true)
assert(W.isOpen, "mouse-down PostClick does not close the wheel")
assert(#PERFORMED == before, "mouse-down PostClick does not call emote API")

-- clicking the icon (mouse-up): the game runs the macro itself, so the add-on must not also call
-- the (blocked) emote API, and the wheel closes like a normal choice
s1:_fire("PostClick", "LeftButton", false)
assert(not W.isOpen, "closed after choosing")
assert(#PERFORMED == before, "emote API not called on the macro path")
ASSERT_NO_ERRORS("secure click")

-- page change re-points the macros at the new page
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen)
W:SetPage(2)
local first = db.pages[2].slots[1]
assert(W.view.slots[1]:GetAttribute("*macrotext1") == ns.SlotMacroText(first), "macro follows the page")
W:Close()

-- in combat (outside restricted zones) InsecureActionButtonTemplate skips its macro, so a click
-- falls back to the normal emote call (both on the same page and after a mid-combat page change)
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen)
IN_COMBAT = true
before = #PERFORMED
NOW = NOW + 1
W.view.slots[1]:_fire("PostClick", "LeftButton", false)
assert(#PERFORMED == before + 1, "in-combat click falls back to emote call when macro didn't run")
assert(not W.isOpen, "closes after in-combat click")

Aurelia_Binding("WHEEL", "down")
assert(W.isOpen)
local pageBefore = W.pageIndex
W:SetPage(1)
assert(W.pageIndex == pageBefore, "page cannot change in combat (secure macros are baked before the fight)")
before = #PERFORMED
NOW = NOW + 1
W.view.slots[1]:_fire("PostClick", "LeftButton", false)
assert(#PERFORMED == before + 1, "in-combat click falls back to the emote call")
IN_COMBAT = false
ASSERT_NO_ERRORS("combat fallback")

-- editing position disables slot macros so dragging/clicking an icon cannot fire an emote
assert(W:EditPosition(), "entered edit mode")
assert(W.view.slots[1]:GetAttribute("*type1") == nil, "no macro while moving the wheel")
assert(W.view.slots[1]:GetAttribute("*macrotext1") == nil, "no macrotext while moving the wheel")
W:FinishEdit()
Aurelia_Binding("WHEEL", "down")
assert(W.view.slots[1]:GetAttribute("*type1") == "macro", "macro restored after edit mode")
W:Close()
ASSERT_NO_ERRORS("edit mode")

print("t24 ok")
