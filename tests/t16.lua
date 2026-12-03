-- the wheel: what is highlighted is what a click does; nothing fires that nobody pointed at
dofile("tests/common.lua")
local W, S, db = ns.Wheel, ns.Settings, ns.db
local L = db.look
local n = db.pages[1].n
local function cursorAt(angleDeg, dist)
  local a = math.rad(angleDeg)
  CURSOR[1] = 960 + math.cos(a) * dist
  CURSOR[2] = 540 + math.sin(a) * dist
end
local function settle() for i = 1, 12 do TICK(W.frame, 0.05) end end
local function wait(t) NOW = NOW + (t or 1) end
local function insets() return W.frame._insets and W.frame._insets[1] or 0 end

-- 1) wheel in the middle of the screen, cursor far to the right, hold mode: a tap fires nothing
db.mode = "hold"; db.position.mode = "center"
cursorAt(0, 500)
local before = #PERFORMED
wait(); Aurelia_Binding("WHEEL", "down"); settle()
assert(W.view.hover == nil, "nothing highlighted before the mouse moves")
wait(0.5); Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen and #PERFORMED == before, "tap without pointing performs nothing")
-- a tiny shake of the hand is not pointing; a real move is
wait(); Aurelia_Binding("WHEEL", "down"); settle()
CURSOR[1] = CURSOR[1] + 2; TICK(W.frame); assert(W.view.hover == nil, "2 px is not a choice")
cursorAt(90, 300); TICK(W.frame); assert(W.view.hover == 1, "after moving, the direction counts")
wait(0.5); Aurelia_Binding("WHEEL", "up")
assert(#PERFORMED == before + 1, "and release performs it")
-- cursor starts in the middle: ready at once (the normal case of a wheel around the cursor)
db.position.mode = "cursor"; CURSOR_HOME()
wait(); Aurelia_Binding("WHEEL", "down"); TICK(W.frame)
cursorAt(90, L.radius); TICK(W.frame); assert(W.view.hover == 1)
Aurelia_Binding("WHEEL", "up"); assert(not W.isOpen)
assert(insets() == 0, "hold mode: only the wheel itself takes clicks")

-- 2) click mode: a click anywhere counts, and far away still highlights
db.mode = "click"; db.keepOpen = false; CURSOR_HOME()
wait(); Aurelia_Binding("WHEEL", "down"); Aurelia_Binding("WHEEL", "up"); settle()
assert(W.isOpen and W.modal and insets() < -1000, "click wheel takes clicks everywhere")
cursorAt(90, 900); TICK(W.frame); assert(W.view.hover == 1, "far away still points at slot 1")
before = #PERFORMED; wait()
W:OnClick("LeftButton"); assert(not W.isOpen and #PERFORMED == before + 1, "far click performs the highlighted emote")
assert(insets() == 0, "closed wheel takes no clicks")

-- 3) "keep the wheel open after choosing": the rest of the screen stays usable, so only what a
--    click can reach is highlighted
db.keepOpen = true; CURSOR_HOME()
wait(); assert(W:Open("click")); settle()
assert(not W.modal and insets() == 0, "keep-open wheel leaves the screen alone")
cursorAt(90, 900); TICK(W.frame); assert(W.view.hover == nil, "outside the wheel nothing is highlighted")
cursorAt(90, L.radius); TICK(W.frame); assert(W.view.hover == 1, "on the wheel it is")
-- switching the option while the wheel is open is followed
db.keepOpen = false; TICK(W.frame); assert(W.modal and insets() < -1000)
db.keepOpen = true; TICK(W.frame); assert(not W.modal and insets() == 0)
W:Close(); db.keepOpen = false

-- 4) tried from the settings window: the window behind it must stay clickable
S:Open("appearance"); CURSOR_HOME()
assert(W:Open("click", nil, "settings")); settle()
assert(not W.modal and insets() == 0, "wheel opened from settings is not modal")
W:Close(); AureliaSettings:Hide()

-- 5) moving the wheel to its fixed spot: no modal clicks, no highlight
assert(W:EditPosition()); settle()
assert(not W.modal and insets() == 0 and W.view.hover == nil)
W:FinishEdit(); db.position.mode = "cursor"

-- 6) a page-jump in hold mode turns the wheel into a click wheel (and it then takes clicks everywhere)
db.pages[1].slots[2] = { t = "page", page = 2 }
db.mode = "hold"; db.lastPage = 1; CURSOR_HOME()
wait(); Aurelia_Binding("WHEEL", "down"); settle()
cursorAt(90 - 360 / n, L.radius); TICK(W.frame); assert(W.view.hover == 2)
wait(0.5); Aurelia_Binding("WHEEL", "up")
assert(W.isOpen and W.mode == "click" and W.modal and insets() < -1000)
W:Close()

-- 6b) next / previous page keys while the wheel is closed, with "reopen on the last page" off:
--     the chosen page is used for the next opening (once)
db.mode = "click"; db.rememberPage = false; db.lastPage = 1; CURSOR_HOME()
Aurelia_Binding("NEXTPAGE", "down"); Aurelia_Binding("NEXTPAGE", "down")
assert(W:Open("click")); assert(W.pageIndex == 3, "opens on the chosen page, got " .. W.pageIndex); W:Close()
assert(W:Open("click")); assert(W.pageIndex == 1, "afterwards page 1 again"); W:Close()
Aurelia_Binding("PREVPAGE", "down")
assert(W:Open("click")); assert(W.pageIndex == #db.pages, "previous from page 1 wraps to the last"); W:Close()
SlashCmdList["AURELIA"]("page 2")
assert(W:Open("click")); assert(W.pageIndex == 2, "/aur page 2 while closed"); W:Close()
db.rememberPage = true; db.lastPage = 1

-- 7) turned off: the key stays silent, the slash command and the minimap button explain
db.enabled = false
local c0 = #CHAT
Aurelia_Binding("WHEEL", "down"); assert(not W.isOpen and #CHAT == c0, "key: silent")
SlashCmdList["AURELIA"]("wheel"); assert(not W.isOpen and #CHAT == c0 + 1 and CHAT[#CHAT]:find("turned off"), "slash: explained")
db.enabled = true

-- 8) the name in the middle: fantasy font for Latin text, the game's own font for anything else
db.mode = "click"; db.lastPage = 1; CURSOR_HOME()
db.pages[1].slots[1] = { t = "custom", name = "\208\159\209\128\208\184\208\178\208\181\209\130", icon = "", cmd = "" }
assert(W:Open("click")); settle()
local latinFont = W.view.title._fontPath
cursorAt(90, L.radius); TICK(W.frame); assert(W.view.hover == 1)
assert(W.view.title._fontPath == "Fonts\\FRIZQT__.TTF", "non-Latin name uses the normal font, got " .. tostring(W.view.title._fontPath))
CURSOR_HOME(); TICK(W.frame); assert(W.view.hover == nil and W.view.title._fontPath == latinFont)
W:Close()
ASSERT_NO_ERRORS("t16")
print("T16 OK")
