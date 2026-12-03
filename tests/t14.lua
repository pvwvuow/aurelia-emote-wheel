-- upgrade from 1.2.1: a lone Alt+G moves to G once; other keys are left alone; G taken -> T
dofile("tests/mock.lua")
SETUP_EMOTES({"wave"})
UNDEF = {}
local function start(binds, global)
  BINDINGS = {}; BSEQ = {}
  for k, a in pairs(binds) do SetBinding(k, a) end
  AureliaDB = { dbVersion = 1, profiles = { Default = {} }, chars = {}, global = global }
  ns = LOAD_ADDON(".")
  FIRE_EVENT("ADDON_LOADED", "Aurelia")
  FIRE_EVENT("PLAYER_LOGIN")
  RUN_TIMERS()
  ASSERT_NO_ERRORS("login")
end
start({ ["ALT-G"] = "AURELIA_WHEEL" }, { autoBound = true, legacyKeysDone = true, welcome = false })
assert(BINDINGS["G"] == "AURELIA_WHEEL" and BINDINGS["ALT-G"] == nil, "Alt+G moved to G")
assert(AureliaDB.global.keyMoved122, "flag set")
start({ ["ALT-G"] = "AURELIA_WHEEL" }, { autoBound = true, legacyKeysDone = true, welcome = false, keyMoved122 = true })
assert(BINDINGS["ALT-G"] == "AURELIA_WHEEL" and BINDINGS["G"] == nil, "moved only once")
start({ ["F6"] = "AURELIA_WHEEL" }, { autoBound = true, legacyKeysDone = true, welcome = false })
assert(BINDINGS["F6"] == "AURELIA_WHEEL" and BINDINGS["G"] == nil, "own key kept")
start({ ["ALT-G"] = "AURELIA_WHEEL", ["G"] = "SOMETHING" }, { autoBound = true, legacyKeysDone = true, welcome = false })
assert(BINDINGS["T"] == "AURELIA_WHEEL" and BINDINGS["ALT-G"] == nil, "G taken: T")
start({ ["ALT-G"] = "AURELIA_WHEEL", ["G"] = "A", ["T"] = "B" }, { autoBound = true, legacyKeysDone = true, welcome = false })
assert(BINDINGS["ALT-G"] == "AURELIA_WHEEL", "nothing free: stay on Alt+G")
print("T14 OK")
