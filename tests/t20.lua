-- keys survive a restart, and a right-click anywhere cancels the wheel
dofile("tests/mock.lua")
SETUP_EMOTES({})
UNDEF = {}
ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login")
local UI = ns.UI

-- the player sets a key: Aurelia keeps its own copy
SetBinding("F9", "AURELIA_NEXTPAGE")
UI.SaveBindings()
assert(ns.global.keys and ns.global.keys.AURELIA_NEXTPAGE[1] == "F9", "copy of the key kept")
assert(SAVED_BINDINGS and SAVED_BINDINGS >= 1, "game asked to save")

-- the game forgot it at the next start: it comes back
SetBinding("F9", nil)
assert(BINDINGS["F9"] == nil)
ns.RestoreKeys()
assert(BINDINGS["F9"] == "AURELIA_NEXTPAGE", "lost key given back")

-- a key that something else uses now is not taken
SetBinding("F9", nil)
SetBinding("F9", "SOMETHING_ELSE")
ns.RestoreKeys()
assert(BINDINGS["F9"] == "SOMETHING_ELSE", "other action keeps its key")

-- a key the player removed on purpose stays removed
SetBinding("F9", nil)
UI.SaveBindings()
ns.RestoreKeys()
assert(BINDINGS["F9"] == nil, "removed key not brought back")
ASSERT_NO_ERRORS("keys")

-- right-click anywhere closes the wheel
local W = ns.Wheel
local f = W.frame
local function tick() f._scripts.OnUpdate(f, 0.016) end
W:Close()
tick()
assert(W:Open("hold"), "hold wheel opens")
tick()
assert(W.isOpen, "still open")
MOUSE_DOWN.RightButton = true
tick()
assert(not W.isOpen, "right-click closes the hold wheel")
MOUSE_DOWN.RightButton = false
tick()

assert(W:Open("click"), "click wheel opens")
tick()
MOUSE_DOWN.RightButton = true
tick()
assert(not W.isOpen, "right-click closes the click wheel")
MOUSE_DOWN.RightButton = false
tick()

-- opened while the right button is already down (a key on it): stays open until a new press
MOUSE_DOWN.RightButton = true
assert(W:Open("click"))
tick()
assert(W.isOpen, "not closed by the press that opened it")
MOUSE_DOWN.RightButton = false
tick()
assert(W.isOpen, "still open after letting go")
MOUSE_DOWN.RightButton = true
tick()
assert(not W.isOpen, "a new right-click closes it")
MOUSE_DOWN.RightButton = false
tick()

-- while the wheel is being moved, right-click belongs to the editor
assert(W:Open("click"))
W.editing = true
tick()
MOUSE_DOWN.RightButton = true
tick()
assert(W.isOpen, "editor keeps right-click")
MOUSE_DOWN.RightButton = false
W.editing = false
W:Close()

ASSERT_NO_ERRORS("t20")
print("T20 OK")
