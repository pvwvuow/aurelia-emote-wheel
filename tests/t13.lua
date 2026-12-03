-- the key: default G, Alt+G moves once, and the wheel closes when the key is up even if the game sends no key-up
dofile("tests/common.lua")
KEYS_DOWN = {}
function IsKeyDown(k) return KEYS_DOWN[k] and true or false end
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
local keys = ns.WheelKeys()
assert(#keys == 1 and keys[1] == "G", "main key of Alt+G")
BINDINGS = {}; BSEQ = {}
SetBinding("BUTTON4", "AURELIA_WHEEL")
assert(#ns.WheelKeys() == 0, "mouse buttons are not polled")
print("T13 OK")
