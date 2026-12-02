dofile("tests/common.lua")
local S, W = ns.Settings, ns.Wheel
local function esc()
  local found = false
  for _, name in ipairs(UISpecialFrames) do
    local f = _G[name]
    if f and f:IsShown() then f:Hide(); found = true end
  end
  return found
end
local function click(btn) btn._scripts.OnClick(btn, "LeftButton") end
local keys = {"general","wheel","appearance","library","profiles","about"}
for _, k in ipairs(keys) do
  S:Open(k)
  assert(AureliaSettings:IsShown(), k .. " open")
  assert(esc(), "esc found")
  assert(not AureliaSettings:IsShown(), "esc closes on " .. k)
  S:Open(k)
  -- X button
  local x
  for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.icon and f.onClick and f._parent == AureliaSettings then x = f end end
  assert(x, "x exists")
  click(x)
  assert(not AureliaSettings:IsShown(), "X closes on " .. k)
  -- footer Close
  S:Open(k)
  local foot
  for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.text and f.text._text == "Close" and f._parent == AureliaSettings then foot = f end end
  assert(foot, "footer close"); click(foot)
  assert(not AureliaSettings:IsShown(), "footer closes on " .. k)
end
-- with a dropdown menu, capture overlay, confirm, text dialog, picker, wheel open
S:Open("general")
local kb
for _, f in ipairs(ALL_FRAMES) do if f.action == "AURELIA_WHEEL" and f.Apply and f:IsVisible() then kb = f break end end
click(kb)
assert(AureliaCapture:IsShown())
AureliaCapture._scripts.OnMouseDown(AureliaCapture, "LeftButton")
assert(not AureliaCapture:IsShown(), "click cancels capture")
click(kb); esc(); assert(not AureliaCapture:IsShown() and not AureliaSettings:IsShown(), "esc closes capture and window")
S:Open("profiles")
ns.UI.TextDialog("t", "h", "abc", nil)
assert(AureliaText:IsShown()); esc(); assert(not AureliaText:IsShown() and not AureliaSettings:IsShown())
S:Open("general")
ns.UI.Confirm("t", "b", function() end)
assert(AureliaConfirm:IsShown()); esc(); assert(not AureliaConfirm:IsShown())
-- wheel opened from settings closes with the window
S:Open("general")
W:Open("click", nil, "settings")
assert(W.isOpen)
AureliaSettings:Hide()
assert(not W.isOpen, "wheel closed with settings")
-- /aur close
S:Open("general"); W:Open("click")
SlashCmdList["AURELIA"]("close")
assert(not AureliaSettings:IsShown() and not W.isOpen)
-- dropdown menu + esc
S:Open("general")
local dd
for _, f in ipairs(ALL_FRAMES) do if f._kind == "Button" and f.onClick and f._parent and f._parent.items and f:IsVisible() then dd = f break end end
click(dd)
assert(AureliaMenu:IsShown(), "menu open")
esc()
assert(not AureliaMenu:IsShown() and not AureliaSettings:IsShown())
ASSERT_NO_ERRORS("t7")
print("T7 OK")
