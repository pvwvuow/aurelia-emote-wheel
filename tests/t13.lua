-- the key: default G, Alt+G moves once, and the wheel closes when the key is up even if the game sends no key-up
dofile("tests/common.lua")
local W, db = ns.Wheel, ns.db
assert(BINDINGS["G"] == "AURELIA_WHEEL", "first login binds G, got " .. tostring(BINDINGS["G"]))
assert(BINDINGS["ALT-G"] == nil, "no Alt+G on a new install")
db.mode = "hold"
local function wait(t) NOW = NOW + (t or 1) end
local function settle() for i = 1, 12 do TICK(W.frame, 0.05) end end
-- hold G, wheel opens; the key-up event never arrives, but G is not down any more
wait()
KEYS_DOWN["G"] = true
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen and W.mode == "hold", "opens")
wait(0.3); TICK(W.frame, 0.3)
assert(W.isOpen, "stays open while G is down")
KEYS_DOWN["G"] = nil
wait(0.3); TICK(W.frame, 0.3)
assert(not W.isOpen, "closes when G is up although no key-up came")
-- a key that is never reported down (odd keyboard) must not close the wheel by itself
wait()
Aurelia_Binding("WHEEL", "down")
assert(W.isOpen)
for i = 1, 20 do wait(0.2); TICK(W.frame, 0.2) end
assert(W.isOpen, "never seen down: left to the key-up event")
Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen, "key-up closes")
-- modifiers: Alt+G is polled as G
BINDINGS = {}; BSEQ = {}
SetBinding("ALT-G", "AURELIA_WHEEL")
local keys, hasWheel = ns.WheelKeys()
assert(#keys == 1 and keys[1].key == "G" and not hasWheel, "main key of Alt+G")
BINDINGS = {}; BSEQ = {}
SetBinding("CTRL--", "AURELIA_WHEEL")
keys = ns.WheelKeys()
assert(#keys == 1 and keys[1].key == "-", "the minus key")
-- a mouse button is watched too: released without a key-up -> the wheel still closes
BINDINGS = {}; BSEQ = {}
SetBinding("BUTTON4", "AURELIA_WHEEL"); SetBinding("SHIFT-BUTTON3", "AURELIA_WHEEL")
keys = ns.WheelKeys()
assert(#keys == 2 and keys[1].mouse == "Button4" and keys[2].mouse == "MiddleButton", "mouse buttons")
wait(); CURSOR_HOME()
MOUSE_DOWN["Button4"] = true
Aurelia_Binding("WHEEL", "down"); assert(W.isOpen)
wait(0.3); TICK(W.frame, 0.3); assert(W.isOpen, "open while the button is down")
MOUSE_DOWN["Button4"] = nil
wait(0.3); TICK(W.frame, 0.3); assert(not W.isOpen, "closes when the mouse button is up")
-- the mouse wheel can't be held: down and up arrive in the same instant, the wheel stays as a click wheel
BINDINGS = {}; BSEQ = {}
SetBinding("MOUSEWHEELUP", "AURELIA_WHEEL")
keys, hasWheel = ns.WheelKeys()
assert(#keys == 0 and hasWheel, "mouse wheel key")
wait(); CURSOR_HOME()
Aurelia_Binding("WHEEL", "down"); Aurelia_Binding("WHEEL", "up")
assert(W.isOpen and W.mode == "click", "mouse-wheel key opens a click wheel")
W:Close()
-- a real key next to it still closes on release
SetBinding("G", "AURELIA_WHEEL")
wait(); Aurelia_Binding("WHEEL", "down"); wait(0.4); Aurelia_Binding("WHEEL", "up")
assert(not W.isOpen, "held key still closes")
ASSERT_NO_ERRORS("t13")
print("T13 OK")
