-- settings survive: what the game writes at logout is read back whole at the next start, an opacity set by hand
-- outlives a theme change, the Library filters are kept, and nothing unreadable can get into the saved file
dofile("tests/mock.lua")
dofile("tests/helpers.lua")
SETUP_EMOTES({ "huzzah", "quack" })
UNDEF = {}
-- the way the game writes saved variables: Lua source. A number that is not a number comes out as text the game
-- cannot read back; in the real game that loses the whole file.
local function write(v)
  local k = type(v)
  if k == "table" then
    local keys = {}
    for key in pairs(v) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, key in ipairs(keys) do
      local ks = type(key) == "number" and ("[" .. key .. "]") or string.format("[%q]", tostring(key))
      out[#out + 1] = ks .. "=" .. write(v[key])
    end
    return "{" .. table.concat(out, ",") .. "}"
  elseif k == "string" then return string.format("%q", v)
  elseif k == "number" then
    if v ~= v then return "-nan(ind)" elseif v == math.huge then return "inf" elseif v == -math.huge then return "-inf" end
    return math.type(v) == "integer" and tostring(v) or string.format("%.17g", v)
  elseif k == "boolean" then return tostring(v)
  end
  error("the game cannot save a " .. k)
end
local function start()
  ALL_FRAMES = {}; TIMERS = {}
  for _, n in ipairs({ "AureliaSettings", "AureliaMenu", "AureliaCapture", "AureliaPicker" }) do _G[n] = nil end
  ns = LOAD_ADDON(".")
  FIRE_EVENT("ADDON_LOADED", "Aurelia"); FIRE_EVENT("PLAYER_LOGIN"); RUN_TIMERS()
  ASSERT_NO_ERRORS("login")
end
local function saved()            -- log out; the text of the file the game would write
  FIRE_EVENT("PLAYER_LOGOUT"); ASSERT_NO_ERRORS("logout")
  return "AureliaDB=" .. (AureliaDB ~= nil and write(AureliaDB) or "nil") .. " GobsmackDB=" .. (GobsmackDB ~= nil and write(GobsmackDB) or "nil")
end
local function restart(text)      -- the game reads that file, then the addon starts
  AureliaDB, GobsmackDB = nil, nil
  assert(load(text), "the saved file cannot be read back")()
  start()
end
local function relog() local t = saved(); restart(t); return t end
local function same(a, b, path)
  assert(type(a) == type(b), path .. ": " .. type(a) .. " became " .. type(b))
  if type(a) ~= "table" then assert(a == b, path .. ": " .. tostring(a) .. " became " .. tostring(b)); return end
  for k, v in pairs(a) do same(v, b[k], path .. "." .. tostring(k)) end
  for k in pairs(b) do assert(a[k] ~= nil, path .. "." .. tostring(k) .. " appeared") end
end
local function copy(t) if type(t) ~= "table" then return t end local r = {} for k, v in pairs(t) do r[k] = copy(v) end return r end
local function openTab(key) if not (AureliaSettings and AureliaSettings:IsShown()) then ns.Settings:Open(key) else ns.Settings:SelectTab(key) end ASSERT_NO_ERRORS("tab " .. key) end
-- the control of a page with this label (a check box, a slider, a dropdown or a color row)
local function control(label)
  for i = #ALL_FRAMES, 1, -1 do
    local f = ALL_FRAMES[i]
    if f.getter and f.setter and type(f.label) == "table" and f.label._text == label and f:IsVisible() then return f end
  end
  error("no control '" .. label .. "'")
end
local function slide(label, v) local c = control(label); c.slider:SetValue(v); ASSERT_NO_ERRORS(label); return c end
local function near(a, b) return math.abs(a - b) < 1e-6 end

-- 1. a restart with nothing touched changes nothing
AureliaDB, GobsmackDB = nil, nil
start()
local t1 = relog(); local t2 = relog()
assert(t1 == t2, "a restart alone changed the saved settings")

-- 2. every control of every page is changed; after a restart the file and the window both still say so
openTab("general")
local changes = {}
local seen = {}
for _, tab in ipairs(ns.Settings.tabs) do
  local key = tab.def.key
  if key ~= "profiles" and key ~= "about" and key ~= "wheel" then   -- the wheel editor: pages and slots are changed below
    openTab(key)
    for _, f in ipairs(ALL_FRAMES) do
      local label = type(f.label) == "table" and f.label._text or nil
      if not seen[f] and f.getter and f.setter and f:IsVisible() and label and label ~= "" and label ~= "Enable Aurelia" and label ~= "Color theme" then
        seen[f] = true
        local v = f.getter()
        local nv
        if type(v) == "boolean" then nv = not v
        elseif type(v) == "number" and f.slider then nv = near(v, f.slider._max) and f.slider._min or f.slider._max
        elseif type(v) == "table" and type(v[1]) == "number" then nv = { 0.11, 0.22, 0.33, 0.45 }
        elseif f.GetItems then for _, it in ipairs(f:GetItems()) do if it.value ~= v then nv = it.value end end end
        if nv ~= nil then
          f.setter(nv); ASSERT_NO_ERRORS("set " .. label)
          changes[#changes + 1] = { tab = key, label = label, f = f }
        end
      end
    end
  end
end
assert(#changes >= 45, "controls changed: " .. #changes)
-- what each control says once all of them were changed (an opacity has a slider and a place in its color row)
for _, c in ipairs(changes) do c.want = copy(c.f.getter()); c.f = nil end
-- and what has no control: pages and slots, where the wheel and the windows stand, the minimap button
ns.db.pages[1].name = "Mine"; ns.db.pages[1].n = 7
ns.db.pages[1].slots[2] = { t = "custom", name = "Hi", icon = "wave", cmd = "/wave\nhello there" }
ns.db.pages[1].slots[3] = { t = "page", page = 2 }
ns.db.pages[1].slots[5] = nil
table.insert(ns.db.pages, ns.NewPage("Sixth", 5))
ns.db.position.mode, ns.db.position.x, ns.db.position.y = "fixed", -210, 95
ns.db.lastPage = 3
ns.global.minimap.angle = 37.5; ns.global.settingsPos = { "TOPLEFT", "TOPLEFT", 120, -80 }
local before = copy(AureliaDB)
relog()
same(before, AureliaDB, "db"); same(AureliaDB, before, "db")
assert(ns.db.pages[1].name == "Mine" and ns.db.pages[1].n == 7 and ns.db.pages[1].slots[2].cmd == "/wave\nhello there" and ns.db.pages[1].slots[5] == nil)
assert(#ns.db.pages == 6 and ns.db.position.mode == "fixed" and ns.db.position.x == -210 and ns.db.lastPage == 3)
openTab("general")
local got = 0
for _, c in ipairs(changes) do
  openTab(c.tab)
  local now = control(c.label).getter()
  if type(now) == "table" then
    for i = 1, 4 do assert(near(now[i], c.want[i]), c.label .. " color " .. i .. ": " .. tostring(c.want[i]) .. " became " .. tostring(now[i])) end
  elseif type(now) == "number" then assert(near(now, c.want), c.label .. ": " .. tostring(c.want) .. " became " .. tostring(now))
  else assert(now == c.want, c.label .. ": " .. tostring(c.want) .. " became " .. tostring(now)) end
  got = got + 1
end
assert(got == #changes)
-- five more restarts: the file never changes by itself
local a = relog()
for i = 1, 5 do local b = relog(); assert(a == b, "restart " .. i .. " changed the file"); a = b end
print("T22 2 ok: " .. #changes .. " controls kept")

-- 3. opacity. Set by hand, it survives a restart AND a change of theme (it used to be thrown away by the theme).
AureliaDB, GobsmackDB = nil, nil
start(); openTab("appearance")
slide("Opacity of the whole wheel", 0.55)
slide("Soft shade behind each emote (0 = none)", 0.1)
slide("Haze opacity", 0.8)
local L = ns.db.look
assert(near(L.opacity, 0.55) and near(L.colors.shade[4], 0.1) and near(L.colors.backdrop[4], 0.8) and L.theme == "custom")
assert(L.ownAlpha.shade and L.ownAlpha.backdrop and not L.ownAlpha.hover)
pickDropdownItem("Moonlight")
L = ns.db.look
assert(L.theme == "moonlight", "the theme is taken")
assert(near(L.colors.shade[4], 0.1) and near(L.colors.backdrop[4], 0.8) and near(L.opacity, 0.55), "the player's own opacity outlives a theme")
local moon = ns.themeByKey.moonlight.colors
for i = 1, 3 do assert(L.colors.hover[i] == moon.hover[i] and L.colors.text[i] == moon.text[i]) end
assert(L.colors.hover[4] == moon.hover[4] and L.colors.sigil[4] == moon.sigil[4], "an opacity that was never touched is the theme's")
pickDropdownItem("High contrast")
L = ns.db.look
assert(near(L.colors.shade[4], 0.1) and L.colors.hover[4] == 1, "also on the theme with the strongest shade")
relog(); openTab("appearance")
L = ns.db.look
assert(L.theme == "contrast" and near(L.opacity, 0.55) and near(L.colors.shade[4], 0.1) and near(L.colors.backdrop[4], 0.8) and L.ownAlpha.shade == true)
assert(near(control("Opacity of the whole wheel").getter(), 0.55) and near(control("Soft shade behind each emote (0 = none)").getter(), 0.1))
assert(control("Color theme").getter() == "contrast")
-- the small opacity slider beside a color counts as set by hand too; the color itself is the theme's again
local row = control("Rune in the middle")
row.alpha.slider:SetValue(0.2); ASSERT_NO_ERRORS("alpha of a color")
assert(near(ns.db.look.colors.sigil[4], 0.2) and ns.db.look.ownAlpha.sigil == true)
row.setter({ 0.9, 0.1, 0.1, 0.2 })
pickDropdownItem("Rose")
local rose = ns.themeByKey.rose.colors
assert(near(ns.db.look.colors.sigil[4], 0.2) and ns.db.look.colors.sigil[1] == rose.sigil[1], "color from the theme, opacity from the player")
-- "Reset appearance" forgets them: every opacity is a theme's again
CLICK("Reset appearance to default"); CLICK("Reset")
assert(next(ns.db.look.ownAlpha) == nil and ns.db.look.theme == "gilded" and ns.db.look.colors.shade[4] == 0.38)
pickDropdownItem("Monochrome")
assert(ns.db.look.theme == "mono" and ns.db.look.colors.shade[4] == 0.30, "after a reset a theme sets every opacity again")
-- the same theme chosen again (to get its colors back) keeps the player's opacity too
slide("Soft shade behind each emote (0 = none)", 0.15); assert(ns.db.look.theme == "custom")
pickDropdownItem("Monochrome"); assert(ns.db.look.theme == "mono" and near(ns.db.look.colors.shade[4], 0.15))
-- another profile starts clean: its opacities are not this one's
assert(ns.CreateProfile("Other", false)); assert(ns.SetProfile("Other")); ns.Settings:RefreshAll()
pickDropdownItem("Ember"); assert(ns.db.look.colors.shade[4] == ns.themeByKey.ember.colors.shade[4] and next(ns.db.look.ownAlpha) == nil)
assert(ns.SetProfile("Default")); ns.Settings:RefreshAll(); assert(near(ns.db.look.colors.shade[4], 0.15) and ns.db.look.ownAlpha.shade)
ns.ResetProfile(); ns.Settings:RefreshAll(); pickDropdownItem("Monochrome"); assert(ns.db.look.colors.shade[4] == 0.30)
-- a profile saved by 1.2.7 (no list of own opacities): nothing breaks, the theme works as before
ns.db.look.ownAlpha = nil; ns.db.look.colors.shade[4] = 0.05
relog()
assert(type(ns.db.look.ownAlpha) == "table" and next(ns.db.look.ownAlpha) == nil and near(ns.db.look.colors.shade[4], 0.05), "kept through the update")
ns.db.look.ownAlpha = { shade = true, nosuch = true, hover = "yes" }
relog(); assert(ns.db.look.ownAlpha.shade == true and ns.db.look.ownAlpha.nosuch == nil and ns.db.look.ownAlpha.hover == nil)
print("T22 3 ok")

-- 4. the Library page: its category and its "hide" box are kept (they were forgotten at every start)
AureliaDB, GobsmackDB = nil, nil
start(); openTab("library")
assert(ns.global.library.cat == "all" and ns.global.library.hideUnavail == false)
local hide = FIND("Hide emotes this client doesn't have", "Button", "label")
assert(hide, "the hide box"); hide._scripts.OnClick(hide); ASSERT_NO_ERRORS("hide")
local catKey = ns.CATEGORIES[2].key
local dd
for _, f in ipairs(ALL_FRAMES) do if f.button and f.GetItems and f:IsVisible() and f.getter() == "all" then dd = f end end
assert(dd, "the category menu"); dd.setter(catKey); dd:Refresh()
assert(ns.global.library.cat == catKey and ns.global.library.hideUnavail == true)
relog(); openTab("library")
assert(ns.global.library.cat == catKey and ns.global.library.hideUnavail == true, "kept in the file")
hide = FIND("Hide emotes this client doesn't have", "Button", "label")
assert(hide.getter() == true, "the box shows it")
local shown
for _, f in ipairs(ALL_FRAMES) do if f.button and f.GetItems and f:IsVisible() and f.getter() == catKey then shown = true end end
assert(shown, "the category menu shows it")
-- the popup picker keeps its own, as before: it starts on every category, and does not write to the saved ones
ns.OpenEmotePicker(function() end); ASSERT_NO_ERRORS("picker")
assert(AureliaPicker.grid.filter.cat == "all" and ns.global.library.cat == catKey)
AureliaPicker.bar.cat.setter(ns.CATEGORIES[3].key); assert(ns.global.library.cat == catKey)
AureliaPicker:Hide()
-- a broken saved value does no harm
ns.global.library = { cat = "nosuch", hideUnavail = "x" }; relog()
assert(ns.global.library.cat == "all" and ns.global.library.hideUnavail == true)
ns.global.library = 5; relog(); assert(type(ns.global.library) == "table" and ns.global.library.cat == "all")
print("T22 4 ok")

-- 5. something unreadable gets into the settings: it is taken out at logout, so the file can always be read back
AureliaDB, GobsmackDB = nil, nil
start()
ns.db.look.opacity = 0 / 0; ns.db.look.scale = math.huge; ns.db.look.colors.hover[2] = 0 / 0
ns.db.position.x = -math.huge; ns.db.junk = function() end; ns.db.pages[2].slots[1] = { t = "emote", key = "wave", f = print }
ns.global.settingsPos = { "CENTER", "CENTER", 0 / 0, 4 }; ns.global.minimap.angle = 0 / 0
ns.global.loop = {}; ns.global.loop.again = ns.global.loop
AureliaDB[true] = 1
ns.db.look.radius = 200; ns.db.mode = "click"
local text = saved()
assert(not text:find("nan", 1, true) and not text:find("inf", 1, true), "nothing unreadable is written")
restart(text)
assert(ns.db.look.opacity == 1 and ns.db.look.scale == 1 and ns.db.position.x == 0 and ns.global.minimap.angle == 215, "what was broken has its default")
assert(ns.db.look.radius == 200 and ns.db.mode == "click" and ns.db.pages[2].slots[1].key == "wave", "what was right beside it is kept")
assert(ns.db.look.colors.hover[1] == ns.themeByKey.gilded.colors.hover[1] and ns.db.look.colors.hover[2] == ns.themeByKey.gilded.colors.hover[2])
openTab("appearance"); openTab("general"); ASSERT_NO_ERRORS("window after a mended file")
-- the old name's table is cleaned as well when it is still there
GobsmackDB = { x = 0 / 0, y = 2 }; text = saved(); assert(not text:find("nan", 1, true)); restart(text); assert(GobsmackDB.y == 2 and GobsmackDB.x == nil)
print("T22 5 ok")

-- 6. "Delete ALL data": nothing of it comes back at the next start, not from the old name's table either
AureliaDB, GobsmackDB = nil, { dbVersion = 1, profiles = { Default = { mode = "click" } }, chars = {}, global = { welcome = false } }
start(); assert(ns.db.mode == "click" and ns.migratedFromOldName, "the old name's settings are taken over")
openTab("about")
CLICK("Delete ALL Aurelia data and reload"); CLICK("Delete and reload")
assert(RELOADED and AureliaDB == nil)
local gone = saved(); assert(GobsmackDB == nil, "the old name's copy goes with it")
restart(gone); assert(ns.db.mode == "hold" and not ns.migratedFromOldName, "really gone")

-- 7. profiles: each keeps its own settings, and the choice is kept for the character
AureliaDB, GobsmackDB = nil, nil
start()
ns.db.look.opacity = 0.4
assert(ns.CreateProfile("Alt", false)); assert(ns.SetProfile("Alt")); ns.db.look.opacity = 0.9; ns.db.mode = "click"
relog()
assert(ns.profileName == "Alt" and near(ns.db.look.opacity, 0.9) and ns.db.mode == "click")
assert(ns.SetProfile("Default") and near(ns.db.look.opacity, 0.4) and ns.db.mode == "hold")
relog(); assert(ns.profileName == "Default" and near(ns.db.look.opacity, 0.4))
-- export and import still carry the look (the list of own opacities is not part of a shared string)
local s = ns.ExportProfile(); assert(ns.ImportProfile(s, "Copy")); assert(near(AureliaDB.profiles.Copy.look.opacity, 0.4))
ASSERT_NO_ERRORS("end")
print("T22 OK")
