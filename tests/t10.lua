dofile("tests/common.lua")
local W, S, UI = ns.Wheel, ns.Settings, ns.UI
local db = ns.db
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

-- enabled
db.enabled = false
Aurelia_Binding("WHEEL", "down"); assert(not W.isOpen, "disabled: key does nothing")
db.enabled = true

-- hold mode: release over slot performs + closes
db.mode = "hold"; wait()
Aurelia_Binding("WHEEL", "down"); assert(W.isOpen and W.mode == "hold"); settle()
cursorAt(slotAngle(2, n), L.radius); TICK(W.frame)
local before = #PERFORMED
wait(0.5)
Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen and #PERFORMED == before + 1, "hold release performs")
assert(PERFORMED[#PERFORMED][2] == nil, "useTarget auto passes no target")

-- hold mode: letting go over the middle closes without choosing; a tap does not leave it open
wait()
cursorAt(0, 0)
local nbefore = #PERFORMED
Aurelia_Binding("WHEEL", "down"); Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen and #PERFORMED == nbefore, "tap closes, nothing performed")
Aurelia_Binding("WHEEL", "down"); settle()
W:OnClick("RightButton"); assert(not W.isOpen, "right click closes")

-- click mode + keepOpen
db.mode = "click"; db.keepOpen = true; wait()
Aurelia_Binding("WHEEL", "down"); Aurelia_Binding("WHEEL", "up"); assert(W.isOpen); settle()
cursorAt(slotAngle(1, n), L.radius); TICK(W.frame)
W:OnClick("LeftButton"); assert(W.isOpen, "keepOpen keeps it open")
db.keepOpen = false; wait()
W:OnClick("LeftButton"); assert(not W.isOpen, "closes after choosing")

-- useTarget never
db.useTarget = "never"; wait()
assert(ns.PerformEmote("wave")); assert(PERFORMED[#PERFORMED][2] == "none", "never -> none")
db.useTarget = "auto"

-- cooldown
db.cooldown = 1.0; wait(2)
assert(ns.PerformEmote("wave") == true)
wait(0.5); assert(ns.PerformEmote("wave") == false, "cooldown blocks")
wait(0.6); assert(ns.PerformEmote("wave") == true, "cooldown over")
db.cooldown = 0.3

-- feedback
db.feedback = true; wait(); local c0 = #CHAT
ns.PerformEmote("dance"); assert(#CHAT == c0 + 1, "feedback prints")
db.feedback = false; wait(); c0 = #CHAT
ns.PerformEmote("dance"); assert(#CHAT == c0, "no feedback")

-- mouse wheel paging
db.rememberPage = false
assert(W:Open("click")); assert(W.pageIndex == 1)
db.wheelScroll = false; W:OnWheel(-1); assert(W.pageIndex == 1, "wheelScroll off")
db.wheelScroll = true; db.invertScroll = false; W:OnWheel(-1); assert(W.pageIndex == 2, "scroll down -> next")
db.invertScroll = true; W:OnWheel(-1); assert(W.pageIndex == 1, "inverted")
db.invertScroll = false
W:OnWheel(-1); W:Close()
-- rememberPage
assert(W:Open("click")); assert(W.pageIndex == 1, "not remembered"); W:Close()
db.rememberPage = true
assert(W:Open("click")); W:SetPage(3); W:Close()
assert(W:Open("click")); assert(W.pageIndex == 3, "remembered page 3"); W:SetPage(1); W:Close()

-- cancelOutside (cursor mode only)
db.position.mode = "cursor"; db.cancelOutside = true
assert(W:Open("click")); settle()
cursorAt(slotAngle(1, n), L.radius + 400); TICK(W.frame); assert(W.view.hover == nil, "far outside cancels")
db.cancelOutside = false; TICK(W.frame); assert(W.view.hover == 1, "far outside still selects when off")
db.cancelOutside = true; db.position.mode = "center"; TICK(W.frame); assert(W.view.hover == 1, "center mode ignores cancelOutside")
db.position.mode = "cursor"; db.cancelOutside = false
W:Close()

-- combat
db.combat = false; IN_COMBAT = true
assert(W:Open("click") == false, "blocked in combat")
db.combat = true; assert(W:Open("click")); W:Close(); IN_COMBAT = false

-- empty slots
db.pages[1].slots[4] = nil
L.showEmpty = false
assert(W:Open("click")); settle(); cursorAt(slotAngle(4, n), L.radius); TICK(W.frame); assert(W.view.hover == nil, "empty slot skipped")
L.showEmpty = true; W.view:Refresh(); TICK(W.frame); assert(W.view.hover == 4, "empty slot selectable when shown")
L.showEmpty = false; W:Close()

-- page-jump slot in hold mode keeps the wheel open on the new page
db.pages[1].slots[4] = { t = "page", page = 2 }
db.mode = "hold"; db.lastPage = 1; wait()
CURSOR_HOME()
Aurelia_Binding("WHEEL", "down"); settle()
cursorAt(slotAngle(4, n), L.radius); TICK(W.frame); assert(W.view.hover == 4)
wait(0.5); Aurelia_Binding("WHEEL", "up")
assert(W.isOpen and W.pageIndex == 2 and W.mode == "click", "jump keeps wheel open on page 2")
W:Close(); db.mode = "click"; db.lastPage = 1

-- next / prev page bindings
assert(W:Open("click")); local p0 = W.pageIndex
Aurelia_Binding("NEXTPAGE", "down"); assert(W.pageIndex == p0 % #db.pages + 1)
Aurelia_Binding("PREVPAGE", "down"); assert(W.pageIndex == p0)

-- live refresh of an open wheel
L.scale = 1.5; L.opacity = 0.5; ns.Fire("LOOK_CHANGED")
assert(W.frame:GetScale() == 1.5, "open wheel follows scale")
L.scale = 1.0; L.opacity = 1; ns.Fire("LOOK_CHANGED")
-- reduce motion
W:Close(); L.anim = 0.3; L.reduceMotion = true
assert(W:Open("click")); assert(W.view.progress == 1, "no opening animation"); W:Close()
L.reduceMotion = false
assert(W:Open("click")); assert(W.view.progress == 0); W:Close()

-- position modes
for _, m in ipairs({ "cursor", "center", "fixed" }) do db.position.mode = m; assert(W:Open("click")); W:Close() end
db.position.mode = "cursor"

-- settings window: remembers its place, can be centered
S:Open("general")
ns.global.settingsPos = { "TOPLEFT", "TOPLEFT", 40, -60 }
S:RestorePosition()
assert(AureliaSettings._points["TOPLEFT"], "restored")
S:CenterWindow(); assert(ns.global.settingsPos == nil and AureliaSettings._points["CENTER"])
ns.global.settingsPos = { 5, {}, "x" }; S:RestorePosition(); assert(AureliaSettings._points["CENTER"], "garbage position ignored")
ns.global.settingsPos = nil
SlashCmdList["AURELIA"]("center"); assert(AureliaSettings:IsShown())

-- slider steppers move exactly one step
S:SelectTab("appearance")
local sl
for _, f in ipairs(ALL_FRAMES) do if f.label and f.label._text == "Icon size" and f.slider and f:IsVisible() then sl = f end end
assert(sl and sl.plus and sl.minus, "steppers")
local v0 = L.iconSize
sl.plus._scripts.OnClick(sl.plus); assert(L.iconSize == v0 + 2, "plus one step: " .. L.iconSize)
sl.minus._scripts.OnClick(sl.minus); assert(L.iconSize == v0, "minus one step")
-- every tab's shortcuts and every link work
local links = 0
for _, f in ipairs(ALL_FRAMES) do
  if f._kind == "Button" and f.text and f.onClick and not f.bg and not f.icon and not f.line and f:IsVisible() then f._scripts.OnClick(f); links = links + 1 end
end
print("section links clicked", links); assert(links >= 7)
-- theme list complete, each applies
for _, t in ipairs(ns.THEMES) do
  L.colors = ns.CopyTable(t.colors); L.theme = t.key; ns.Fire("LOOK_CHANGED")
end
ASSERT_NO_ERRORS("t10")
print("T10 OK")
