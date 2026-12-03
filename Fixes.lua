local ADDON, ns = ...
local UI = ns.UI

------------------------------------------------------------------------
-- 1. Keys that survive a restart.
-- The game keeps key bindings in its own file, but on some clients a binding set from an add-on
-- was not written (or was forgotten at the next start). So Aurelia keeps its own copy of its four
-- keys and gives back any key that the game lost, as long as the key is still free.
------------------------------------------------------------------------
local ACTIONS = { "AURELIA_WHEEL", "AURELIA_NEXTPAGE", "AURELIA_PREVPAGE", "AURELIA_SETTINGS" }
local restored = false
local touched = false -- the player changed a key himself since the game started

local function currentKeys(act)
    local out = {}
    for _, k in ipairs({ GetBindingKey(act) }) do
        if type(k) == "string" and k ~= "" and #out < 2 then out[#out + 1] = k end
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
                for i = 1, math.min(#list, 2) do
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

------------------------------------------------------------------------
-- 3. Keys are taken the way the game names them on an English keyboard.
-- Letters, digits, F keys and mouse buttons have one name in every language, but on another
-- keyboard language the game names a symbol key after the letter printed on it (the same key can
-- be "`" on one and a Persian letter or a sign on another), so a key chosen that way would only
-- work in that one language. Such a key is not taken; the player is told to choose it again with
-- the keyboard on English. A key like that that is already set gets one note at login.
------------------------------------------------------------------------
local function foreignKey(k)
    return type(k) == "string" and k:find("[\128-\255]") ~= nil
end

if UI.CaptureKey then
    local origCapture = UI.CaptureKey
    function UI.CaptureKey(title, onKey, onClose)
        return origCapture(title, function(key)
            if foreignKey(key) then
                ns.Print("That key is named after the keyboard language, so it would only work in that language. Switch the keyboard to English and choose it again.")
                return
            end
            if onKey then onKey(key) end
        end, onClose)
    end
end

-- keys in other scripts are shown whole (the old text cut them in the middle of a letter)
if UI.PrettyKey then
    local origPretty = UI.PrettyKey
    function UI.PrettyKey(k)
        if foreignKey(k) then return k end
        return origPretty(k)
    end
end

ns.On("LOGIN", function()
    if not (C_Timer and C_Timer.After and GetBindingKey) then return end
    C_Timer.After(5, function()
        for _, act in ipairs(ACTIONS) do
            for _, k in ipairs({ GetBindingKey(act) }) do
                if foreignKey(k) then
                    ns.Print("Your key " .. k .. " only works while the keyboard is in the language it was set in. Open /aur and choose it again with the keyboard on English.")
                    return
                end
            end
        end
    end)
end)
