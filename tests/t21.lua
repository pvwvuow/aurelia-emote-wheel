-- keys work with every keyboard language: each English key has a Persian twin
dofile("tests/mock.lua")
SETUP_EMOTES({})
ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login")
local UI = ns.UI

-- the Persian letters of three keys, written as bytes so that this file stays plain ASCII
local FA_G = "\217\132"        -- the letter on the G key
local FA_F = "\216\168"        -- the letter on the F key
local FA_D = "\219\140"        -- the letter on the D key (Persian yeh)
local AR_D = "\217\138"        -- Arabic yeh: the same key on an Arabic keyboard
assert(ns.MirrorKey("G") == FA_G, "G twin")
assert(ns.MirrorKey("ALT-CTRL-F") == "ALT-CTRL-" .. FA_F, "twin keeps the modifiers")
assert(ns.MirrorKey("F9") == nil and ns.MirrorKey("BUTTON4") == nil and ns.MirrorKey("MOUSEWHEELUP") == nil, "no twin")
assert(ns.MirrorKey("SHIFT--") == nil, "minus key")
assert(ns.LatinKey(FA_G) == "G" and ns.LatinKey("SHIFT-" .. FA_F) == "SHIFT-F", "back to English")
assert(ns.LatinKey(AR_D) == "D" and ns.LatinKey(FA_D) == "D", "both spellings of yeh")
assert(ns.LatinKey("F9") == "F9" and ns.LatinKey("ALT-G") == "ALT-G", "English stays")
assert(ns.LatinKey(nil) == nil and ns.MirrorKey(nil) == nil, "nil is fine")

-- the first-run key (from Minimap.lua) gets its twin by itself
local wheelKeys = { GetBindingKey("AURELIA_WHEEL") }
assert(#wheelKeys == 2, "default key and its twin, got " .. #wheelKeys)
assert(BINDINGS["G"] == "AURELIA_WHEEL" and BINDINGS[FA_G] == "AURELIA_WHEEL", "G and its twin")

-- the settings buttons only show the English key
local kb1 = UI.KeyBind(UIParent, "AURELIA_WHEEL", 1, 160)
local kb2 = UI.KeyBind(UIParent, "AURELIA_WHEEL", 2, 160)
assert(kb1:Current() == "G", "slot 1 shows G, got " .. tostring(kb1:Current()))
assert(kb2:Current() == nil, "slot 2 is empty")

-- a key pressed on the Persian keyboard while choosing becomes the English key, with its twin
kb1:Apply(FA_F)
assert(kb1:Current() == "F", "slot 1 is F now")
assert(BINDINGS["F"] == "AURELIA_WHEEL" and BINDINGS[FA_F] == "AURELIA_WHEEL", "F and its twin")
assert(BINDINGS["G"] == nil and BINDINGS[FA_G] == nil, "old key and its twin gone")
assert(kb2:Current() == nil)

-- slot 2 with a modifier
kb2:Apply("ALT-" .. FA_G)
assert(kb2:Current() == "ALT-G" and kb1:Current() == "F", "two keys")
assert(BINDINGS["ALT-G"] == "AURELIA_WHEEL" and BINDINGS["ALT-" .. FA_G] == "AURELIA_WHEEL", "ALT-G twin")

-- the game's own copy lists them all, and Aurelia keeps its own copy of all four
assert(#ns.global.keys.AURELIA_WHEEL == 4, "copy has all four, got " .. #ns.global.keys.AURELIA_WHEEL)

-- unbinding slot 1 removes the key and its twin; slot 2 moves up
kb1:Clear()
assert(BINDINGS["F"] == nil and BINDINGS[FA_F] == nil, "F and its twin removed")
assert(kb1:Current() == "ALT-G" and kb2:Current() == nil, "ALT-G moved up")
assert(BINDINGS["ALT-" .. FA_G] == "AURELIA_WHEEL", "its twin stays")

-- a twin that something else already uses is not taken
SetBinding("ALT-G", nil)
SetBinding("ALT-" .. FA_G, nil)
SetBinding(FA_D, "SOMETHING_ELSE")
kb1:Apply("D")
assert(BINDINGS["D"] == "AURELIA_WHEEL", "D bound")
assert(BINDINGS[FA_D] == "SOMETHING_ELSE", "other action keeps the Persian letter")
assert(kb1:Current() == "D")

-- the game forgot every key at the next start: all of them come back, twins too
SetBinding("D", nil)
SetBinding(FA_D, nil)
UI.SaveBindings()
SetBinding("H", "AURELIA_NEXTPAGE")
UI.SaveBindings()
assert(BINDINGS[ns.MirrorKey("H")] == "AURELIA_NEXTPAGE", "page key has a twin")
SetBinding("H", nil)
SetBinding(ns.MirrorKey("H"), nil)
ns.RestoreKeys()
assert(BINDINGS["H"] == "AURELIA_NEXTPAGE" and BINDINGS[ns.MirrorKey("H")] == "AURELIA_NEXTPAGE", "restored with twin")

-- a key only found on the Persian keyboard (set in the game's own window) is shown as it is
SetBinding("H", nil)
SetBinding(ns.MirrorKey("H"), nil)
SetBinding(FA_D, "AURELIA_PREVPAGE")
local kb3 = UI.KeyBind(UIParent, "AURELIA_PREVPAGE", 1, 160)
assert(kb3:Current() == FA_D, "Persian-only key still listed")

-- no change of keys during a fight
IN_COMBAT = true
local before = {}
for k, a in pairs(BINDINGS) do before[k] = a end
kb3:Apply("K")
UI.SaveBindings()
for k, a in pairs(BINDINGS) do assert(before[k] == a, "binding changed in combat: " .. k) end
for k in pairs(before) do assert(BINDINGS[k] == before[k]) end
IN_COMBAT = false

-- hold mode: the wheel reads its keys, twins included, without trouble
BINDINGS = { G = "AURELIA_WHEEL", [FA_G] = "AURELIA_WHEEL" }
BSEQ = { G = 1, [FA_G] = 2 }
local keys = ns.WheelKeys()
assert(#keys == 2 and keys[1].key == "G" and keys[2].key == FA_G, "wheel keys")

ASSERT_NO_ERRORS("t21")
print("T21 OK")
