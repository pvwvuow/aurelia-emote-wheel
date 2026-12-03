dofile("tests/common.lua")
local S, W = ns.Settings, ns.Wheel
local esc = CloseSpecialWindows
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
-- Esc closes one thing at a time, the topmost first
click(kb); assert(esc()); assert(not AureliaCapture:IsShown() and AureliaSettings:IsShown(), "esc closes only the capture")
assert(esc()); assert(not AureliaSettings:IsShown(), "second esc closes the window")
assert(not esc(), "nothing left for esc")
S:Open("profiles")
ns.UI.TextDialog("t", "h", "abc", nil)
assert(AureliaText:IsShown()); esc(); assert(not AureliaText:IsShown() and AureliaSettings:IsShown(), "esc closes only the text window")
ns.UI.Confirm("t", "b", function() end)
assert(AureliaConfirm:IsShown()); esc(); assert(not AureliaConfirm:IsShown() and AureliaSettings:IsShown(), "esc closes only the question")
-- a question on top of the text window: question first, then the text window, then the settings
ns.UI.TextDialog("t", "h", "abc", nil); ns.UI.Confirm("t", "b", function() end)
esc(); assert(not AureliaConfirm:IsShown() and AureliaText:IsShown())
esc(); assert(not AureliaText:IsShown() and AureliaSettings:IsShown())
-- the emote picker and a menu inside it
ns.OpenEmotePicker(function() end, "pick")
assert(AureliaPicker:IsShown())
ns.UI.OpenMenu(AureliaPicker, { { value = 1, text = "one" } }, function() end, 1)
assert(AureliaMenu:IsShown())
esc(); assert(not AureliaMenu:IsShown() and AureliaPicker:IsShown(), "menu first")
esc(); assert(not AureliaPicker:IsShown() and AureliaSettings:IsShown(), "then the picker")
-- the wheel over the settings: the wheel goes first
W:Open("click", nil, "settings"); assert(W.isOpen)
esc(); assert(not W.isOpen and AureliaSettings:IsShown(), "wheel first")
esc(); assert(not AureliaSettings:IsShown())
-- hiding the whole interface is not Esc
S:Open("general")
assert(AureliaEscape:IsShown() and AureliaEscape._parent ~= UIParent or AureliaEscape._noParent, "stand-in frame is independent of UIParent")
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
assert(not AureliaMenu:IsShown() and AureliaSettings:IsShown(), "esc closes only the menu")
esc()
assert(not AureliaSettings:IsShown())
assert(not AureliaEscape:IsShown(), "stand-in hidden when nothing is open")
-- the stand-in frame is shown exactly while something of Aurelia is open, however it was closed
-- (otherwise a later Esc would be swallowed, or would not reach the window)
local function standIn(expect, what) assert(AureliaEscape:IsShown() == expect, "stand-in after " .. what) end
standIn(false, "start")
W:Open("click"); standIn(true, "wheel open"); W:Close(); standIn(false, "wheel closed by itself")
S:Open("general"); standIn(true, "settings open"); AureliaSettings:Hide(); standIn(false, "settings hidden")
ns.UI.Confirm("t", "b"); standIn(true, "question"); AureliaConfirm:Hide(); standIn(false, "question closed")
ns.UI.TextDialog("t", "h", "abc", nil); standIn(true, "text"); AureliaText:Hide(); standIn(false, "text closed")
ns.OpenEmotePicker(function() end, "pick"); standIn(true, "picker"); AureliaPicker:Hide(); standIn(false, "picker closed")
ns.UI.OpenMenu(AureliaSettings, { { value = 1, text = "one" } }, function() end, 1); standIn(true, "menu"); AureliaMenu:Hide(); standIn(false, "menu closed")
ns.UI.CaptureKey("x", function() end); standIn(true, "capture"); AureliaCapture:Hide(); standIn(false, "capture closed")
ASSERT_NO_ERRORS("t7")
print("T7 OK")
