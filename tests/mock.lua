-- Minimal fake of the WoW UI API, enough to load Aurelia and drive it.
unpack = table.unpack
loadstring = load
math.atan2 = function(y, x) return math.atan(y, x) end
tinsert = table.insert
tremove = table.remove
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

ERRORS = {}
LOG = {}
local function logf(...) LOG[#LOG + 1] = table.concat({ ... }, " ") end

NOW = 1000
function GetTime() return NOW end

CURSOR = { 960, 540 }
-- back to where every fake frame has its middle (a wheel that opens around the cursor starts like this)
function CURSOR_HOME() CURSOR[1], CURSOR[2] = 960, 540 end
function GetCursorPosition() return CURSOR[1], CURSOR[2] end

IN_COMBAT = false
function InCombatLockdown() return IN_COMBAT end
SHIFT, CTRL, ALT = false, false, false
function IsShiftKeyDown() return SHIFT end
function IsControlKeyDown() return CTRL end
function IsAltKeyDown() return ALT end

function geterrorhandler()
    return function(e) ERRORS[#ERRORS + 1] = tostring(e) end
end

STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

-----------------------------------------------------------------------
-- frames / regions
-----------------------------------------------------------------------
ALL_FRAMES = {}
local Obj = {}
local noop = function() end

Obj.__index = function(t, k)
    local m = rawget(Obj, k)
    if m ~= nil then return m end
    if type(k) == "string" and k:match("^[A-Z]") then
        return noop
    end
    return nil
end

local function new(kind, parent)
    local o = setmetatable({}, Obj)
    o._kind = kind
    o._parent = parent
    o._scripts = {}
    o._hooks = {}
    o._shown = true
    o._w, o._h = 100, 100
    o._scale = 1
    o._level = 1
    o._text = ""
    o._points = {}
    o._value = 0
    o._min, o._max = 0, 100
    o._children = {}
    if parent and parent._children then parent._children[#parent._children + 1] = o end
    ALL_FRAMES[#ALL_FRAMES + 1] = o
    return o
end

function Obj:GetObjectType() return self._kind end
function Obj:GetParent() return self._parent end
function Obj:GetName() return self._name end
function Obj:SetSize(w, h) self._w, self._h = w, h end
function Obj:SetWidth(w) self._w = w end
function Obj:SetHeight(h) self._h = h end
function Obj:GetWidth() return self._w end
function Obj:GetHeight() return self._h end
function Obj:GetSize() return self._w, self._h end
function Obj:SetScale(s) assert(type(s) == "number" and s > 0, "bad scale") self._scale = s end
function Obj:GetScale() return self._scale end
function Obj:GetEffectiveScale()
    local p = self._parent
    return self._scale * ((p and p.GetEffectiveScale) and p:GetEffectiveScale() or 1)
end
function Obj:GetCenter() return 960, 540 end
function Obj:GetBottom() return 400 end
function Obj:GetTop() return 500 end
function Obj:GetLeft() return 100 end
function Obj:GetRight() return 200 end
function Obj:GetFrameLevel() return self._level end
function Obj:SetFrameLevel(l) assert(type(l) == "number", "level") self._level = l end
function Obj:GetFrameStrata() return "MEDIUM" end
function Obj:SetPoint(...)
    local n = select("#", ...)
    local a = { ... }
    assert(type(a[1]) == "string", "SetPoint needs a point name")
    self._points[a[1]] = a
    for i = 2, n do
        local v = a[i]
        if v ~= nil and type(v) ~= "number" and type(v) ~= "string" and type(v) ~= "table" then
            error("SetPoint bad arg " .. i)
        end
        if type(v) == "table" and v._kind == nil then error("SetPoint relativeTo is not a frame") end
    end
end
function Obj:ClearAllPoints() self._points = {} end
function Obj:SetAllPoints() self._points = { ALL = true } end
function Obj:GetNumPoints() local n = 0 for _ in pairs(self._points) do n = n + 1 end return n end

function Obj:Show()
    if not self._shown then
        self._shown = true
        self:_fire("OnShow")
    end
    self._shownCalled = true
end
function Obj:Hide()
    if self._shown then
        self._shown = false
        self:_fire("OnHide")
    end
end
function Obj:IsShown() return self._shown end
function Obj:IsVisible()
    local o = self
    while o do
        if not o._shown then return false end
        o = o._parent
    end
    return true
end

function Obj:_fire(name, ...)
    local f = self._scripts[name]
    if f then f(self, ...) end
    for _, h in ipairs(self._hooks[name] or {}) do h(self, ...) end
end
function Obj:SetScript(name, fn) self._scripts[name] = fn; self._hooks[name] = nil end
function Obj:GetScript(name) return self._scripts[name] end
function Obj:HookScript(name, fn)
    self._hooks[name] = self._hooks[name] or {}
    table.insert(self._hooks[name], fn)
end
function Obj:HasScript() return true end
function Obj:SetAttribute(k, v) self._attrs = self._attrs or {}; self._attrs[k] = v end
function Obj:GetAttribute(k) return self._attrs and self._attrs[k] end
function Obj:RegisterForClicks(...) self._clicks = { ... } end
function Obj:SetFrameRef(k, v) self._refs = self._refs or {}; self._refs[k] = v end
function Obj:GetFrameRef(k) return self._refs and self._refs[k] end
function Obj:RegisterEvent(e) self._events = self._events or {}; self._events[e] = true end
function Obj:UnregisterEvent(e) if self._events then self._events[e] = nil end end

function Obj:SetText(t)
    t = t == nil and "" or t
    assert(type(t) == "string" or type(t) == "number", "SetText needs string, got " .. type(t))
    self._text = tostring(t)
    if self._kind == "EditBox" then self:_fire("OnTextChanged", false) end
end
function Obj:GetText() return self._text end
function Obj:GetStringWidth() return #self._text * 6 end
function Obj:SetFont(path, size, flags)
    assert(type(path) == "string", "SetFont path")
    assert(type(size) == "number" and size > 0, "SetFont size")
    self._font = true
    self._fontPath = path
end
function Obj:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function Obj:SetTextColor(r, g, b, a)
    assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetTextColor numbers")
end
function Obj:SetColorTexture(r, g, b, a)
    assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetColorTexture numbers")
    assert(a == nil or type(a) == "number", "SetColorTexture alpha")
end
function Obj:SetVertexColor(r, g, b, a)
    assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetVertexColor numbers")
    assert(a == nil or type(a) == "number", "SetVertexColor alpha")
end
function Obj:SetTexture(t) self._tex = t end
function Obj:SetAlpha(a) assert(type(a) == "number", "SetAlpha") end
function Obj:SetRotation(r) assert(type(r) == "number", "SetRotation") end

function Obj:CreateTexture(name, layer, inherits, sub)
    local t = new("Texture", self)
    t._layer = layer
    return t
end
function Obj:CreateFontString(name, layer, inherits)
    local t = new("FontString", self)
    return t
end

-- slider
function Obj:SetMinMaxValues(a, b)
    self._min, self._max = a, b
    local v = math.max(a, math.min(b, self._value))
    if v ~= self._value then
        self._value = v
        self:_fire("OnValueChanged", v, false)
    end
end
function Obj:GetMinMaxValues() return self._min, self._max end
function Obj:SetValue(v)
    assert(type(v) == "number", "SetValue number")
    v = math.max(self._min, math.min(self._max, v))
    if v ~= self._value then
        self._value = v
        self:_fire("OnValueChanged", v, false)
    end
end
function Obj:GetValue() return self._value end
function Obj:GetThumbTexture()
    self._thumb = self._thumb or new("Texture", self)
    return self._thumb
end
function Obj:SetVerticalScroll(v) self._vscroll = v end
function Obj:GetVerticalScroll() return self._vscroll or 0 end
function Obj:SetScrollChild(c) self._scrollChild = c end

-- edit box
function Obj:SetFocus() self._focus = true; self:_fire("OnEditFocusGained") end
function Obj:ClearFocus() if self._focus then self._focus = false; self:_fire("OnEditFocusLost") end end
function Obj:HasFocus() return self._focus or false end
function Obj:SetCursorPosition() end
function Obj:HighlightText() end

function Obj:Raise() end
function Obj:SetHitRectInsets(l, r, t, b)
    assert(type(l) == "number" and type(r) == "number" and type(t) == "number" and type(b) == "number", "insets")
    self._insets = { l, r, t, b }
end
function Obj:IsMouseOver() return false end

function CreateFrame(kind, name, parent, template)
    assert(type(kind) == "string", "CreateFrame kind")
    assert(template == nil or template == "SecureActionButtonTemplate" or template == "InsecureActionButtonTemplate"
        or template == "SecureHandlerBaseTemplate" or template == "SecureHandlerClickTemplate"
        or template == "SecureActionButtonTemplate,SecureHandlerClickTemplate", "template used: " .. tostring(template))
    local f = new(kind, parent or UIParent)
    f._template = template
    f._noParent = (parent == nil)
    f._name = name
    f._shown = true
    if name then _G[name] = f end
    if kind == "Slider" then f._value = 0 end
    return f
end

UIParent = setmetatable({}, Obj)
UIParent._kind = "Frame"; UIParent._scripts = {}; UIParent._hooks = {}; UIParent._shown = true
UIParent._w, UIParent._h = 1920, 1080
UIParent._scale = 1; UIParent._points = {}; UIParent._children = {}
function UIParent:GetEffectiveScale() return 1 end
Minimap = setmetatable({}, Obj)
Minimap._kind = "Frame"; Minimap._scripts = {}; Minimap._hooks = {}; Minimap._shown = true
Minimap._w, Minimap._h = 140, 140; Minimap._scale = 1; Minimap._points = {}; Minimap._children = {}
function Minimap:GetEffectiveScale() return 1 end

function GetScreenWidth() return 1920 end
function GetScreenHeight() return 1080 end

-----------------------------------------------------------------------
-- fonts / tooltip / chat
-----------------------------------------------------------------------
GameFontNormal = setmetatable({}, Obj)
GameFontNormal._scripts = {}
function GameFontNormal:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
GameFontHighlight = {}
ChatFontNormal = {}

GameTooltip = setmetatable({}, Obj)
GameTooltip._scripts = {}
function GameTooltip:SetOwner(o, a) assert(o and o._kind, "tooltip owner") end
function GameTooltip:SetText(t) assert(type(t) == "string", "tooltip text") end
function GameTooltip:AddLine(t) assert(type(t) == "string", "tooltip line") end

CHAT = {}
DEFAULT_CHAT_FRAME = { editBox = setmetatable({ _text = "", _scripts = {}, _hooks = {}, _kind = "EditBox", _children = {} }, Obj) }
function DEFAULT_CHAT_FRAME:AddMessage(m) CHAT[#CHAT + 1] = m end
SENT = {}
-- current clients: the edit box sends itself (ChatFrameEditBoxMixin:SendText); the old global
-- only exists with the deprecation fallbacks. Tests switch between the two with these.
function DEFAULT_CHAT_FRAME.editBox:SendText() SENT[#SENT + 1] = self:GetText() end
ChatEdit_SendText = nil

-----------------------------------------------------------------------
-- game API
-----------------------------------------------------------------------
function UnitName() return "Tester" end
function GetRealmName() return "Realm" end
function GetAddOnMetadata(a, k) return k == "Version" and "1.0.0" or nil end
C_AddOns = nil

PERFORMED = {}
C_ChatInfo = { PerformEmote = function(token, target) PERFORMED[#PERFORMED + 1] = { token, target } return true end }
C_Timer = { After = function(t, f) TIMERS = TIMERS or {}; TIMERS[#TIMERS + 1] = f end }
function RUN_TIMERS() local t = TIMERS or {}; TIMERS = {}; for _, f in ipairs(t) do f() end end

SOUNDKIT = {}
SOUNDS = {}
function PlaySound(id) SOUNDS[#SOUNDS + 1] = id end

UISpecialFrames = {}
-- what the game does when Esc is pressed: hide every shown "special" frame
function CloseSpecialWindows()
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        local f = _G[name]
        if f and f:IsShown() then f:Hide(); found = true end
    end
    return found
end
KEYS_DOWN = {}
function IsKeyDown(k) return KEYS_DOWN[k] and true or false end
MOUSE_DOWN = {}
function IsMouseButtonDown(b) return MOUSE_DOWN[b] and true or false end
SlashCmdList = {}
function ReloadUI() RELOADED = true end

-- key bindings (WoW returns keys in the order they were bound)
BINDINGS = {}
BSEQ = {}
local seq = 0
function GetBindingKey(action)
    local keys = {}
    for k, a in pairs(BINDINGS) do if a == action then keys[#keys + 1] = k end end
    table.sort(keys, function(a, b) return BSEQ[a] < BSEQ[b] end)
    return unpack(keys)
end
function GetBindingAction(key) return BINDINGS[key] or "" end
function SetBinding(key, action)
    if action == nil then BINDINGS[key] = nil; BSEQ[key] = nil else
        seq = seq + 1
        BINDINGS[key] = action; BSEQ[key] = seq
    end
    return true
end
function GetCurrentBindingSet() return 1 end
WRAPPED_SCRIPTS = {}
function SecureHandlerWrapScript(frame, script, owner, snippet)
    WRAPPED_SCRIPTS[#WRAPPED_SCRIPTS + 1] = { frame = frame, script = script, snippet = snippet }
end
OVERRIDE_BINDINGS = {}
function SetOverrideBindingClick(owner, priority, key, button, mouse)
    OVERRIDE_BINDINGS[key] = { owner = owner, button = button, mouse = mouse }
    return true
end
function ClearOverrideBindings(owner)
    for k, v in pairs(OVERRIDE_BINDINGS) do if v.owner == owner then OVERRIDE_BINDINGS[k] = nil end end
end
function SaveBindings() SAVED_BINDINGS = (SAVED_BINDINGS or 0) + 1 end
function GetMinimapShape() return "ROUND" end

-- colour picker (new style)
ColorPickerFrame = setmetatable({ _scripts = {}, _hooks = {}, _kind = "Frame", _children = {} }, Obj)
function ColorPickerFrame:SetupColorPickerAndShow(info) PICKER = info end
function ColorPickerFrame:GetColorRGB() return PICK_RGB[1], PICK_RGB[2], PICK_RGB[3] end
PICK_RGB = { 0.2, 0.4, 0.6 }

Settings = {
    RegisterCanvasLayoutCategory = function(panel, name) CANVAS = panel; return { GetID = function() return 1 end } end,
    RegisterAddOnCategory = function() end,
}
AddonCompartmentFrame = { RegisterAddon = function(_, info) COMPARTMENT = info end }

-- emote globals of an old client (some retail-only emotes missing)
function SETUP_EMOTES(excluded)
    local names = dofile("tests/names_list.lua")
    local skip = {}
    for _, k in ipairs(excluded or {}) do skip[k] = true end
    local i = 0
    for _, k in ipairs(names) do
        if not skip[k] then
            i = i + 1
            _G["EMOTE" .. i .. "_TOKEN"] = k:upper()
            _G["EMOTE" .. i .. "_CMD1"] = "/" .. k
        end
    end
end

-----------------------------------------------------------------------
-- helpers for tests
-----------------------------------------------------------------------
function LOAD_ADDON(dir)
    local ns = {}
    ADDON_NS = ns
    local toc = {}
    for line in io.lines(dir .. "/Aurelia.toc") do
        if line:match("%.lua$") then toc[#toc + 1] = line end
    end
    for _, f in ipairs(toc) do
        local chunk, err = loadfile(dir .. "/" .. f)
        if not chunk then error("SYNTAX: " .. err) end
        chunk("Aurelia", ns)
    end
    return ns
end

function FIND_FRAMES(kind) local r = {} for _, f in ipairs(ALL_FRAMES) do if f._kind == kind then r[#r + 1] = f end end return r end
function FIRE_EVENT(event, ...)
    for _, f in ipairs(ALL_FRAMES) do
        if f._events and f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
    end
end
function ASSERT_NO_ERRORS(label)
    if #ERRORS > 0 then
        local e = ERRORS[1]
        local n = #ERRORS
        ERRORS = {}
        error(label .. ": " .. n .. " error(s), first: " .. e, 2)
    end
end
