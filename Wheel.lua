local ADDON, ns = ...
local UI = ns.UI
local C = UI.C

local floor, sqrt, sin, cos, rad, deg, min, max = math.floor, math.sqrt, math.sin, math.cos, math.rad, math.deg, math.min, math.max
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local TEX = {
    circle = ns.MEDIA .. "circle.tga",
    disc = ns.MEDIA .. "disc.tga",
    light = ns.MEDIA .. "light.tga",
    beam = ns.MEDIA .. "beam.tga",
    sigil = ns.MEDIA .. "sigil.tga",
}

local function lerp(a, b, t) return a + (b - a) * t end

------------------------------------------------------------------------
-- WheelView: draws one page. Only floating pictograms: every emote gets a
-- soft, slightly dark glow that lights up when the cursor is on it, plus a
-- thin light beam from the center and a small rune in the middle.
-- Used by the real wheel and by the previews inside the settings window.
------------------------------------------------------------------------
local View = {}
View.__index = View

function ns.NewWheelView(parent, opts)
    local v = setmetatable({ opts = opts or {}, slots = {}, dots = {}, hover = nil, selected = nil, progress = 1, pageIndex = 1, clock = 0 }, View)
    local f = CreateFrame("Frame", nil, parent)
    v.frame = f
    v.disc = f:CreateTexture(nil, "BACKGROUND")
    v.disc:SetTexture(TEX.disc)
    v.disc:SetPoint("CENTER")
    v.disc:Hide()
    v.beam = f:CreateTexture(nil, "BORDER")
    v.beam:SetTexture(TEX.beam)
    v.beam:Hide()
    v.sigil = f:CreateTexture(nil, "ARTWORK")
    v.sigil:SetTexture(TEX.sigil)
    v.title = UI.Text(f, "", 18, C.text, "CENTER", "OVERLAY")
    v.title:SetWordWrap(true)
    v.sub = UI.Text(f, "", 11, C.dim, "CENTER", "OVERLAY")
    v.sub:SetWordWrap(false)
    f:SetScript("OnUpdate", function(_, e) v:Animate(e) end)
    return v
end

function View:GetPage()
    local pages = ns.db.pages
    return pages[self.pageIndex] or pages[1]
end

function View:EnsureSlot(i)
    local s = self.slots[i]
    if s then return s end
    local v = self
    -- InsecureActionButtonTemplate runs Blizzard's own SecureActionButton_OnClick (so a real click
    -- on the icon executes the slot's macro untainted, even in battlegrounds and restricted chat),
    -- without inheriting SecureFrameTemplate — so the wheel itself never becomes protected and can
    -- still open, close, move and animate cleanly during combat without ADDON_ACTION_BLOCKED.
    if self.opts.preview then
        s = CreateFrame("Button", nil, self.frame)
    else
        s = CreateFrame("Button", nil, self.frame, "InsecureActionButtonTemplate")
    end
    s.index = i
    s.t = 0
    s.light = s:CreateTexture(nil, "BACKGROUND")
    s.light:SetTexture(TEX.light)
    s.light:SetPoint("CENTER")
    -- editor only: gold corner ticks around the slot being edited
    s.sel = {}
    for _, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local h = UI.Solid(s, "ARTWORK", C.accent)
        h:SetPoint(p)
        h:SetSize(10, 1)
        local v2 = UI.Solid(s, "ARTWORK", C.accent)
        v2:SetPoint(p)
        v2:SetSize(1, 10)
        h:Hide()
        v2:Hide()
        s.sel[#s.sel + 1] = h
        s.sel[#s.sel + 1] = v2
    end
    s.icon = s:CreateTexture(nil, "OVERLAY")
    s.icon:SetPoint("CENTER")
    s.label = UI.Text(self.frame, "", 12, C.text, "LEFT")
    s.label:Hide()
    s:EnableMouse(true)
    if not self.opts.preview then
        -- Modern clients (Retail, Classic, Forever) default ActionButtonUseKeyDown to 1; without
        -- useOnKeyDown = false, SecureActionButton_OnClick ignores LeftButtonUp and runs nothing.
        -- Registering both up and down also covers any older client that ignores useOnKeyDown.
        if s.SetAttribute and not InCombatLockdown() then s:SetAttribute("useOnKeyDown", false) end
        s:RegisterForClicks("LeftButtonUp", "LeftButtonDown", "RightButtonUp", "RightButtonDown")
        s:HookScript("PostClick", function(_, btn, down)
            if down then return end
            if v.onSecureClick then v.onSecureClick(i, btn) end
        end)
    end
    if self.opts.preview then
        s:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        s:SetScript("OnClick", function(_, btn) if v.onSlotClick then v.onSlotClick(i, btn) end end)
        s:SetScript("OnEnter", function(self2)
            v.mouseOver = true
            v:SetHover(i)
            if GameTooltip and self2.data then
                if self2.data.emote then
                    UI.EmoteTooltip(self2, self2.data.emote)
                else
                    GameTooltip:SetOwner(self2, "ANCHOR_RIGHT")
                    GameTooltip:SetText(self2.data.label, 1, 1, 1)
                    if self2.data.sub then GameTooltip:AddLine(self2.data.sub, 0.8, 0.8, 0.8) end
                    GameTooltip:Show()
                end
            end
        end)
        s:SetScript("OnLeave", function()
            v.mouseOver = false
            v:SetHover(nil)
            if GameTooltip then GameTooltip:Hide() end
        end)
    end
    self.slots[i] = s
    return s
end

-- sizes, colors and light for one slot, from its hover amount s.t (0..1)
function View:ApplySlot(i)
    local s = self.slots[i]
    if not s or not s.data then return end
    local L = ns.db.look
    local K = L.colors
    local t = s.t or 0
    local data = s.data
    local hs = 1 + (L.hoverScale - 1) * t
    s:SetSize(L.slotSize, L.slotSize)
    s.icon:SetSize(L.iconSize * hs, L.iconSize * hs)

    local af = 1
    if data.kind == "empty" then
        af = 0.30
    elseif not data.avail and (L.dimUnavailable or data.missing) then
        af = 0.28
    end
    local ic, ih = K.icon, K.iconHover
    local ia = lerp(L.idleAlpha, 1, t) * af
    s.icon:SetVertexColor(lerp(ic[1], ih[1], t), lerp(ic[2], ih[2], t), lerp(ic[3], ih[3], t), lerp(ic[4] or 1, ih[4] or 1, t) * ia)

    local sh, hv = K.shade, K.hover
    local la = lerp(sh[4], hv[4], t)
    if data.kind == "empty" then la = la * 0.5 end
    if af < 1 then la = la * 0.6 end
    local lsz = L.slotSize * lerp(1.45, L.lightSize, t)
    s.light:SetSize(lsz, lsz)
    s.light:SetVertexColor(lerp(sh[1], hv[1], t), lerp(sh[2], hv[2], t), lerp(sh[3], hv[3], t), la)

    local selected = (self.selected == i)
    for _, tk in ipairs(s.sel) do
        if selected then tk:Show() else tk:Hide() end
    end
end

-- the name next to a slot
function View:StyleSlot(i)
    local s = self.slots[i]
    if not s or not s.data then return end
    local L = ns.db.look
    local K = L.colors
    local hovered = (self.hover == i)
    self:ApplySlot(i)
    local mode = L.labels
    if mode == "always" or (mode == "hover" and hovered) then
        local lab = s.label
        lab:SetFont(UI.Font(), L.labelSize, "OUTLINE")
        lab:SetTextColor(K.text[1], K.text[2], K.text[3], K.text[4] or 1)
        lab:SetText(s.data.label)
        lab:ClearAllPoints()
        local n = self:GetPage().n
        local a2 = rad(ns.SlotAngle(i, n))
        local r = L.radius * (0.55 + 0.45 * self.progress) + L.slotSize / 2 + 4
        local x, y = cos(a2) * r, sin(a2) * r
        local c = cos(a2)
        if c > 0.35 then
            lab:SetPoint("LEFT", self.frame, "CENTER", x, y)
        elseif c < -0.35 then
            lab:SetPoint("RIGHT", self.frame, "CENTER", x, y)
        elseif sin(a2) > 0 then
            lab:SetPoint("BOTTOM", self.frame, "CENTER", x, y)
        else
            lab:SetPoint("TOP", self.frame, "CENTER", x, y)
        end
        lab:SetAlpha(self.progress)
        lab:Show()
    else
        s.label:Hide()
    end
end

function View:Place(progress)
    progress = progress or self.progress or 1
    self.progress = progress
    local page = self:GetPage()
    if not page then return end
    local L = ns.db.look
    local n = page.n
    local r = L.radius * (0.55 + 0.45 * progress)
    for i = 1, n do
        local s = self.slots[i]
        if s then
            local a = rad(ns.SlotAngle(i, n))
            s:ClearAllPoints()
            s:SetPoint("CENTER", self.frame, "CENTER", cos(a) * r, sin(a) * r)
            s:SetAlpha(progress)
        end
    end
    self.disc:SetAlpha(progress)
    self.title:SetAlpha(progress)
    self.sub:SetAlpha(progress)
    self.sigil:SetAlpha(progress)
    self:UpdateBeam(0)
end

-- thin light beam from the center toward the highlighted slot (fades in/out)
function View:UpdateBeam(e)
    local L = ns.db.look
    local page = self:GetPage()
    local beam = self.beam
    if not page or not L.showPointer or not beam.SetRotation then
        beam:Hide()
        return
    end
    if self.hover then self.beamIdx = self.hover end
    local target = self.hover and 1 or 0
    local a = self.beamA or 0
    if a ~= target then
        if L.reduceMotion then
            a = target
        elseif target > a then
            a = min(1, a + e / 0.12)
        else
            a = max(0, a - e / 0.16)
        end
        self.beamA = a
    end
    local idx = self.beamIdx
    if a <= 0.001 or not idx or idx > page.n then
        beam:Hide()
        return
    end
    local ang = rad(ns.SlotAngle(idx, page.n))
    local R = L.radius * (0.55 + 0.45 * self.progress)
    local r0 = max(12, R * L.deadZone * 0.8)
    local r1 = R - L.iconSize * 0.62
    if r1 <= r0 + 10 then
        beam:Hide()
        return
    end
    local len = r1 - r0
    local mid = (r0 + r1) / 2
    beam:SetSize(len, len)
    beam:ClearAllPoints()
    beam:SetPoint("CENTER", self.frame, "CENTER", cos(ang) * mid, sin(ang) * mid)
    beam:SetRotation(ang - rad(90))
    local hv = L.colors.hover
    beam:SetVertexColor(hv[1], hv[2], hv[3], min(1, hv[4]) * a * 0.7 * self.progress)
    beam:Show()
end

function View:Animate(e)
    local db = ns.db
    if not db then return end
    local L = db.look
    local page = self.page
    if not page then return end
    self.clock = self.clock + e
    -- demo mode (appearance preview): walk the highlight around by itself
    if self.opts.demo and not self.mouseOver then
        self.demoT = (self.demoT or 0) + e
        if self.demoT > 1.3 then
            self.demoT = 0
            self.demoIdx = ((self.demoIdx or 0) % page.n) + 1
            self:SetHover(self.demoIdx)
        end
    end
    -- hover light / zoom glide
    local rate = L.reduceMotion and 1 or (e / 0.10)
    for i = 1, page.n do
        local s = self.slots[i]
        if s and s.data and s:IsShown() then
            local target = (self.hover == i) and 1 or 0
            local t = s.t or 0
            if t ~= target then
                if target > t then t = min(target, t + rate) else t = max(target, t - rate) end
                s.t = t
                self:ApplySlot(i)
            end
        end
    end
    self:UpdateBeam(e)
    -- the rune breathes very slowly
    if L.showSigil and not L.reduceMotion then
        local sg = L.colors.sigil
        local pulse = 0.78 + 0.22 * sin(self.clock * 1.6)
        self.sigil:SetVertexColor(sg[1], sg[2], sg[3], (sg[4] or 0.5) * pulse)
    end
end

function View:UpdateCenter()
    local L = ns.db.look
    local K = L.colors
    local page = self:GetPage()
    local f = self.frame
    local sigilOn = L.showSigil
    if sigilOn then
        local ss = max(26, min(54, L.radius * 0.28))
        self.sigil:SetSize(ss, ss)
        self.sigil:ClearAllPoints()
        self.sigil:SetPoint("CENTER", f, "CENTER", 0, L.showCenter and (ss * 0.5 + 12) or 0)
        local sg = K.sigil
        self.sigil:SetVertexColor(sg[1], sg[2], sg[3], sg[4] or 0.5)
        self.sigil:Show()
    else
        self.sigil:Hide()
    end
    if not L.showCenter or not page then
        self.title:Hide()
        self.sub:Hide()
        return
    end
    local w = max(120, 2 * L.radius * L.deadZone + 40)
    self.title:SetWidth(w)
    self.sub:SetWidth(w)
    if self.title.SetShadowOffset then
        self.title:SetShadowOffset(1, -1)
        self.title:SetShadowColor(0, 0, 0, 0.9)
    end
    self.title:SetTextColor(K.text[1], K.text[2], K.text[3], K.text[4] or 1)
    self.title:ClearAllPoints()
    self.sub:ClearAllPoints()
    if sigilOn then
        self.title:SetPoint("TOP", f, "CENTER", 0, 6)
    else
        self.title:SetPoint("BOTTOM", f, "CENTER", 0, 3)
    end
    self.sub:SetPoint("TOP", self.title, "BOTTOM", 0, -3)
    local t, s
    if self.centerOverride then
        t, s = self.centerOverride[1], self.centerOverride[2]
    elseif self.hover and self.slots[self.hover] and self.slots[self.hover].data then
        local d = self.slots[self.hover].data
        t, s = d.label, d.sub or ""
    else
        -- nothing under the cursor: the addon's name in the middle, the page under it
        local total = #ns.db.pages
        t = ns.TITLE
        s = page.name or ""
        if total > 1 then
            s = (s ~= "" and (s .. "  -  ") or "") .. self.pageIndex .. " / " .. total
        end
    end
    t = t or ""
    -- the fantasy font only has Latin letters: names in other scripts use the game's normal font
    local font = t:find("[\128-\255]") and UI.Font() or UI.FantasyFont()
    self.title:SetFont(font, L.labelSize + 5, "")
    self.title:SetText(t)
    self.sub:SetText(s or "")
    self.title:Show()
    self.sub:Show()
end

function View:Refresh()
    local db = ns.db
    if not db then return end
    local L = db.look
    local K = L.colors
    local page = self:GetPage()
    if not page then return end
    self.page = page
    local n = page.n
    local R, ss = L.radius, L.slotSize
    local extra = (L.labels ~= "never") and 110 or 24
    local size = 2 * (R + ss * L.lightSize / 2 + extra)
    self.size = size
    self.frame:SetSize(size, size)
    if self.opts.maxSize then self.frame:SetScale(min(1, self.opts.maxSize / size)) end

    if L.showBackdrop then
        local dsize = 2 * (R + ss * 0.9)
        self.disc:SetSize(dsize, dsize)
        self.disc:SetVertexColor(K.backdrop[1], K.backdrop[2], K.backdrop[3], K.backdrop[4])
        self.disc:Show()
    else
        self.disc:Hide()
    end

    local preview = self.opts.preview
    local editing = not preview and ns.Wheel and ns.Wheel.editing
    local canSecure = not preview and not InCombatLockdown()
    for i = 1, ns.MAX_SLOTS do
        local s = self:EnsureSlot(i)
        if not preview then
            s:EnableMouse(not editing)
        end
        if canSecure and s.SetAttribute then
            local macro = (not editing and i <= n) and ns.SlotMacroText(page.slots[i]) or nil
            s:SetAttribute("useOnKeyDown", false)
            -- "*type1" / "*macrotext1" match any modifier (e.g. clicking while still holding Shift/Alt
            -- from a Shift-G or Alt-E wheel keybind).
            s:SetAttribute("*type1", macro and "macro" or nil)
            s:SetAttribute("*macrotext1", macro)
            s:SetAttribute("*type2", nil)
            s.macroFor = macro and page.slots[i] or nil
            s.macroText = macro
        end
        if i <= n then
            s.data = ns.ResolveSlot(page.slots[i])
            s.icon:SetTexture(s.data.icon)
            s.t = (self.hover == i) and 1 or 0
            if s.data.kind == "empty" and not preview and not L.showEmpty then
                s:Hide()
                s.label:Hide()
            else
                s:Show()
                self:StyleSlot(i)
            end
        else
            s.data = nil
            s:Hide()
            s.label:Hide()
        end
    end

    -- page dots
    local total = #db.pages
    local showDots = L.showDots and total > 1
    for i = 1, max(total, #self.dots) do
        local d = self.dots[i]
        if showDots and i <= total then
            if not d then
                d = self.frame:CreateTexture(nil, "ARTWORK")
                d:SetTexture(TEX.circle)
                d:SetSize(6, 6)
                self.dots[i] = d
            end
            local x = (i - (total + 1) / 2) * 12
            d:ClearAllPoints()
            d:SetPoint("CENTER", self.frame, "CENTER", x, -(R + ss * 0.5 + 22))
            if i == self.pageIndex then
                d:SetVertexColor(K.hover[1], K.hover[2], K.hover[3], 1)
            else
                d:SetVertexColor(K.text[1], K.text[2], K.text[3], 0.25)
            end
            d:Show()
        elseif d then
            d:Hide()
        end
    end

    self:Place(self.progress)
    self:UpdateCenter()
    -- keep the pre-armed secure overlay (combat/BG icon clicks) in step, out of combat only
    if not preview and ns.Wheel and ns.Wheel.SyncSecure then ns.Wheel:SyncSecure() end
end

function View:SetPage(i)
    self.pageIndex = i
    self.hover = nil
    self.beamA = 0
    self:Refresh()
end

function View:SetHover(i)
    if self.hover == i then return end
    local old = self.hover
    self.hover = i
    if old then self:StyleSlot(old) end
    if i then self:StyleSlot(i) end
    self:UpdateCenter()
end

function View:SetSelected(i)
    local old = self.selected
    self.selected = i
    if old then self:StyleSlot(old) end
    if i then self:StyleSlot(i) end
end

------------------------------------------------------------------------
-- the real wheel
------------------------------------------------------------------------
local W = {}
ns.Wheel = W
W.isOpen = false

function W:Init()
    if self.frame then return end
    local f = CreateFrame("Frame", "AureliaWheel", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetPoint("CENTER")
    f:Hide()
    self.frame = f
    self.view = ns.NewWheelView(f, {})
    self.view.frame:SetPoint("CENTER", f, "CENTER")
    self.view.onSecureClick = function(idx, btn) W:OnSlotClick(idx, btn) end

    f:SetScript("OnUpdate", function(_, elapsed) W:OnUpdate(elapsed) end)
    f:SetScript("OnMouseUp", function(_, btn) W:OnClick(btn) end)
    f:SetScript("OnMouseWheel", function(_, d) W:OnWheel(d) end)
    f:SetScript("OnDragStart", function(self2) if W.editing then self2:StartMoving() end end)
    f:SetScript("OnDragStop", function(self2) self2:StopMovingOrSizing() end)
    f:SetScript("OnHide", function() W:OnHide() end)
    UI.RegisterSpecial("AureliaWheel", 20)

    -- The mouse wheel turns pages anywhere on the screen, not only over the wheel. A click wheel
    -- already covers the screen; a hold wheel or a "keep open" wheel leaves clicks to the game, so
    -- this screen-wide frame takes the mouse wheel only: clicks and the pointer go through it.
    local c = CreateFrame("Frame", "AureliaWheelScroll", UIParent)
    c:SetFrameStrata("FULLSCREEN_DIALOG")
    c:SetAllPoints(UIParent)
    c:EnableMouse(false)
    if c.SetMouseClickEnabled then c:SetMouseClickEnabled(false) end
    if c.SetMouseMotionEnabled then c:SetMouseMotionEnabled(false) end
    c:EnableMouseWheel(true)
    c:SetScript("OnMouseWheel", function(_, d) W:OnWheel(d) end)
    c:Hide()
    self.scroller = c

    ns.On("PROFILE_CHANGED", function()
        W.startPage = nil
        if W.isOpen then W:Close() end
    end)
    ns.On("COMBAT_START", function()
        if W.isOpen and not ns.db.combat then W:Close() end
        -- PLAYER_REGEN_DISABLED comes just before lockdown: last chance to update the secure buttons
        W:SyncSecure()
        if W.isOpen then W:ShowSecureAtWheel() end
    end)
    -- secure slot macros cannot be re-pointed during combat (a page changed mid-fight leaves
    -- them on the old page); put them back in step with the icons when the fight ends
    ns.On("COMBAT_END", function()
        if W.secureDirty then W:InstallSecureBindings() end
        W:SyncSecure()
        if W.isOpen and W.view then W.view:Refresh() end
    end)
    W:InitSecure()
    -- an open wheel follows option changes right away (e.g. "Try the real wheel now")
    local function live()
        if not W.isOpen or W.editing then return end
        local db = ns.db
        if not db.pages[W.pageIndex] then W.pageIndex = 1 end
        W.frame:SetScale(db.look.scale)
        W.view.pageIndex = W.pageIndex
        W.view:Refresh()
        W.frame:SetSize(W.view.size, W.view.size)
        W.frame:SetAlpha(db.look.opacity)
        if db.position.mode ~= "cursor" then W:Position() end
    end
    ns.On("LOOK_CHANGED", live)
    ns.On("PAGES_CHANGED", live)
end
ns.On("LOGIN", function() W:Init() end)

function W:OnHide()
    -- hidden together with the whole interface (Alt+Z, a cinematic): really close, so the wheel
    -- does not come back, dead, when the interface returns
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    local was = self.isOpen
    self.isOpen = false
    self.opener = nil
    self.holdKeys = nil
    self.holdSeen = false
    self.wheelKey = false
    self.armed = nil
    self.view.hover = nil
    self.view.centerOverride = nil
    if self.editing then
        self.editing = false
        ns.Fire("WHEEL_EDIT_DONE")
    end
    self:UpdateHitRect()
    if not InCombatLockdown() then W:HideSecure() end
    if was then
        ns.PlaySound("close")
        ns.Fire("WHEEL_CLOSED")
    end
end

-- In click mode a click anywhere on the screen counts (it chooses the highlighted emote, or closes
-- the wheel), so what is highlighted is always what a click does. Not while the wheel stays open
-- after choosing, while it is being tried from the settings window, or while it is being moved:
-- then only clicks on the wheel itself count and the rest of the screen stays usable.
function W:WantsModal()
    return (self.isOpen and self.mode == "click" and not self.editing and self.opener ~= "settings"
        and not ns.db.keepOpen) and true or false
end

-- Pages by mouse wheel away from the wheel: needed when the wheel is not covering the screen itself.
-- Not while it is being moved, not when tried from the settings window (its lists scroll), and not
-- when "Mouse wheel changes pages" is off (the camera keeps its zoom).
function W:WantsScroller()
    return (self.isOpen and not self.modal and not self.editing and self.opener ~= "settings"
        and ns.db.wheelScroll) and true or false
end

function W:UpdateHitRect()
    local f = self.frame
    if not f then return end
    self.modal = self:WantsModal()
    if f.SetHitRectInsets then
        local n = self.modal and -20000 or 0
        f:SetHitRectInsets(n, n, n, n)
    end
    local c = self.scroller
    if c then
        self.scrolling = self:WantsScroller()
        if self.scrolling then
            c:SetFrameLevel(max(f:GetFrameLevel() - 1, 0))
            c:Show()
        elseif c:IsShown() then
            c:Hide()
        end
    end
end

function W:Position()
    local f = self.frame
    local L = ns.db.look
    local pos = ns.db.position
    local s = f:GetScale()
    f:ClearAllPoints()
    if self.editing or pos.mode == "fixed" then
        f:SetPoint("CENTER", UIParent, "CENTER", pos.x / s, pos.y / s)
    elseif pos.mode == "center" then
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    else
        local x, y = GetCursorPosition()
        local es = f:GetEffectiveScale()
        x, y = x / es, y / es
        local half = L.radius + L.slotSize * L.hoverScale / 2 + 12
        local sw = UIParent:GetWidth() / s
        local sh = UIParent:GetHeight() / s
        if L.clampScreen then
            x = ns.Clamp(x, half, max(half, sw - half))
            y = ns.Clamp(y, half, max(half, sh - half))
        end
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    end
end

function W:Open(mode, startPage, opener)
    if self.isOpen or not self.frame then return false end
    local db = ns.db
    if not db then return false end
    if not db.enabled then
        ns.Print("Aurelia is turned off. Turn it on in /aur (General).")
        return false
    end
    if InCombatLockdown() and not db.combat then
        ns.Print("The wheel is turned off during combat (change it in /aur).")
        return false
    end
    local L = db.look
    self.mode = mode or "click"
    self.opener = opener
    local idx = startPage or self.startPage or (db.rememberPage and db.lastPage) or 1
    self.startPage = nil
    if not db.pages[idx] then idx = 1 end
    self.pageIndex = idx
    self.frame:SetScale(L.scale)
    local v = self.view
    v.pageIndex = idx
    v.hover = nil
    v.progress = (L.anim > 0 and not L.reduceMotion) and 0 or 1
    v:Refresh()
    self.frame:SetSize(v.size, v.size)
    self:Position()
    self.frame:SetAlpha(L.opacity)
    self.openedAt = GetTime()
    self.holdKeys, self.wheelKey = nil, false
    if self.mode == "hold" then self.holdKeys, self.wheelKey = ns.WheelKeys() end
    self.holdSeen = false
    self.armed = nil
    self.isOpen = true
    self:UpdateHitRect()
    if not InCombatLockdown() then
        self:SyncSecure()
        self:ShowSecureAtWheel()
    end
    self.frame:Show()
    ns.PlaySound("open")
    ns.Fire("WHEEL_OPENED")
    return true
end

function W:Close()
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
end

function W:Toggle(mode, opener)
    if self.isOpen then self:Close() else self:Open(mode, nil, opener) end
end

function W:SetPage(i)
    if InCombatLockdown() then
        -- secure slot macros are baked out of combat; changing page mid-fight would
        -- leave the icons pointing at one page and the macros at another
        ns.Print("Aurelia: pages cannot change during combat (the secure emote buttons are set before the fight).")
        return
    end
    local db = ns.db
    local n = #db.pages
    i = ((floor(i) - 1) % n) + 1
    self.pageIndex = i
    if db.rememberPage then db.lastPage = i end
    if self.isOpen then
        self.view:SetPage(i)
        ns.PlaySound("page")
    end
end

function W:ChangePage(delta)
    if InCombatLockdown() then
        ns.Print("Aurelia: pages cannot change during combat (the secure emote buttons are set before the fight).")
        return
    end
    local db = ns.db
    if not db then return end
    if self.isOpen then
        self:SetPage(self.pageIndex + delta)
    else
        -- closed wheel: the page is kept for the next time it opens
        local cur = self.startPage or (db.rememberPage and db.lastPage) or 1
        local n = #db.pages
        if cur > n then cur = 1 end
        local i = ((cur + delta - 1) % n) + 1
        db.lastPage = i
        self.startPage = i
        self:SyncSecure()
        ns.Print("Wheel page: " .. db.pages[i].name .. " (" .. i .. "/" .. n .. ")")
    end
end

-- In a battleground / arena the game blocks an add-on's own emote call, so a slot that has a macro
-- can only be used by a real click on its icon (the secure button runs it as the player's macro).
-- A key release or a click beside the icon cannot do that, so the wheel waits for the click.
function W:NeedsIconClick(slot)
    return slot ~= nil and ns.EmoteRestricted() and ns.SlotMacroText(slot) ~= nil
end

function W:Use(idx)
    local page = ns.db.pages[self.pageIndex]
    local slot = page and page.slots[idx]
    local keep, target = ns.ExecuteSlot(slot)
    if keep and target then
        if ns.db.pages[target] then self:SetPage(target) end
        return true
    end
    ns.PlaySound("select")
    return false
end

function W:OnClick(btn)
    if not self.isOpen then return end
    if self.editing then
        if btn == "RightButton" then self:FinishEdit() end
        return
    end
    if btn == "RightButton" then
        self:Close()
        return
    end
    if btn ~= "LeftButton" then return end
    local idx = self.view.hover
    if not idx then
        if self.mode == "click" then self:Close() end
        return
    end
    local page = ns.db.pages[self.pageIndex]
    if self:NeedsIconClick(page and page.slots[idx]) then
        if InCombatLockdown() and not self:SecureArmed() then
            ns.RestrictedHint()
            self:Close()
        else
            ns.RestrictedHint("The game blocks add-on emotes here (battleground / arena): click right on the icon.")
        end
        return
    end
    if self:Use(idx) then return end
    if self.mode == "click" and ns.db.keepOpen then return end
    self:Close()
end

-- a click on a slot icon itself: the secure button has already run the slot's macro (that is
-- what makes emotes work in a battleground), so this only does the bookkeeping around it.
-- Slots without a macro (page jumps, empty, unavailable emotes) and macros that could not be
-- re-pointed during combat fall back to the normal path.
function W:OnSlotClick(idx, btn)
    if not self.isOpen then return end
    if self.editing then
        if btn == "RightButton" then self:FinishEdit() end
        return
    end
    if btn == "RightButton" then
        self:Close()
        return
    end
    if btn ~= "LeftButton" then return end
    local page = ns.db.pages[self.pageIndex]
    local slot = page and page.slots[idx]
    local macro = slot and ns.SlotMacroText(slot)
    local btnFrame = self.view.slots[idx]
    -- InsecureActionButtonTemplate skips its macro while InCombatLockdown() is true
    local macroRan = (not InCombatLockdown()) and macro and btnFrame
        and btnFrame.macroFor == slot and btnFrame.macroText == macro
    if not macroRan then
        if InCombatLockdown() and self:NeedsIconClick(slot) then
            -- the secure overlay sits over the icon and runs the macro in combat;
            -- reaching here means it was not armed, so do not pretend it worked
            ns.RestrictedHint()
            return
        end
        if self:Use(idx) then return end
    else
        ns.PlaySound("select")
        if ns.db.feedback then ns.Print("-> " .. ns.ResolveSlot(slot).label) end
    end
    if self.mode == "click" and ns.db.keepOpen then return end
    self:Close()
end

-- What the wheel key is made of, so a released key is noticed even when the game does not report
-- the key-up: a list of { key = "G" } / { mouse = "Button4" }, and whether one of the keys is the
-- mouse wheel (which cannot be held at all).
local MOUSE_NAMES = { BUTTON3 = "MiddleButton" }
function ns.WheelKeys()
    local out, hasWheel = {}, false
    if not GetBindingKey then return out, hasWheel end
    for _, full in ipairs({ GetBindingKey("AURELIA_WHEEL") }) do
        if type(full) == "string" and full ~= "" then
            local main = full:match("([^%-]+)$") or "-" -- "ALT-G" -> "G"; the minus key itself ends in "-"
            if main:find("^MOUSEWHEEL") then
                hasWheel = true
            elseif main:find("^BUTTON%d+$") then
                out[#out + 1] = { mouse = MOUSE_NAMES[main] or ("Button" .. main:match("%d+")) }
            elseif not main:find("PAD") then
                out[#out + 1] = { key = main }
            end
        end
    end
    return out, hasWheel
end

local function keyIsDown(k)
    local ok, down
    if k.mouse then
        if not IsMouseButtonDown then return false end
        ok, down = pcall(IsMouseButtonDown, k.mouse)
    else
        if not IsKeyDown then return false end
        ok, down = pcall(IsKeyDown, k.key)
    end
    return (ok and down) and true or false
end

-- hold-mode key released: choose what is under the cursor (if anything) and close
function W:Release()
    if not self.isOpen or self.editing or self.mode ~= "hold" then return end
    if self.wheelKey and GetTime() == self.openedAt then
        -- opened with the mouse wheel: it "lets go" in the same instant and can't be held,
        -- so the wheel carries on as a click wheel
        self.mode = "click"
        self:UpdateHitRect()
        return
    end
    local idx = self.view.hover
    local page = ns.db.pages[self.pageIndex]
    local slot = idx and page and page.slots[idx]
    if slot and slot.t == "page" then
        -- a "jump to page" slot: the key is already up, so stay open and carry on with the mouse
        self.mode = "click"
        self:Use(idx)
        self:UpdateHitRect()
        return
    end
    if self:NeedsIconClick(slot) then
        if InCombatLockdown() and not self:SecureArmed() then
            self:Close()
            ns.RestrictedHint()
            return
        end
        -- the key is up, but an emote cannot be done from a key release here: stay open as a click
        -- wheel with the slot still lit, and one click on its icon does it
        self.mode = "click"
        self:UpdateHitRect()
        ns.RestrictedHint("The game blocks add-on emotes here (battleground / arena): click the icon to use it.")
        return
    end
    self:Close()
    if idx then self:Use(idx) end
end

-- The mouse wheel stops at the first and the last page: one flick too many must not throw you back to the
-- other end. (The next / previous page keys still go round.)
function W:OnWheel(d)
    if not ns.db.wheelScroll or self.editing then return end
    local dir = (d > 0) and -1 or 1
    if ns.db.invertScroll then dir = -dir end
    local n = #ns.db.pages
    local i = min(max(self.pageIndex + dir, 1), n)
    if i ~= self.pageIndex then self:SetPage(i) end
end

function W:OnUpdate(elapsed)
    if not self.isOpen then return end
    local L = ns.db.look
    local v = self.view
    if v.progress < 1 then
        local p = (L.anim > 0 and not L.reduceMotion) and min(1, v.progress + elapsed / L.anim) or 1
        v.progress = p
        v:Place(p)
        if L.labels == "always" then v:Refresh() end
    end
    if self.editing then return end
    -- hold mode safety net: once the key has been seen down, "not down any more" means released
    if self.mode == "hold" and self.holdKeys and #self.holdKeys > 0 then
        local down = false
        for _, k in ipairs(self.holdKeys) do
            if keyIsDown(k) then down = true break end
        end
        if down then
            self.holdSeen = true
        elseif self.holdSeen and (GetTime() - (self.openedAt or 0)) > 0.1 then
            self:Release()
            return
        end
    end
    local cx, cy = self.frame:GetCenter()
    if not cx then return end
    local px, py = GetCursorPosition()
    local es = self.frame:GetEffectiveScale()
    px, py = px / es, py / es
    local dx, dy = px - cx, py - cy
    local dist = sqrt(dx * dx + dy * dy)
    if self.modal ~= self:WantsModal() or self.scrolling ~= self:WantsScroller() then self:UpdateHitRect() end
    -- A wheel that opens with the cursor already away from its middle (pushed in from a screen edge,
    -- or shown in the middle of the screen / at a fixed spot) waits for the mouse to move a little
    -- before it highlights anything, so a quick tap never fires an emote nobody pointed at.
    if self.armed == nil then
        self.armed = dist <= max(L.deadZone * L.radius, 2)
        self.armX, self.armY = px, py
    elseif not self.armed then
        local mx, my = px - self.armX, py - self.armY
        if mx * mx + my * my > 16 then self.armed = true end
    end
    local page = ns.db.pages[self.pageIndex]
    local idx = nil
    if page and self.armed and dist > L.deadZone * L.radius then
        local n = page.n
        idx = ns.AngleToIndex(deg(atan2(dy, dx)), n)
        -- when only clicks on the wheel itself count, only highlight what such a click can reach
        if self.mode == "click" and not self.modal and dist > (v.size or 0) / 2 then idx = nil end
        -- only around the cursor: with a wheel in the middle of the screen the mouse is allowed to be far away
        if ns.db.cancelOutside and ns.db.position.mode == "cursor" and dist > L.radius + L.slotSize * 0.75 + 40 then idx = nil end
        local slot = page.slots[idx]
        if idx and (not slot or not slot.t) and not L.showEmpty then idx = nil end
    end
    if idx ~= v.hover then
        v:SetHover(idx)
        if idx then ns.PlaySound("hover") end
    end
end

-- drag the wheel to choose its fixed position
function W:EditPosition()
    if not self.frame then return false end
    if self.isOpen then self.frame:Hide() end
    self.editing = true
    self.view.centerOverride = { "Drag to move", "Right-click to finish" }
    local ok = self:Open("click")
    if not ok then
        self.editing = false
        self.view.centerOverride = nil
        return false
    end
    return true
end

function W:FinishEdit()
    if not self.editing then return end
    local f = self.frame
    local cx, cy = f:GetCenter()
    if cx then
        local s = f:GetScale()
        ns.db.position.x = floor(cx * s - UIParent:GetWidth() / 2 + 0.5)
        ns.db.position.y = floor(cy * s - UIParent:GetHeight() / 2 + 0.5)
        ns.db.position.mode = "fixed"
    end
    f:Hide() -- OnHide clears editing and fires WHEEL_EDIT_DONE
end

ns.On("PROFILE_CHANGED", function()
    if W.view and W.isOpen then W:Close() end
end)


------------------------------------------------------------------------
-- Secure overlay: the OPie/Charades pattern for emotes in combat and in
-- battlegrounds. InsecureActionButtonTemplate (the visible slots above)
-- skips its macro during InCombatLockdown(), and PerformEmote is blocked
-- in restricted chat, so neither can fire mid-fight in a battleground.
-- What does work, and what other radial addons use, is a set of
-- SecureActionButtonTemplate buttons created and configured OUT of
-- combat (macrotext baked in), shown/hidden in combat only by
-- SecureHandler snippets triggered by the player's own key press, and
-- clicked by the player: one hardware click, one emote macro, exactly
-- like a hand-made macro on an action bar. No automation, no insecure
-- call into protected code.
--
-- The overlay buttons are invisible (alpha 0) and sit exactly over the
-- wheel icons. The wheel key is routed through an override click
-- binding to a SecureHandlerClickTemplate toggle: its snippet shows or
-- hides the overlay (allowed in combat because it runs in Blizzard's
-- restricted environment), and its PostClick runs the normal insecure
-- binding logic that opens/closes the visible wheel.
------------------------------------------------------------------------

local SECURE_TOGGLE_SNIPPET = [=[
    local wheel = self:GetFrameRef("wheel")
    local backdrop = self:GetFrameRef("backdrop")
    local ui = self:GetFrameRef("ui")
    if down then
        if self:GetAttribute("aurOff") or (self:GetAttribute("aurNoCombat") and PlayerInCombat()) then
            return
        end
        if self:GetAttribute("aurOpen") then
            wheel:Hide()
            backdrop:Hide()
            self:SetAttribute("aurOpen", nil)
        else
            local pos = self:GetAttribute("aurPos")
            local sc = wheel:GetScale()
            local sw, sh = ui:GetWidth() / sc, ui:GetHeight() / sc
            local x, y = sw / 2, sh / 2
            if pos == "cursor" then
                local fx, fy = ui:GetMousePosition() -- fractions of the screen (0..1)
                if fx then
                    x, y = fx * sw, fy * sh
                    local half = self:GetAttribute("aurHalf")
                    if half then
                        if x > sw - half then x = sw - half end
                        if x < half then x = half end
                        if y > sh - half then y = sh - half end
                        if y < half then y = half end
                    end
                end
            elseif pos == "fixed" then
                x = x + (self:GetAttribute("aurFixedX") or 0)
                y = y + (self:GetAttribute("aurFixedY") or 0)
            end
            self:SetAttribute("aurCX", x)
            self:SetAttribute("aurCY", y)
            wheel:ClearAllPoints()
            wheel:SetPoint("CENTER", ui, "BOTTOMLEFT", x, y)
            wheel:Show()
            if self:GetAttribute("aurModal") then backdrop:Show() end
            self:SetAttribute("aurOpen", true)
        end
    else
        -- key released: in hold mode the release normally chooses and
        -- closes, so hide the overlay too -- unless this is a restricted
        -- place (battleground/arena), where the wheel stays open and the
        -- player clicks the icon, so the overlay must stay up
        local middle
        local fx, fy = ui:GetMousePosition()
        local cx, cy = self:GetAttribute("aurCX"), self:GetAttribute("aurCY")
        if fx and cx and cy then
            local sc = wheel:GetScale()
            local dx, dy = fx * ui:GetWidth() / sc - cx, fy * ui:GetHeight() / sc - cy
            local dead = self:GetAttribute("aurDead") or 0
            middle = dx * dx + dy * dy <= dead * dead
        end
        if self:GetAttribute("aurHold") and (middle or not self:GetAttribute("aurStayOnUp"))
            and self:GetAttribute("aurOpen") then
            wheel:Hide()
            backdrop:Hide()
            self:SetAttribute("aurOpen", nil)
        end
    end
]=]

local SECURE_SLOT_SNIPPET = [=[
    if not down then
        local toggle = self:GetFrameRef("toggle")
        if button == "RightButton" or not toggle:GetAttribute("aurKeepOpen") then
            self:GetFrameRef("wheel"):Hide()
            self:GetFrameRef("backdrop"):Hide()
            toggle:SetAttribute("aurOpen", nil)
        end
    end
]=]

local SECURE_BACKDROP_SNIPPET = [=[
    if not down then
        local toggle = self:GetFrameRef("toggle")
        local middle
        local ui = toggle:GetFrameRef("ui")
        local wheel = self:GetFrameRef("wheel")
        local fx, fy = ui:GetMousePosition()
        local cx, cy = toggle:GetAttribute("aurCX"), toggle:GetAttribute("aurCY")
        if fx and cx and cy then
            local sc = wheel:GetScale()
            local dx, dy = fx * ui:GetWidth() / sc - cx, fy * ui:GetHeight() / sc - cy
            local dead = toggle:GetAttribute("aurDead") or 0
            middle = dx * dx + dy * dy <= dead * dead
        end
        if button == "RightButton" or middle or not toggle:GetAttribute("aurStayOnUp") then
            self:GetFrameRef("wheel"):Hide()
            self:Hide()
            toggle:SetAttribute("aurOpen", nil)
        end
    end
]=]

function W:SecureArmed()
    return self.secureWheel ~= nil and self.secureWheel:IsShown()
end

function W:InitSecure()
    if self.secureWheel then return end
    if not CreateFrame then return end
    local ok, container = pcall(CreateFrame, "Frame", "AureliaSecureWheel", UIParent, "SecureHandlerBaseTemplate")
    if not ok or not container then return end
    container:SetFrameStrata("FULLSCREEN_DIALOG")
    container:SetFrameLevel((self.frame and self.frame:GetFrameLevel() or 1) + 20)
    container:SetPoint("CENTER")
    container:EnableMouse(false)
    container:Hide()
    self.secureWheel = container
    self.secureSlots = {}

    local backdrop = CreateFrame("Button", "AureliaSecureBackdrop", UIParent, "SecureHandlerClickTemplate")
    backdrop:SetFrameStrata("FULLSCREEN_DIALOG")
    backdrop:SetFrameLevel((self.frame and self.frame:GetFrameLevel() or 1) + 10)
    backdrop:SetAllPoints(UIParent)
    backdrop:SetAlpha(0)
    backdrop:RegisterForClicks("LeftButtonUp", "LeftButtonDown", "RightButtonUp", "RightButtonDown")
    backdrop:Hide()
    self.secureBackdrop = backdrop

    -- Protected full-screen anchor for the snippet's mouse position. The
    -- snippet must not call GetMousePosition (or SetPoint against) UIParent:
    -- restricted frame handles only allow a few starred methods on
    -- non-protected frames, so ui:GetMousePosition() errored inside the
    -- snippet, the click aborted before PostClick, and the wheel key did
    -- nothing at all in the default cursor position mode (1.2.13 bug).
    local anchor = CreateFrame("Frame", "AureliaSecureAnchor", UIParent, "SecureHandlerBaseTemplate")
    anchor:SetAllPoints(UIParent)
    anchor:EnableMouse(false)
    if anchor.SetMouseClickEnabled then anchor:SetMouseClickEnabled(false) end
    if anchor.SetMouseMotionEnabled then anchor:SetMouseMotionEnabled(false) end
    anchor:Show()
    self.secureAnchor = anchor

    local toggle = CreateFrame("Button", "AureliaSecureToggle", UIParent, "SecureHandlerClickTemplate")
    toggle:SetSize(1, 1)
    toggle:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    toggle:SetAlpha(0)
    toggle:EnableMouse(true)
    if toggle.SetMouseClickEnabled then toggle:SetMouseClickEnabled(true) end
    toggle:RegisterForClicks("AnyDown", "AnyUp")
    self.secureToggle = toggle

    toggle:SetFrameRef("wheel", container)
    toggle:SetFrameRef("backdrop", backdrop)
    toggle:SetFrameRef("ui", anchor)
    toggle:SetAttribute("_onclick", SECURE_TOGGLE_SNIPPET)
    toggle:HookScript("PostClick", function(_, _, down)
        if not Aurelia_Binding then return end
        local db = ns.db
        if down and db and db.enabled and db.combat and InCombatLockdown() then
            -- Esc / right-click may have closed the visible wheel while the overlay stayed up
            if not container:IsShown() then
                W:Close()
                return
            end
            if W.isOpen then return end
        end
        Aurelia_Binding("WHEEL", down and "down" or "up")
    end)

    backdrop:SetFrameRef("wheel", container)
    backdrop:SetFrameRef("toggle", toggle)
    backdrop:SetAttribute("_onclick", SECURE_BACKDROP_SNIPPET)
    backdrop:HookScript("PostClick", function(_, btn, down)
        if not down then W:OnClick(btn) end
    end)

    for i = 1, ns.MAX_SLOTS do
        local b = CreateFrame("Button", "AureliaSecureSlot" .. i, container,
            "SecureActionButtonTemplate,SecureHandlerBaseTemplate") -- the second one gives SetFrameRef
        b:SetAlpha(0)
        b:RegisterForClicks("LeftButtonUp", "LeftButtonDown", "RightButtonUp", "RightButtonDown")
        b:SetFrameRef("wheel", container)
        b:SetFrameRef("backdrop", backdrop)
        b:SetFrameRef("toggle", toggle)
        -- PostClick wrap: the snippet runs after the macro, so hiding the
        -- overlay can never swallow the emote it was clicked for
        if SecureHandlerWrapScript then
            SecureHandlerWrapScript(b, "PostClick", b, SECURE_SLOT_SNIPPET)
        end
        local idx = i
        b:HookScript("PostClick", function(_, btn, down)
            if not down then W:OnSecureSlotClick(idx, btn) end
        end)
        self.secureSlots[i] = b
    end

    -- resync baked attributes/bindings when the world or bindings change
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("UPDATE_BINDINGS")
    pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
    pcall(ev.RegisterEvent, ev, "ZONE_CHANGED_NEW_AREA")
    ev:SetScript("OnEvent", function(_, event)
        if InCombatLockdown() then
            W.secureDirty = true
            return
        end
        if event == "UPDATE_BINDINGS" then W:InstallSecureBindings() end
        W:SyncSecure()
    end)
    self.secureEvents = ev

    self:InstallSecureBindings()
    self:SyncSecure()
end

-- Route the wheel key through the secure toggle so its snippet can
-- show/hide the overlay in combat. PostClick keeps the old behaviour.
function W:InstallSecureBindings()
    local toggle = self.secureToggle
    if not toggle or InCombatLockdown() then
        self.secureDirty = true
        return
    end
    self.secureDirty = nil
    local keys = GetBindingKey and table.concat({ GetBindingKey("AURELIA_WHEEL") }, " ") or ""
    if keys == self.boundKeys then return end
    self.boundKeys = keys -- set first: the calls below can re-enter this function
    if ClearOverrideBindings then ClearOverrideBindings(toggle) end
    if not (GetBindingKey and SetOverrideBindingClick) then return end
    for _, key in ipairs({ GetBindingKey("AURELIA_WHEEL") }) do
        if type(key) == "string" and key ~= "" then
            pcall(SetOverrideBindingClick, toggle, true, key, "AureliaSecureToggle", "LeftButton")
        end
    end
end

-- Bake everything the secure overlay needs. Out of combat only: secure
-- attributes, positions and sizes cannot change during lockdown.
function W:SyncSecure()
    local container = self.secureWheel
    if not container or InCombatLockdown() or not ns.db then return end
    local db = ns.db
    local L = db.look
    local idx = self.isOpen and self.pageIndex or self.startPage
        or (db.rememberPage and db.lastPage) or 1
    local page = db.pages[idx] or db.pages[1]
    if not page then return end
    self.securePage = idx
    local size = self.view and self.view.size or (2 * (L.radius + L.slotSize))
    container:SetSize(size, size)
    container:SetScale(L.scale or 1)
    local editing = self.editing
    for i = 1, ns.MAX_SLOTS do
        local b = self.secureSlots[i]
        local slot = (i <= page.n) and page.slots[i] or nil
        local macro = (slot and not editing) and ns.SlotMacroText(slot) or nil
        b:SetSize(L.slotSize, L.slotSize)
        b:ClearAllPoints()
        if slot then
            local a = rad(ns.SlotAngle(i, page.n))
            b:SetPoint("CENTER", container, "CENTER", cos(a) * L.radius, sin(a) * L.radius)
            b:Show()
        else
            b:SetPoint("CENTER", container, "CENTER", 0, 0)
            b:Hide()
        end
        b:SetAttribute("useOnKeyDown", false)
        b:SetAttribute("*type1", macro and "macro" or nil)
        b:SetAttribute("*macrotext1", macro)
        b:SetAttribute("*type2", nil)
        b.macroFor = macro and slot or nil
        b.macroText = macro
    end
    local toggle = self.secureToggle
    if toggle then
        toggle:SetAttribute("aurHold", db.mode == "hold" or nil)
        toggle:SetAttribute("aurKeepOpen", (db.mode == "click" and db.keepOpen) or nil)
        toggle:SetAttribute("aurModal",
            (db.mode == "click" and not db.keepOpen) or nil)
        -- restricted place: hold-release must keep the wheel (and overlay)
        -- open so the player can click the icon, in or out of combat
        toggle:SetAttribute("aurStayOnUp", ns.EmoteRestricted() or nil)
        toggle:SetAttribute("aurPos", db.position.mode)
        local s = L.scale or 1
        toggle:SetAttribute("aurFixedX", (db.position.x or 0) / s)
        toggle:SetAttribute("aurFixedY", (db.position.y or 0) / s)
        toggle:SetAttribute("aurHalf", L.clampScreen and (L.radius + L.slotSize * L.hoverScale / 2 + 12) or nil)
        toggle:SetAttribute("aurDead", L.deadZone * L.radius)
        toggle:SetAttribute("aurOff", (not db.enabled) or nil)
        toggle:SetAttribute("aurNoCombat", (not db.combat) or nil)
    end
end

function W:ShowSecureAtWheel()
    local container = self.secureWheel
    if not container or InCombatLockdown() or self.editing then return end
    local cx, cy = self.frame:GetCenter()
    if cx and cy then
        local s = container:GetScale() or 1
        container:ClearAllPoints()
        container:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / s, cy / s)
    end
    container:Show()
    if self.secureToggle then
        if cx and cy then
            local s = container:GetScale() or 1
            self.secureToggle:SetAttribute("aurCX", cx / s)
            self.secureToggle:SetAttribute("aurCY", cy / s)
        end
        self.secureToggle:SetAttribute("aurOpen", true)
        if self.secureToggle:GetAttribute("aurModal") and self.secureBackdrop then
            self.secureBackdrop:Show()
        end
    end
end

function W:HideSecure()
    if InCombatLockdown() then return end
    if self.secureWheel then self.secureWheel:Hide() end
    if self.secureBackdrop then self.secureBackdrop:Hide() end
    if self.secureToggle then self.secureToggle:SetAttribute("aurOpen", nil) end
end

-- A click on the invisible secure button over an icon. Unlike the
-- insecure slot, its macro runs in combat and in battlegrounds, so this
-- is only bookkeeping around an emote the game already performed.
function W:OnSecureSlotClick(idx, btn)
    if not self.isOpen then return end
    if self.editing then
        if btn == "RightButton" then self:FinishEdit() end
        return
    end
    if btn == "RightButton" then
        self:Close()
        return
    end
    if btn ~= "LeftButton" then return end
    local page = ns.db.pages[self.pageIndex]
    local slot = page and page.slots[idx]
    local macro = slot and ns.SlotMacroText(slot)
    local b = self.secureSlots and self.secureSlots[idx]
    local macroRan = macro and b and b.macroFor == slot and b.macroText == macro
        and self.securePage == self.pageIndex
    if not macroRan then
        if InCombatLockdown() and self:NeedsIconClick(slot) then
            ns.RestrictedHint()
            return
        end
        if self:Use(idx) then return end
    else
        ns.PlaySound("select")
        if ns.db.feedback then ns.Print("-> " .. ns.ResolveSlot(slot).label) end
    end
    if self.mode == "click" and ns.db.keepOpen then return end
    self:Close()
end
