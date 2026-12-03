-- keys are taken in their English names; a key named after another keyboard language is refused
dofile("tests/mock.lua")
SETUP_EMOTES({"wave"})
UNDEF = {}
local FA = "\216\165"   -- some non-ASCII key name
local DIV = "\195\183"  -- the division sign
local function start(binds)
  BINDINGS = {}; BSEQ = {}
  for k, a in pairs(binds or {}) do SetBinding(k, a) end
  AureliaDB = { dbVersion = 1, profiles = { Default = {} }, chars = {}, global = { autoBound = true, legacyKeysDone = true, keyMoved122 = true, welcome = false } }
  ns = LOAD_ADDON(".")
  FIRE_EVENT("ADDON_LOADED", "Aurelia")
  FIRE_EVENT("PLAYER_LOGIN")
  RUN_TIMERS()
  ASSERT_NO_ERRORS("login")
end
local function chatHas(s)
  for _, line in ipairs(CHAT) do if tostring(line):find(s, 1, true) then return true end end
  return false
end
-- 1. an English key set at login: no note
start({ ["G"] = "AURELIA_WHEEL" })
assert(not chatHas("only works while"), "no note for an English key")
-- 2. a key set in another language: one note at login
start({ [DIV] = "AURELIA_WHEEL" })
assert(chatHas("only works while"), "note for a key named after another language")
-- 3. capture: a foreign key is refused, an English one passes
local UI = ns.UI
local got
UI.CaptureKey("test", function(k) got = k end)
local cap = AureliaCapture
assert(cap and cap:IsShown(), "capture open")
local n0 = #CHAT
cap._scripts.OnKeyDown(cap, FA)
assert(got == nil, "foreign key refused")
assert(#CHAT == n0 + 1 and tostring(CHAT[#CHAT]):find("English", 1, true), "told to use English")
assert(not cap:IsShown(), "capture closed")
UI.CaptureKey("test", function(k) got = k end)
cap._scripts.OnKeyDown(cap, "G")
assert(got == "G", "English key accepted: " .. tostring(got))
UI.CaptureKey("test", function(k) got = k end)
cap._scripts.OnKeyDown(cap, "F7")
assert(got == "F7", "F key accepted")
-- 4. the settings button: a foreign key changes nothing, an English one binds
start({ ["G"] = "AURELIA_WHEEL" })
local kb
for _, f in ipairs(ALL_FRAMES) do end
UI = ns.UI
local b = UI.KeyBind(UIParent, "AURELIA_WHEEL", 1, 160)
b:Apply("H")
assert(BINDINGS["H"] == "AURELIA_WHEEL" and BINDINGS["G"] == nil, "English key bound")
b:Refresh()
assert(b.text._text == "H", "label: " .. tostring(b.text._text))
-- 4b. through the real button: click it, press a foreign key: nothing changes
b._scripts.OnClick(b, "LeftButton")
assert(AureliaCapture:IsShown(), "capture opened by the button")
AureliaCapture._scripts.OnKeyDown(AureliaCapture, FA)
assert(BINDINGS["H"] == "AURELIA_WHEEL" and BINDINGS[FA] == nil, "foreign key not bound")
b._scripts.OnClick(b, "LeftButton")
AureliaCapture._scripts.OnKeyDown(AureliaCapture, "J")
assert(BINDINGS["J"] == "AURELIA_WHEEL" and BINDINGS["H"] == nil, "English key bound through the button")
-- 5. names in other scripts are shown whole
assert(UI.PrettyKey(DIV) == DIV, "foreign key shown whole")
assert(UI.PrettyKey("SHIFT-F7") == "Shift+F7", "normal key unchanged: " .. tostring(UI.PrettyKey("SHIFT-F7")))
ASSERT_NO_ERRORS("end")
print("T21 OK")
