dofile("tests/mock.lua")
SETUP_EMOTES({"huzzah","impressed","magnificent","quack","lean","boop","boot","forthealliance","forthehorde"})

-- strict globals
local UNDEF = {}
local allowedNew = {}
setmetatable(_G, {
  __index = function(_, k) UNDEF[k] = (UNDEF[k] or 0) + 1; return nil end,
  __newindex = function(t, k, v) allowedNew[k] = true; rawset(t, k, v) end,
})

local ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login")
print("db ok:", ns.db ~= nil, "profile", ns.profileName, "avail", ns.availableCount, "of", #ns.emotes)
print("new globals:"); local g = {} for k in pairs(allowedNew) do g[#g+1]=k end table.sort(g) print(table.concat(g, ", "))
print("chat:"); for _, m in ipairs(CHAT) do print("  ", m) end
print("binding:", GetBindingKey("AURELIA_WHEEL"))

local u = {} for k in pairs(UNDEF) do u[#u+1]=k end table.sort(u) print("undefined reads:", table.concat(u, ", "))
