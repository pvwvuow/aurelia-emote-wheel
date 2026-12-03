local ADDON, ns = ...
local UI = ns.UI

------------------------------------------------------------------------
-- 1. Keys that survive a restart.
-- The game keeps key bindings in its own file, but on some clients a binding set from an add-on
-- was not written (or was forgotten at the next start). So Aurelia keeps its own copy of its four
-- keys and gives back any key that the game lost, as long as the key is still free.
------------------------------------------------------------------------
local ACTIONS = { "AURELIA_WHEEL", "AURELIA_NEXTPAGE", "AURELIA_PREVPAGE", "AURELIA_SETTINGS" }
local MAX_KEYS = 6 -- two keys of the player, and what was learned for them on another keyboard language
local restored = false
local touched = false -- the player changed a key himself since the game started

local function currentKeys(act)
    local out = {}
    for _, k in ipairs({ GetBindingKey(act) }) do
        if type(k) == "string" and k ~= "" and #out < MAX_KEYS then out[#out + 1] = k end
    end
    return out
end

local function snapshot(force)
    if not ns.global or not GetBindingKey then return end
    if not restored and not force then return end
    local keys = {}
    for _, act in ipairs(ACTIONS) do keys[act] = currentKeys(act) end
    ns.global.keys = keys
end

-- writes the bindings to the game's file (both ways, the client uses whichever it has)
local function writeBindings()
    local set = 1
    if GetCurrentBindingSet then
        local ok, s = pcall(GetCurrentBindingSet)
        if ok and type(s) == "number" and s >= 1 then set = s end
    end
    if AttemptToSaveBindings then pcall(AttemptToSaveBindings, set) end
    if SaveBindings then pcall(SaveBindings, set) end
end

-- every place that changes a key calls this (UI.lua, Minimap.lua)
function UI.SaveBindings()
    writeBindings()
    touched = true
    snapshot(true)
end

local function restore()
    if InCombatLockdown() then return end
    local saved = ns.global and ns.global.keys
    if type(saved) == "table" and GetBindingAction and SetBinding then
        local changed = false
        for _, act in ipairs(ACTIONS) do
            local list = saved[act]
            if type(list) == "table" then
                for i = 1, math.min(#list, MAX_KEYS) do
                    local k = list[i]
                    if type(k) == "string" and k ~= "" and (GetBindingAction(k) or "") == "" then
                        local ok, res = pcall(SetBinding, k, act)
                        if ok and res ~= false then changed = true end
                    end
                end
            end
        end
        if changed then
            writeBindings()
            if UI.RefreshKeyBinds then UI.RefreshKeyBinds() end
        end
    end
    restored = true
end
ns.RestoreKeys = restore

ns.On("LOGIN", function()
    restore()
    -- once more a moment later, in case the game loaded its own bindings after us
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function() if not touched then restore() end end)
    end
end)
ns.On("COMBAT_END", function() if not restored then restore() end end)

local ev = CreateFrame("Frame")
local okEvents = pcall(function()
    ev:RegisterEvent("UPDATE_BINDINGS")
    ev:RegisterEvent("PLAYER_LOGOUT")
end)
if okEvents then
    ev:SetScript("OnEvent", function() snapshot() end)
end

------------------------------------------------------------------------
-- 3. Keys on another keyboard language.
-- The game may name a key after the letter on it, so with a Persian keyboard the key that says G
-- is not "G", and a key bound as "G" does nothing there (and the other way round). Aurelia does not
-- guess the names: after a letter key is chosen it asks for the same key once more on the other
-- language, and binds whatever name the game gives it. The settings window shows the first key only.
-- ns.global.alts[action][other name] = the key it belongs to.
------------------------------------------------------------------------
local MODS = { "ALT-", "CTRL-", "SHIFT-", "META-" }

-- "ALT-CTRL-G" -> "ALT-CTRL-", "G"
local function splitKey(key)
    local prefix, rest = "", key
    local again = true
    while again do
        again = false
        for _, p in ipairs(MODS) do
            if #rest > #p and rest:sub(1, #p) == p then
                prefix = prefix .. p
                rest = rest:sub(#p + 1)
                again = true
            end
        end
    end
    return prefix, rest
end

-- keys whose name can depend on the keyboard language: one character (a letter, a digit, a sign)
local function isLanguageKey(key)
    if type(key) ~= "string" then return false end
    local _, main = splitKey(key)
    return #main == 1 or main:find("[\128-\255]") ~= nil
end

local function allKeys(action)
    local out = {}
    for _, k in ipairs({ GetBindingKey(action) }) do
        if type(k) == "string" and k ~= "" then out[#out + 1] = k end
    end
    return out
end

local function altsOf(action)
    local g = ns.global
    if not g then return {} end
    if type(g.alts) ~= "table" then g.alts = {} end
    if type(g.alts[action]) ~= "table" then g.alts[action] = {} end
    return g.alts[action]
end

-- the keys the player sees: a learned key of another language is hidden while its first key is bound
local function logicalKeys(action)
    local all = allKeys(action)
    local has = {}
    for _, k in ipairs(all) do has[k] = true end
    local alts = altsOf(action)
    local out = {}
    for _, k in ipairs(all) do
        local first = alts[k]
        if not (first and has[first]) then out[#out + 1] = k end
    end
    return out
end

-- names in other scripts are shown as they are (the original cuts a letter in half)
local origPretty = UI.PrettyKey
function UI.PrettyKey(k)
    if type(k) == "string" and k:find("[\128-\255]") then
        local prefix, main = splitKey(k)
        local mods = prefix:gsub("(%a)(%a*)%-", function(a, b) return a .. b:lower() .. "+" end)
        return mods .. main
    end
    return origPretty(k)
end

local origHint
-- the second question: the same key on the other language
local function learnOther(action, first)
    if InCombatLockdown() or not isLanguageKey(first) then return end
    UI.CaptureKey("Now press the same key on your other keyboard language\n(change the language first)", function(second)
        if InCombatLockdown() then return end
        if second == first then
            ns.Print("The game names this key the same in both languages, nothing more to set.")
            return
        end
        if not isLanguageKey(second) then
            ns.Print("That is not a letter key, skipped.")
            return
        end
        local existing = GetBindingAction and GetBindingAction(second) or ""
        if existing ~= "" and existing ~= action then
            ns.Print(UI.PrettyKey(second) .. " was bound to " .. (_G["BINDING_NAME_" .. existing] or existing) .. ", replaced.")
        end
        altsOf(action)[second] = first
        SetBinding(second, action)
        UI.SaveBindings()
        ns.Print(UI.PrettyKey(first) .. " and " .. UI.PrettyKey(second) .. " now both open it.")
        if UI.RefreshKeyBinds then UI.RefreshKeyBinds() end
    end, function()
        local cap = _G["AureliaCapture"]
        if cap and cap.hint and origHint then cap.hint:SetText(origHint) end
    end)
    local cap = _G["AureliaCapture"]
    if cap and cap.hint then
        origHint = origHint or cap.hint:GetText()
        cap.hint:SetText("Esc or Cancel skips this. Hold the same Shift / Ctrl / Alt again.")
    end
end

-- The key buttons of the settings window.
local origKeyBind = UI.KeyBind
function UI.KeyBind(parent, action, slotIndex, width)
    local b = origKeyBind(parent, action, slotIndex, width)

    function b:Current()
        return logicalKeys(self.action)[self.slotIndex]
    end

    -- slots: up to two keys. Every other key of this action is dropped; what was learned for a
    -- key that stays is bound again.
    function b:Rebind(slots)
        for _, k in ipairs(allKeys(self.action)) do SetBinding(k) end
        local seen = {}
        for i = 1, 2 do
            local k = slots[i]
            if k and not seen[k] then
                seen[k] = true
                SetBinding(k, self.action)
            end
        end
        local alts = altsOf(self.action)
        for other, first in pairs(alts) do
            if seen[first] and (GetBindingAction(other) or "") == "" then
                SetBinding(other, self.action)
            elseif not seen[first] then
                alts[other] = nil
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
        local keys = logicalKeys(self.action)
        local slots = { keys[1], keys[2] }
        local idx = self.slotIndex
        if idx > #keys + 1 then idx = #keys + 1 end
        slots[idx] = key
        self:Rebind(slots)
        self:StopCapture()
        if GetBindingAction and GetBindingAction(key) ~= self.action then
            ns.Print("The game did not accept " .. UI.PrettyKey(key) .. ". Use the 'Open the game's Key Bindings' button instead (look for Aurelia under AddOns).")
        else
            learnOther(self.action, key)
        end
        UI.RefreshKeyBinds()
    end

    function b:Clear()
        if InCombatLockdown() then ns.Print("Can't change key bindings during combat.") return end
        local keys = logicalKeys(self.action)
        if not keys[self.slotIndex] then return end
        local slots = {}
        for i = 1, 2 do
            if i ~= self.slotIndex and keys[i] then slots[#slots + 1] = keys[i] end
        end
        self:Rebind(slots)
        UI.RefreshKeyBinds()
    end

    return b
end

-- once: say how to make the keys work on another keyboard language
ns.On("LOGIN", function()
    if not ns.global or ns.global.layoutTip126 then return end
    local function tip()
        if not ns.global or ns.global.layoutTip126 then return end
        ns.global.layoutTip126 = true
        ns.Print("Keys on another keyboard language: open /aur, click the wheel key, press it, then press the same key once more on the other language.")
    end
    if C_Timer and C_Timer.After then C_Timer.After(8, tip) end
end)

------------------------------------------------------------------------
-- 2. A right-click anywhere cancels the wheel (hold mode too, where only clicks on the wheel
-- itself reach it). A fresh press counts: a wheel that was opened with a right-click key
-- does not close at once.
------------------------------------------------------------------------
ns.On("LOGIN", function()
    local W = ns.Wheel
    if not W or not W.frame or not IsMouseButtonDown then return end
    local old = W.frame:GetScript("OnUpdate")
    local lastOpen, prev
    W.frame:SetScript("OnUpdate", function(f, e)
        if old then old(f, e) end
        if not W.isOpen then
            lastOpen = nil
            return
        end
        if W.editing then return end
        local ok, down = pcall(IsMouseButtonDown, "RightButton")
        down = (ok and down) and true or false
        if lastOpen ~= W.openedAt then
            lastOpen = W.openedAt
            prev = down
            return
        end
        local pressed = down and not prev
        prev = down
        if pressed then W:Close() end
    end)
end)
