local ADDON, ns = ...
local UI = ns.UI

------------------------------------------------------------------------
-- 1. Keys that survive a restart.
-- The game keeps key bindings in its own file, but on some clients a binding set from an add-on
-- was not written (or was forgotten at the next start). So Aurelia keeps its own copy of its four
-- keys and gives back any key that the game lost, as long as the key is still free.
------------------------------------------------------------------------
local ACTIONS = { "AURELIA_WHEEL", "AURELIA_NEXTPAGE", "AURELIA_PREVPAGE", "AURELIA_SETTINGS" }
local MAX_KEYS = 6 -- two keys of the player, and the same two typed on another keyboard language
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

------------------------------------------------------------------------
-- 3. Keys that work in every keyboard language.
-- The game names a key after the letter on it, so with a Persian keyboard the key that says G is
-- not "G" but a Persian letter, and a key bound as "G" does nothing there (and the other way round).
-- Aurelia therefore binds every letter and digit key twice: as the English key and as the same
-- physical key on a Persian keyboard. The settings window only ever shows the English one.
-- (Another language: put a second key in "Key 2", typed on that keyboard.)
------------------------------------------------------------------------
local TO_PERSIAN = {
    ["Q"] = "\216\182", -- Persian layout key for Q
    ["W"] = "\216\181", -- Persian layout key for W
    ["E"] = "\216\171", -- Persian layout key for E
    ["R"] = "\217\130", -- Persian layout key for R
    ["T"] = "\217\129", -- Persian layout key for T
    ["Y"] = "\216\186", -- Persian layout key for Y
    ["U"] = "\216\185", -- Persian layout key for U
    ["I"] = "\217\135", -- Persian layout key for I
    ["O"] = "\216\174", -- Persian layout key for O
    ["P"] = "\216\173", -- Persian layout key for P
    ["A"] = "\216\180", -- Persian layout key for A
    ["S"] = "\216\179", -- Persian layout key for S
    ["D"] = "\219\140", -- Persian layout key for D
    ["F"] = "\216\168", -- Persian layout key for F
    ["G"] = "\217\132", -- Persian layout key for G
    ["H"] = "\216\167", -- Persian layout key for H
    ["J"] = "\216\170", -- Persian layout key for J
    ["K"] = "\217\134", -- Persian layout key for K
    ["L"] = "\217\133", -- Persian layout key for L
    ["Z"] = "\216\184", -- Persian layout key for Z
    ["X"] = "\216\183", -- Persian layout key for X
    ["C"] = "\216\178", -- Persian layout key for C
    ["V"] = "\216\177", -- Persian layout key for V
    ["B"] = "\216\176", -- Persian layout key for B
    ["N"] = "\216\175", -- Persian layout key for N
    ["M"] = "\216\166", -- Persian layout key for M
    ["["] = "\216\172", -- Persian layout key for [
    ["]"] = "\218\134", -- Persian layout key for ]
    [";"] = "\218\169", -- Persian layout key for ;
    ["'"] = "\218\175", -- Persian layout key for '
    [","] = "\217\136", -- Persian layout key for ,
    ["1"] = "\219\177", -- Persian layout key for 1
    ["2"] = "\219\178", -- Persian layout key for 2
    ["3"] = "\219\179", -- Persian layout key for 3
    ["4"] = "\219\180", -- Persian layout key for 4
    ["5"] = "\219\181", -- Persian layout key for 5
    ["6"] = "\219\182", -- Persian layout key for 6
    ["7"] = "\219\183", -- Persian layout key for 7
    ["8"] = "\219\184", -- Persian layout key for 8
    ["9"] = "\219\185", -- Persian layout key for 9
    ["0"] = "\219\176", -- Persian layout key for 0
}
-- other spellings of the same keys (Arabic yeh / kaf, Arabic-Indic digits)
local TO_LATIN = {
    ["\217\138"] = "D",
    ["\217\131"] = ";",
    ["\217\160"] = "0",
    ["\217\161"] = "1",
    ["\217\162"] = "2",
    ["\217\163"] = "3",
    ["\217\164"] = "4",
    ["\217\165"] = "5",
    ["\217\166"] = "6",
    ["\217\167"] = "7",
    ["\217\168"] = "8",
    ["\217\169"] = "9",
}
for lat, fa in pairs(TO_PERSIAN) do TO_LATIN[fa] = lat end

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

-- the key as it is named on an English keyboard (a key that is not a Persian letter stays as it is)
function ns.LatinKey(key)
    if type(key) ~= "string" then return key end
    local prefix, main = splitKey(key)
    local lat = TO_LATIN[main]
    if lat then return prefix .. lat end
    return key
end

-- the same physical key on a Persian keyboard (nil when it has no such letter)
function ns.MirrorKey(key)
    if type(key) ~= "string" then return nil end
    local prefix, main = splitKey(key)
    local fa = TO_PERSIAN[main]
    if fa then return prefix .. fa end
    return nil
end

local function allKeys(action)
    local out = {}
    for _, k in ipairs({ GetBindingKey(action) }) do
        if type(k) == "string" and k ~= "" then out[#out + 1] = k end
    end
    return out
end

-- the keys the player sees: a Persian twin is hidden when its English key is bound to the same action
local function logicalKeys(action)
    local all = allKeys(action)
    local has = {}
    for _, k in ipairs(all) do has[k] = true end
    local out = {}
    for _, k in ipairs(all) do
        local lat = ns.LatinKey(k)
        if lat == k or not has[lat] then out[#out + 1] = k end
    end
    return out
end

-- gives every English key of Aurelia its Persian twin, when that key is free. True if it changed anything.
local function pairUp()
    if InCombatLockdown() or not (GetBindingKey and SetBinding and GetBindingAction) then return false end
    -- not before the first-run key and the Alt+G move (Minimap.lua) are done: they count the keys
    if not (ns.global and ns.global.autoBound and ns.global.keyMoved122) then return false end
    local changed = false
    for _, act in ipairs(ACTIONS) do
        for _, k in ipairs(allKeys(act)) do
            local m = ns.MirrorKey(k)
            if m and (GetBindingAction(m) or "") == "" then
                local ok, res = pcall(SetBinding, m, act)
                if ok and res ~= false then changed = true end
            end
        end
    end
    return changed
end

-- every place that changes a key calls this (UI.lua, Minimap.lua)
function UI.SaveBindings()
    pcall(pairUp)
    writeBindings()
    touched = true
    snapshot(true)
end

local function restore()
    if InCombatLockdown() then return end
    local saved = ns.global and ns.global.keys
    local changed = false
    if type(saved) == "table" and GetBindingAction and SetBinding then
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
    end
    local okPair, paired = pcall(pairUp)
    if okPair and paired then changed = true end
    if changed then
        writeBindings()
        if UI.RefreshKeyBinds then UI.RefreshKeyBinds() end
    end
    restored = true
end
ns.RestoreKeys = restore

ns.On("LOGIN", function()
    restore()
    -- once more a moment later, in case the game loaded its own bindings after us
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function() if not touched then restore() end end)
        -- after the first-run key and the Alt+G move (they run at 2 and 3 seconds)
        C_Timer.After(6, function()
            local ok, paired = pcall(pairUp)
            if ok and paired then
                writeBindings()
                if UI.RefreshKeyBinds then UI.RefreshKeyBinds() end
            end
        end)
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

-- The key buttons of the settings window: they show and change the English keys; the Persian twins
-- follow by themselves. A key pressed on a Persian keyboard while choosing is turned into its English name.
local origKeyBind = UI.KeyBind
function UI.KeyBind(parent, action, slotIndex, width)
    local b = origKeyBind(parent, action, slotIndex, width)

    function b:Current()
        return logicalKeys(self.action)[self.slotIndex]
    end

    -- slots: up to two keys; every other key of this action (the twins) is dropped and made again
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
        UI.SaveBindings() -- also binds the Persian twins
    end

    function b:Apply(key)
        if InCombatLockdown() then
            ns.Print("Can't change key bindings during combat.")
            self:StopCapture()
            return
        end
        key = ns.LatinKey(key)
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
