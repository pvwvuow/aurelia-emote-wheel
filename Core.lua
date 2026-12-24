local ADDON, ns = ...

ns.ADDON = ADDON
ns.TITLE = "Aurelia"
ns.PATH = "Interface\\AddOns\\" .. ADDON .. "\\"
ns.MEDIA = ns.PATH .. "Media\\"

local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.VERSION = (getMeta and getMeta(ADDON, "Version")) or "1.0.0"

local floor, max, min = math.floor, math.max, math.min
local tinsert, tsort = table.insert, table.sort

------------------------------------------------------------------------
-- small utilities
------------------------------------------------------------------------
function ns.Print(msg)
    local f = DEFAULT_CHAT_FRAME or ChatFrame1
    if f then f:AddMessage("|cffffc84a" .. ns.TITLE .. "|r " .. tostring(msg)) end
end

function ns.Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function ns.Round(v, step)
    if not step or step <= 0 then return v end
    local r = floor(v / step + 0.5) * step
    return tonumber(string.format("%.4f", r))
end

function ns.Trim(s)
    return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- shortens a string to at most maxBytes without cutting a multi-byte (UTF-8) character in half
function ns.Cut(s, maxBytes)
    if type(s) ~= "string" or #s <= maxBytes then return s end
    local e = maxBytes
    while e > 0 do
        local b = s:byte(e + 1)
        if not b or b < 128 or b >= 192 then break end
        e = e - 1
    end
    return s:sub(1, e)
end

function ns.CopyTable(t)
    if type(t) ~= "table" then return t end
    local r = {}
    for k, v in pairs(t) do r[k] = ns.CopyTable(v) end
    return r
end

-- fill keys that are missing in dst with defaults from src (deep)
function ns.Merge(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil or (type(v) == "table" and type(dst[k]) ~= "table") then
            dst[k] = ns.CopyTable(v)
        elseif type(dst[k]) == "table" and type(v) == "table" then
            ns.Merge(dst[k], v)
        end
    end
    return dst
end

-- callbacks
local callbacks = {}
function ns.On(event, fn)
    callbacks[event] = callbacks[event] or {}
    tinsert(callbacks[event], fn)
end

function ns.Fire(event, ...)
    local list = callbacks[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then
            local h = geterrorhandler and geterrorhandler()
            if h then h(err) end
        end
    end
end

local function playSound(id)
    if not id then return end
    if PlaySound then pcall(PlaySound, id) end
end
function ns.PlaySound(kind)
    local db = ns.db
    if not db or not db.sound then return end
    local kit = SOUNDKIT or {}
    if kind == "open" and db.sound.open then
        playSound(kit.IG_MAINMENU_OPEN or 850)
    elseif kind == "close" and db.sound.open then
        playSound(kit.IG_MAINMENU_CLOSE or 851)
    elseif kind == "select" and db.sound.select then
        playSound(kit.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    elseif kind == "hover" and db.sound.hover then
        playSound(kit.U_CHAT_SCROLL_BUTTON or 1115)
    elseif kind == "page" and db.sound.open then
        playSound(kit.IG_ABILITY_PAGE_TURN or 836)
    end
end

------------------------------------------------------------------------
-- emote catalog + client availability
------------------------------------------------------------------------
ns.emotes = {}
ns.emoteByKey = {}
ns.catByKey = {}
for _, c in ipairs(ns.CATEGORIES) do ns.catByKey[c.key] = c end
for _, e in ipairs(ns.EMOTE_DATA) do
    e.slash = "/" .. e.key
    e.token = e.key:upper()
    e.icon = ns.MEDIA .. "Emotes\\" .. e.key .. ".tga"
    e.avail = true
    e.search = (e.key .. " " .. e.label):lower()
    ns.emotes[#ns.emotes + 1] = e
    ns.emoteByKey[e.key] = e
end

-- Reads the client's own emote tables so only real emotes of THIS client are
-- marked available (classic era / TBC / retail / Forever differ).
function ns.RefreshAvailability()
    local tokens, cmds, found = {}, {}, false
    for i = 1, 1000 do
        local tok = _G["EMOTE" .. i .. "_TOKEN"]
        if type(tok) == "string" then
            found = true
            tokens[tok] = true
            for j = 1, 30 do
                local c = _G["EMOTE" .. i .. "_CMD" .. j]
                if type(c) ~= "string" then break end
                c = c:lower():gsub("^/", "")
                cmds[c] = tok
            end
        end
    end
    ns.emoteTablesFound = found
    local count = 0
    for _, e in ipairs(ns.emotes) do
        local up = e.key:upper()
        if not found then
            e.avail, e.token = true, up
        elseif tokens[up] then
            e.avail, e.token = true, up
        elseif cmds[e.key] then
            e.avail, e.token = true, cmds[e.key]
        else
            e.avail, e.token = false, up
        end
        if e.avail then count = count + 1 end
    end
    ns.availableCount = count
end

------------------------------------------------------------------------
-- defaults
------------------------------------------------------------------------
ns.LOOK_SPEC = {
    scale      = { 0.5, 2.0, 0.05 },
    radius     = { 70, 320, 5 },
    slotSize   = { 30, 110, 2 },
    iconSize   = { 16, 100, 2 },
    hoverScale = { 1.0, 1.6, 0.02 },
    deadZone   = { 0.0, 0.8, 0.02 },
    opacity    = { 0.2, 1.0, 0.05 },
    anim       = { 0.0, 0.5, 0.01 },
    labelSize  = { 8, 28, 1 },
    rotation   = { -180, 180, 5 },
    lightSize  = { 1.2, 3.5, 0.1 },
    idleAlpha  = { 0.15, 1.0, 0.05 },
}

local function theme(key, label, hover, iconHover, text, shadeA)
    return { key = key, label = label, colors = {
        shade = { 0, 0, 0, shadeA or 0.38 },
        hover = hover,
        text = text,
        icon = { 1, 1, 1, 1 },
        iconHover = iconHover,
        sigil = { hover[1], hover[2], hover[3], 0.55 },
        backdrop = { 0, 0, 0, 0.35 },
    } }
end
ns.THEMES = {
    theme("gilded", "Gilded (default)", { 1.00, 0.80, 0.35, 0.85 }, { 1.00, 0.94, 0.72, 1 }, { 1.00, 0.97, 0.88, 1 }),
    theme("moonlight", "Moonlight", { 0.55, 0.80, 1.00, 0.85 }, { 0.86, 0.95, 1.00, 1 }, { 0.90, 0.96, 1.00, 1 }),
    theme("verdant", "Verdant", { 0.55, 1.00, 0.40, 0.80 }, { 0.86, 1.00, 0.78, 1 }, { 0.92, 1.00, 0.88, 1 }),
    theme("ember", "Ember", { 1.00, 0.50, 0.22, 0.90 }, { 1.00, 0.86, 0.66, 1 }, { 1.00, 0.94, 0.88, 1 }),
    theme("arcane", "Arcane", { 0.76, 0.46, 1.00, 0.90 }, { 0.93, 0.86, 1.00, 1 }, { 0.95, 0.90, 1.00, 1 }),
    theme("rose", "Rose", { 1.00, 0.40, 0.55, 0.85 }, { 1.00, 0.86, 0.90, 1 }, { 1.00, 0.92, 0.94, 1 }),
    theme("mono", "Monochrome", { 1.00, 1.00, 1.00, 0.75 }, { 1.00, 1.00, 1.00, 1 }, { 1, 1, 1, 1 }, 0.30),
    theme("contrast", "High contrast", { 1.00, 1.00, 0.20, 1.00 }, { 1.00, 1.00, 0.45, 1 }, { 1, 1, 1, 1 }, 0.75),
}
ns.themeByKey = {}
for _, t in ipairs(ns.THEMES) do ns.themeByKey[t.key] = t end

local function E(key) return { t = "emote", key = key } end

local function defaultPages()
    local function page(name, keys)
        local p = { name = name, n = #keys, slots = {} }
        for i, k in ipairs(keys) do p.slots[i] = E(k) end
        return p
    end
    return {
        page("Favorites", { "wave", "cheer", "laugh", "dance", "thank", "kiss", "bow", "cry", "sleep", "flex", "salute", "no" }),
        page("Friendly", { "hello", "hug", "highfive", "applaud", "congratulate", "welcome", "bye", "pat", "hail", "comfort", "commend", "agree" }),
        page("Fun", { "silly", "dance", "sing", "whistle", "violin", "moo", "meow", "bark", "purr", "moon", "jk", "flirt" }),
        page("Mood", { "angry", "sad", "scared", "shy", "bored", "confused", "ponder", "shrug", "facepalm", "sigh", "blush", "cringe" }),
        page("Raid", { "followme", "wait", "ready", "charge", "flee", "hurry", "point", "signal", "openfire", "incoming", "helpme", "healme" }),
    }
end

function ns.DefaultProfile()
    return {
        enabled = true,
        mode = "hold",           -- hold | click
        keepOpen = false,        -- click mode: stay open after choosing
        combat = true,
        useTarget = "auto",      -- auto | never
        wheelScroll = true,
        invertScroll = false,
        rememberPage = true,
        lastPage = 1,
        cancelOutside = false,
        feedback = false,
        cooldown = 0.30,
        sound = { open = true, select = true, hover = false },
        position = { mode = "cursor", x = 0, y = 0 },
        look = {
            design = 2, theme = "gilded",
            scale = 1.0, radius = 125, slotSize = 66, iconSize = 46, hoverScale = 1.22,
            lightSize = 2.3, idleAlpha = 0.72,
            deadZone = 0.30, opacity = 1.0, anim = 0.12, labelSize = 14,
            rotation = 0, reverse = false,
            labels = "never",   -- never | hover | always
            showBackdrop = false, showPointer = true, showSigil = true, showEmpty = false,
            showDots = true, showCenter = true, dimUnavailable = true,
            clampScreen = true, reduceMotion = false,
            colors = ns.CopyTable(ns.themeByKey.gilded.colors),
            ownAlpha = {},      -- [color key] = true: its opacity was set by the player, so a theme leaves it alone
        },
        pages = defaultPages(),
    }
end

function ns.DefaultGlobal()
    return { minimap = { hide = false, angle = 215 }, welcome = true, autoBound = false, settingsScale = 1.0,
        library = { cat = "all", hideUnavail = false } }
end

------------------------------------------------------------------------
-- sanitising (used on load and on every import, so bad data never crashes)
------------------------------------------------------------------------
local MAX_SLOTS, MIN_SLOTS, MAX_PAGES = 16, 3, 24
ns.MAX_SLOTS, ns.MIN_SLOTS, ns.MAX_PAGES = MAX_SLOTS, MIN_SLOTS, MAX_PAGES

local function num(v, lo, hi, def)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return def end
    return ns.Clamp(v, lo, hi)
end

local function cleanColor(c, def)
    if type(c) ~= "table" then return ns.CopyTable(def) end
    return {
        num(c[1], 0, 1, def[1]), num(c[2], 0, 1, def[2]), num(c[3], 0, 1, def[3]), num(c[4], 0, 1, def[4] or 1),
    }
end

local function str(v, maxlen, def)
    if type(v) ~= "string" then return def end
    return ns.Cut(v, maxlen)
end

function ns.CleanSlot(s)
    if type(s) ~= "table" then return nil end
    if s.t == "emote" then
        local k = str(s.key, 40)
        if not k or k == "" then return nil end
        return { t = "emote", key = k }
    elseif s.t == "custom" then
        local icon = s.icon
        if type(icon) == "number" then icon = floor(icon) else icon = str(icon, 200, "") end
        return { t = "custom", name = str(s.name, 40, ""), icon = icon, cmd = str(s.cmd, 1500, "") }
    elseif s.t == "page" then
        local p = tonumber(s.page)
        if not p then return nil end
        return { t = "page", page = ns.Clamp(floor(p), 1, 99) }
    end
    return nil
end

function ns.CleanPages(pages)
    local out = {}
    if type(pages) == "table" then
        for i = 1, MAX_PAGES do
            local p = pages[i]
            if type(p) == "table" then
                local np = {
                    name = str(p.name, 40, "Page " .. i),
                    n = floor(num(p.n, MIN_SLOTS, MAX_SLOTS, 12)),
                    slots = {},
                }
                if type(p.slots) == "table" then
                    for k = 1, MAX_SLOTS do
                        local cs = ns.CleanSlot(p.slots[k])
                        if cs then np.slots[k] = cs end
                    end
                end
                out[#out + 1] = np
            end
        end
    end
    if #out == 0 then out = defaultPages() end
    return out
end

function ns.Sanitize(p)
    local d = ns.DefaultProfile()
    -- old look (discs, rings) -> new minimal design: keep only the few things that still mean the same
    if type(p.look) == "table" and p.look.design ~= 2 then
        local old = p.look
        p.look = ns.CopyTable(d.look)
        for _, k in ipairs({ "scale", "rotation", "reverse", "opacity", "labels", "labelSize", "showEmpty", "showDots", "showCenter", "dimUnavailable", "clampScreen", "anim" }) do
            if old[k] ~= nil then p.look[k] = old[k] end
        end
    end
    local defaultPagesCopy = d.pages
    d.pages = nil -- never merge page defaults into the user's pages (would resurrect deleted slots)
    ns.Merge(p, d)
    d.pages = defaultPagesCopy
    if p.mode ~= "hold" and p.mode ~= "click" then p.mode = "hold" end
    if p.useTarget ~= "auto" and p.useTarget ~= "never" then p.useTarget = "auto" end
    p.cooldown = num(p.cooldown, 0.25, 3, 0.30)
    p.lastPage = floor(num(p.lastPage, 1, MAX_PAGES, 1))
    for _, k in ipairs({ "enabled", "keepOpen", "combat", "wheelScroll", "invertScroll", "rememberPage", "cancelOutside", "feedback" }) do
        p[k] = p[k] and true or false
    end
    for _, k in ipairs({ "open", "select", "hover" }) do p.sound[k] = p.sound[k] and true or false end
    if p.position.mode ~= "cursor" and p.position.mode ~= "fixed" and p.position.mode ~= "center" then p.position.mode = "cursor" end
    p.position.x = num(p.position.x, -5000, 5000, 0)
    p.position.y = num(p.position.y, -5000, 5000, 0)
    local L = p.look
    for key, spec in pairs(ns.LOOK_SPEC) do L[key] = num(L[key], spec[1], spec[2], d.look[key]) end
    if L.labels ~= "never" and L.labels ~= "hover" and L.labels ~= "always" then L.labels = "never" end
    if type(L.theme) ~= "string" then L.theme = "custom" end
    for _, k in ipairs({ "showBackdrop", "showPointer", "showSigil", "showEmpty", "showDots", "showCenter", "dimUnavailable", "reverse", "clampScreen", "reduceMotion" }) do
        L[k] = L[k] and true or false
    end
    for key, def in pairs(d.look.colors) do L.colors[key] = cleanColor(L.colors[key], def) end
    local own = {}
    if type(L.ownAlpha) == "table" then
        for key in pairs(d.look.colors) do if L.ownAlpha[key] == true then own[key] = true end end
    end
    L.ownAlpha = own
    p.pages = ns.CleanPages(p.pages)
    if p.lastPage > #p.pages then p.lastPage = 1 end
    return p
end

------------------------------------------------------------------------
-- saved variables + profiles
------------------------------------------------------------------------
local rememberLook   -- defined further down, with the rule for opacities and themes
function ns.CharKey()
    local name = UnitName and UnitName("player") or "Player"
    local realm = GetRealmName and GetRealmName() or "Realm"
    return name .. "-" .. realm
end

function ns.InitDB()
    -- one-time carry-over from the old name (the addon used to be called Gobsmack)
    if type(AureliaDB) ~= "table" and type(GobsmackDB) == "table" then
        AureliaDB = GobsmackDB
        ns.migratedFromOldName = true
    end
    if type(AureliaDB) ~= "table" then AureliaDB = {} end
    local d = AureliaDB
    d.dbVersion = d.dbVersion or 1
    if type(d.profiles) ~= "table" then d.profiles = {} end
    if type(d.chars) ~= "table" then d.chars = {} end
    if type(d.global) ~= "table" then d.global = {} end
    for name, p in pairs(d.profiles) do
        if type(name) ~= "string" or type(p) ~= "table" then d.profiles[name] = nil end
    end
    for ck, pn in pairs(d.chars) do
        if type(ck) ~= "string" or type(pn) ~= "string" then d.chars[ck] = nil end
    end
    ns.Merge(d.global, ns.DefaultGlobal())
    if type(d.global.minimap) ~= "table" then d.global.minimap = ns.DefaultGlobal().minimap end
    d.global.minimap.angle = tonumber(d.global.minimap.angle) or 215
    d.global.settingsScale = ns.Clamp(tonumber(d.global.settingsScale) or 1, 0.6, 1.5)
    local lib = d.global.library
    if type(lib) ~= "table" then lib = {}; d.global.library = lib end
    if type(lib.cat) ~= "string" or not (lib.cat == "all" or ns.catByKey[lib.cat]) then lib.cat = "all" end
    lib.hideUnavail = lib.hideUnavail and true or false
    ns.global = d.global
    local ck = ns.CharKey()
    local pname = d.chars[ck]
    if type(pname) ~= "string" or not d.profiles[pname] then
        pname = "Default"
        d.chars[ck] = pname
    end
    if not d.profiles[pname] then d.profiles[pname] = ns.DefaultProfile() end
    ns.SetProfile(pname, true)
end

function ns.SetProfile(name, silent)
    local d = AureliaDB
    if not d.profiles[name] then return false end
    ns.profileName = name
    ns.db = ns.Sanitize(d.profiles[name])
    rememberLook()
    d.chars[ns.CharKey()] = name
    if not silent then ns.Fire("PROFILE_CHANGED") end
    return true
end

-- An opacity the player set himself outlives a theme. The Appearance page changes colors in three ways, and they
-- are told apart here by what happened to the tables (every one of them ends in LOOK_CHANGED):
--   a theme was chosen:         look.colors is a NEW table (a copy of the theme's colors)
--   the appearance was reset:   look itself is a new table
--   one color or one opacity:   look.colors is the same table and one entry in it differs
-- Before 1.2.8 choosing a theme threw away every opacity set by hand (shade, light, haze, rune...).
local seen = {}
function rememberLook()
    local L = ns.db and ns.db.look
    seen = {}
    if type(L) ~= "table" or type(L.colors) ~= "table" then return end
    seen.look, seen.colors, seen.alpha = L, L.colors, {}
    for k, c in pairs(L.colors) do
        if type(c) == "table" then seen.alpha[k] = c[4] end
    end
end
ns.On("LOOK_CHANGED", function()
    local L = ns.db and ns.db.look
    if type(L) ~= "table" or type(L.colors) ~= "table" then return end
    if type(L.ownAlpha) ~= "table" then L.ownAlpha = {} end
    if seen.look == L and seen.alpha then
        if seen.colors ~= L.colors then
            for k, c in pairs(L.colors) do          -- a theme: the player's own opacities go back in
                local a = seen.alpha[k]
                if L.ownAlpha[k] and type(c) == "table" and type(a) == "number" and a == a then c[4] = ns.Clamp(a, 0, 1) end
            end
        else
            for k, c in pairs(L.colors) do          -- an opacity was moved by hand: it is the player's from now on
                if type(c) == "table" and c[4] ~= seen.alpha[k] then L.ownAlpha[k] = true end
            end
        end
    end
    rememberLook()
end)

-- Called when the game is about to write the settings to its file. A number that is not a number (or anything that
-- is not plain data) would be written in a way the game cannot read back, and it then throws the WHOLE file away:
-- every profile and every setting. So nothing like that is left in it. Missing values get their defaults at the
-- next start (ns.Sanitize).
local function cleanSaved(t, depth, seen)
    seen[t] = true
    for k, v in pairs(t) do
        local kind, kk = type(v), type(k)
        if kk ~= "string" and kk ~= "number" then
            t[k] = nil
        elseif kind == "number" then
            if v ~= v or v == math.huge or v == -math.huge then t[k] = nil end
        elseif kind == "table" then
            if depth >= 12 or seen[v] then t[k] = nil else cleanSaved(v, depth + 1, seen) end
        elseif kind ~= "string" and kind ~= "boolean" then
            t[k] = nil
        end
    end
end
function ns.CleanSaved()
    local seen = {}
    if type(AureliaDB) == "table" then pcall(cleanSaved, AureliaDB, 0, seen) end
    if type(GobsmackDB) == "table" and not seen[GobsmackDB] then pcall(cleanSaved, GobsmackDB, 0, seen) end
end

function ns.ListProfiles()
    local list = {}
    for name in pairs(AureliaDB.profiles) do list[#list + 1] = name end
    tsort(list, function(a, b) return a:lower() < b:lower() end)
    return list
end

function ns.ValidProfileName(name)
    name = ns.Trim(name)
    if name == "" then return nil, "Enter a profile name." end
    if #name > 64 then return nil, "That name is too long." end
    if AureliaDB.profiles[name] then return nil, "A profile with that name already exists." end
    return name
end

function ns.CreateProfile(name, copyCurrent)
    local clean, err = ns.ValidProfileName(name)
    if not clean then return nil, err end
    local p
    if copyCurrent then p = ns.CopyTable(ns.db) else p = ns.DefaultProfile() end
    AureliaDB.profiles[clean] = p
    return clean
end

function ns.DeleteProfile(name)
    local d = AureliaDB
    if not d.profiles[name] then return false, "No such profile." end
    local count = 0
    for _ in pairs(d.profiles) do count = count + 1 end
    if count <= 1 then return false, "You can't delete the only profile." end
    d.profiles[name] = nil
    local fallback
    for _, n in ipairs(ns.ListProfiles()) do fallback = fallback or n end
    if d.profiles.Default then fallback = "Default" end
    for ck, pn in pairs(d.chars) do
        if pn == name then d.chars[ck] = fallback end
    end
    if ns.profileName == name then ns.SetProfile(fallback) end
    return true
end

function ns.RenameProfile(old, new)
    local d = AureliaDB
    if not d.profiles[old] then return false, "No such profile." end
    local clean, err = ns.ValidProfileName(new)
    if not clean then return false, err end
    d.profiles[clean] = d.profiles[old]
    d.profiles[old] = nil
    for ck, pn in pairs(d.chars) do
        if pn == old then d.chars[ck] = clean end
    end
    if ns.profileName == old then ns.profileName = clean end
    return true, clean
end

function ns.ResetProfile()
    local p = ns.db
    for k in pairs(p) do p[k] = nil end
    ns.Merge(p, ns.DefaultProfile())
    ns.db = ns.Sanitize(p)
    rememberLook()
    ns.Fire("PROFILE_CHANGED")
end

------------------------------------------------------------------------
-- export / import (no loadstring: a strict parser, so strings can't run code)
------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64REV = {}
for i = 1, #B64 do B64REV[B64:sub(i, i)] = i - 1 end

local function b64enc(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1 = floor(n / 262144) % 64
        local c2 = floor(n / 4096) % 64
        local c3 = floor(n / 64) % 64
        local c4 = n % 64
        out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1) ..
            (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
    end
    return table.concat(out)
end

local function b64dec(s)
    s = s:gsub("%s+", "")
    if #s % 4 ~= 0 then return nil end
    local out = {}
    for i = 1, #s, 4 do
        local c1, c2, c3, c4 = s:sub(i, i), s:sub(i + 1, i + 1), s:sub(i + 2, i + 2), s:sub(i + 3, i + 3)
        local v1, v2 = B64REV[c1], B64REV[c2]
        if not v1 or not v2 then return nil end
        local v3 = c3 == "=" and 0 or B64REV[c3]
        local v4 = c4 == "=" and 0 or B64REV[c4]
        if not v3 or not v4 then return nil end
        local n = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
        local b1, b2, b3 = floor(n / 65536) % 256, floor(n / 256) % 256, n % 256
        out[#out + 1] = string.char(b1)
        if c3 ~= "=" then out[#out + 1] = string.char(b2) end
        if c4 ~= "=" then out[#out + 1] = string.char(b3) end
    end
    return table.concat(out)
end

local function serialize(v, out, depth)
    local t = type(v)
    if t == "number" then
        out[#out + 1] = "n" .. string.format("%.10g", v) .. ";"
    elseif t == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif t == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif t == "table" then
        if depth > 8 then error("too deep") end
        out[#out + 1] = "{"
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        tsort(keys, function(a, b)
            local ta, tb = type(a), type(b)
            if ta ~= tb then return ta < tb end
            return a < b
        end)
        for _, k in ipairs(keys) do
            serialize(k, out, depth + 1)
            serialize(v[k], out, depth + 1)
        end
        out[#out + 1] = "}"
    end
end

local function deserialize(s)
    local pos = 1
    local len = #s
    local function value(depth)
        if depth > 8 then error("too deep") end
        local c = s:sub(pos, pos)
        if c == "n" then
            local e = s:find(";", pos, true)
            if not e then error("bad number") end
            local v = tonumber(s:sub(pos + 1, e - 1))
            if not v then error("bad number") end
            pos = e + 1
            return v
        elseif c == "s" then
            local colon = s:find(":", pos, true)
            if not colon then error("bad string") end
            local l = tonumber(s:sub(pos + 1, colon - 1))
            if not l or l < 0 or l > 20000 or colon + l > len then error("bad string") end
            local v = s:sub(colon + 1, colon + l)
            pos = colon + l + 1
            return v
        elseif c == "T" then
            pos = pos + 1
            return true
        elseif c == "F" then
            pos = pos + 1
            return false
        elseif c == "{" then
            pos = pos + 1
            local t = {}
            local n = 0
            while true do
                if pos > len then error("unterminated") end
                if s:sub(pos, pos) == "}" then pos = pos + 1 break end
                local k = value(depth + 1)
                if type(k) == "table" or type(k) == "boolean" then error("bad key") end
                local v = value(depth + 1)
                t[k] = v
                n = n + 1
                if n > 4000 then error("too big") end
            end
            return t
        end
        error("unexpected data")
    end
    local v = value(0)
    if pos <= len then error("trailing data") end
    return v
end

local EXPORT_PREFIX = "AUR1:"
local LEGACY_PREFIX = "GOBS1:" -- strings exported under the old name still import

function ns.ExportProfile()
    local out = {}
    serialize(ns.db, out, 0)
    return EXPORT_PREFIX .. b64enc(table.concat(out))
end

-- copies only keys that exist in the default profile with a matching type
local function overlay(dst, src)
    for k, v in pairs(dst) do
        local sv = src[k]
        if type(v) == "table" and type(sv) == "table" and k ~= "pages" then
            overlay(v, sv)
        elseif sv ~= nil and type(sv) == type(v) then
            dst[k] = sv
        end
    end
end

function ns.ParseImport(text)
    text = ns.Trim(text)
    if text == "" then return nil, "Nothing to import." end
    if #text > 200000 then return nil, "That text is too large." end
    local prefix = EXPORT_PREFIX
    if text:sub(1, #LEGACY_PREFIX) == LEGACY_PREFIX then prefix = LEGACY_PREFIX end
    if text:sub(1, #prefix) ~= prefix then return nil, "This doesn't look like an Aurelia string." end
    local raw = b64dec(text:sub(#prefix + 1))
    if not raw then return nil, "The string is damaged (bad encoding)." end
    local ok, data = pcall(deserialize, raw)
    if not ok or type(data) ~= "table" then return nil, "The string is damaged or incomplete." end
    local p = ns.DefaultProfile()
    overlay(p, data)
    p.pages = ns.CleanPages(data.pages)
    ns.Sanitize(p)
    return p
end

function ns.ImportProfile(text, name)
    local p, err = ns.ParseImport(text)
    if not p then return nil, err end
    local clean, nerr = ns.ValidProfileName(name)
    if not clean then return nil, nerr end
    AureliaDB.profiles[clean] = p
    return clean
end

------------------------------------------------------------------------
-- geometry (angles in degrees, 90 = top, counter-clockwise like math)
------------------------------------------------------------------------
function ns.SlotAngle(i, n)
    local L = ns.db.look
    local dir = L.reverse and 1 or -1
    return 90 - (L.rotation or 0) + dir * (i - 1) * 360 / n
end

function ns.AngleToIndex(ang, n)
    local L = ns.db.look
    local dir = L.reverse and 1 or -1
    local step = 360 / n
    local delta = ((ang - 90 + (L.rotation or 0)) * dir) % 360
    return floor((delta + step / 2) / step) % n + 1
end

------------------------------------------------------------------------
-- slot resolving + running things
------------------------------------------------------------------------
function ns.ResolveIcon(v)
    if type(v) == "number" then return v end
    if type(v) ~= "string" or v == "" then return ns.MEDIA .. "ui_custom.tga" end
    local n = tonumber(v)
    if n then return n end
    local e = ns.emoteByKey[v:lower():gsub("^/", "")]
    if e then return e.icon end
    if v:find("[\\/]") then return v end
    return "Interface\\Icons\\" .. v
end

function ns.ResolveSlot(slot)
    if type(slot) ~= "table" or not slot.t then
        return { kind = "empty", label = "Empty", icon = ns.MEDIA .. "ui_plus.tga", avail = false }
    end
    if slot.t == "emote" then
        local e = ns.emoteByKey[slot.key]
        if e then
            return { kind = "emote", label = e.label, icon = e.icon, avail = e.avail, key = e.key, emote = e,
                sub = e.avail and e.slash or (e.slash .. "  (not in this client)") }
        end
        return { kind = "emote", label = tostring(slot.key), icon = ns.MEDIA .. "ui_custom.tga", avail = false, missing = true,
            sub = "Unknown emote" }
    elseif slot.t == "custom" then
        local name = (slot.name and slot.name ~= "") and slot.name or "Custom"
        return { kind = "custom", label = name, icon = ns.ResolveIcon(slot.icon), avail = true, sub = "Custom action" }
    elseif slot.t == "page" then
        local pages = ns.db.pages
        local target = pages[slot.page]
        return { kind = "page", label = target and target.name or ("Page " .. tostring(slot.page)),
            icon = ns.MEDIA .. "ui_page.tga", avail = target ~= nil, sub = "Go to page " .. tostring(slot.page) }
    end
    return { kind = "empty", label = "Empty", icon = ns.MEDIA .. "ui_plus.tga", avail = false }
end

-- true while the game does not let add-ons send chat (boss encounters, rated matches, some instances)
function ns.ChatLocked()
    local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not f then return false end
    local ok, locked = pcall(function() return f() == true end)
    return ok and locked or false
end

-- Places where the game blocks an add-on's own emote call (battlegrounds and arenas; in Midnight
-- C_ChatInfo.PerformEmote is a restricted function). There the only thing that works is a click the
-- player makes on a secure button (see Wheel.lua), which runs the emote as the player's own macro.
-- Besides the places we know, the first ADDON_ACTION_BLOCKED for an emote call teaches us the
-- current place is one too (it is forgotten again on the next loading screen).
function ns.EmoteRestricted()
    if ns.emoteBlocked then return true end
    if ns.ChatLocked() then return true end
    if IsInInstance then
        local ok, inInstance, kind = pcall(IsInInstance)
        if ok and inInstance and (kind == "pvp" or kind == "arena") then return true end
    end
    return false
end

-- says (at most every few seconds) why nothing happened, instead of failing in silence
local lastHint = -100
function ns.RestrictedHint(text)
    local now = GetTime()
    if now - lastHint < 3 then return end
    lastHint = now
    if not text then
        if InCombatLockdown and InCombatLockdown() then
            text = "The game doesn't let add-ons do emotes during combat here (battleground / arena / restricted chat). Wait until combat ends and click the icon on the wheel, or type it like /dance."
        else
            text = "The game doesn't let add-ons do emotes here (battleground / arena / restricted chat). Click the icon on the wheel, or type the emote yourself, like /dance."
        end
    end
    ns.Print(text)
end

local lastEmote = 0
local tryingEmote = false
function ns.PerformEmote(key, silent)
    local e = ns.emoteByKey[key]
    if not e then
        if not silent then ns.Print("Unknown emote: " .. tostring(key)) end
        return false
    end
    if not e.avail then
        if not silent then ns.Print(e.label .. " isn't available in this game version.") end
        return false
    end
    if ns.EmoteRestricted() then
        -- calling it here is blocked by the game (and shows its "add-on action blocked" box), so
        -- do not call it, and do not pretend that the emote was done
        if not silent then ns.RestrictedHint() end
        return false
    end
    local now = GetTime()
    if now - lastEmote < ns.db.cooldown then return false end
    local target = (ns.db.useTarget == "never") and "none" or nil
    local ok = false
    tryingEmote = true
    if C_ChatInfo and C_ChatInfo.PerformEmote then
        -- Its answer is not used. Some clients (Classic, Forever) answer false right after doing the emote, which
        -- printed a refusal under every emote (1.2.3 to 1.2.10). When the game really refuses one it says so in chat
        -- itself, and trying again another way would do the emote twice. Only an error falls through to the old ways.
        ok = pcall(C_ChatInfo.PerformEmote, e.token, target)
    end
    if not ok and DoEmote then
        ok = pcall(DoEmote, e.token, target)
    end
    tryingEmote = false
    if ns.emoteBlocked then
        if not silent then ns.RestrictedHint() end
        return false
    end
    if not ok then
        ok = ns.RunSlash(e.slash)
    end
    if ok then lastEmote = now end
    if ok and ns.db.feedback then ns.Print("-> " .. e.label) end
    return ok
end

-- the chat edit box the game itself would use for a typed line
local function chatEditBox()
    local eb = DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox
    if not eb and ChatFrame1 then eb = ChatFrame1.editBox end
    if not eb then eb = ChatFrame1EditBox end
    return eb
end

-- runs one chat line exactly as if it had been typed and sent
function ns.RunSlash(line)
    local eb = chatEditBox()
    if not eb or not eb.SetText then return false end
    -- current clients: the edit box sends itself; older ones: the global function
    local send
    if type(eb.SendText) == "function" then
        send = function() eb:SendText() end
    elseif ChatEdit_SendText then
        send = function() ChatEdit_SendText(eb) end
    else
        return false
    end
    local old = eb.GetText and eb:GetText() or ""
    local ok = pcall(function()
        eb:SetText(line)
        send()
    end)
    pcall(eb.SetText, eb, old or "")
    return ok
end

-- says a plain line of text
function ns.Say(text)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if send and pcall(send, text, "SAY") then return true end
    return ns.RunSlash("/s " .. text)
end

function ns.RunCommandText(text)
    if type(text) ~= "string" then return false end
    local ran, blocked = false, false
    local locked = ns.ChatLocked()
    for line in text:gmatch("[^\r\n]+") do
        local line = ns.Trim(line)
        if line ~= "" then
            if line:sub(1, 1) == "/" then
                if ns.RunSlash(line) then ran = true end
            elseif locked then
                blocked = true
            elseif ns.Say(line) then
                ran = true
            end
        end
    end
    if blocked then ns.Print("The game doesn't let add-ons send chat right now (encounter or instance rules), so the text was not said.") end
    return ran
end

-- returns true when the wheel should stay open (page jumps)
function ns.ExecuteSlot(slot)
    local data = ns.ResolveSlot(slot)
    if data.kind == "emote" then
        ns.PerformEmote(data.key)
    elseif data.kind == "custom" then
        ns.RunCommandText(slot.cmd)
        if ns.db.feedback then ns.Print("-> " .. data.label) end
    elseif data.kind == "page" then
        return true, slot.page
    end
    return false
end

-- The macro text a slot runs as, for the wheel's secure slot buttons. In a battleground (and
-- other places with chat rules) the game protects the emote call itself: an add-on calling
-- PerformEmote/DoEmote there is blocked (ADDON_ACTION_BLOCKED) and the emote silently does
-- nothing. A secure button clicked by the player runs its macro as the player's own macro,
-- which the game allows there. Page jumps and empty slots have no macro.
function ns.SlotMacroText(slot)
    local data = ns.ResolveSlot(slot)
    if data.kind == "emote" then
        if data.avail and data.emote then return data.emote.slash end
        return nil
    elseif data.kind == "custom" and type(slot.cmd) == "string" then
        local out = {}
        for raw in slot.cmd:gmatch("[^\r\n]+") do
            local line = ns.Trim(raw)
            if line ~= "" then
                out[#out + 1] = (line:sub(1, 1) == "/") and line or ("/s " .. line)
            end
        end
        if #out > 0 then
            local text = table.concat(out, "\n")
            -- WoW 11.0+ caps macrotext at 255 characters; longer custom commands fall back to RunCommandText
            if #text <= 255 then return text end
        end
    end
    return nil
end

------------------------------------------------------------------------
-- page helpers
------------------------------------------------------------------------
function ns.NewPage(name, n)
    return { name = name or "New page", n = n or 12, slots = {} }
end

------------------------------------------------------------------------
-- bootstrap
------------------------------------------------------------------------
local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_REGEN_DISABLED")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(boot.RegisterEvent, boot, "PLAYER_LOGOUT")
pcall(boot.RegisterEvent, boot, "ADDON_ACTION_BLOCKED")
pcall(boot.RegisterEvent, boot, "PLAYER_ENTERING_WORLD")
boot:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        ns.InitDB()
    elseif event == "PLAYER_LOGIN" then
        ns.RefreshAvailability()
        ns.loggedIn = true
        ns.Fire("LOGIN")
        if ns.db.enabled and ns.global.welcome then
            ns.Print("v" .. ns.VERSION .. " loaded. Type /aur for settings.")
        end
    elseif event == "PLAYER_LOGOUT" then
        -- "Delete ALL Aurelia data" empties AureliaDB; the old name's copy goes too, or it would be taken over again
        if AureliaDB == nil then GobsmackDB = nil end
        ns.CleanSaved()
    elseif event == "ADDON_ACTION_BLOCKED" then
        -- the game refused one of our emote calls (on 12.x the function name can be "UNKNOWN()")
        if arg1 == ADDON and (tryingEmote or (type(arg2) == "string" and arg2:find("Emote"))) then
            ns.emoteBlocked = true
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        ns.emoteBlocked = nil
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.Fire("COMBAT_START")
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.Fire("COMBAT_END")
    end
end)

------------------------------------------------------------------------
-- binding entry points (Bindings.xml calls these)
------------------------------------------------------------------------
BINDING_HEADER_AURELIA = "Aurelia"
BINDING_NAME_AURELIA_WHEEL = "Open emote wheel"
BINDING_NAME_AURELIA_NEXTPAGE = "Next wheel page"
BINDING_NAME_AURELIA_PREVPAGE = "Previous wheel page"
BINDING_NAME_AURELIA_SETTINGS = "Open Aurelia settings"

function Aurelia_Binding(action, keystate)
    if not ns.db then return end
    local W = ns.Wheel
    if action == "WHEEL" then
        if not W or not ns.db.enabled then return end
        if ns.db.mode == "hold" then
            if keystate == "up" then
                W:Release()
            elseif W.isOpen then
                W:Close(false)
            else
                W:Open("hold")
            end
        elseif keystate ~= "up" then
            W:Toggle("click")
        end
    elseif action == "NEXTPAGE" then
        if W and keystate ~= "up" then W:ChangePage(1) end
    elseif action == "PREVPAGE" then
        if W and keystate ~= "up" then W:ChangePage(-1) end
    elseif action == "SETTINGS" then
        if keystate ~= "up" and ns.Settings then ns.Settings:Toggle() end
    end
end

function Aurelia_OnAddonCompartmentClick()
    if ns.Settings then ns.Settings:Toggle() end
end
function Aurelia_OnAddonCompartmentEnter(_, frame)
    if not GameTooltip then return end
    GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText("Aurelia", 1, 1, 1)
    GameTooltip:AddLine("Click to open settings.", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end
function Aurelia_OnAddonCompartmentLeave()
    if GameTooltip then GameTooltip:Hide() end
end
