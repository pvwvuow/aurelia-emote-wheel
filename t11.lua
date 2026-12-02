-- upgrading from the old name: data, keys and old export strings must survive
dofile("tests/mock.lua")
SETUP_EMOTES({"huzzah"})
UNDEF = {}
GobsmackDB = { dbVersion = 1, profiles = { Default = { scale = 1.3 }, Mine = {} }, chars = { ["Tester-Realm"] = "Mine" }, global = { autoBound = true, welcome = false } }
SetBinding("F6", "GOBSMACK_WHEEL")
SetBinding("F7", "GOBSMACK_NEXTPAGE")
ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login")
assert(type(AureliaDB) == "table" and AureliaDB.profiles.Mine, "old profiles carried over")
assert(ns.profileName == "Mine", "same profile chosen: " .. tostring(ns.profileName))
assert(BINDINGS["F6"] == "AURELIA_WHEEL" and BINDINGS["F7"] == "AURELIA_NEXTPAGE", "keys moved: " .. tostring(BINDINGS["F6"]))
assert(AureliaDB.global.legacyKeysDone, "flag set")
-- old export string still imports, new export uses the new prefix
local exp = ns.ExportProfile()
assert(exp:sub(1, 5) == "AUR1:")
local old = "GOBS1:" .. exp:sub(6)
local p, err = ns.ParseImport(old)
assert(p, "legacy import: " .. tostring(err))
local p2 = ns.ParseImport(exp)
assert(p2, "new import")
local bad, e = ns.ParseImport("FOO1:abc")
assert(not bad and e:find("Aurelia"))
-- fresh install: no old data, no crash, no stray keys
print("T11 OK")
