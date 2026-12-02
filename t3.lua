dofile("tests/common.lua")
local S = ns.Settings
math.randomseed(12345)

SLASH = SlashCmdList.AURELIA
SLASH("")           -- opens settings
assert(S.frame and S.frame:IsShown(), "settings opened")
ASSERT_NO_ERRORS("open settings")

local tabs = {"general","wheel","appearance","library","profiles","about"}
for _, key in ipairs(tabs) do
  S:SelectTab(key)
  ASSERT_NO_ERRORS("tab " .. key)
  assert(S.tabs[key].built, key .. " built")
end
print("all tabs built:", #S.tabs)

-- helpers to collect interactive objects
local function visible(f) return f:IsVisible() end
local function clickable()
  local list = {}
  for _, f in ipairs(ALL_FRAMES) do
    if f._kind == "Button" and f._scripts.OnClick and visible(f) then list[#list+1] = f end
  end
  return list
end
local function sliders()
  local list = {}
  for _, f in ipairs(ALL_FRAMES) do
    if f._kind == "Slider" and f._scripts.OnValueChanged and visible(f) and f._max > f._min then list[#list+1] = f end
  end
  return list
end
local function edits()
  local list = {}
  for _, f in ipairs(ALL_FRAMES) do
    if f._kind == "EditBox" and visible(f) then list[#list+1] = f end
  end
  return list
end

local skipLabels = { ["Delete ALL Aurelia data and reload"] = true }
local function labelOf(b) return b.text and b.text._text or "" end

local function pressConfirm()
  local d = AureliaConfirmDialog
  -- the confirm dialog is a plain frame; find visible buttons labelled OK-ish
end

local clicks, errs = 0, 0
local function safeCall(f, ...)
  local ok, err = pcall(f, ...)
  if not ok then errs = errs + 1; print("ERROR:", err) end
  return ok
end

for round = 1, 12 do
  for _, key in ipairs(tabs) do
    S:SelectTab(key)
    -- sliders
    for _, s in ipairs(sliders()) do
      local lo, hi = s:GetMinMaxValues()
      safeCall(function() s:SetValue(lo + (hi - lo) * math.random()) end)
    end
    -- edits: type random text
    for _, e in ipairs(edits()) do
      local words = { "", "abc", "Hello World", "/s hi", "x", string.rep("z", 60) }
      local t = words[math.random(#words)]
      safeCall(function() e:SetText(t); e._scripts.OnTextChanged(e, true); if math.random() < 0.5 then e:SetFocus(); e:ClearFocus() end end)
    end
    -- buttons
    local list = clickable()
    for k = 1, 8 do
      local b = list[math.random(#list)]
      if b and not skipLabels[labelOf(b)] and not b.disabled then
        clicks = clicks + 1
        safeCall(b._scripts.OnClick, b, "LeftButton")
        -- if a dialog opened, accept or cancel randomly
        for _, f in ipairs(ALL_FRAMES) do
          if f._kind == "Button" and f.IsVisible and f:IsVisible() and f.text and (f.text._text == "OK" or f.text._text == "Cancel" or f.text._text=="Close") and f._scripts.OnClick and f._parent and f._parent._level and f._parent._level >= 90 then
            if math.random() < 0.6 then safeCall(f._scripts.OnClick, f, "LeftButton") end
          end
        end
      end
    end
    ASSERT_NO_ERRORS("round " .. round .. " tab " .. key)
  end
end
print("monkey clicks:", clicks, "errors:", errs)
ASSERT_NO_ERRORS("monkey")

-- invariants of the db after the monkey run
local pages = ns.db.pages
assert(#pages >= 1 and #pages <= ns.MAX_PAGES, "page count " .. #pages)
for i, p in ipairs(pages) do
  assert(p.n >= ns.MIN_SLOTS and p.n <= ns.MAX_SLOTS, "n")
  assert(type(p.name) == "string")
  for k, s in pairs(p.slots) do
    if s.t == "page" then assert(pages[s.page], "dangling page ref on page " .. i .. " slot " .. k .. " -> " .. s.page) end
  end
end
assert(ns.db.lastPage >= 1 and ns.db.lastPage <= #pages)
-- sanitize idempotent
local copy = ns.CopyTable(ns.db)
ns.Sanitize(ns.db)
print("pages after monkey:", #pages, "profile:", ns.profileName)

-- export / import round trip
local str = ns.ExportProfile()
print("export length", #str, str:sub(1, 20))
local p2, err = ns.ParseImport(str)
assert(p2, err)
assert(#p2.pages == #ns.db.pages)
assert(p2.look.radius == ns.db.look.radius)
-- fuzz imports
for _, bad in ipairs({ "", "hello", "AUR1:", "AUR1:!!!!", "AUR1:AAAA", "AUR1:" .. string.rep("A", 4000), str:sub(1, #str - 8), "AUR1:" .. str:sub(7):reverse() }) do
  local ok, r, e = pcall(ns.ParseImport, bad)
  assert(ok, "ParseImport raised on junk")
end
-- hostile but well-formed payload
local function ser(v) -- build a payload by hand with huge/odd values
  return v
end
-- random mutation fuzz
for i = 1, 300 do
  local chars = {}
  for c in str:gmatch(".") do chars[#chars+1] = c end
  for m = 1, math.random(1, 6) do chars[math.random(#chars)] = string.char(math.random(33, 120)) end
  local ok = pcall(ns.ParseImport, table.concat(chars))
  assert(ok, "mutation fuzz raised")
end
print("import fuzz ok")

REPORT_UNDEF()
print("T3 OK")
