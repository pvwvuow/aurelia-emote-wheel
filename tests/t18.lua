-- logging in during a fight: keys can't be set then, so the first key is given when the fight ends
dofile("tests/mock.lua")
SETUP_EMOTES({})
UNDEF = {}
IN_COMBAT = true
ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login")
assert(BINDINGS["G"] == nil and not ns.global.autoBound, "no key during combat")
IN_COMBAT = false
FIRE_EVENT("PLAYER_REGEN_ENABLED")
assert(BINDINGS["G"] == "AURELIA_WHEEL" and ns.global.autoBound, "key given after the fight")
-- and only once
SetBinding("G", nil)
FIRE_EVENT("PLAYER_REGEN_ENABLED")
assert(BINDINGS["G"] == nil, "not bound again (the player removed it)")
ASSERT_NO_ERRORS("t18")
print("T18 OK")
