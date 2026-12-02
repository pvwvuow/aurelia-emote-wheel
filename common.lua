dofile("tests/mock.lua")
SETUP_EMOTES({"huzzah","impressed","magnificent","quack","lean","boop","boot","forthealliance","forthehorde"})
UNDEF = {}
local _UNDEF = UNDEF
setmetatable(_G, {
  __index = function(_, k) rawset(_UNDEF, k, (rawget(_UNDEF,k) or 0)+1); return nil end,
})
ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login")
function REPORT_UNDEF()
  local u = {} for k in pairs(_UNDEF) do if not tostring(k):match("^EMOTE%d") then u[#u+1]=k end end table.sort(u)
  print("undefined global reads (should all be optional APIs):", table.concat(u, ", "))
end
function TICK(frame, dt) if frame._scripts.OnUpdate then frame._scripts.OnUpdate(frame, dt or 0.016) end end
