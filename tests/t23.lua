-- the mouse wheel stops at the first and the last page instead of going round; the page keys still go round
dofile("tests/common.lua")
local W, db = ns.Wheel, ns.db
local sounds = 0
local play = ns.PlaySound
ns.PlaySound = function(what, ...) if what == "page" then sounds = sounds + 1 end return play(what, ...) end
db.rememberPage = false; db.wheelScroll = true; db.invertScroll = false
local n = #db.pages
assert(n >= 3, "default profile has several pages: " .. n)
assert(W:Open("click")); assert(W.pageIndex == 1)

-- up on the first page: stays, no page sound
sounds = 0
for _ = 1, 5 do W:OnWheel(1) end
assert(W.pageIndex == 1, "first page: wheel up stays on 1, got " .. W.pageIndex)
assert(sounds == 0, "no page sound at the first page")

-- down to the end, then many more flicks: stays on the last page
for _ = 1, n - 1 do W:OnWheel(-1) end
assert(W.pageIndex == n, "reached the last page")
sounds = 0
for _ = 1, 10 do W:OnWheel(-1) end
assert(W.pageIndex == n, "last page: wheel down stays on " .. n .. ", got " .. W.pageIndex)
assert(sounds == 0, "no page sound at the last page")
-- and back up works
W:OnWheel(1); assert(W.pageIndex == n - 1, "wheel up from the last page")

-- inverted scrolling stops at the ends too
db.invertScroll = true
for _ = 1, 20 do W:OnWheel(1) end
assert(W.pageIndex == n, "inverted: stops at the last page")
for _ = 1, 20 do W:OnWheel(-1) end
assert(W.pageIndex == 1, "inverted: stops at the first page")
db.invertScroll = false

-- the remembered page follows the wheel and is never pushed past the end
db.rememberPage = true
for _ = 1, 20 do W:OnWheel(-1) end
assert(db.lastPage == n, "remembered page is the last one")
W:Close()
assert(W:Open("click")); assert(W.pageIndex == n, "reopens on the last page")

-- a single page: the wheel does nothing
local saved = db.pages
db.pages = { saved[1] }
W:SetPage(1); sounds = 0
W:OnWheel(-1); W:OnWheel(1)
assert(W.pageIndex == 1 and sounds == 0, "one page: wheel does nothing")
db.pages = saved

-- a page removed while the wheel was open: the wheel lands on the new last page, not on a missing one
W:SetPage(n)
local removed = table.remove(db.pages)
W:OnWheel(-1)
assert(W.pageIndex == n - 1 and db.pages[W.pageIndex], "lands on the new last page")
table.insert(db.pages, removed)

-- page keys still go round
W:SetPage(n)
Aurelia_Binding("NEXTPAGE", "down"); assert(W.pageIndex == 1, "next-page key goes round to 1")
Aurelia_Binding("PREVPAGE", "down"); assert(W.pageIndex == n, "previous-page key goes round to the last")

-- off / while editing: nothing
db.wheelScroll = false; W:SetPage(2); W:OnWheel(-1); assert(W.pageIndex == 2, "wheel scrolling off")
db.wheelScroll = true
W:Close()
-- 1.2.10: the mouse wheel turns pages away from the wheel too, in every way the wheel can be open
local sc = AureliaWheelScroll
assert(sc, "screen-wide scroll catcher exists")
assert(not sc:IsShown(), "hidden while the wheel is closed")
local function scroll(d) assert(sc:IsShown(), "catcher up"); sc._scripts.OnMouseWheel(sc, d) end
local function tick() W.frame._scripts.OnUpdate(W.frame, 0.016) end
W:Close(); db.rememberPage = false
-- hold wheel (key held): clicks are the game's, but the wheel still pages
db.mode = "hold"; CURSOR_HOME()
KEYS_DOWN["G"] = true; Aurelia_Binding("WHEEL", "down"); tick()
assert(W.isOpen and W.mode == "hold" and not W.modal, "hold wheel open, not modal")
scroll(-1); assert(W.pageIndex == 2, "hold: scroll outside -> page 2")
scroll(-1); scroll(1); assert(W.pageIndex == 2)
for _ = 1, 10 do scroll(-1) end; assert(W.pageIndex == n, "hold: stops at the last page")
KEYS_DOWN["G"] = nil; NOW = NOW + 1; Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen and not sc:IsShown(), "catcher goes with the wheel")
-- keep-open wheel
db.mode = "click"; db.keepOpen = true; NOW = NOW + 1
assert(W:Open("click")); tick()
assert(not W.modal and sc:IsShown(), "keep-open: catcher up")
scroll(-1); assert(W.pageIndex == 2, "keep-open: scroll outside pages")
W:Close(); assert(not sc:IsShown())
db.keepOpen = false
-- click wheel covers the screen itself: no second catcher needed
assert(W:Open("click")); tick()
assert(W.modal and not sc:IsShown(), "modal click wheel: its own frame takes the wheel")
W:OnWheel(-1); assert(W.pageIndex == 2)
-- a hold wheel that turns into a click wheel (page-jump slot / opened by the mouse wheel key) hands over
W:Close()
-- option off: the camera keeps the mouse wheel
db.wheelScroll = false; db.keepOpen = true
assert(W:Open("click")); tick()
assert(not sc:IsShown(), "wheel paging off: nothing taken from the camera")
db.wheelScroll = true; tick()
assert(sc:IsShown(), "turned on while open: follows at once")
W:Close(); db.keepOpen = false
-- tried from the settings window, or being moved: no catcher
assert(W:Open("click", nil, "settings")); tick(); assert(not sc:IsShown(), "from settings: none"); W:Close()
assert(W:EditPosition()); tick(); assert(not sc:IsShown(), "while moving: none"); W:FinishEdit()
db.position.mode = "cursor"
-- hidden with the interface (Alt+Z): gone with it
db.keepOpen = true; assert(W:Open("click")); tick(); assert(sc:IsShown())
W.frame:Hide(); assert(not W.isOpen and not sc:IsShown(), "interface hidden: catcher gone")
db.keepOpen = false
ASSERT_NO_ERRORS("t23")
print("T23 OK")
