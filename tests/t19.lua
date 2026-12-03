-- random stress: thousands of random key / mouse / option events (fixed seeds, so every run is the
-- same); nothing may error and a few invariants must always hold.
-- Other seeds: lua tests/t19.lua <seed> [steps]
dofile("tests/common.lua")
dofile("tests/helpers.lua")
local W, S, db = ns.Wheel, ns.Settings, ns.db
local STEPS = tonumber(arg and arg[2]) or 1500
for _, seed in ipairs((arg and arg[1]) and { tonumber(arg[1]) } or { 11, 23, 37 }) do
math.randomseed(seed)
local performed0, sent0 = #PERFORMED, #SENT
local R = math.random
local tabs = { "general", "wheel", "appearance", "library", "profiles", "about" }
local keyHeld = false
local function inv(step, what)
  if #ERRORS > 0 then error("seed " .. seed .. " step " .. step .. " after " .. what .. ": " .. ERRORS[1]) end
  local any = false
  for _, n in ipairs({ "AureliaSettings", "AureliaWheel", "AureliaPicker", "AureliaMenu", "AureliaText", "AureliaConfirm", "AureliaCapture" }) do
    if _G[n] and _G[n]:IsShown() then any = true end
  end
  if AureliaEscape then assert(AureliaEscape:IsShown() == any, "seed " .. seed .. " step " .. step .. " stand-in wrong after " .. what) end
  assert(W.isOpen == AureliaWheel:IsShown(), "isOpen mismatch after " .. what)
  if not W.isOpen then assert((AureliaWheel._insets and AureliaWheel._insets[1] or 0) == 0, "closed wheel still takes clicks after " .. what) end
  if W.isOpen then
    local modal = (AureliaWheel._insets and AureliaWheel._insets[1] or 0) < 0
    if modal then assert(W.mode == "click" and not W.editing, "modal in wrong state after " .. what) end
  end
  assert(db.pages[1], "a page always exists")
end
local actions = {
  function() NOW = NOW + R() * 0.6 return "wait" end,
  function() CURSOR[1] = R(0, 1920); CURSOR[2] = R(0, 1080) return "move" end,
  function() CURSOR_HOME() return "home" end,
  function() keyHeld = true; KEYS_DOWN["G"] = true; Aurelia_Binding("WHEEL", "down") return "key down" end,
  function() keyHeld = false; KEYS_DOWN["G"] = nil; Aurelia_Binding("WHEEL", "up") return "key up" end,
  function() KEYS_DOWN["G"] = nil return "key lost" end,
  function() if W.frame then TICK(W.frame, R() * 0.3) end return "tick" end,
  function() if W.isOpen then W:OnClick(R(2) == 1 and "LeftButton" or "RightButton") end return "click" end,
  function() if W.isOpen then W:OnWheel(R(2) == 1 and 1 or -1) end return "scroll" end,
  function() CloseSpecialWindows() return "esc" end,
  function() db.mode = R(2) == 1 and "hold" or "click" return "mode" end,
  function() db.keepOpen = R(2) == 1 return "keepOpen" end,
  function() db.position.mode = ({ "cursor", "center", "fixed" })[R(3)] return "position" end,
  function() db.enabled = R(8) ~= 1 return "enabled" end,
  function() db.combat = R(2) == 1; IN_COMBAT = R(3) == 1; FIRE_EVENT(IN_COMBAT and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED") return "combat" end,
  function() db.rememberPage = R(2) == 1 return "remember" end,
  function() db.cancelOutside = R(2) == 1 return "cancelOutside" end,
  function() db.look.showEmpty = R(2) == 1; db.look.labels = ({ "never", "hover", "always" })[R(3)]; ns.Fire("LOOK_CHANGED") return "look" end,
  function() db.look.deadZone = R(0, 40) / 50; db.look.radius = R(70, 320); db.look.scale = R(5, 20) / 10; ns.Fire("LOOK_CHANGED") return "sizes" end,
  function() S:Open(tabs[R(#tabs)]) return "settings" end,
  function() if S.frame then S.frame:Hide() end return "settings hide" end,
  function() Aurelia_Binding("NEXTPAGE", "down") return "next" end,
  function() Aurelia_Binding("PREVPAGE", "down") return "prev" end,
  function() SlashCmdList["AURELIA"](({ "wheel", "close", "page next", "page 2", "do wave", "minimap", "list", "", "center" })[R(9)]) return "slash" end,
  function() W:Open("click", nil, R(2) == 1 and "settings" or nil) return "open click" end,
  function() if R(6) == 1 then W:EditPosition() end return "edit pos" end,
  function() if W.editing then W:FinishEdit() end return "finish edit" end,
  function()
    local p = db.pages[R(#db.pages)]
    local i = R(p.n)
    local k = R(4)
    if k == 1 then p.slots[i] = nil
    elseif k == 2 then p.slots[i] = { t = "emote", key = ns.emotes[R(#ns.emotes)].key }
    elseif k == 3 then p.slots[i] = { t = "custom", name = "x", icon = "", cmd = "/s hi\nplain" }
    else p.slots[i] = { t = "page", page = R(#db.pages + 1) } end
    ns.Fire("PAGES_CHANGED")
    return "slot"
  end,
  function()
    if #db.pages < 6 and R(2) == 1 then table.insert(db.pages, ns.NewPage("P", R(3, 16)))
    elseif #db.pages > 1 then table.remove(db.pages, R(#db.pages)) end
    if db.lastPage > #db.pages then db.lastPage = 1 end
    ns.Fire("PAGES_CHANGED")
    return "pages"
  end,
  function() -- point at a slot of the open wheel
    if W.isOpen then
      local a = math.rad(R(0, 359)); local d = R(40, 400)
      TICK(W.frame, 0.05)
      CURSOR[1] = 960 + math.cos(a) * d; CURSOR[2] = 540 + math.sin(a) * d
      TICK(W.frame, 0.05)
    end
    return "point"
  end,
  function() -- a whole hold gesture
    NOW = NOW + 1; CURSOR_HOME()
    KEYS_DOWN["G"] = true; Aurelia_Binding("WHEEL", "down")
    if W.isOpen then
      TICK(W.frame, 0.05)
      local a = math.rad(R(0, 359))
      CURSOR[1] = 960 + math.cos(a) * db.look.radius; CURSOR[2] = 540 + math.sin(a) * db.look.radius
      TICK(W.frame, 0.2); NOW = NOW + 0.3
    end
    KEYS_DOWN["G"] = nil
    if R(4) == 1 then if W.frame then TICK(W.frame, 0.2) end else Aurelia_Binding("WHEEL", "up") end
    return "hold gesture"
  end,
  function() ns.UI.Confirm("t", "b", function() end) return "confirm" end,
  function() ns.OpenEmotePicker(function() end, "p") return "picker" end,
  function() ns.UI.CloseAll() return "closeall" end,
  function() local n = "Fz" .. R(3); if not AureliaDB.profiles[n] then ns.CreateProfile(n, R(2) == 1) end; ns.SetProfile(n); db = ns.db return "profile" end,
  function() local t = ns.ExportProfile(); local p = assert(ns.ParseImport(t)); return "export" end,
}
for step = 1, STEPS do
  local what = actions[R(#actions)]()
  db = ns.db
  inv(step, what)
end
print("seed " .. seed .. ": performed " .. (#PERFORMED - performed0) .. ", sent " .. (#SENT - sent0))
end
ASSERT_NO_ERRORS("t19")
print("T19 OK")
