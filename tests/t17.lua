-- the wheel editor and the small widgets
dofile("tests/common.lua")
dofile("tests/helpers.lua")
local S, UI, db = ns.Settings, ns.UI, ns.db
S:Open("wheel")
local api = S.tabs.wheel.api
local view = api.view
db.pages[1].slots[1] = { t = "custom", name = "Alpha", icon = "", cmd = "/s one" }
db.pages[1].slots[2] = { t = "custom", name = "Beta", icon = "", cmd = "/s two" }
ns.Fire("PAGES_CHANGED")
local function edits()
  local r = {}
  for _, f in ipairs(ALL_FRAMES) do if f.edit and f.SetValue and f:IsVisible() then r[#r + 1] = f end end
  return r
end
view.onSlotClick(1)
local e = edits()
assert(#e == 4, "page name + three custom fields, got " .. #e)
local nameEdit, cName, cIcon, cCmd = e[1], e[2], e[3], e[4]
assert(cName:GetValue() == "Alpha" and cIcon.placeholder and cCmd.Place, "fields identified")

-- 1) typing in a field, then clicking another slot: the field must show (and edit) the new slot
cName.edit:SetFocus()
TYPE(cName, "Alpha!")
assert(db.pages[1].slots[1].name == "Alpha!")
view.onSlotClick(2)
assert(not cName.edit:HasFocus(), "the field lets go of the keyboard")
assert(cName:GetValue() == "Beta", "the field shows the new slot, got " .. cName:GetValue())
TYPE(cName, "Beta!")
assert(db.pages[1].slots[2].name == "Beta!" and db.pages[1].slots[1].name == "Alpha!", "each slot keeps its own name")
-- same slot, still typing: the keyboard stays
cName.edit:SetFocus(); TYPE(cName, "Beta!!")
ns.Fire("PAGES_CHANGED")
assert(cName.edit:HasFocus(), "refresh of the same slot does not interrupt typing")
cName.edit:ClearFocus()
-- the command box too
cCmd.edit:SetFocus(); view.onSlotClick(1)
assert(not cCmd.edit:HasFocus() and cCmd:GetValue() == "/s one")

-- 2) page name: empty name + switching page -> the old page gets its number back, the field follows
nameEdit.edit:SetFocus(); TYPE(nameEdit, "")
assert(db.pages[1].name == "")
local row2
for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.index == 2 and f.hl and f:IsVisible() then row2 = f end end
assert(row2, "page row 2")
row2._scripts.OnClick(row2)
assert(S.wheelPage == 2 and not nameEdit.edit:HasFocus())
assert(nameEdit:GetValue() == db.pages[2].name, "field shows page 2")
assert(db.pages[1].name == "Page 1", "empty name repaired: " .. tostring(db.pages[1].name))
TYPE(nameEdit, "Second"); assert(db.pages[2].name == "Second" and db.pages[1].name == "Page 1")
-- adding a page while the name field has the keyboard
nameEdit.edit:SetFocus()
CLICK("Add page")
assert(not nameEdit.edit:HasFocus() and nameEdit:GetValue() == db.pages[S.wheelPage].name, "new page shown in the field")
-- names are cut on whole letters
local cyr = "\208\159\209\128\208\184\208\178\208\181\209\130"
TYPE(nameEdit, string.rep(cyr, 5)) -- 60 bytes
assert(#db.pages[S.wheelPage].name == 40, "40 bytes kept")
TYPE(nameEdit, "x" .. string.rep(cyr, 5))
assert(#db.pages[S.wheelPage].name == 39, "never half a letter: " .. #db.pages[S.wheelPage].name)

-- 3) the little icon next to the icon field follows the typing
S.wheelPage = 1; api.refresh(); view.onSlotClick(1)
local tex
for _, f in ipairs(ALL_FRAMES) do
  if f._kind == "Texture" and f._parent and f._parent._parent == cIcon._parent and f._w == 22 and f._parent._w == 46 then tex = f end
end
assert(tex, "icon preview texture")
TYPE(cIcon, "dance")
assert(tex._tex == ns.emoteByKey.dance.icon, "preview follows the icon field")

-- 4) a long text in the command box scrolls with the cursor
assert(cCmd.offset == 0)
cCmd.edit._scripts.OnCursorChanged(cCmd.edit, 0, -300, 2, 14)
assert(cCmd.offset > 0, "box scrolled down to the cursor")
local off = cCmd.offset
cCmd.edit._scripts.OnCursorChanged(cCmd.edit, 0, -10, 2, 14)
assert(cCmd.offset < off, "and back up")
cCmd.edit._scripts.OnCursorChanged(cCmd.edit, 0, -300, 2, 14)
cCmd:SetValue("short"); assert(cCmd.offset == 0, "new text starts at the top")

-- 5) long menus show that there is more
local items = {}
for i = 1, 20 do items[i] = { value = i, text = "item " .. i } end
UI.OpenMenu(nameEdit, items, function() end, 1)
assert(AureliaMenu.more:IsShown() and not AureliaMenu.less:IsShown(), "more below")
AureliaMenu._scripts.OnMouseWheel(AureliaMenu, -1)
assert(AureliaMenu.more:IsShown() and AureliaMenu.less:IsShown(), "more above and below")
for i = 1, 5 do AureliaMenu._scripts.OnMouseWheel(AureliaMenu, -1) end
assert(not AureliaMenu.more:IsShown() and AureliaMenu.less:IsShown(), "end of the list")
AureliaMenu:Hide()
UI.OpenMenu(nameEdit, { { value = 1, text = "a" }, { value = 2, text = "b" } }, function() end, 1)
assert(not AureliaMenu.more:IsShown() and not AureliaMenu.less:IsShown(), "short list: no arrows")
AureliaMenu:Hide()

-- 6) key capture: closes when a fight starts, and never touches the combat-restricted keyboard call
S:SelectTab("general")
local called = 0
local kb
for _, f in ipairs(ALL_FRAMES) do if f.action == "AURELIA_WHEEL" and f.Apply and f:IsVisible() then kb = f break end end
kb._scripts.OnClick(kb, "LeftButton")
assert(AureliaCapture:IsShown())
rawset(AureliaCapture, "SetPropagateKeyboardInput", function() called = called + 1 end)
AureliaCapture._scripts.OnKeyDown(AureliaCapture, "LSHIFT")
AureliaCapture._scripts.OnShow(AureliaCapture)
assert(called == 0, "SetPropagateKeyboardInput is not used")
FIRE_EVENT("PLAYER_REGEN_DISABLED")
assert(not AureliaCapture:IsShown() and not kb.capturing, "capture ends when combat starts")

-- 7) another profile: an open question about the old one goes away
S:SelectTab("wheel")
assert(ns.CreateProfile("Other", false))
UI.Confirm("Delete page", "really?", function() error("must not run") end)
assert(AureliaConfirm:IsShown())
ns.SetProfile("Other")
assert(not AureliaConfirm:IsShown(), "question closed with the profile change")
ASSERT_NO_ERRORS("t17")
print("T17 OK")
