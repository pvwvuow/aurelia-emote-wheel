dofile("tests/common.lua")
local W = ns.Wheel
local db = ns.db

local function cursorAt(angleDeg, dist)
  local f = W.frame
  local es = f:GetEffectiveScale()
  local cx, cy = f:GetCenter()
  local a = math.rad(angleDeg)
  CURSOR[1] = (cx + math.cos(a) * dist) * es
  CURSOR[2] = (cy + math.sin(a) * dist) * es
end

-- open in hold mode
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen, "wheel should be open")
for i = 1, 12 do TICK(W.frame, 0.05) end
ASSERT_NO_ERRORS("open")
assert(W.view.progress == 1, "anim finished")

local n = db.pages[1].n
local expectedKeys = {}
for i = 1, n do expectedKeys[i] = db.pages[1].slots[i].key end

local L = db.look
for i = 1, n do
  local ang = 90 - (i - 1) * 360 / n
  cursorAt(ang, L.radius)
  TICK(W.frame)
  assert(W.view.hover == i, "slot " .. i .. " expected, got " .. tostring(W.view.hover))
  cursorAt(ang + 360 / n * 0.45, L.radius)
  TICK(W.frame)
  assert(W.view.hover == i, "edge slot " .. i .. " got " .. tostring(W.view.hover))
end
-- dead zone
cursorAt(0, 5); TICK(W.frame)
assert(W.view.hover == nil, "dead zone should select nothing")

-- release over slot 3 performs the right emote
cursorAt(90 - 2 * 360 / n, L.radius); TICK(W.frame)
NOW = NOW + 1
Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen, "closed after release")
assert(#PERFORMED == 1 and PERFORMED[1][1] == expectedKeys[3]:upper(), "performed " .. tostring(PERFORMED[1] and PERFORMED[1][1]))
print("performed:", PERFORMED[1][1], "target:", tostring(PERFORMED[1][2]))

-- hold mode is strict: a tap opens and closes the wheel again, nothing stays open
NOW = NOW + 1
Aurelia_Binding("WHEEL", "down"); assert(W.isOpen and W.mode == "hold", "down opens")
Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen, "tap does not leave the wheel open")

-- click mode, keepOpen false
db.mode = "click"
NOW = NOW + 1
Aurelia_Binding("WHEEL", "down"); Aurelia_Binding("WHEEL", "up")
assert(W.isOpen, "click mode opens")
for i = 1, 10 do TICK(W.frame, 0.05) end
cursorAt(90, L.radius); TICK(W.frame)
W:OnClick("LeftButton")
assert(not W.isOpen, "closed after click")
assert(#PERFORMED == 2, "second emote performed")

-- keepOpen
db.keepOpen = true
NOW = NOW + 1
CURSOR_HOME()
W:Open("click"); for i = 1, 10 do TICK(W.frame, 0.05) end
cursorAt(90, L.radius); TICK(W.frame)
NOW = NOW + 1
W:OnClick("LeftButton")
assert(W.isOpen, "keepOpen keeps open")
-- mouse wheel pages
local before = W.pageIndex
W:OnWheel(-1)
assert(W.pageIndex == before + 1, "wheel next page")
W:OnWheel(1)
assert(W.pageIndex == before, "wheel prev page")
assert(before == 1, "on the first page")
W:OnWheel(1)
assert(W.pageIndex == 1, "the mouse wheel stops at the first page (no wrap to the last)")
-- right click closes
W:OnClick("RightButton")
assert(not W.isOpen, "right click closes")
db.keepOpen = false
ASSERT_NO_ERRORS("wheel")

-- unavailable emote: huzzah not in client
local e = ns.emoteByKey.huzzah
assert(not e.avail, "huzzah unavailable in this fake client")
local before = #PERFORMED
assert(ns.PerformEmote("huzzah") == false)
assert(#PERFORMED == before)

-- useTarget never
db.useTarget = "never"
NOW = NOW + 5
ns.PerformEmote("wave")
assert(PERFORMED[#PERFORMED][2] == "none", "never aim -> 'none'")

-- cooldown
local c = #PERFORMED
ns.PerformEmote("wave")
assert(#PERFORMED == c, "cooldown blocks")

-- combat off
db.combat = false; IN_COMBAT = true
assert(W:Open("click") == false, "combat blocked")
IN_COMBAT = false; db.combat = true

-- scale 1.6 & fixed position
db.look.scale = 1.6
db.position.mode = "fixed"; db.position.x = 100; db.position.y = -50
W:Open("click")
for i = 1, 10 do TICK(W.frame, 0.05) end
local es = W.frame:GetEffectiveScale()
assert(math.abs(es - 1.6) < 1e-6)
cursorAt(90 - 4 * 360 / n, L.radius); TICK(W.frame)
assert(W.view.hover == 5, "scaled hover " .. tostring(W.view.hover))
W:Close()
db.look.scale = 1; db.position.mode = "cursor"

-- edit position
assert(W:EditPosition() == true)
assert(W.editing)
W:FinishEdit()
assert(not W.isOpen and db.position.mode == "fixed")
print("saved pos", db.position.x, db.position.y)
db.position.mode = "cursor"

-- extremes: radius 320, 16 slots, empty slots
db.look.radius = 320; db.pages[1].n = 16
for r = 1, 3 do W:Open("click"); for i = 1, 10 do TICK(W.frame, 0.05) end; cursorAt(10 * r, 200); TICK(W.frame); W:Close() end
ASSERT_NO_ERRORS("extremes")

-- page jump slot
db.look.radius = 130
db.pages[1].n = 12
db.pages[1].slots[1] = { t = "page", page = 3 }
db.lastPage = 1
W:Open("click"); for i = 1, 10 do TICK(W.frame, 0.05) end
cursorAt(90, 130); TICK(W.frame)
W:OnClick("LeftButton")
assert(W.isOpen and W.pageIndex == 3, "jump to page 3")
W:Close()
-- custom slot
db.pages[3].slots[1] = { t = "custom", name = "GG", icon = "cheer", cmd = "/s gg\n/cheer\nhello" }
W:Open("click"); for i = 1, 10 do TICK(W.frame, 0.05) end
cursorAt(90, 130); TICK(W.frame); W:OnClick("LeftButton")
for _, s in ipairs(SENT) do print("sent:", s) end
ASSERT_NO_ERRORS("custom")
REPORT_UNDEF()
print("T2 OK")
