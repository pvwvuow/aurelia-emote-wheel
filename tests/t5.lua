dofile("tests/common.lua")
local S = ns.Settings
SlashCmdList.AURELIA("")
dofile("tests/helpers.lua")

-- ---------- library filters ----------
S:SelectTab("library")
local function countGrid()
  local n = 0
  for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.emote and f:IsVisible() then n = n + 1 end end
  return n
end
local base = countGrid()
print("library shows", base)
assert(base == 258, "all emotes listed " .. base)
local search = EDIT_WITH_PLACEHOLDER("Search emotes...")
TYPE(search, "dan")
local c = countGrid()
print("search 'dan' ->", c)
assert(c >= 1 and c < 10)
TYPE(search, "")
assert(countGrid() == 258)
TYPE(search, "Zzzz")
assert(countGrid() == 0)
TYPE(search, "")
-- category
pickDropdownItem("Hostile")
TYPE(search, "")
local hostile = countGrid()
print("hostile", hostile)
assert(hostile > 20 and hostile < 258)
-- hide unavailable check
pickDropdownItem("All categories")
local chk = FIND("Hide emotes this client doesn't have", "Button", "label")
assert(chk, "hide check")
chk._scripts.OnClick(chk)
local avail = countGrid()
print("only available:", avail)
assert(avail == ns.availableCount, "available count matches " .. avail .. " vs " .. tostring(ns.availableCount))
chk._scripts.OnClick(chk)
assert(countGrid() == 258)

-- ---------- keybind capture ----------
S:SelectTab("general")
local kbs = {}
for _, f in ipairs(ALL_FRAMES) do if f.action == "AURELIA_WHEEL" and f.Apply and f:IsVisible() then kbs[#kbs + 1] = f end end
assert(#kbs == 2, "two key buttons for wheel")
local kb1, kb2 = kbs[1], kbs[2]
print("kb1 label before:", kb1.text._text)
kb1._scripts.OnClick(kb1)             -- start capture
assert(kb1.capturing)
SHIFT = true
AureliaCapture._scripts.OnKeyDown(AureliaCapture, "F7")
SHIFT = false
assert(not kb1.capturing)
assert(BINDINGS["SHIFT-F7"] == "AURELIA_WHEEL", "bound")
assert(BINDINGS["ALT-G"] == nil, "old key removed")
print("kb1 label after:", kb1.text._text)
assert(kb1.text._text == "Shift+F7")
-- modifier keys only are ignored
kb2._scripts.OnClick(kb2)
AureliaCapture._scripts.OnKeyDown(AureliaCapture, "LSHIFT")
assert(kb2.capturing, "still waiting after modifier")
AureliaCapture._scripts.OnMouseDown(AureliaCapture, "Button4")
assert(BINDINGS["BUTTON4"] == "AURELIA_WHEEL")
assert(kb2.text._text == "Mouse 4")
-- conflict message
BINDINGS["F9"] = "TOGGLEWORLDMAP"
kb2._scripts.OnClick(kb2)
AureliaCapture._scripts.OnKeyDown(AureliaCapture, "F9")
assert(BINDINGS["F9"] == "AURELIA_WHEEL" and BINDINGS["BUTTON4"] == nil)
local last = CHAT[#CHAT]
print("chat:", last)
-- escape cancels
kb2._scripts.OnClick(kb2)
AureliaCapture._scripts.OnKeyDown(AureliaCapture, "ESCAPE")
assert(not kb2.capturing and BINDINGS["F9"] == "AURELIA_WHEEL")
-- wheel capture
kb2._scripts.OnClick(kb2)
AureliaCapture._scripts.OnMouseWheel(AureliaCapture, 1)
assert(BINDINGS["MOUSEWHEELUP"] == "AURELIA_WHEEL")
-- combat blocks
IN_COMBAT = true
kb1._scripts.OnClick(kb1)
assert(not kb1.capturing, "no capture in combat")
IN_COMBAT = false
-- clear button
local xs = {}
for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.icon and f.onClick and f:IsVisible() and f._parent and f._parent._w == 740 then xs[#xs+1] = f end end
print("clear buttons", #xs)
xs[1]._scripts.OnClick(xs[1])
assert(BINDINGS["SHIFT-F7"] == nil)
ASSERT_NO_ERRORS("keybinds")
assert(SAVED_BINDINGS and SAVED_BINDINGS > 0)

-- ---------- colors ----------
S:SelectTab("appearance")
local sw
for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.color and f:IsVisible() then sw = f break end end
assert(sw, "swatch")
sw._scripts.OnClick(sw)
assert(PICKER, "picker called")
PICK_RGB = { 0.9, 0.1, 0.2 }
PICKER.swatchFunc()
local cur = ns.db.look.colors.shade
assert(math.abs(cur[1] - 0.9) < 1e-6 and ns.db.look.theme == "custom", "color stored, theme custom")
-- theme change resets
pickDropdownItem("Moonlight")
assert(ns.db.look.theme == "moonlight" and ns.db.look.colors.hover[3] > 0.9)
ASSERT_NO_ERRORS("colors")

-- ---------- sliders write the db ----------
local function sliderByLabel(label)
  for _, f in ipairs(ALL_FRAMES) do if f.label and f.label._text == label and f.slider and f:IsVisible() then return f end end
end
local r = sliderByLabel("Radius (distance of the emotes from the center)")
assert(r, "radius slider")
r.slider:SetValue(200)
assert(ns.db.look.radius == 200, "radius saved: " .. tostring(ns.db.look.radius))
r.slider:SetValue(131)   -- not on step -> rounds to 130
print("radius after 131:", ns.db.look.radius)
assert(ns.db.look.radius == 130)

-- ---------- profiles ----------
S:SelectTab("profiles")
local nameEdit = EDIT_WITH_PLACEHOLDER("Name for a new profile")
TYPE(nameEdit, "Alt Profile")
CLICK("Copy the current profile")
assert(ns.profileName == "Alt Profile", "switched to new profile")
assert(#ns.db.pages == #AureliaDB.profiles.Default.pages)
ns.db.look.radius = 222
-- duplicate name rejected
TYPE(nameEdit, "Alt Profile")
CLICK("Create blank profile")
assert(ns.profileName == "Alt Profile")
CLICK("Give this character its own profile")
assert(ns.profileName == "Tester-Realm")
assert(ns.db.look.radius == 222, "copy keeps values")
-- rename
local rn = EDIT_WITH_PLACEHOLDER("New name for the active profile")
TYPE(rn, "Renamed")
CLICK("Rename")
assert(ns.profileName == "Renamed" and AureliaDB.profiles["Renamed"] and not AureliaDB.profiles["Tester-Realm"])
assert(AureliaDB.chars["Tester-Realm"] == "Renamed")
-- switch via dropdown
pickDropdownItem("Default")
assert(ns.profileName == "Default")
-- delete current
pickDropdownItem("Renamed")
CLICK("Delete this profile"); CLICK("Delete")
assert(AureliaDB.profiles["Renamed"] == nil)
assert(AureliaDB.profiles[ns.profileName], "fell back to an existing profile: " .. tostring(ns.profileName))
-- export dialog / import
CLICK("Export this profile")
local exported
for _, f in ipairs(ALL_FRAMES) do if f._kind == "EditBox" and f._text:sub(1, 5) == "AUR1:" then exported = f._text end end
assert(exported, "export text shown")
CLICK("Import a profile...")
-- fill the import box
local box
for _, f in ipairs(ALL_FRAMES) do if f._kind == "EditBox" and f:IsVisible() and f._maxletters == nil and f._parent and f._parent._parent == nil then end end
local dlgEdit = AureliaDB and nil
-- find dialog via the OK button labelled "Import"
local imp = FIND("Import")
assert(imp, "import button")
local dlg = imp._parent
dlg.edit:SetText("garbage")
imp._scripts.OnClick(imp)
print("import status:", dlg.status._text)
assert(dlg.status._text ~= "", "bad import reports")
dlg.edit:SetText(exported)
local before = 0 for _ in pairs(AureliaDB.profiles) do before = before + 1 end
imp._scripts.OnClick(imp)
local after = 0 for _ in pairs(AureliaDB.profiles) do after = after + 1 end
assert(after == before + 1, "profile imported")
print("active after import:", ns.profileName)
ASSERT_NO_ERRORS("profiles")

-- ---------- general tab toggles ----------
S:SelectTab("general")
local cb = FIND("Show the minimap button", "Button", "label")
assert(cb)
cb._scripts.OnClick(cb)
assert(ns.global.minimap.hide == true and not ns.Minimap.button:IsShown())
cb._scripts.OnClick(cb)
assert(not ns.global.minimap.hide and ns.Minimap.button:IsShown())

-- ---------- slash commands ----------
local sl = SlashCmdList.AURELIA
NOW = NOW + 10
sl("do dance")
assert(PERFORMED[#PERFORMED][1] == "DANCE", "do dance")
NOW = NOW + 10
sl("do high five")
print("do 'high five' ->", PERFORMED[#PERFORMED][1])
sl("page next"); sl("page prev"); sl("page 2"); sl("profile Default"); sl("minimap"); sl("minimap"); sl("list"); sl("help"); sl("wheel"); sl("wheel")
assert(not ns.Wheel.isOpen)
sl("settings")
ASSERT_NO_ERRORS("slash")
-- addon compartment + canvas
assert(CANVAS and COMPARTMENT, "registered in options and compartment")
COMPARTMENT.func()
REPORT_UNDEF()
print("T5 OK")
