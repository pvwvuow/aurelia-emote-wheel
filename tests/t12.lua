-- the middle of the wheel: the addon's name while nothing is under the cursor, the emote's name when there is
dofile("tests/mock.lua")
SETUP_EMOTES({"wave", "cheer", "laugh", "dance"})
UNDEF = {}
ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login")
assert(ns.Wheel:Open("click"), "wheel opens")
local v = ns.Wheel.view
assert(v.title:GetText() == "Aurelia", "idle title: " .. tostring(v.title:GetText()))
local total = #ns.db.pages
local sub = v.sub:GetText()
assert(sub:find(ns.db.pages[1].name, 1, true) and sub:find("1 / " .. total, 1, true), "idle sub: " .. tostring(sub))
v:SetHover(1)
assert(v.title:GetText() ~= "Aurelia", "emote name when hovering: " .. tostring(v.title:GetText()))
v:SetHover(nil)
assert(v.title:GetText() == "Aurelia", "name comes back")
-- a single page: no counter
ns.db.pages = { ns.db.pages[1] }
v:SetPage(1)
assert(v.sub:GetText() == ns.db.pages[1].name, "single page sub: " .. tostring(v.sub:GetText()))
ASSERT_NO_ERRORS("end")
print("T12 OK")
