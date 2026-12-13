-- Secure overlay (OPie/Charades pattern): pre-armed SecureActionButtonTemplate
-- buttons over the icons, shown in combat by a SecureHandler snippet on the
-- wheel key, so an icon click fires its emote macro mid-combat in a
-- battleground where PerformEmote and InsecureActionButtonTemplate cannot.
dofile("tests/common.lua")
local W = ns.Wheel
local db = ns.db

-- overlay exists, hidden, with baked macros for the current page
assert(W.secureWheel, "secure overlay created")
assert(W.secureWheel._template == "SecureHandlerBaseTemplate", "overlay is a secure handler frame")
assert(not W.secureWheel:IsShown(), "overlay hidden while wheel closed")
local b1 = W.secureSlots[1]
assert(b1._template == "SecureActionButtonTemplate", "secure slot template")
assert(b1:GetAttribute("*type1") == "macro", "secure slot runs a macro")
assert(b1:GetAttribute("*macrotext1") == "/wave", "secure slot macro baked out of combat")
assert(b1:GetAttribute("useOnKeyDown") == false, "secure slot fires on mouse-up")
local wrapped = false
for _, w in ipairs(WRAPPED_SCRIPTS) do if w.frame == b1 and w.script == "PostClick" then wrapped = true end end
assert(wrapped, "secure slot hides overlay from a PostClick wrap, after its macro")
assert(type(W.secureToggle:GetAttribute("_onclick")) == "string", "toggle has show/hide snippet")
assert(W.secureToggle:GetFrameRef("wheel") == W.secureWheel, "toggle snippet can reach overlay")
-- regression: snippet mouse position must come from a protected frame, never
-- UIParent (restricted handles cannot call GetMousePosition on non-protected
-- frames; that error aborted the click and the wheel key did nothing)
assert(W.secureAnchor and W.secureAnchor._template == "SecureHandlerBaseTemplate", "secure anchor is protected")
assert(W.secureToggle:GetFrameRef("ui") == W.secureAnchor, "snippet ui ref is the protected anchor, not UIParent")

-- wheel key is routed through the secure toggle when bound
SetBinding("G", "AURELIA_WHEEL")
W:InstallSecureBindings()
assert(OVERRIDE_BINDINGS["G"] and OVERRIDE_BINDINGS["G"].button == "AureliaSecureToggle",
    "wheel key override-clicks the secure toggle")

-- opening out of combat arms the overlay; closing disarms it
db.mode = "click"
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen and W:SecureArmed(), "overlay armed while wheel open")
W:Close()
assert(not W:SecureArmed(), "overlay disarmed after close")

-- in combat in a restricted place: icon click on the secure overlay is
-- bookkeeping only (the game ran the macro), no blocked API call, wheel closes
ns.emoteBlocked = true
db.mode = "hold"
W:SyncSecure()
assert(W.secureToggle:GetAttribute("aurStayOnUp") == true, "restricted place keeps overlay up on key release")
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen)
IN_COMBAT = true
W.secureWheel:Show() -- what the toggle snippet does in combat
W.view.hover = 1
W:Release()
assert(W.isOpen, "hold release in combat battleground keeps wheel open for the icon click")
local before = #PERFORMED
b1:_fire("PostClick", "LeftButton", false)
assert(#PERFORMED == before, "secure macro path does not call the blocked emote API")
assert(not W.isOpen, "wheel closes after secure icon click")
IN_COMBAT = false
ns.emoteBlocked = nil
W:SyncSecure()

-- pages cannot change in combat, open or closed
Aurelia_Binding("WHEEL", "down")
local pageBefore = W.pageIndex
IN_COMBAT = true
W:SetPage(pageBefore == 1 and 2 or 1)
assert(W.pageIndex == pageBefore, "SetPage blocked in combat")
W:ChangePage(1)
assert(W.pageIndex == pageBefore, "ChangePage blocked in combat")
IN_COMBAT = false
W:Close()
ASSERT_NO_ERRORS("secure overlay")

print("t26 ok")
