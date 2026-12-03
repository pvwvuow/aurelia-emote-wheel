local ADDON, ns = ...
local UI = ns.UI
local C = UI.C

local M = {}
ns.Minimap = M

local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
local cos, sin, rad, deg, max, min = math.cos, math.sin, math.rad, math.deg, math.max, math.min

function M:Place()
    local b = self.button
    if not b or not Minimap then return end
    local angle = ns.global.minimap.angle or 215
    local a = rad(angle)
    local half = Minimap:GetWidth() / 2 + 5
    local x, y = cos(a) * half, sin(a) * half
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape ~= "ROUND" then
        x = max(-half, min(x * 1.42, half))
        y = max(-half, min(y * 1.42, half))
    end
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function M:Update()
    if not self.button then return end
    if ns.global.minimap.hide then self.button:Hide() else self.button:Show() end
    self:Place()
end

local function onDrag()
    local mx, my = Minimap:GetCenter()
    if not mx then return end
    local px, py = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    px, py = px / s, py / s
    ns.global.minimap.angle = deg(atan2(py - my, px - mx)) % 360
    M:Place()
end

function M:Init()
    if self.button or not Minimap then return end
    local b = CreateFrame("Button", "AureliaMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local overlay = b:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture(ns.MEDIA .. "logo.tga")
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            if ns.Wheel then ns.Wheel:Toggle("click") end
        else
            ns.Settings:Toggle()
        end
    end)
    b:SetScript("OnDragStart", function(self) self.dragging = true; self:SetScript("OnUpdate", onDrag) end)
    b:SetScript("OnDragStop", function(self) self.dragging = false; self:SetScript("OnUpdate", nil); M:Place() end)
    b:SetScript("OnEnter", function(self)
        if self.dragging or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Aurelia", 1, 1, 1)
        GameTooltip:AddLine("Left-click: settings", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Right-click: open the wheel", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Drag: move this button", 0.6, 0.6, 0.65)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    self.button = b
    self:Update()
end

ns.On("LOGIN", function() M:Init() end)

-- keys the user set under the old name (GOBSMACK_*) follow to the new actions, once
ns.On("LOGIN", function()
    if ns.global.legacyKeysDone then return end
    local function try()
        if InCombatLockdown() then return end
        ns.global.legacyKeysDone = true
        if not (GetBindingKey and SetBinding) then return end
        local moved = false
        for _, name in ipairs({ "WHEEL", "NEXTPAGE", "PREVPAGE", "SETTINGS" }) do
            local ok, keys = pcall(function() return { GetBindingKey("GOB" .. "SMACK_" .. name) } end)
            if ok and keys and #keys > 0 and #{ GetBindingKey("AURELIA_" .. name) } == 0 then
                for _, k in ipairs(keys) do
                    if SetBinding(k, "AURELIA_" .. name) then moved = true end
                end
            end
        end
        if moved then UI.SaveBindings() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(2, try) else try() end
    ns.On("COMBAT_END", function() if not ns.global.legacyKeysDone then try() end end)
end)

-- the wheel's own key: a single key that is easy to hold, taken from this list if it is free
local DEFAULT_KEYS = { "G", "T" }
local function freeKey()
    for _, k in ipairs(DEFAULT_KEYS) do
        local action = GetBindingAction and GetBindingAction(k) or ""
        if action == "" or action == nil then return k end
    end
end

-- first run: give the wheel a key if a free one exists, so it works right away.
-- Up to 1.2.1 the key was Alt+G; if that is still the only key, it moves to the new one, once.
ns.On("LOGIN", function()
    if ns.global.autoBound and ns.global.keyMoved122 then return end
    local function try()
        if InCombatLockdown() then return end
        local firstRun = not ns.global.autoBound
        ns.global.autoBound = true
        ns.global.keyMoved122 = true
        local keys = { GetBindingKey("AURELIA_WHEEL") }
        if #keys > 0 then
            if not firstRun and #keys == 1 and keys[1] == "ALT-G" then
                local k = freeKey()
                if k and SetBinding(k, "AURELIA_WHEEL") then
                    SetBinding("ALT-G", nil)
                    UI.SaveBindings()
                    ns.Print("The wheel key is now " .. UI.PrettyKey(k) .. " (it was Alt+G). Change it in /aur.")
                end
            end
            return
        end
        if not firstRun then return end
        local k = freeKey()
        if k then
            if SetBinding(k, "AURELIA_WHEEL") then
                UI.SaveBindings()
                ns.Print("The wheel is bound to " .. UI.PrettyKey(k) .. " (hold it in game). Change it in /aur.")
            end
            return
        end
        ns.Print("Pick a key for the wheel in /aur (General tab).")
    end
    if C_Timer and C_Timer.After then C_Timer.After(3, try) else try() end
    -- logged in during a fight: keys can't be set then, so it happens when the fight is over
    ns.On("COMBAT_END", function()
        if not (ns.global.autoBound and ns.global.keyMoved122) then try() end
    end)
end)
