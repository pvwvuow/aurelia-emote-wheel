-- keys on another keyboard language: the same key is asked for once more and bound under the name the game gives it
dofile("tests/mock.lua")
SETUP_EMOTES({})
ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login")
local UI = ns.UI

-- Persian letters written as bytes, so that this file stays plain ASCII
local FA_G = "\217\132"
local FA_F = "\216\168"
local function cap() return AureliaCapture end
local function press(key) cap()._scripts.OnKeyDown(cap(), key) end
local function count(action) return #{ GetBindingKey(action) } end

-- nothing is guessed: the first-run key is just G
assert(BINDINGS["G"] == "AURELIA_WHEEL" and count("AURELIA_WHEEL") == 1, "only G at first")
local kb1 = UI.KeyBind(UIParent, "AURELIA_WHEEL", 1, 160)
local kb2 = UI.KeyBind(UIParent, "AURELIA_WHEEL", 2, 160)
assert(kb1:Current() == "G" and kb2:Current() == nil)

-- a letter key: the second question appears, and the answer is bound too
kb1:Apply("F")
assert(cap():IsShown(), "second question shown")
press(FA_F)
assert(not cap():IsShown())
assert(BINDINGS["F"] == "AURELIA_WHEEL" and BINDINGS[FA_F] == "AURELIA_WHEEL", "both names bound")
assert(BINDINGS["G"] == nil, "old key gone")
assert(kb1:Current() == "F" and kb2:Current() == nil, "only the first key is shown")
assert(count("AURELIA_WHEEL") == 2)
assert(ns.global.alts.AURELIA_WHEEL[FA_F] == "F")

-- the other way round: first key typed on the Persian keyboard
kb1:Apply(FA_G)
assert(cap():IsShown())
press("G")
assert(BINDINGS[FA_G] == "AURELIA_WHEEL" and BINDINGS["G"] == "AURELIA_WHEEL" and BINDINGS["F"] == nil and BINDINGS[FA_F] == nil, "replaced as a pair")
assert(kb1:Current() == FA_G, "shows the first key as typed")
assert(UI.PrettyKey(FA_G) == FA_G and UI.PrettyKey("ALT-" .. FA_G) == "Alt+" .. FA_G, "other scripts shown whole")
assert(UI.PrettyKey("SHIFT-F7") == "Shift+F7" and UI.PrettyKey("G") == "G" and UI.PrettyKey(nil) == "Not bound", "normal names unchanged")

-- the game gives the same name in both languages: nothing to add
kb1:Apply("H")
assert(cap():IsShown())
local c0 = #CHAT
press("H")
assert(count("AURELIA_WHEEL") == 1 and #CHAT == c0 + 1 and CHAT[#CHAT]:find("same"), "same name noted")

-- skipping the question (Esc) keeps just the first key
kb1:Apply("J")
assert(cap():IsShown())
press("ESCAPE")
assert(not cap():IsShown() and count("AURELIA_WHEEL") == 1 and BINDINGS["J"] == "AURELIA_WHEEL")

-- keys that do not depend on the language ask nothing
for _, k in ipairs({ "F9", "SHIFT-F7", "BUTTON4", "MOUSEWHEELUP", "SPACE", "ALT-F2" }) do
  kb1:Apply(k)
  assert(not cap():IsShown(), k .. " asks nothing")
end
-- a modifier is part of the question
kb1:Apply("ALT-G")
assert(cap():IsShown())
ALT = true; press("S"); ALT = false
assert(BINDINGS["ALT-G"] == "AURELIA_WHEEL" and BINDINGS["ALT-S"] == "AURELIA_WHEEL", "modifier kept in the second name")
-- answering with something that is not a letter key is skipped
kb1:Apply("K"); assert(cap():IsShown()); press("F9")
assert(BINDINGS["F9"] == nil and count("AURELIA_WHEEL") == 1, "not a letter key, skipped")

-- a key another action uses is taken from it (and the player is told)
SetBinding(FA_F, "SOMETHING_ELSE")
kb1:Apply("F"); press(FA_F)
assert(BINDINGS[FA_F] == "AURELIA_WHEEL" and CHAT[#CHAT - 1]:find("replaced"), "replaced with a message")

-- slot 2 is independent, and the learned key follows its own first key
kb2:Apply("L"); press(FA_G)
assert(kb1:Current() == "F" and kb2:Current() == "L", "two shown keys")
assert(count("AURELIA_WHEEL") == 4, "four names bound, got " .. count("AURELIA_WHEEL"))
assert(#ns.global.keys.AURELIA_WHEEL == 4, "own copy keeps all four")

-- unbinding slot 1 removes the key and what was learned for it; slot 2 moves up
kb1:Clear()
assert(BINDINGS["F"] == nil and BINDINGS[FA_F] == nil, "first key and its twin gone")
assert(kb1:Current() == "L" and kb2:Current() == nil and count("AURELIA_WHEEL") == 2)
assert(ns.global.alts.AURELIA_WHEEL[FA_F] == nil, "forgotten")

-- changing slot 2 keeps what slot 1 learned
kb2:Apply("M"); press("M")
assert(kb1:Current() == "L" and kb2:Current() == "M" and BINDINGS[FA_G] == "AURELIA_WHEEL", "slot 1 keeps its pair")

-- the game forgot the keys at the next start: all come back
local saved = {}
for k, a in pairs(BINDINGS) do saved[k] = a end
for k in pairs(saved) do SetBinding(k, nil) end
ns.RestoreKeys()
for k, a in pairs(saved) do if a:find("^AURELIA_") then assert(BINDINGS[k] == a, "restored " .. k) end end

-- no change during a fight, and a started question ends
IN_COMBAT = true
local before = {}
for k, a in pairs(BINDINGS) do before[k] = a end
kb1:Apply("Q")
for k, a in pairs(BINDINGS) do assert(before[k] == a, "changed in combat: " .. k) end
IN_COMBAT = false

-- the wheel watches every name it has
BINDINGS = { G = "AURELIA_WHEEL", [FA_G] = "AURELIA_WHEEL" }
BSEQ = { G = 1, [FA_G] = 2 }
local keys = ns.WheelKeys()
assert(#keys == 2 and keys[1].key == "G" and keys[2].key == FA_G, "wheel keys")

-- the tip comes once
local tips = 0
for _, m in ipairs(CHAT) do if m:find("another keyboard language") then tips = tips + 1 end end
assert(tips == 1 and ns.global.layoutTip126, "one tip, got " .. tips)
ASSERT_NO_ERRORS("t21")
print("T21 OK")
