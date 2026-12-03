local ADDON, ns = ...

-- Tiny widget kit. Plain frames + textures only (no Blizzard templates), so it
-- keeps working across Classic Era / TBC / Retail / WoW Forever.
-- Look: near-black glass, warm hairlines, gold corner ticks, serif fantasy titles.
local UI = {}
ns.UI = UI

local floor, max, min = math.floor, math.max, math.min
local WHITE = "Interface\\Buttons\\WHITE8X8"
UI.WHITE = WHITE

local GLYPH = {
    close = ns.MEDIA .. "close.tga",
    check = ns.MEDIA .. "check.tga",
    down = ns.MEDIA .. "chev_d.tga",
    right = ns.MEDIA .. "chev_r.tga",
    diamond = ns.MEDIA .. "diamond.tga",
    sigil = ns.MEDIA .. "sigil.tga",
}
UI.GLYPH = GLYPH

local C = {
    bg     = { 0.028, 0.030, 0.038, 0.97 },
    panel  = { 0.052, 0.055, 0.068, 1 },
    panel2 = { 0.082, 0.085, 0.102, 1 },
    line   = { 0.300, 0.270, 0.200, 1 },
    accent = { 1.00, 0.80, 0.35, 1 },
    text   = { 1.00, 0.97, 0.90, 1 },
    dim    = { 0.68, 0.65, 0.58, 1 },
    hover  = { 0.155, 0.128, 0.070, 1 },
    faint  = { 1, 1, 1, 0.035 },
    danger = { 0.96, 0.40, 0.36, 1 },
    ok     = { 0.45, 0.85, 0.55, 1 },
}
UI.C = C

function UI.Font()
    if GameFontNormal and GameFontNormal.GetFont then
        local f = GameFontNormal:GetFont()
        if f then return f end
    end
    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

function UI.FantasyFont()
    if UI._fantasy == nil then
        UI._fantasy = false
        local ok, res = pcall(function()
            local fs = UIParent:CreateFontString(nil, "OVERLAY")
            return fs:SetFont("Fonts\\MORPHEUS.TTF", 14, "")
        end)
        if ok and res ~= false then UI._fantasy = "Fonts\\MORPHEUS.TTF" end
    end
    return UI._fantasy or UI.Font()
end

function UI.Text(parent, str, size, color, justify, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlight")
    fs:SetFont(UI.Font(), size or 12, "")
    local c = color or C.text
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    if str then fs:SetText(str) end
    return fs
end

-- serif fantasy heading (falls back to the normal font where it's missing)
function UI.Title(parent, str, size, color, justify, layer)
    local fs = UI.Text(parent, nil, size or 16, color or C.accent, justify, layer)
    fs:SetFont(UI.FantasyFont(), size or 16, "")
    if str then fs:SetText(str) end
    return fs
end

function UI.Solid(parent, layer, c, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    return t
end

function UI.Glyph(parent, name, size, c, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(GLYPH[name] or name)
    t:SetSize(size or 12, size or 12)
    c = c or C.text
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    return t
end

function UI.Border(f, c, size)
    size = size or 1
    c = c or C.line
    local e = {}
    e.t = UI.Solid(f, "BORDER", c)
    e.t:SetPoint("TOPLEFT"); e.t:SetPoint("TOPRIGHT"); e.t:SetHeight(size)
    e.b = UI.Solid(f, "BORDER", c)
    e.b:SetPoint("BOTTOMLEFT"); e.b:SetPoint("BOTTOMRIGHT"); e.b:SetHeight(size)
    e.l = UI.Solid(f, "BORDER", c)
    e.l:SetPoint("TOPLEFT"); e.l:SetPoint("BOTTOMLEFT"); e.l:SetWidth(size)
    e.r = UI.Solid(f, "BORDER", c)
    e.r:SetPoint("TOPRIGHT"); e.r:SetPoint("BOTTOMRIGHT"); e.r:SetWidth(size)
    f.edges = e
    function f:SetBorderColor(r, g, b, a)
        for _, t in pairs(self.edges) do t:SetColorTexture(r, g, b, a or 1) end
    end
    return e
end

-- small gold ticks on the four corners of a frame
function UI.Corners(f, c, len, thick)
    c = c or C.accent
    len = len or 12
    thick = thick or 1
    local list = {}
    for _, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local h = UI.Solid(f, "ARTWORK", c)
        h:SetPoint(p)
        h:SetSize(len, thick)
        local v = UI.Solid(f, "ARTWORK", c)
        v:SetPoint(p)
        v:SetSize(thick, len)
        list[#list + 1] = h
        list[#list + 1] = v
    end
    f.corners = list
    return list
end

function UI.Box(parent, w, h, bgc, linec)
    local f = CreateFrame("Frame", nil, parent)
    if w then f:SetSize(w, h) end
    f.bg = UI.Solid(f, "BACKGROUND", bgc or C.panel)
    f.bg:SetAllPoints()
    UI.Border(f, linec or C.line)
    return f
end

-- a floating window: dark glass, hairline, gold corner ticks
function UI.Window(parent, w, h)
    local f = UI.Box(parent, w, h, C.bg, C.line)
    UI.Corners(f, C.accent, 14, 1)
    return f
end

function UI.Tip(f, title, text)
    f.tipTitle, f.tipText = title, text
    if f.tipHooked then return end
    f.tipHooked = true
    f:HookScript("OnEnter", function(self)
        if not self.tipTitle or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tipTitle, 1, 0.82, 0.38)
        if self.tipText then GameTooltip:AddLine(self.tipText, 0.92, 0.90, 0.84, true) end
        GameTooltip:Show()
    end)
    f:HookScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

------------------------------------------------------------------------
-- Button (hairline frame; warm fill and gold edge on hover)
------------------------------------------------------------------------
function UI.Button(parent, text, w, h, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 110, h or 24)
    b.bg = UI.Solid(b, "BACKGROUND", C.faint)
    b.bg:SetAllPoints()
    UI.Border(b, C.line)
    b.text = UI.Text(b, text, 12, C.text, "CENTER")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetWordWrap(false)
    b.onClick = onClick
    b:RegisterForClicks("LeftButtonUp")
    function b:Refresh()
        local hov = self.hovering and not self.disabled
        local sel = self.active
        if hov or sel then
            self.bg:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], hov and 0.95 or 0.7)
            self:SetBorderColor(C.accent[1], C.accent[2], C.accent[3], hov and 1 or 0.75)
        else
            self.bg:SetColorTexture(C.faint[1], C.faint[2], C.faint[3], C.faint[4])
            self:SetBorderColor(C.line[1], C.line[2], C.line[3], self.disabled and 0.5 or 1)
        end
        local tc = self.textColor or (sel and C.accent) or C.text
        self.text:SetTextColor(tc[1], tc[2], tc[3], self.disabled and 0.4 or (tc[4] or 1))
    end
    function b:SetLabel(t) self.text:SetText(t or "") end
    function b:SetDisabled(d) self.disabled = d and true or false; self:Refresh() end
    function b:SetActive(a) self.active = a and true or false; self:Refresh() end
    b:SetScript("OnEnter", function(self) self.hovering = true; self:Refresh() end)
    b:SetScript("OnLeave", function(self) self.hovering = false; self:Refresh() end)
    b:SetScript("OnClick", function(self, btn)
        if not self.disabled and self.onClick then self.onClick(self, btn) end
    end)
    b:Refresh()
    return b
end

-- a bare glyph button (close, unbind, steppers): no frame, lights up gold
function UI.IconButton(parent, glyph, size, onClick, hit)
    local b = CreateFrame("Button", nil, parent)
    hit = hit or (size + 12)
    b:SetSize(hit, hit)
    b.icon = UI.Glyph(b, glyph, size, C.dim)
    b.icon:SetPoint("CENTER")
    b.onClick = onClick
    b:RegisterForClicks("LeftButtonUp")
    function b:Refresh()
        local c = (self.hovering and not self.disabled) and C.accent or C.dim
        self.icon:SetVertexColor(c[1], c[2], c[3], self.disabled and 0.35 or 1)
    end
    function b:SetDisabled(d) self.disabled = d and true or false; self:Refresh() end
    b:SetScript("OnEnter", function(self) self.hovering = true; self:Refresh() end)
    b:SetScript("OnLeave", function(self) self.hovering = false; self:Refresh() end)
    b:SetScript("OnClick", function(self, btn)
        if not self.disabled and self.onClick then self.onClick(self, btn) end
    end)
    return b
end

-- a tab: serif text, gold underline with a small gem when active
function UI.Tab(parent, text, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 110, h or 30)
    b.text = UI.Title(b, text, 15, C.dim, "CENTER")
    b.text:SetPoint("CENTER", 0, 2)
    b.line = UI.Solid(b, "ARTWORK", C.accent)
    b.line:SetPoint("BOTTOMLEFT", 8, 0)
    b.line:SetPoint("BOTTOMRIGHT", -8, 0)
    b.line:SetHeight(1)
    b.gem = UI.Glyph(b, "diamond", 9, C.accent, "OVERLAY")
    b.gem:SetPoint("CENTER", b, "BOTTOM", 0, 0)
    b:RegisterForClicks("LeftButtonUp")
    function b:Refresh()
        local c = self.active and C.accent or (self.hovering and C.text or C.dim)
        self.text:SetTextColor(c[1], c[2], c[3], 1)
        if self.active then
            self.line:Show()
            self.gem:Show()
        else
            self.line:Hide()
            self.gem:Hide()
        end
    end
    function b:SetLabel(t) self.text:SetText(t or "") end
    function b:SetActive(a) self.active = a and true or false; self:Refresh() end
    b:SetScript("OnEnter", function(self) self.hovering = true; self:Refresh() end)
    b:SetScript("OnLeave", function(self) self.hovering = false; self:Refresh() end)
    b:SetScript("OnClick", function(self, btn)
        if self.onClick then self.onClick(self, btn) end
    end)
    b:Refresh()
    return b
end

-- a plain text link (section shortcuts)
function UI.Link(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b.text = UI.Text(b, text, 11, C.dim, "LEFT")
    b.text:SetPoint("LEFT", 0, 0)
    local w = b.text.GetStringWidth and b.text:GetStringWidth()
    if type(w) ~= "number" or w <= 0 then w = #text * 6.5 end
    b:SetSize(w + 2, 20)
    b.onClick = onClick
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnEnter", function(self) self.text:SetTextColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    b:SetScript("OnLeave", function(self) self.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1) end)
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
    return b
end

------------------------------------------------------------------------
-- Check box
------------------------------------------------------------------------
function UI.Check(parent, label, getter, setter, tipText)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(320, 22)
    f.box = UI.Box(f, 15, 15, C.faint, C.line)
    f.box:SetPoint("LEFT", 0, 0)
    f.mark = UI.Glyph(f.box, "check", 15, C.accent, "ARTWORK")
    f.mark:SetPoint("CENTER", 0, 0)
    f.label = UI.Text(f, label, 12, C.text)
    f.label:SetPoint("LEFT", f.box, "RIGHT", 9, 0)
    local lw = f.label.GetStringWidth and f.label:GetStringWidth()
    if type(lw) == "number" and lw > 0 then f:SetWidth(min(760, max(120, lw + 30))) end
    f.getter, f.setter = getter, setter
    function f:Refresh()
        local on = self.getter() and true or false
        if on then self.mark:Show() else self.mark:Hide() end
        local lc = (on or self.hovering) and C.accent or C.line
        self.box:SetBorderColor(lc[1], lc[2], lc[3], self.disabled and 0.4 or (self.hovering and 1 or (on and 0.7 or 1)))
        local tc = self.disabled and C.dim or C.text
        self.label:SetTextColor(tc[1], tc[2], tc[3], self.disabled and 0.5 or 1)
    end
    function f:SetDisabled(d) self.disabled = d and true or false; self:Refresh() end
    f:SetScript("OnClick", function(self)
        if self.disabled then return end
        self.setter(not self.getter())
        self:Refresh()
    end)
    f:SetScript("OnEnter", function(self) self.hovering = true; self:Refresh() end)
    f:SetScript("OnLeave", function(self) self.hovering = false; self:Refresh() end)
    if tipText then UI.Tip(f, label, tipText) end
    return f
end

------------------------------------------------------------------------
-- Slider: hairline track, gold fill, diamond thumb, fine-step arrows
------------------------------------------------------------------------
function UI.Slider(parent, label, minV, maxV, step, getter, setter, fmt, width)
    local f = CreateFrame("Frame", nil, parent)
    width = width or 320
    f:SetSize(width, 40)
    f.busy = true
    f.label = UI.Text(f, label, 12, C.text)
    f.label:SetPoint("TOPLEFT", 0, 0)
    f.value = UI.Text(f, "", 12, C.accent, "RIGHT")
    f.value:SetPoint("TOPRIGHT", 0, 0)

    local THUMB = 14
    local s = CreateFrame("Slider", nil, f)
    s:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -22)
    s:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, -22)
    s:SetHeight(14)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local track = UI.Solid(s, "BACKGROUND", C.line)
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(1)
    local fill = UI.Solid(s, "BORDER", C.accent)
    fill:SetPoint("LEFT", s, "LEFT", 0, 0)
    fill:SetHeight(1)
    s:SetThumbTexture(GLYPH.diamond)
    local th = s:GetThumbTexture()
    th:SetSize(THUMB, THUMB)
    th:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
    f.slider = s
    f.trackW = width - 36
    f.getter, f.setter = getter, setter

    local function show(v)
        f.value:SetText(fmt and fmt(v) or tostring(v))
        local frac = (maxV > minV) and ((v - minV) / (maxV - minV)) or 0
        local w = THUMB / 2 + frac * max(0, f.trackW - THUMB)
        if frac <= 0.001 then
            fill:Hide()
        else
            fill:SetWidth(max(1, w))
            fill:Show()
        end
    end
    function f:SetTrackWidth(w)
        self.trackW = w
        show(self.cur or minV)
    end
    s:SetScript("OnValueChanged", function(_, v)
        if f.busy then return end
        v = ns.Round(v, step)
        show(v)
        if f.cur ~= v then
            f.cur = v
            f.setter(v)
        end
    end)
    s:SetScript("OnEnter", function() th:SetVertexColor(1, 1, 1, 1) end)
    s:SetScript("OnLeave", function() th:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end)

    -- one exact step at a time (easier than dragging for small changes)
    local function nudge(dir)
        local v = ns.Clamp(ns.Round((f.cur or minV) + dir * step, step), minV, maxV)
        s:SetValue(v)
    end
    f.minus = UI.IconButton(f, "right", 10, function() nudge(-1) end, 16)
    f.minus.icon:SetTexCoord(1, 0, 0, 1)
    f.minus:SetPoint("RIGHT", s, "LEFT", -2, 0)
    f.plus = UI.IconButton(f, "right", 10, function() nudge(1) end, 16)
    f.plus:SetPoint("LEFT", s, "RIGHT", 2, 0)

    function f:Refresh()
        self.busy = true
        local v = self.getter()
        if type(v) ~= "number" then v = minV end
        s:SetValue(v)
        self.cur = ns.Round(v, step)
        show(self.cur)
        self.busy = false
    end
    return f
end

------------------------------------------------------------------------
-- Menu / dropdown
------------------------------------------------------------------------
local ROWS = 14
local menu
local function buildMenu()
    local m = CreateFrame("Frame", "AureliaMenu", UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetFrameLevel(50)
    m:EnableMouse(true)
    m:EnableMouseWheel(true)
    m:Hide()
    m.bg = UI.Solid(m, "BACKGROUND", { C.bg[1], C.bg[2], C.bg[3], 1 })
    m.bg:SetAllPoints()
    UI.Border(m, C.line)
    UI.Corners(m, C.accent, 8, 1)
    m.rows = {}
    m.offset = 0
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:SetFrameLevel(40)
    catcher:Hide()
    catcher:RegisterForClicks("AnyUp")
    catcher:SetScript("OnClick", function() m:Hide() end)
    m.catcher = catcher
    m:SetScript("OnShow", function() catcher:Show() end)
    m:SetScript("OnHide", function() catcher:Hide() end)
    UI.RegisterSpecial("AureliaMenu", 70)
    -- small arrows when the list continues above or below (the mouse wheel scrolls it)
    m.more = UI.Glyph(m, "down", 9, C.accent, "OVERLAY")
    m.more:SetPoint("BOTTOMRIGHT", -5, 5)
    m.less = UI.Glyph(m, "down", 9, C.accent, "OVERLAY")
    m.less:SetTexCoord(0, 1, 1, 0)
    m.less:SetPoint("TOPRIGHT", -5, -5)
    m:SetScript("OnMouseWheel", function(self, d)
        local n = #self.items
        if n <= ROWS then return end
        self.offset = ns.Clamp(self.offset - d * 2, 0, n - ROWS)
        self:Render()
    end)
    function m:Render()
        local items = self.items
        local shown = min(#items, ROWS)
        for i = 1, shown do
            local row = self.rows[i]
            if not row then
                row = CreateFrame("Button", nil, self)
                row:SetHeight(22)
                row.hl = UI.Solid(row, "BACKGROUND", C.hover)
                row.hl:SetAllPoints()
                row.hl:Hide()
                row.text = UI.Text(row, "", 12, C.text)
                row.text:SetPoint("LEFT", 10, 0)
                row.text:SetPoint("RIGHT", -10, 0)
                row.text:SetWordWrap(false)
                row:SetScript("OnEnter", function(r) if not r.item.header then r.hl:Show() end end)
                row:SetScript("OnLeave", function(r) r.hl:Hide() end)
                row:SetScript("OnClick", function(r)
                    local it = r.item
                    if it.header or it.disabled then return end
                    self:Hide()
                    if self.onSelect then self.onSelect(it.value, it) end
                end)
                self.rows[i] = row
            end
            local it = items[i + self.offset]
            row.item = it
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self, "TOPLEFT", 2, -2 - (i - 1) * 22)
            row:SetPoint("TOPRIGHT", self, "TOPRIGHT", -2, -2 - (i - 1) * 22)
            row.text:SetText(it.text or "")
            local col = it.header and C.accent or (it.disabled and C.dim or ((it.value == self.selected) and C.accent or C.text))
            row.text:SetTextColor(col[1], col[2], col[3], 1)
            row.hl:Hide()
            row:Show()
        end
        for i = shown + 1, #self.rows do self.rows[i]:Hide() end
        if self.offset > 0 then self.less:Show() else self.less:Hide() end
        if self.offset + shown < #items then self.more:Show() else self.more:Hide() end
        self:SetHeight(shown * 22 + 4)
    end
    return m
end

function UI.OpenMenu(anchor, items, onSelect, selected, minWidth)
    if not menu then menu = buildMenu() end
    local m = menu
    if m:IsShown() and m.owner == anchor then m:Hide() return end
    m.owner = anchor
    m.items = items
    m.onSelect = onSelect
    m.selected = selected
    m.offset = 0
    if selected ~= nil then
        for i, it in ipairs(items) do
            if it.value == selected and i > ROWS then m.offset = min(i - 1, #items - ROWS) end
        end
    end
    m:SetScale(anchor:GetEffectiveScale() / UIParent:GetEffectiveScale())
    m:SetWidth(max(minWidth or 0, anchor:GetWidth(), 140))
    m:Render()
    m:ClearAllPoints()
    local bottom = anchor:GetBottom() or 200
    if bottom - m:GetHeight() < 20 then
        m:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 2)
    else
        m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    end
    m:Show()
end

function UI.CloseMenu()
    if menu then menu:Hide() end
end

function UI.Dropdown(parent, label, width, items, getter, setter)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, label and 46 or 26)
    if label then
        f.label = UI.Text(f, label, 12, C.text)
        f.label:SetPoint("TOPLEFT", 0, 0)
    end
    f.items, f.getter, f.setter = items, getter, setter
    local b = UI.Button(f, "", width, 26)
    b:SetPoint("TOPLEFT", 0, label and -20 or 0)
    b.text:SetJustifyH("LEFT")
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -22, 0)
    b.arrow = UI.Glyph(b, "down", 10, C.dim)
    b.arrow:SetPoint("RIGHT", -8, 0)
    f.button = b
    function f:GetItems()
        if type(self.items) == "function" then return self.items() end
        return self.items
    end
    b.onClick = function()
        UI.OpenMenu(b, f:GetItems(), function(v)
            f.setter(v)
            f:Refresh()
        end, f.getter(), width)
    end
    function f:Refresh()
        local cur = self.getter()
        local txt = tostring(cur)
        for _, it in ipairs(self:GetItems()) do
            if it.value == cur then txt = it.text break end
        end
        self.button:SetLabel(txt)
    end
    function f:SetDisabled(d) self.button:SetDisabled(d) end
    return f
end

------------------------------------------------------------------------
-- Edit box (single line: just an underline; multi line: hairline box)
------------------------------------------------------------------------
function UI.Edit(parent, w, h, multiline, maxBytes)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h or 24)
    f.bg = UI.Solid(f, "BACKGROUND", C.faint)
    f.bg:SetAllPoints()
    if multiline then
        UI.Border(f, C.line)
    else
        f.under = UI.Solid(f, "BORDER", C.line)
        f.under:SetPoint("BOTTOMLEFT")
        f.under:SetPoint("BOTTOMRIGHT")
        f.under:SetHeight(1)
        function f:SetBorderColor(r, g, b, a) self.under:SetColorTexture(r, g, b, a or 1) end
    end
    local e = CreateFrame("EditBox", nil, f)
    e:SetFont(UI.Font(), 12, "")
    e:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    e:SetAutoFocus(false)
    e:SetTextInsets(6, 6, 4, 4)
    maxBytes = maxBytes or (multiline and 1500 or 120)
    e:SetMaxLetters(maxBytes)
    if e.SetMaxBytes then e:SetMaxBytes(maxBytes + 1) end
    if multiline then
        e:SetMultiLine(true)
        e:SetPoint("TOPLEFT", 0, 0)
        e:SetWidth(w)
        if f.SetClipsChildren then f:SetClipsChildren(true) end
        -- a long text scrolls inside the box: the line with the cursor always stays in view
        f.offset = 0
        local function place()
            e:ClearAllPoints()
            e:SetPoint("TOPLEFT", f, "TOPLEFT", 0, f.offset)
        end
        f.Place = place
        e:SetScript("OnCursorChanged", function(_, _, y, _, ch)
            if type(y) ~= "number" then return end
            local view = f:GetHeight() or 0
            local top = -y
            local bottom = top + (type(ch) == "number" and ch or 14) + 8
            local off = f.offset
            if bottom > off + view then off = bottom - view end
            if top - 4 < off then off = max(0, top - 4) end
            if off ~= f.offset then
                f.offset = off
                place()
            end
        end)
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel", function(_, d)
            local range = max(0, (e:GetHeight() or 0) - (f:GetHeight() or 0))
            local off = ns.Clamp(f.offset - d * 28, 0, range)
            if off ~= f.offset then
                f.offset = off
                place()
            end
        end)
    else
        e:SetMultiLine(false)
        e:SetAllPoints()
    end
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    if not multiline then
        e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    end
    e:SetScript("OnEditFocusGained", function() f:SetBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    e:SetScript("OnEditFocusLost", function()
        f:SetBorderColor(C.line[1], C.line[2], C.line[3], 1)
        if f.onCommit and not f.quiet then f.onCommit(e:GetText()) end
    end)
    e:SetScript("OnTextChanged", function(self, user)
        if f.placeholder then
            if self:GetText() == "" and not self:HasFocus() then f.placeholder:Show() else f.placeholder:Hide() end
        end
        if user and f.onChange then f.onChange(self:GetText()) end
    end)
    f.edit = e
    -- clicking anywhere in the field (also the empty part of a big box) starts typing
    f:EnableMouse(true)
    f:SetScript("OnMouseDown", function() e:SetFocus() end)
    -- stop typing here without running onCommit (the thing being edited is about to change)
    function f:Blur()
        if not self.edit:HasFocus() then return end
        self.quiet = true
        self.edit:ClearFocus()
        self.quiet = false
    end
    function f:SetValue(t)
        self.edit:SetText(t or "")
        self.edit:SetCursorPosition(0)
        if self.Place and self.offset ~= 0 then
            self.offset = 0
            self.Place()
        end
        if self.placeholder then
            if (t or "") == "" then self.placeholder:Show() else self.placeholder:Hide() end
        end
    end
    function f:GetValue() return self.edit:GetText() end
    function f:SetPlaceholder(t)
        local p = UI.Text(self, t, 12, C.dim)
        p:SetPoint("LEFT", 7, 0)
        self.placeholder = p
        e:HookScript("OnEditFocusGained", function() p:Hide() end)
        e:HookScript("OnEditFocusLost", function(s) if s:GetText() == "" then p:Show() end end)
    end
    return f
end

------------------------------------------------------------------------
-- Scroll area (thin gold-on-hover bar; wheel, drag and page keys)
------------------------------------------------------------------------
function UI.Scroll(parent, w, h)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(w, h)
    local sf = CreateFrame("ScrollFrame", nil, box)
    sf:SetPoint("TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(w - 14, 10)
    sf:SetScrollChild(content)

    local bar = CreateFrame("Slider", nil, box)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(10)
    bar:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    local track = UI.Solid(bar, "BACKGROUND", C.line)
    track:SetPoint("TOP"); track:SetPoint("BOTTOM"); track:SetWidth(1)
    track:SetAlpha(0.5)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetThumbTexture(WHITE)
    local th = bar:GetThumbTexture()
    th:SetSize(3, 44)
    th:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 0.9)
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, v) sf:SetVerticalScroll(v) end)
    bar:SetScript("OnEnter", function() th:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    bar:SetScript("OnLeave", function() th:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 0.9) end)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(_, d)
        bar:SetValue(bar:GetValue() - d * 48)
    end)

    box.content, box.sf, box.bar = content, sf, bar
    function box:Update()
        local range = max(0, content:GetHeight() - box:GetHeight())
        bar:SetMinMaxValues(0, range)
        if range <= 0 then
            bar:SetValue(0)
            bar:Hide()
        else
            bar:Show()
            if bar:GetValue() > range then bar:SetValue(range) end
        end
    end
    function box:ScrollToTop() bar:SetValue(0) end
    function box:ScrollTo(y)
        local _, hi = bar:GetMinMaxValues()
        bar:SetValue(ns.Clamp(y or 0, 0, hi or 0))
    end
    sf:SetScript("OnSizeChanged", function() box:Update() end)
    return box
end

------------------------------------------------------------------------
-- vertical layout helper
------------------------------------------------------------------------
function UI.Layout(content, x, width)
    local L = { content = content, x = x or 0, y = 0, width = width or 300, sections = {} }
    function L:Header(text)
        if self.y > 0 then self.y = self.y + 14 end
        self.sections[#self.sections + 1] = { text = text, y = max(0, self.y - 4) }
        local fs = UI.Title(self.content, text, 17, C.accent)
        fs:SetPoint("TOPLEFT", self.content, "TOPLEFT", self.x, -self.y)
        local line = UI.Solid(self.content, "ARTWORK", C.line)
        line:SetPoint("TOPLEFT", self.content, "TOPLEFT", self.x, -(self.y + 24))
        line:SetSize(self.width, 1)
        local tick = UI.Solid(self.content, "OVERLAY", C.accent)
        tick:SetPoint("TOPLEFT", self.content, "TOPLEFT", self.x, -(self.y + 24))
        tick:SetSize(34, 1)
        self.y = self.y + 36
        return fs
    end
    function L:Add(w, h, indent)
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", self.content, "TOPLEFT", self.x + (indent or 0), -self.y)
        self.y = self.y + (h or w:GetHeight()) + 8
        return w
    end
    function L:Note(text, h)
        local fs = UI.Text(self.content, text, 11, C.dim)
        fs:SetPoint("TOPLEFT", self.content, "TOPLEFT", self.x, -self.y)
        fs:SetWidth(self.width)
        fs:SetJustifyV("TOP")
        h = h or (14 * math.ceil((#text * 6.2) / self.width))
        self.y = self.y + h + 6
        return fs
    end
    function L:Gap(n) self.y = self.y + (n or 8) end
    function L:Finish() self.content:SetHeight(self.y + 12) end
    return L
end

------------------------------------------------------------------------
-- Colour swatch row
------------------------------------------------------------------------
function UI.PickColor(r, g, b, onChange)
    UI.pickerOpen = true
    local ok = pcall(function()
        if ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({
                r = r, g = g, b = b, hasOpacity = false,
                swatchFunc = function()
                    local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                    onChange(nr, ng, nb)
                end,
                cancelFunc = function() onChange(r, g, b) end,
            })
        else
            ColorPickerFrame.hasOpacity = false
            ColorPickerFrame.opacityFunc = nil
            ColorPickerFrame.opacity = nil
            ColorPickerFrame.previousValues = { r = r, g = g, b = b }
            ColorPickerFrame.func = function()
                local nr, ng, nb = ColorPickerFrame:GetColorRGB()
                onChange(nr, ng, nb)
            end
            ColorPickerFrame.cancelFunc = function(prev)
                prev = prev or { r = r, g = g, b = b }
                onChange(prev.r, prev.g, prev.b)
            end
            ColorPickerFrame:SetColorRGB(r, g, b)
            ColorPickerFrame:Hide()
            ColorPickerFrame:Show()
        end
    end)
    if not ok then ns.Print("The colour picker isn't available in this client.") end
end

-- getter returns {r,g,b,a}; setter(tbl) is called after any change
function UI.ColorRow(parent, label, getter, setter, withAlpha)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(440, 26)
    f.label = UI.Text(f, label, 12, C.text)
    f.label:SetPoint("LEFT", 0, 0)
    f.swatch = CreateFrame("Button", nil, f)
    f.swatch:SetSize(34, 18)
    f.swatch:SetPoint("LEFT", 250, 0)
    f.swatch.border = UI.Box(f.swatch, 34, 18, C.faint, C.line)
    f.swatch.border:SetAllPoints()
    f.swatch.color = UI.Solid(f.swatch, "ARTWORK", { 1, 1, 1, 1 })
    f.swatch.color:SetPoint("TOPLEFT", 2, -2)
    f.swatch.color:SetPoint("BOTTOMRIGHT", -2, 2)
    f.getter, f.setter = getter, setter
    f.swatch:SetScript("OnClick", function()
        local c = f.getter()
        UI.PickColor(c[1], c[2], c[3], function(r, g, b)
            local cur = f.getter()
            f.setter({ r, g, b, cur[4] or 1 })
            f:Refresh()
        end)
    end)
    f.swatch:SetScript("OnEnter", function() f.swatch.border:SetBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    f.swatch:SetScript("OnLeave", function() f.swatch.border:SetBorderColor(C.line[1], C.line[2], C.line[3], 1) end)
    if withAlpha then
        f.alpha = UI.Slider(f, "", 0, 1, 0.05, function() return (f.getter()[4]) or 1 end, function(v)
            local c = f.getter()
            f.setter({ c[1], c[2], c[3], v })
            f:Refresh()
        end, function(v) return floor(v * 100 + 0.5) .. "%" end, 120)
        f.alpha:SetPoint("LEFT", 298, 6)
        f.alpha.label:SetText("")
        f.alpha:SetHeight(20)
        f.alpha.slider:ClearAllPoints()
        f.alpha.slider:SetPoint("LEFT", f.alpha, "LEFT", 0, 0)
        f.alpha.slider:SetWidth(96)
        f.alpha:SetTrackWidth(96)
        f.alpha.minus:Hide()
        f.alpha.plus:Hide()
        f.alpha.value:ClearAllPoints()
        f.alpha.value:SetPoint("LEFT", f.alpha.slider, "RIGHT", 8, 0)
        UI.Tip(f.alpha.slider, label, "Opacity of this color.")
    end
    function f:Refresh()
        local c = self.getter()
        self.swatch.color:SetColorTexture(c[1], c[2], c[3], 1)
        if self.alpha then self.alpha:Refresh() end
    end
    return f
end

------------------------------------------------------------------------
-- Key capture button
------------------------------------------------------------------------
local MOD_KEYS = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, LMETA = 1, RMETA = 1, UNKNOWN = 1 }
local MOUSE_MAP = {
    MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5", Button6 = "BUTTON6",
    Button7 = "BUTTON7", Button8 = "BUTTON8", Button9 = "BUTTON9", Button10 = "BUTTON10",
}

function UI.PrettyKey(k)
    if not k or k == "" then return "Not bound" end
    local out = {}
    local rest = k
    for _, mod in ipairs({ "ALT", "CTRL", "SHIFT", "META" }) do
        if rest:sub(1, #mod + 1) == mod .. "-" then
            out[#out + 1] = mod:sub(1, 1) .. mod:sub(2):lower()
            rest = rest:sub(#mod + 2)
        end
    end
    local main = rest
    local n = rest:match("^BUTTON(%d+)$")
    if n then
        main = "Mouse " .. n
    elseif rest == "MOUSEWHEELUP" then
        main = "Wheel Up"
    elseif rest == "MOUSEWHEELDOWN" then
        main = "Wheel Down"
    elseif rest:match("^NUMPAD") then
        main = "Num " .. rest:sub(7)
    elseif #rest > 1 then
        main = rest:sub(1, 1) .. rest:sub(2):lower()
    end
    out[#out + 1] = main
    return table.concat(out, "+")
end

function UI.SaveBindings()
    pcall(function()
        local set = GetCurrentBindingSet and GetCurrentBindingSet() or 1
        if AttemptToSaveBindings then
            AttemptToSaveBindings(set)
        elseif SaveBindings then
            SaveBindings(set)
        end
    end)
end

local function modPrefix()
    local p = ""
    if IsAltKeyDown and IsAltKeyDown() then p = p .. "ALT-" end
    if IsControlKeyDown and IsControlKeyDown() then p = p .. "CTRL-" end
    if IsShiftKeyDown and IsShiftKeyDown() then p = p .. "SHIFT-" end
    return p
end

local capture
function UI.CaptureKey(title, onKey, onClose)
    if not capture then
        local o = CreateFrame("Frame", "AureliaCapture", UIParent)
        o:SetAllPoints(UIParent)
        o:SetFrameStrata("FULLSCREEN_DIALOG")
        o:SetFrameLevel(200)
        o:EnableMouse(true)
        o:EnableKeyboard(true)
        o:EnableMouseWheel(true)
        o.bg = UI.Solid(o, "BACKGROUND", { 0, 0, 0, 0.78 })
        o.bg:SetAllPoints()
        o.gem = UI.Glyph(o, "sigil", 44, C.accent)
        o.gem:SetPoint("CENTER", 0, 110)
        o.text = UI.Title(o, "", 24, C.accent, "CENTER")
        o.text:SetPoint("CENTER", 0, 40)
        o.text:SetWidth(600)
        o.hint = UI.Text(o, "Esc cancels. Shift/Ctrl/Alt + key works. Extra mouse buttons and the mouse wheel work too.", 12, C.dim, "CENTER")
        o.hint:SetPoint("TOP", o.text, "BOTTOM", 0, -14)
        o.hint:SetWidth(600)
        o.cancel = UI.Button(o, "Cancel", 110, 28, function() o:Hide() end)
        o.cancel:SetPoint("TOP", o.hint, "BOTTOM", 0, -22)
        o.cancel:SetFrameLevel(o:GetFrameLevel() + 5)
        o.game = UI.Button(o, "Open the game's Key Bindings", 220, 26, function()
            o:Hide()
            UI.OpenGameKeybinds()
        end)
        o.game:SetPoint("TOP", o.cancel, "BOTTOM", 0, -10)
        o.game:SetFrameLevel(o:GetFrameLevel() + 5)
        local function finish(k)
            local cb = o.cb
            o:Hide()
            if cb then cb(k) end
        end
        -- (a frame with the keyboard enabled keeps every key to itself by default, which is what
        -- a capture needs; SetPropagateKeyboardInput is deliberately not touched: the game blocks
        -- it during combat)
        o:SetScript("OnShow", function(self) self.idle = 0 end)
        -- safety net: the overlay always disappears by itself
        o:SetScript("OnUpdate", function(self, elapsed)
            self.idle = (self.idle or 0) + elapsed
            if self.idle > 20 then self:Hide() end
        end)
        o:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then self:Hide() return end
            if MOD_KEYS[key] then return end
            finish(modPrefix() .. key)
        end)
        o:SetScript("OnMouseDown", function(self, btn)
            if btn == "LeftButton" or btn == "RightButton" then
                self:Hide() -- plain clicks can't be bound, they cancel
                return
            end
            local m = MOUSE_MAP[btn]
            if m then finish(modPrefix() .. m) end
        end)
        o:SetScript("OnMouseWheel", function(self, d)
            finish(modPrefix() .. (d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"))
        end)
        o:SetScript("OnHide", function(self)
            local c = self.onClose
            self.cb, self.onClose = nil, nil
            if c then c() end
        end)
        o:Hide()
        UI.RegisterSpecial("AureliaCapture", 200)
        capture = o
    end
    capture.cb, capture.onClose = onKey, onClose
    capture.text:SetText(title or "Press a key")
    capture:Show()
end

ns.On("COMBAT_START", function()
    if capture and capture:IsShown() then capture:Hide() end
end)

function UI.OpenGameKeybinds()
    local ok = pcall(function()
        if Settings and Settings.OpenToCategory and Settings.KEYBINDINGS_CATEGORY_ID then
            Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
        elseif KeyBindingFrame_LoadUI then
            KeyBindingFrame_LoadUI()
            if KeyBindingFrame then ShowUIPanel(KeyBindingFrame) end
        elseif KeyBindingFrame then
            ShowUIPanel(KeyBindingFrame)
        else
            error("no keybinding frame")
        end
    end)
    if not ok then ns.Print("Open Game Menu > Options > Key Bindings, then look under AddOns for Aurelia.") end
end

local keybindButtons = {}
function UI.KeyBind(parent, action, slotIndex, width)
    local b = UI.Button(parent, "", width or 150, 24)
    b.action, b.slotIndex = action, slotIndex
    keybindButtons[#keybindButtons + 1] = b
    local baseRefresh = b.Refresh

    function b:Current()
        local keys = { GetBindingKey(self.action) }
        return keys[self.slotIndex]
    end
    function b:Refresh()
        if self.capturing then
            self:SetLabel("Press a key...")
            self.textColor = C.accent
        else
            local k = self:Current()
            self:SetLabel(UI.PrettyKey(k))
            self.textColor = k and C.text or C.dim
        end
        baseRefresh(self)
    end
    function b:StopCapture()
        self.capturing = false
        self:Refresh()
    end
    -- rebinds the action so key slots keep their order (slot 1 stays first)
    function b:Rebind(slots)
        local keys = { GetBindingKey(self.action) }
        for _, k in ipairs(keys) do SetBinding(k) end
        local seen = {}
        for i = 1, 2 do
            local k = slots[i]
            if k and not seen[k] then
                seen[k] = true
                SetBinding(k, self.action)
            end
        end
        UI.SaveBindings()
    end
    function b:Apply(key)
        if InCombatLockdown() then
            ns.Print("Can't change key bindings during combat.")
            self:StopCapture()
            return
        end
        local existing = GetBindingAction and GetBindingAction(key) or ""
        if existing ~= "" and existing ~= self.action then
            ns.Print(UI.PrettyKey(key) .. " was bound to " .. (_G["BINDING_NAME_" .. existing] or existing) .. ", replaced.")
        end
        local keys = { GetBindingKey(self.action) }
        local slots = { keys[1], keys[2] }
        local idx = self.slotIndex
        if idx > #keys + 1 then idx = #keys + 1 end
        slots[idx] = key
        self:Rebind(slots)
        self:StopCapture()
        if GetBindingAction and GetBindingAction(key) ~= self.action then
            ns.Print("The game did not accept " .. UI.PrettyKey(key) .. ". Use the 'Open the game's Key Bindings' button instead (look for Aurelia under AddOns).")
        end
        for _, kb in ipairs(keybindButtons) do kb:Refresh() end
    end
    function b:Clear()
        if InCombatLockdown() then ns.Print("Can't change key bindings during combat.") return end
        local keys = { GetBindingKey(self.action) }
        if not keys[self.slotIndex] then return end
        local slots = {}
        for i = 1, 2 do
            if i ~= self.slotIndex and keys[i] then slots[#slots + 1] = keys[i] end
        end
        self:Rebind(slots)
        for _, kb in ipairs(keybindButtons) do kb:Refresh() end
    end
    b.onClick = function(self)
        if InCombatLockdown() then ns.Print("Can't change key bindings during combat.") return end
        self.capturing = true
        self:Refresh()
        local name = _G["BINDING_NAME_" .. self.action] or self.action
        UI.CaptureKey("Press the key or mouse button for\n" .. name,
            function(key) self:Apply(key) end,
            function() self:StopCapture() end)
    end
    b:SetScript("OnHide", function(self) if self.capturing then self:StopCapture() end end)
    return b
end

function UI.RefreshKeyBinds()
    for _, kb in ipairs(keybindButtons) do kb:Refresh() end
end

------------------------------------------------------------------------
-- Modal dialogs
------------------------------------------------------------------------
local dialog
local function buildDialog()
    local d = UI.Window(UIParent, 420, 160)
    d:SetFrameStrata("FULLSCREEN_DIALOG")
    d:SetFrameLevel(100)
    d:SetPoint("CENTER", 0, 80)
    d:EnableMouse(true)
    d:SetToplevel(true)
    _G["AureliaConfirm"] = d
    UI.RegisterSpecial("AureliaConfirm", 100)
    local x = UI.IconButton(d, "close", 12, function() d:Hide() end, 28)
    x:SetPoint("TOPRIGHT", -6, -6)
    x:SetFrameLevel(d:GetFrameLevel() + 10)
    d.title = UI.Title(d, "", 18, C.accent)
    d.title:SetPoint("TOPLEFT", 16, -14)
    d.body = UI.Text(d, "", 12, C.text)
    d.body:SetPoint("TOPLEFT", 16, -42)
    d.body:SetPoint("TOPRIGHT", -16, -42)
    d.body:SetJustifyV("TOP")
    d.ok = UI.Button(d, "OK", 110, 26)
    d.cancel = UI.Button(d, "Cancel", 110, 26)
    d.ok:SetPoint("BOTTOMRIGHT", -16, 14)
    d.cancel:SetPoint("RIGHT", d.ok, "LEFT", -8, 0)
    d.ok.onClick = function()
        local f = d.onOK
        d:Hide()
        if f then f() end
    end
    d.cancel.onClick = function() d:Hide() end
    d:Hide()
    return d
end

function UI.Confirm(title, text, onOK, okLabel, danger)
    if not dialog then dialog = buildDialog() end
    local d = dialog
    d.title:SetText(title or "Confirm")
    d.body:SetText(text or "")
    d.ok:SetLabel(okLabel or "OK")
    d.ok.textColor = danger and C.danger or nil
    d.ok:Refresh()
    d.cancel:Show()
    d.onOK = onOK
    d:SetHeight(150 + (#(text or "") > 120 and 20 or 0))
    d:Show()
end

function UI.Notice(title, text)
    UI.Confirm(title, text, nil, "OK")
    dialog.cancel:Hide()
end

-- big text window: used for export (read-only) and import (paste)
local textDialog
function UI.TextDialog(title, hint, text, onAccept, acceptLabel)
    if not textDialog then
        local d = UI.Window(UIParent, 560, 360)
        d:SetFrameStrata("FULLSCREEN_DIALOG")
        d:SetFrameLevel(90)
        d:SetPoint("CENTER", 0, 40)
        d:EnableMouse(true)
        d:SetToplevel(true)
        _G["AureliaText"] = d
        UI.RegisterSpecial("AureliaText", 90)
        local x = UI.IconButton(d, "close", 12, function() d:Hide() end, 28)
        x:SetPoint("TOPRIGHT", -6, -6)
        x:SetFrameLevel(d:GetFrameLevel() + 10)
        d.title = UI.Title(d, "", 18, C.accent)
        d.title:SetPoint("TOPLEFT", 16, -14)
        d.hint = UI.Text(d, "", 11, C.dim)
        d.hint:SetPoint("TOPLEFT", 16, -38)
        d.hint:SetPoint("TOPRIGHT", -16, -38)
        local eb = UI.Box(d, 536, 238, C.faint, C.line)
        eb:SetPoint("TOPLEFT", 12, -60)
        eb:EnableMouse(true)
        eb:SetScript("OnMouseDown", function() if d.edit then d.edit:SetFocus() end end)
        d.scroll = UI.Scroll(d, 528, 230)
        d.scroll:SetPoint("TOPLEFT", 16, -64)
        d.scroll:SetFrameLevel(eb:GetFrameLevel() + 2)
        local e = CreateFrame("EditBox", nil, d.scroll.content)
        e:SetFont(UI.Font(), 11, "")
        e:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
        e:SetMultiLine(true)
        e:SetAutoFocus(false)
        e:SetMaxLetters(200000)
        if e.SetMaxBytes then e:SetMaxBytes(400000) end
        e:SetPoint("TOPLEFT", 0, 0)
        e:SetWidth(512)
        e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        e:SetScript("OnTextChanged", function(self)
            local len = #self:GetText()
            local h = max(230, (floor(len / 85) + 2) * 14)
            self:SetHeight(h)
            d.scroll.content:SetHeight(h)
            d.scroll:Update()
        end)
        d.edit = e
        d.ok = UI.Button(d, "OK", 120, 26)
        d.ok:SetPoint("BOTTOMRIGHT", -16, 14)
        d.close = UI.Button(d, "Close", 100, 26, function() d:Hide() end)
        d.close:SetPoint("RIGHT", d.ok, "LEFT", -8, 0)
        d.ok.onClick = function()
            if d.onAccept then d.onAccept(d.edit:GetText(), d) end
        end
        d.status = UI.Text(d, "", 12, C.danger)
        d.status:SetPoint("BOTTOMLEFT", 16, 20)
        d.status:SetPoint("RIGHT", d.close, "LEFT", -10, 0)
        d.status:SetWordWrap(false)
        textDialog = d
    end
    local d = textDialog
    d.title:SetText(title or "")
    d.hint:SetText(hint or "")
    d.status:SetText("")
    d.onAccept = onAccept
    d.edit:SetText(text or "")
    d.edit:SetCursorPosition(0)
    if onAccept then
        d.ok:SetLabel(acceptLabel or "OK")
        d.ok:Show()
    else
        d.ok:Hide()
    end
    d:Show()
    d.edit:SetFocus()
    if not onAccept then d.edit:HighlightText() end
    return d
end

------------------------------------------------------------------------
-- Tooltip for emote
------------------------------------------------------------------------
function UI.EmoteTooltip(owner, e)
    if not GameTooltip or not e then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(e.label, 1, 0.97, 0.90)
    GameTooltip:AddLine(e.slash, 1, 0.80, 0.35)
    local cat = ns.catByKey[e.cat]
    if cat then GameTooltip:AddLine(cat.label, 0.7, 0.7, 0.75) end
    if not e.avail then
        GameTooltip:AddLine("Not available in this game version", 0.9, 0.35, 0.3)
    elseif e.retail then
        GameTooltip:AddLine("Newer clients only (hidden on older versions)", 0.6, 0.6, 0.65)
    end
    GameTooltip:Show()
end

------------------------------------------------------------------------
-- Closing helpers (every window can always be dismissed)
------------------------------------------------------------------------
-- Esc closes ONE Aurelia window at a time, the topmost first (a menu before the window under it,
-- the wheel before the settings), instead of everything at once. The game only knows one hidden
-- stand-in frame, "AureliaEscape": it is shown while any Aurelia window is open, and when the game
-- hides it (Esc was pressed) the topmost open window is closed.
local escList = {}
local escProxy

local function escSync()
    if not escProxy then return end
    local any = false
    for _, it in ipairs(escList) do
        if it.frame:IsShown() then any = true break end
    end
    if any ~= (escProxy:IsShown() and true or false) then
        escProxy.internal = true
        if any then escProxy:Show() else escProxy:Hide() end
        escProxy.internal = false
    end
end

-- call this after the frame's own OnShow / OnHide scripts are set (SetScript would drop the hooks)
function UI.RegisterSpecial(name, order)
    local frame = name and _G[name]
    if not frame then return end
    for _, it in ipairs(escList) do
        if it.frame == frame then return end
    end
    if not escProxy then
        -- no parent: hiding the whole interface (Alt+Z) must not look like Esc
        escProxy = CreateFrame("Frame", "AureliaEscape")
        escProxy:Hide()
        escProxy:SetScript("OnHide", function(self)
            if self.internal then return end
            local top
            for _, it in ipairs(escList) do
                if it.frame:IsShown() and (not top or it.order > top.order) then top = it end
            end
            -- (an error in that window must not stop the game from closing other add-ons' windows)
            if top then pcall(top.frame.Hide, top.frame) end
            escSync()
            -- and once more a moment later, in case the game does not let a frame show itself
            -- again from inside its own OnHide
            if C_Timer and C_Timer.After then C_Timer.After(0, escSync) end
        end)
        if UISpecialFrames then table.insert(UISpecialFrames, "AureliaEscape") end
    end
    escList[#escList + 1] = { frame = frame, order = order or 50 }
    frame:HookScript("OnShow", escSync)
    frame:HookScript("OnHide", escSync)
    escSync()
end

function UI.CloseAll()
    if menu then menu:Hide() end
    if capture then capture:Hide() end
    if dialog then dialog:Hide() end
    if textDialog then textDialog:Hide() end
    if _G["AureliaPicker"] then _G["AureliaPicker"]:Hide() end
    if UI.pickerOpen and ColorPickerFrame and ColorPickerFrame.IsShown and ColorPickerFrame:IsShown() then ColorPickerFrame:Hide() end
    UI.pickerOpen = false
end
