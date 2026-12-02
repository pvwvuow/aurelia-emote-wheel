dofile("tests/common.lua")
local S = ns.Settings
SlashCmdList.AURELIA("")

function FIND(label, kind)
  for i = #ALL_FRAMES, 1, -1 do
    local f = ALL_FRAMES[i]
    if f._kind == (kind or "Button") and f.text and f.text._text == label and f:IsVisible() then return f end
  end
end
function CLICK(label, btn)
  local b = FIND(label)
  assert(b, "no visible button '" .. label .. "'")
  assert(b._scripts.OnClick, "button without OnClick: " .. label)
  b._scripts.OnClick(b, btn or "LeftButton")
  ASSERT_NO_ERRORS("click " .. label)
end
function EDIT_WITH_PLACEHOLDER(ph)
  for _, f in ipairs(ALL_FRAMES) do
    if f.edit and f.placeholder and f.placeholder._text == ph and f:IsVisible() then return f end
  end
end

S:SelectTab("wheel")
local pages = ns.db.pages
assert(S.wheelPage == 1)
local n0 = #pages

-- add page
CLICK("Add page")
assert(#pages == n0 + 1 and S.wheelPage == 2, "page added after current")
-- duplicate
CLICK("Duplicate")
assert(#pages == n0 + 2 and S.wheelPage == 3)
-- move up / down
local nameBefore = pages[3].name
CLICK("Move up")
assert(pages[2].name == nameBefore and S.wheelPage == 2)
CLICK("Move down")
assert(pages[3].name == nameBefore and S.wheelPage == 3)
-- name edit
local nameEdit
for _, f in ipairs(ALL_FRAMES) do if f.edit and f.onChange and f:IsVisible() and f._w == 330 and f.onCommit then nameEdit = f end end
assert(nameEdit, "name edit found")
nameEdit.edit:SetText("My Page"); nameEdit.edit._scripts.OnTextChanged(nameEdit.edit, true)
assert(pages[3].name == "My Page", "rename works")
-- slot click -> select slot 5 via preview
local view
for _, f in ipairs(ALL_FRAMES) do end
-- find slot buttons of preview view: buttons with index and OnClick created by view
local slots = {}
for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.index and f.icon and f._scripts.OnClick and f:IsVisible() then slots[f.index] = f end end
assert(slots[5], "preview slot 5 exists")
slots[5]._scripts.OnClick(slots[5], "LeftButton")
assert(S.wheelSel == 5)
-- change slot type to emote -> picker opens
local function pickDropdownItem(label, itemText)
  -- open dropdown whose label text matches, choose item
  for _, f in ipairs(ALL_FRAMES) do
    if f.label and f.label._text == label and f.button and f:IsVisible() then
      f.button._scripts.OnClick(f.button, "LeftButton")
      local menu = AureliaMenu
      assert(menu and menu:IsShown(), "menu shown")
      for _, row in ipairs(menu.rows) do
        if row:IsShown() and row.text._text == itemText then row._scripts.OnClick(row); ASSERT_NO_ERRORS("menu " .. itemText) return true end
      end
      error("item not in menu: " .. itemText)
    end
  end
  error("dropdown not found: " .. label)
end
pickDropdownItem("What this slot does", "An emote")
assert(pages[3].slots[5] and pages[3].slots[5].t == "emote")
assert(AureliaPicker and AureliaPicker:IsShown(), "picker opened")
-- pick an emote from grid: click the first visible emote button
local picked
for _, f in ipairs(ALL_FRAMES) do
  if f._kind == "Button" and f.emote and f:IsVisible() then
    local a = f._parent
    while a and a ~= AureliaPicker do a = a._parent end
    if a == AureliaPicker then picked = f break end
  end
end
assert(picked, "grid button in picker")
local pk = picked.emote.key
picked._scripts.OnClick(picked, "LeftButton")
assert(pages[3].slots[5].key == pk, "emote assigned: " .. tostring(pages[3].slots[5].key) .. " vs " .. pk)
assert(not AureliaPicker:IsShown())
-- picker search filter
-- custom type
pickDropdownItem("What this slot does", "Custom text or command")
assert(pages[3].slots[5].t == "custom")
-- type in custom fields
local function editNear(w) for _, f in ipairs(ALL_FRAMES) do if f.edit and f:IsVisible() and f._w == w and f.onChange then return f end end end
local cmd = editNear(238)
local found = {}
for _, f in ipairs(ALL_FRAMES) do if f.edit and f:IsVisible() and f.onChange then found[#found+1] = f end end
print("visible edits with onChange:", #found)
for _, f in ipairs(found) do
  if f._w == 238 and f._h == 110 then
    f.edit:SetText("/dance\nhello"); f.edit._scripts.OnTextChanged(f.edit, true)
  elseif f._w == 238 then
    f.edit:SetText("Party"); f.edit._scripts.OnTextChanged(f.edit, true)
  elseif f._w == 130 then
    f.edit:SetText("wave"); f.edit._scripts.OnTextChanged(f.edit, true)
  end
end
assert(pages[3].slots[5].name == "Party" and pages[3].slots[5].icon == "wave" and pages[3].slots[5].cmd:find("dance"), "custom fields saved")
-- run it
CLICK("Run it now")
-- page jump type
pickDropdownItem("What this slot does", "Jump to another page")
assert(pages[3].slots[5].t == "page")
-- swap
CLICK("Move >")
assert(S.wheelSel == 6 and pages[3].slots[6].t == "page")
CLICK("< Move")
assert(S.wheelSel == 5)
-- slot count
pickDropdownItem("Slots on this page", "16 slots")
assert(pages[3].n == 16)
pickDropdownItem("Slots on this page", "4 slots")
assert(pages[3].n == 4 and S.wheelSel == 4)
-- clear
CLICK("Clear")
assert(pages[3].slots[S.wheelSel] == nil)

-- page ref remap: slot on page 1 pointing at page 3, delete page 2
pages[1].slots[1] = { t = "page", page = 3 }
S.wheelPage = 2; ns.Fire("PAGES_CHANGED")
CLICK("Delete page")
-- confirm dialog -> click "Delete"
CLICK("Delete")
assert(#pages == n0 + 1, "page deleted")
assert(pages[1].slots[1].page == 2, "ref remapped to " .. tostring(pages[1].slots[1].page))
assert(pages[pages[1].slots[1].page].name == "My Page")
-- delete down to 1 page
while #pages > 1 do
  S.wheelPage = 1; ns.Fire("PAGES_CHANGED")
  CLICK("Delete page"); CLICK("Delete")
end
assert(#pages == 1)
CLICK("Delete page")   -- should show notice, not delete
assert(#pages == 1)

-- library tab: assign to slot
S:SelectTab("library")
local gridBtn
for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.emote and f:IsVisible() then gridBtn = f break end end
assert(gridBtn, "library grid button")
gridBtn._scripts.OnClick(gridBtn, "LeftButton")
CLICK("Perform now")
CLICK("Put it in the selected slot")
assert(S.currentTab == "wheel")
assert(pages[1].slots[S.wheelSel] and pages[1].slots[S.wheelSel].t == "emote")

-- filters in library
for _, f in ipairs(ALL_FRAMES) do
  if f.edit and f.placeholder and f.placeholder._text == "Search emotes..." and f:IsVisible() then
    f.edit:SetText("dan"); f.edit._scripts.OnTextChanged(f.edit, true)
  end
end
ASSERT_NO_ERRORS("filter")
local shown = 0
for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.emote and f:IsVisible() then shown = shown + 1 end end
print("emotes shown for 'dan':", shown)

print("T4 OK")
