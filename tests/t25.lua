-- Battlegrounds / arenas / chat lockdown: the game blocks an add-on's own emote call. t24 covered
-- a click on the icon; this covers the other ways the wheel used to call the blocked API (the
-- default "hold" mode releases the key over a slot, a click beside the icon, /aur do and the
-- settings buttons), plus InChatMessagingLockdown, combat in a BG, and UNKNOWN() block events.
dofile("tests/common.lua")
local W, db = ns.Wheel, ns.db
local L = db.look
local function cursorAt(angleDeg, dist)
  local cx, cy = W.frame:GetCenter()
  local a = math.rad(angleDeg)
  CURSOR[1] = cx + math.cos(a) * dist
  CURSOR[2] = cy + math.sin(a) * dist
end
local function settle() for i = 1, 12 do TICK(W.frame, 0.05) end end
local function slotAngle(i, n) return 90 - (i - 1) * 360 / n end
local function wait(t) NOW = NOW + (t or 1) end
local n = db.pages[1].n
local function chatHas(text)
  for _, m in ipairs(CHAT) do if m:find(text, 1, true) then return true end end
  return false
end

local PLACE = { inInstance = false, kind = "none" }
function IsInInstance() return PLACE.inInstance, PLACE.kind end

db.enabled = true
db.feedback = true
db.pages[1].slots[2] = { t = "emote", key = "wave" }

-- 1) outside a battleground nothing changes: releasing the key over a slot does the emote
assert(not ns.EmoteRestricted(), "open world is not restricted")
db.mode = "hold"; wait()
CURSOR_HOME()
Aurelia_Binding("WHEEL", "down"); assert(W.isOpen and W.mode == "hold"); settle()
cursorAt(slotAngle(2, n), L.radius); TICK(W.frame)
local before = #PERFORMED
wait(0.5)
Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen and #PERFORMED == before + 1, "open world: release performs the emote")
ASSERT_NO_ERRORS("open world")

-- 2) in a battleground (out of combat): releasing the key must not call the blocked API; the wheel
-- stays open as a click wheel with the slot lit, and one click on the icon does it (macro)
PLACE.inInstance, PLACE.kind = true, "pvp"
assert(ns.EmoteRestricted(), "battleground is restricted")
wait(5); CHAT = {}
CURSOR_HOME()
Aurelia_Binding("WHEEL", "down"); assert(W.isOpen and W.mode == "hold"); settle()
cursorAt(slotAngle(2, n), L.radius); TICK(W.frame); assert(W.view.hover == 2, "slot 2 is hovered")
before = #PERFORMED
wait(0.5)
Aurelia_Binding("WHEEL", "up")
assert(#PERFORMED == before, "battleground: the blocked emote API is not called on key release")
assert(W.isOpen and W.mode == "click", "battleground: wheel waits for a click on the icon")
assert(W.view.hover == 2, "the chosen slot stays lit")
assert(chatHas("click"), "the player is told what to do")
local s2 = W.view.slots[2]
assert(s2:GetAttribute("*type1") == "macro" and s2:GetAttribute("*macrotext1") == "/wave", "icon runs /wave as a macro")
assert(s2:GetAttribute("useOnKeyDown") == false, "icon fires on mouse-up even when ActionButtonUseKeyDown=1")
-- a click beside the icon (inside the sector) cannot run the macro: still no blocked call, still open
W:OnClick("LeftButton")
assert(#PERFORMED == before and W.isOpen, "click beside the icon does not call the blocked API")
-- the click on the icon itself (down ignored, up closes)
s2:_fire("PostClick", "LeftButton", true)
assert(W.isOpen and #PERFORMED == before, "mouse-down does not close yet")
s2:_fire("PostClick", "LeftButton", false)
assert(not W.isOpen and #PERFORMED == before, "icon click closes; the game ran the macro, not the add-on")
ASSERT_NO_ERRORS("battleground release")

-- 3) in a battleground DURING combat: releasing the key closes the wheel (no modal trap) and explains
IN_COMBAT = true
wait(5); CHAT = {}
CURSOR_HOME()
Aurelia_Binding("WHEEL", "down"); assert(W.isOpen and W.mode == "hold"); settle()
cursorAt(slotAngle(2, n), L.radius); TICK(W.frame); assert(W.view.hover == 2)
before = #PERFORMED
wait(0.5)
Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen, "BG in combat: wheel closes instead of trapping clicks")
assert(#PERFORMED == before, "BG in combat: no blocked API call")
assert(chatHas("combat"), "BG in combat: tells the player to wait until combat ends")
-- clicking an icon directly during combat in a BG does not print a false "-> Wave"
wait(5); CHAT = {}
Aurelia_Binding("WHEEL", "down"); settle()
W.view.slots[2]:_fire("PostClick", "LeftButton", false)
assert(#PERFORMED == before, "BG in combat icon click: no blocked API call")
assert(not chatHas("-> "), "BG in combat icon click: no false confirmation")
assert(chatHas("combat"), "BG in combat icon click: explains combat restriction")
W:Close()
IN_COMBAT = false
ASSERT_NO_ERRORS("battleground combat")

-- 4) a page-jump slot still works on release (no macro, no blocked call involved)
db.pages[1].slots[4] = { t = "page", page = 2 }
wait()
CURSOR_HOME()
Aurelia_Binding("WHEEL", "down"); settle()
cursorAt(slotAngle(4, n), L.radius); TICK(W.frame); assert(W.view.hover == 4)
wait(0.5); Aurelia_Binding("WHEEL", "up")
assert(W.isOpen and W.pageIndex == 2, "page jump works in a battleground")
W:Close(); db.lastPage = 1

-- 5) other callers (/aur do, "Perform now") do not call the blocked API or claim success
wait(5); CHAT = {}
before = #PERFORMED
assert(ns.PerformEmote("wave") == false, "PerformEmote reports that nothing was done")
assert(#PERFORMED == before, "no blocked call from PerformEmote")
assert(chatHas("emote"), "PerformEmote explains why")
assert(not chatHas("-> "), "no false '-> Wave' confirmation")

-- 6) leaving the battleground restores the normal behaviour
PLACE.inInstance, PLACE.kind = false, "none"
assert(not ns.EmoteRestricted(), "restricted only inside the battleground")
wait(1)
assert(ns.PerformEmote("wave") == true and #PERFORMED == before + 1, "emotes work again outside")

-- 7) C_ChatInfo.InChatMessagingLockdown() (M+ keys, raid bosses, etc.) is treated as restricted
C_ChatInfo.InChatMessagingLockdown = function() return true end
assert(ns.EmoteRestricted(), "chat messaging lockdown is restricted")
C_ChatInfo.InChatMessagingLockdown = nil
assert(not ns.EmoteRestricted(), "cleared when chat lockdown ends")

-- 8) a place we did not know about teaches itself from ADDON_ACTION_BLOCKED (including "UNKNOWN()" on 12.x)
FIRE_EVENT("ADDON_ACTION_BLOCKED", "SomeOtherAddon", "C_ChatInfo.PerformEmote")
assert(not ns.EmoteRestricted(), "another add-on's block is not ours")
FIRE_EVENT("ADDON_ACTION_BLOCKED", "Aurelia", "UNKNOWN()")
assert(not ns.EmoteRestricted(), "unrelated UNKNOWN() outside PerformEmote is ignored")
FIRE_EVENT("ADDON_ACTION_BLOCKED", "Aurelia", "C_ChatInfo.PerformEmote")
assert(ns.EmoteRestricted(), "our own named blocked emote call is learned")
FIRE_EVENT("PLAYER_ENTERING_WORLD")
assert(not ns.EmoteRestricted(), "forgotten on the next loading screen")

-- synchronous UNKNOWN() fired while PerformEmote is calling C_ChatInfo.PerformEmote
local origPerform = C_ChatInfo.PerformEmote
C_ChatInfo.PerformEmote = function()
    FIRE_EVENT("ADDON_ACTION_BLOCKED", "Aurelia", "UNKNOWN()")
    return false
end
wait(5); CHAT = {}
assert(ns.PerformEmote("wave") == false, "blocked UNKNOWN() returns false")
assert(ns.EmoteRestricted(), "UNKNOWN() during PerformEmote is learned")
assert(not chatHas("-> "), "no false confirmation when blocked")
C_ChatInfo.PerformEmote = origPerform
FIRE_EVENT("PLAYER_ENTERING_WORLD")
assert(not ns.EmoteRestricted(), "forgotten on the next loading screen")
ASSERT_NO_ERRORS("end")

print("t25 ok")
