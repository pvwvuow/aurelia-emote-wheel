local ADDON, ns = ...
local UI = ns.UI
local C = UI.C
local tinsert = table.insert

local S = {}
ns.Settings = S
S.tabDefs = {}
S.tabs = {}

function S:RegisterTab(order, key, label, builder)
    tinsert(self.tabDefs, { order = order, key = key, label = label, builder = builder })
end

local function changed() ns.Fire("LOOK_CHANGED") end
S.changed = changed

------------------------------------------------------------------------
-- window
------------------------------------------------------------------------
function S:Build()
    if self.frame then return end
    table.sort(self.tabDefs, function(a, b) return a.order < b.order end)

    local f = CreateFrame("Frame", "AureliaSettings", UIParent)
    f:SetSize(840, 664)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f.bg = UI.Solid(f, "BACKGROUND", C.bg)
    f.bg:SetAllPoints()
    UI.Border(f, C.line)
    UI.Corners(f, C.accent, 18, 1)
    f:SetScale(ns.global.settingsScale or 1)
    f:Hide()
    self.frame = f
    self:RestorePosition()

    -- title bar (drag to move, right-click to close)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", -48, 0)
    bar:SetHeight(46)
    bar:SetFrameLevel(f:GetFrameLevel() + 1)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() f:StartMoving() end)
    bar:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        S:SavePosition()
    end)
    bar:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then f:Hide() end end)
    local logo = UI.Glyph(f, "sigil", 30, C.accent)
    logo:SetPoint("TOPLEFT", 14, -8)
    local title = UI.Title(f, "Aurelia", 24, C.accent)
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    local ver = UI.Text(f, "emote wheel    v" .. ns.VERSION, 11, C.dim)
    ver:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 12, 3)
    local close = UI.IconButton(f, "close", 14, function() f:Hide() end, 34)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetFrameLevel(f:GetFrameLevel() + 40)
    close:RegisterForClicks("AnyUp")
    UI.Tip(close, "Close", "You can also press Esc.")

    -- tabs
    local x = 12
    for _, def in ipairs(self.tabDefs) do
        local b = UI.Tab(f, def.label, 116, 30)
        b:SetPoint("TOPLEFT", x, -50)
        b:SetFrameLevel(f:GetFrameLevel() + 10)
        x = x + 118
        local tab = { def = def, button = b, built = false }
        b.onClick = function() S:SelectTab(def.key) end
        self.tabs[def.key] = tab
        self.tabs[#self.tabs + 1] = tab
    end
    local sep = UI.Solid(f, "ARTWORK", C.line)
    sep:SetPoint("TOPLEFT", 12, -80)
    sep:SetPoint("TOPRIGHT", -12, -80)
    sep:SetHeight(1)

    self.content = CreateFrame("Frame", nil, f)
    self.content:SetPoint("TOPLEFT", 12, -92)
    self.content:SetPoint("BOTTOMRIGHT", -12, 46)
    self.content:SetFrameLevel(f:GetFrameLevel() + 2)
    for _, tab in ipairs(self.tabs) do
        local pane = CreateFrame("Frame", nil, self.content)
        pane:SetAllPoints()
        pane:Hide()
        tab.pane = pane
    end

    -- footer
    local fsep = UI.Solid(f, "ARTWORK", C.line)
    fsep:SetPoint("BOTTOMLEFT", 12, 44)
    fsep:SetPoint("BOTTOMRIGHT", -12, 44)
    fsep:SetHeight(1)
    fsep:SetAlpha(0.6)
    local foot = UI.Button(f, "Close", 120, 26, function() f:Hide() end)
    foot:SetPoint("BOTTOMRIGHT", -12, 10)
    foot:SetFrameLevel(f:GetFrameLevel() + 40)
    local hint = UI.Text(f, "Esc closes this window. Drag the title to move it. Changes are saved as you make them.", 11, C.dim)
    hint:SetPoint("BOTTOMLEFT", 14, 17)

    f:SetScript("OnShow", function() S:RefreshAll() end)
    f:SetScript("OnHide", function()
        UI.CloseAll()
        if ns.Wheel and ns.Wheel.opener == "settings" then ns.Wheel:Close() end
    end)

    UI.RegisterSpecial("AureliaSettings", 10)

    -- another profile: nothing that was open (a menu, a question, the emote picker) still fits
    ns.On("PROFILE_CHANGED", function()
        UI.CloseAll()
        S:RefreshAll()
    end)
    ns.On("LOOK_CHANGED", function() S:RefreshAll() end)
    ns.On("PAGES_CHANGED", function() S:RefreshAll() end)
    ns.On("WHEEL_EDIT_DONE", function()
        if S.reopenAfterEdit then
            S.reopenAfterEdit = false
            S:Open("appearance")
        end
    end)
end

-- the window remembers where it was dragged to
function S:SavePosition()
    local f = self.frame
    if not f then return end
    local p, _, rp, x, y = f:GetPoint(1)
    if type(p) == "string" and type(x) == "number" and type(y) == "number" then
        ns.global.settingsPos = { p, rp or p, x, y }
    end
end

function S:RestorePosition()
    local f = self.frame
    if not f then return end
    local pos = ns.global.settingsPos
    f:ClearAllPoints()
    if type(pos) == "table" and type(pos[1]) == "string" and type(pos[2]) == "string"
        and type(pos[3]) == "number" and type(pos[4]) == "number" then
        local ok = pcall(f.SetPoint, f, pos[1], UIParent, pos[2], pos[3], pos[4])
        if ok then return end
        f:ClearAllPoints()
    end
    f:SetPoint("CENTER")
end

function S:CenterWindow()
    ns.global.settingsPos = nil
    self:RestorePosition()
end

-- a row of shortcuts above a long page: click to jump to that section
function S.SectionNav(pane, scroll, L, short)
    if not L.sections or #L.sections < 2 then return end
    local nav = CreateFrame("Frame", nil, pane)
    nav:SetPoint("TOPLEFT", 0, 0)
    nav:SetSize(scroll:GetWidth(), 20)
    local x = 6
    for i, sec in ipairs(L.sections) do
        local b = UI.Link(nav, (short and short[i]) or sec.text, function() scroll:ScrollTo(sec.y) end)
        b:SetPoint("LEFT", x, 0)
        UI.Tip(b, sec.text, "Jump to this section.")
        x = x + b:GetWidth() + 16
    end
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", 0, -26)
    scroll:SetHeight(scroll:GetHeight() - 26)
    scroll:Update()
    return nav
end

function S:SelectTab(key)
    if not self.frame then return end
    local target = self.tabs[key] or self.tabs[1]
    for _, tab in ipairs(self.tabs) do
        local on = (tab == target)
        tab.button:SetActive(on)
        if on then
            if not tab.built then
                tab.built = true
                local ok, res = pcall(tab.def.builder, tab.pane, S)
                if ok then
                    tab.api = res or {}
                else
                    tab.api = {}
                    local fs = UI.Text(tab.pane, "This page could not be built:\n" .. tostring(res), 12, C.danger)
                    fs:SetPoint("TOPLEFT", 20, -20)
                    fs:SetWidth(700)
                    fs:SetJustifyV("TOP")
                    geterrorhandler()(res)
                end
            end
            tab.pane:Show()
        else
            tab.pane:Hide()
        end
    end
    self.currentTab = target.def.key
    if target.api and target.api.refresh then
        local ok, err = pcall(target.api.refresh)
        if not ok and not target.refreshFailed then
            target.refreshFailed = true
            geterrorhandler()(err)
        end
    end
end

function S:RefreshAll()
    if not self.frame or not self.frame:IsShown() then return end
    for _, tab in ipairs(self.tabs) do
        if tab.built and tab.pane:IsShown() and tab.api and tab.api.refresh then
            local ok, err = pcall(tab.api.refresh)
            if not ok and not tab.refreshFailed then
                tab.refreshFailed = true
                geterrorhandler()(err)
            end
        end
    end
end

function S:Open(key)
    if not ns.db then return end
    self:Build()
    self.frame:Show()
    self:SelectTab(key or self.currentTab or "general")
end

function S:Toggle()
    self:Build()
    if self.frame:IsShown() then self.frame:Hide() else self:Open() end
end

------------------------------------------------------------------------
-- helpers shared by tabs
------------------------------------------------------------------------
local function refreshControls(list)
    for _, c in ipairs(list) do
        if c.Refresh then c:Refresh() end
    end
end

local function newTabScroll(pane)
    local scroll = UI.Scroll(pane, 796, 518)
    scroll:SetPoint("TOPLEFT", 0, 0)
    return scroll
end

local function boolSetter(tbl, key)
    return function(v) tbl()[key] = v and true or false end
end

------------------------------------------------------------------------
-- General tab
------------------------------------------------------------------------
S:RegisterTab(1, "general", "General", function(pane)
    local scroll = newTabScroll(pane)
    local L = UI.Layout(scroll.content, 6, 760)
    local controls = {}
    local function add(w, h, indent)
        L:Add(w, h, indent)
        controls[#controls + 1] = w
        return w
    end
    local function db() return ns.db end

    L:Header("Opening the wheel")
    add(UI.Check(scroll.content, "Enable Aurelia", function() return db().enabled end, function(v)
        db().enabled = v
        if not v and ns.Wheel then ns.Wheel:Close() end
    end))
    add(UI.Dropdown(scroll.content, "How the wheel opens", 330, {
        { value = "hold", text = "Hold the key, release over a slot to choose" },
        { value = "click", text = "Press the key, then click a slot" },
    }, function() return db().mode end, function(v) db().mode = v end), 46)
    L:Note("Hold: keep the key down, move toward an emote and let go to use it; let go over the middle to close without choosing. Click: a click anywhere uses the highlighted emote; a click in the middle, a right-click or Esc closes the wheel.", 28)

    local function keyRow(label, action)
        local row = CreateFrame("Frame", nil, scroll.content)
        row:SetSize(740, 26)
        local fs = UI.Text(row, label, 12, C.text)
        fs:SetPoint("LEFT", 0, 0)
        if not row.head and action == "AURELIA_WHEEL" then
            local h1 = UI.Text(row, "Key 1", 10, C.dim)
            h1:SetPoint("BOTTOMLEFT", row, "TOPLEFT", 190, 1)
            local h2 = UI.Text(row, "Key 2 (optional)", 10, C.dim)
            h2:SetPoint("BOTTOMLEFT", row, "TOPLEFT", 390, 1)
        end
        local kb1 = UI.KeyBind(row, action, 1, 160)
        kb1:SetPoint("LEFT", 190, 0)
        local x1 = UI.IconButton(row, "close", 9, function() kb1:Clear() end, 22)
        x1:SetPoint("LEFT", kb1, "RIGHT", 2, 0)
        UI.Tip(x1, "Unbind", "Removes this key.")
        local kb2 = UI.KeyBind(row, action, 2, 160)
        kb2:SetPoint("LEFT", x1, "RIGHT", 16, 0)
        local x2 = UI.IconButton(row, "close", 9, function() kb2:Clear() end, 22)
        x2:SetPoint("LEFT", kb2, "RIGHT", 2, 0)
        UI.Tip(x2, "Unbind", "Removes this key.")
        row.Refresh = function() kb1:Refresh(); kb2:Refresh() end
        return row
    end
    L:Gap(12)
    add(keyRow("Open the wheel", "AURELIA_WHEEL"), 26)
    add(keyRow("Next wheel page", "AURELIA_NEXTPAGE"), 26)
    add(keyRow("Previous wheel page", "AURELIA_PREVPAGE"), 26)
    add(keyRow("Open these settings", "AURELIA_SETTINGS"), 26)
    add(UI.Button(scroll.content, "Open the game's Key Bindings", 220, 24, function() UI.OpenGameKeybinds() end), 24)
    L:Note("Click a box, then press the key (Shift/Ctrl/Alt combinations and extra mouse buttons work). Esc cancels. Not possible during combat.", 28)
    add(UI.Check(scroll.content, "Click mode: keep the wheel open after choosing", function() return db().keepOpen end,
        function(v) db().keepOpen = v end,
        "The wheel stays until you close it (right-click, Esc or the key). While it is open the rest of the screen stays usable: only clicks on the wheel itself count."))
    add(UI.Check(scroll.content, "Allow the wheel during combat", function() return db().combat end,
        function(v) db().combat = v end,
        "Emotes themselves work in combat. Custom commands that cast spells are blocked by the game."))

    L:Header("Behavior")
    add(UI.Dropdown(scroll.content, "Who the emote is aimed at", 330, {
        { value = "auto", text = "My target if I have one (normal game behavior)" },
        { value = "never", text = "Never aim at anyone (solo emotes)" },
    }, function() return db().useTarget end, function(v) db().useTarget = v end), 46)
    add(UI.Check(scroll.content, "Mouse wheel changes the page while the wheel is open", function() return db().wheelScroll end,
        function(v) db().wheelScroll = v end))
    add(UI.Check(scroll.content, "Reverse the mouse wheel direction", function() return db().invertScroll end,
        function(v) db().invertScroll = v end))
    add(UI.Check(scroll.content, "Reopen on the page I used last", function() return db().rememberPage end,
        function(v) db().rememberPage = v end))
    add(UI.Check(scroll.content, "Choose nothing when the cursor is far outside the wheel", function() return db().cancelOutside end,
        function(v) db().cancelOutside = v end,
        "Only when the wheel opens around the cursor. With the wheel in the middle of the screen or at a fixed spot, the direction of the mouse always counts."))
    add(UI.Check(scroll.content, "Print the chosen emote in chat", function() return db().feedback end,
        function(v) db().feedback = v end))
    add(UI.Slider(scroll.content, "Pause between two emotes", 0.25, 2, 0.05, function() return db().cooldown end,
        function(v) db().cooldown = v end, function(v) return string.format("%.2f s", v) end, 330), 40)

    L:Header("Sounds")
    add(UI.Check(scroll.content, "Play a sound when the wheel opens or changes page", function() return db().sound.open end,
        function(v) db().sound.open = v end))
    add(UI.Check(scroll.content, "Play a sound when an emote is chosen", function() return db().sound.select end,
        function(v) db().sound.select = v end))
    add(UI.Check(scroll.content, "Play a tick when the cursor moves to another slot", function() return db().sound.hover end,
        function(v) db().sound.hover = v end))

    L:Header("Interface")
    add(UI.Check(scroll.content, "Show the minimap button", function() return not ns.global.minimap.hide end, function(v)
        ns.global.minimap.hide = not v
        if ns.Minimap then ns.Minimap:Update() end
    end))
    add(UI.Check(scroll.content, "Print a line in chat when the game loads", function() return ns.global.welcome end,
        function(v) ns.global.welcome = v end))
    local function applyScale()
        if S.frame and S.frame:GetScale() ~= ns.global.settingsScale then S.frame:SetScale(ns.global.settingsScale) end
    end
    local scaleCtl = add(UI.Slider(scroll.content, "Size of this settings window (applies when you let go)", 0.7, 1.4, 0.05, function() return ns.global.settingsScale end,
        function(v)
            ns.global.settingsScale = v
            if not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then applyScale() end
        end, function(v) return math.floor(v * 100 + 0.5) .. "%" end, 330), 40)
    scaleCtl.slider:HookScript("OnMouseUp", applyScale)
    add(UI.Button(scroll.content, "Put this window back in the middle", 250, 24, function() S:CenterWindow() end), 24)

    local row = CreateFrame("Frame", nil, scroll.content)
    row:SetSize(740, 28)
    local test = UI.Button(row, "Open the wheel now (test)", 200, 26, function()
        if ns.Wheel then
            ns.Wheel:Close()
            ns.Wheel:Open("click", nil, "settings")
        end
    end)
    test:SetPoint("LEFT", 0, 0)
    UI.Tip(test, "Open the wheel now", "Opens the real wheel so you can try your settings. Esc or right-click closes it.")
    add(row, 28)

    L:Finish()
    scroll:Update()
    S.SectionNav(pane, scroll, L, { "Opening the wheel", "Behavior", "Sounds", "Interface" })
    return { refresh = function() refreshControls(controls) end }
end)

------------------------------------------------------------------------
-- Appearance tab
------------------------------------------------------------------------
local COLOR_ROWS = {
    { "shade", "Soft shade behind each emote" },
    { "hover", "Light when the cursor is on an emote" },
    { "icon", "Icon color (idle)" },
    { "iconHover", "Icon color (highlighted)" },
    { "text", "Name text" },
    { "sigil", "Rune in the middle" },
    { "backdrop", "Haze behind the whole wheel" },
}

S:RegisterTab(3, "appearance", "Appearance", function(pane)
    local scroll = UI.Scroll(pane, 480, 518)
    scroll:SetPoint("TOPLEFT", 0, 0)
    local L = UI.Layout(scroll.content, 6, 440)
    local controls = {}
    local function add(w, h, indent)
        L:Add(w, h, indent)
        controls[#controls + 1] = w
        return w
    end
    local function look() return ns.db.look end
    local function setLook(key)
        return function(v)
            look()[key] = v
            changed()
        end
    end
    local function checkLook(label, key, tip)
        add(UI.Check(scroll.content, label, function() return look()[key] end, function(v)
            look()[key] = v and true or false
            changed()
        end, tip))
    end
    local function sliderLook(label, key, fmt)
        local spec = ns.LOOK_SPEC[key]
        add(UI.Slider(scroll.content, label, spec[1], spec[2], spec[3], function() return look()[key] end, setLook(key), fmt, 440), 40)
    end
    -- a slider that edits the opacity (4th number) of one of the colors
    local function sliderAlpha(label, colorKey)
        add(UI.Slider(scroll.content, label, 0, 1, 0.05,
            function() return look().colors[colorKey][4] or 1 end,
            function(v) look().colors[colorKey][4] = v; look().theme = "custom"; changed() end,
            function(v) return math.floor(v * 100 + 0.5) .. "%" end, 440), 40)
    end
    local function pct(v) return math.floor(v * 100 + 0.5) .. "%" end
    local function px(v) return math.floor(v + 0.5) .. " px" end
    local function times(v) return string.format("x%.1f", v) end

    L:Header("Theme")
    local themeItems = function()
        local items = {}
        for _, t in ipairs(ns.THEMES) do items[#items + 1] = { value = t.key, text = t.label } end
        items[#items + 1] = { value = "custom", text = "Custom (your own colors)" }
        return items
    end
    add(UI.Dropdown(scroll.content, "Color theme", 330, themeItems, function() return look().theme end, function(v)
        local t = ns.themeByKey[v]
        if t then
            look().colors = ns.CopyTable(t.colors)
            look().theme = v
            changed()
        end
    end), 46)

    L:Header("Layout")
    sliderLook("Wheel size (scale)", "scale", pct)
    sliderLook("Radius (distance of the emotes from the center)", "radius", px)
    sliderLook("Space for each emote (mouse target)", "slotSize", px)
    sliderLook("Icon size", "iconSize", px)
    sliderLook("Dead zone in the middle (cursor in here chooses nothing)", "deadZone", pct)
    sliderLook("Rotate the wheel (where emote 1 sits)", "rotation", function(v) return math.floor(v + 0.5) .. " deg" end)
    checkLook("Number the emotes counter-clockwise", "reverse")
    sliderLook("Opacity of the whole wheel", "opacity", pct)
    sliderLook("Opening animation", "anim", function(v) return v <= 0 and "Off" or string.format("%.2f s", v) end)

    L:Header("Light and motion")
    sliderLook("Icon brightness when idle", "idleAlpha", pct)
    sliderAlpha("Soft shade behind each emote (0 = none)", "shade")
    sliderLook("Zoom when highlighted", "hoverScale", pct)
    sliderLook("Size of the light on hover", "lightSize", times)
    sliderAlpha("Strength of the light on hover", "hover")
    checkLook("Light beam from the middle toward the highlighted emote", "showPointer")
    checkLook("Small rune in the middle", "showSigil")
    checkLook("Reduce motion (no gliding, pulsing or opening animation)", "reduceMotion",
        "Everything changes instantly. Easier on the eyes, and for motion sensitivity.")

    L:Header("Names")
    checkLook("Show the name of the highlighted emote in the middle", "showCenter")
    add(UI.Dropdown(scroll.content, "Names next to the emotes", 330, {
        { value = "never", text = "Never (middle name only)" },
        { value = "hover", text = "Only for the highlighted emote" },
        { value = "always", text = "Always" },
    }, function() return look().labels end, function(v) look().labels = v; changed() end), 46)
    sliderLook("Text size", "labelSize", function(v) return math.floor(v) .. " pt" end)

    L:Header("Extras")
    checkLook("Soft haze behind the whole wheel", "showBackdrop", "Off by default. Helps readability on bright backgrounds.")
    sliderAlpha("Haze opacity", "backdrop")
    checkLook("Show empty slots", "showEmpty", "Empty slots are always visible in the editor; this only affects the real wheel.")
    checkLook("Page dots under the wheel", "showDots")
    checkLook("Dim emotes this game version doesn't have", "dimUnavailable")

    L:Header("Colors")
    for _, def in ipairs(COLOR_ROWS) do
        local key, label = def[1], def[2]
        add(UI.ColorRow(scroll.content, label, function() return look().colors[key] end, function(c)
            look().colors[key] = c
            look().theme = "custom"
            changed()
        end, true), 26)
    end

    L:Header("Position")
    add(UI.Dropdown(scroll.content, "Where the wheel appears", 330, {
        { value = "cursor", text = "Around the mouse cursor" },
        { value = "center", text = "Always in the middle of the screen" },
        { value = "fixed", text = "At a spot I choose" },
    }, function() return ns.db.position.mode end, function(v) ns.db.position.mode = v; changed() end), 46)
    checkLook("Keep the wheel inside the screen when it opens at the cursor", "clampScreen")
    L:Note("In the middle-of-screen and chosen-spot modes the mouse can be anywhere: the highlighted emote follows the direction from the wheel's center to your cursor.", 40)
    local prow = CreateFrame("Frame", nil, scroll.content)
    prow:SetSize(440, 28)
    local move = UI.Button(prow, "Choose the fixed spot...", 190, 26, function()
        if not ns.Wheel then return end
        if ns.Wheel:EditPosition() then
            S.reopenAfterEdit = true
            if S.frame then S.frame:Hide() end
        end
    end)
    move:SetPoint("LEFT", 0, 0)
    local center = UI.Button(prow, "Center it", 100, 26, function()
        ns.db.position.x, ns.db.position.y = 0, 0
        changed()
    end)
    center:SetPoint("LEFT", move, "RIGHT", 8, 0)
    add(prow, 28)
    L:Note("\"Choose the fixed spot\" shows the wheel: drag it where you want it, then right-click.", 28)

    local rrow = CreateFrame("Frame", nil, scroll.content)
    rrow:SetSize(440, 28)
    local rst = UI.Button(rrow, "Reset appearance to default", 220, 26, function()
        UI.Confirm("Reset appearance", "Sizes, colors and display options go back to the defaults. Your pages and slots stay as they are.",
            function()
                ns.db.look = ns.CopyTable(ns.DefaultProfile().look)
                ns.db.position = { mode = "cursor", x = 0, y = 0 }
                changed()
            end, "Reset", true)
    end)
    rst:SetPoint("LEFT", 0, 0)
    add(rrow, 28)

    L:Finish()
    scroll:Update()
    S.SectionNav(pane, scroll, L, { "Theme", "Layout", "Light", "Names", "Extras", "Colors", "Position" })

    -- live preview (a dark card only so the white icons can be seen inside the settings window)
    local box = UI.Box(pane, 300, 300, { 0.012, 0.014, 0.020, 1 }, C.line)
    box:SetPoint("TOPRIGHT", -4, -4)
    UI.Corners(box, C.accent, 10, 1)
    local cap = UI.Title(pane, "Live preview", 15, C.accent, "CENTER")
    cap:SetPoint("TOP", box, "BOTTOM", 0, -8)
    local view = ns.NewWheelView(box, { preview = true, maxSize = 292, demo = true })
    view.frame:SetPoint("CENTER", box, "CENTER", 0, 0)
    S.appearanceView = view
    local note = UI.Text(pane, "The highlight walks around by itself.\nMove the mouse over the preview to take over.", 11, C.dim, "CENTER")
    note:SetPoint("TOP", cap, "BOTTOM", 0, -6)
    note:SetWidth(300)
    local try = UI.Button(pane, "Try the real wheel now", 220, 28, function()
        if ns.Wheel then ns.Wheel:Toggle("click", "settings") end
    end)
    try:SetPoint("TOP", note, "BOTTOM", 0, -14)
    UI.Tip(try, "Try the real wheel", "Opens the wheel at the cursor. Click an emote to use it, or press Esc / right-click to close.")

    local function refresh()
        refreshControls(controls)
        local idx = S.wheelPage or 1
        if not ns.db.pages[idx] then idx = 1 end
        view.pageIndex = idx
        view:Refresh()
    end
    return { refresh = refresh }
end)

------------------------------------------------------------------------
-- Profiles tab
------------------------------------------------------------------------
S:RegisterTab(5, "profiles", "Profiles", function(pane)
    local scroll = newTabScroll(pane)
    local L = UI.Layout(scroll.content, 6, 760)
    local controls = {}
    local function add(w, h, indent)
        L:Add(w, h, indent)
        controls[#controls + 1] = w
        return w
    end
    local function profileItems()
        local items = {}
        for _, n in ipairs(ns.ListProfiles()) do items[#items + 1] = { value = n, text = n } end
        return items
    end

    L:Header("Profile of this character")
    add(UI.Dropdown(scroll.content, "Active profile", 330, profileItems,
        function() return ns.profileName end,
        function(v) ns.SetProfile(v) end), 46)
    L:Note("A profile holds every option, color, page and slot. Characters can share one profile or have their own.", 28)

    local info = UI.Text(scroll.content, "", 12, C.dim)
    info:SetWidth(740)
    info:SetPoint("TOPLEFT", scroll.content, "TOPLEFT", 6, -L.y)
    L.y = L.y + 22

    local function report(ok, msg)
        if not ok then UI.Notice("Profiles", msg or "That didn't work.") end
    end

    local newName = UI.Edit(scroll.content, 330, 26, false, 48)
    newName:SetPlaceholder("Name for a new profile")
    add(newName, 26)
    local row1 = CreateFrame("Frame", nil, scroll.content)
    row1:SetSize(740, 28)
    local b1 = UI.Button(row1, "Create blank profile", 190, 26, function()
        local name, err = ns.CreateProfile(newName:GetValue(), false)
        if not name then report(false, err) return end
        newName:SetValue("")
        ns.SetProfile(name)
    end)
    b1:SetPoint("LEFT", 0, 0)
    local b2 = UI.Button(row1, "Copy the current profile", 190, 26, function()
        local name, err = ns.CreateProfile(newName:GetValue(), true)
        if not name then report(false, err) return end
        newName:SetValue("")
        ns.SetProfile(name)
    end)
    b2:SetPoint("LEFT", b1, "RIGHT", 8, 0)
    add(row1, 28)

    local row2 = CreateFrame("Frame", nil, scroll.content)
    row2:SetSize(740, 28)
    local b3 = UI.Button(row2, "Give this character its own profile", 250, 26, function()
        local key = ns.CharKey()
        if AureliaDB.profiles[key] then
            ns.SetProfile(key)
        else
            local name, err = ns.CreateProfile(key, true)
            if name then ns.SetProfile(name) else report(false, err) end
        end
    end)
    b3:SetPoint("LEFT", 0, 0)
    add(row2, 28)

    L:Header("Rename, delete, reset")
    local renameEdit = UI.Edit(scroll.content, 330, 26, false, 48)
    renameEdit:SetPlaceholder("New name for the active profile")
    add(renameEdit, 26)
    local row3 = CreateFrame("Frame", nil, scroll.content)
    row3:SetSize(740, 28)
    local rn = UI.Button(row3, "Rename", 120, 26, function()
        local ok, res = ns.RenameProfile(ns.profileName, renameEdit:GetValue())
        if not ok then report(false, res) return end
        renameEdit:SetValue("")
        ns.Fire("PROFILE_CHANGED")
    end)
    rn:SetPoint("LEFT", 0, 0)
    local del = UI.Button(row3, "Delete this profile", 170, 26, function()
        local name = ns.profileName
        UI.Confirm("Delete profile", "Delete \"" .. tostring(name) .. "\"? Characters using it switch to another profile. This can't be undone.",
            function()
                local ok, err = ns.DeleteProfile(name)
                if not ok then report(false, err) end
            end, "Delete", true)
    end)
    del:SetPoint("LEFT", rn, "RIGHT", 8, 0)
    del.textColor = C.danger
    del:Refresh()
    local rs = UI.Button(row3, "Reset this profile to defaults", 220, 26, function()
        UI.Confirm("Reset profile", "Every option and every page of the profile \"" .. tostring(ns.profileName) ..
            "\" goes back to the defaults. This can't be undone.", function() ns.ResetProfile() end, "Reset", true)
    end)
    rs:SetPoint("LEFT", del, "RIGHT", 8, 0)
    rs.textColor = C.danger
    rs:Refresh()
    add(row3, 28)

    L:Header("Share a profile")
    L:Note("Export gives you one line of text to send to a friend. Import reads such a line into a new profile (it never overwrites your current one).", 28)
    local row4 = CreateFrame("Frame", nil, scroll.content)
    row4:SetSize(740, 28)
    local ex = UI.Button(row4, "Export this profile", 180, 26, function()
        local ok, text = pcall(ns.ExportProfile)
        if not ok then report(false, "Couldn't create the export text.") return end
        UI.TextDialog("Export profile", "Press Ctrl+C to copy this text, then paste it wherever you like.", text, nil)
    end)
    ex:SetPoint("LEFT", 0, 0)
    local im = UI.Button(row4, "Import a profile...", 180, 26, function()
        UI.TextDialog("Import profile", "Paste the text that starts with AUR1: and press Import.", "", function(text, dlg)
            local p, err = ns.ParseImport(text)
            if not p then dlg.status:SetText(err or "Invalid text.") return end
            local base, name, i = "Imported", "Imported", 1
            while AureliaDB.profiles[name] do
                i = i + 1
                name = base .. " " .. i
            end
            AureliaDB.profiles[name] = p
            dlg:Hide()
            ns.SetProfile(name)
            UI.Notice("Imported", "Saved as \"" .. name .. "\" and switched to it. You can rename it here.")
        end, "Import")
    end)
    im:SetPoint("LEFT", ex, "RIGHT", 8, 0)
    add(row4, 28)

    L:Finish()
    scroll:Update()
    return {
        refresh = function()
            refreshControls(controls)
            local users = {}
            for ck, pn in pairs(AureliaDB.chars) do
                if pn == ns.profileName then users[#users + 1] = ck end
            end
            table.sort(users)
            local txt = "Used by: " .. (#users > 0 and table.concat(users, ", ") or "nobody") .. "   |   Pages: " .. #ns.db.pages
            if #txt > 130 then txt = txt:sub(1, 127) .. "..." end
            info:SetText(txt)
        end,
    }
end)

------------------------------------------------------------------------
-- About tab
------------------------------------------------------------------------
S:RegisterTab(6, "about", "About", function(pane)
    local scroll = newTabScroll(pane)
    local L = UI.Layout(scroll.content, 6, 760)
    local function text(str, h, color)
        local fs = UI.Text(scroll.content, str, 12, color or C.text)
        fs:SetPoint("TOPLEFT", scroll.content, "TOPLEFT", 6, -L.y)
        fs:SetWidth(740)
        fs:SetJustifyV("TOP")
        L.y = L.y + h + 8
        return fs
    end

    L:Header("Aurelia " .. ns.VERSION)
    text("A radial emote wheel with an icon for every emote in the game. Open it with a key, move the mouse toward an icon and let go.", 34)

    L:Header("Quick start")
    text("1. General tab: bind a key to \"Open the wheel\".\n" ..
        "2. Wheel tab: pick a page, click a slot and choose what it does (an emote, your own text or command, or a jump to another page).\n" ..
        "3. Appearance tab: change size, colors and layout; the preview updates live.\n" ..
        "4. Hold the key in game, move toward a slot, release. Mouse wheel switches pages.", 76)

    L:Header("Slash commands")
    text("/aur   open these settings\n" ..
        "/aur wheel   open or close the wheel\n" ..
        "/aur do <emote>   perform an emote, for example /aur do dance\n" ..
        "/aur page next | prev | <number>   change the wheel page\n" ..
        "/aur profile <name>   switch profile        /aur minimap   show or hide the minimap button\n" ..
        "/aur list   how many emotes this game version has        /aur help   this list\n" ..
        "/aur center   bring this window back to the middle of the screen", 108)

    L:Header("Good to know")
    text("Emotes that don't exist in your game version (for example the retail-only ones on Classic) are dimmed and skipped automatically.\n" ..
        "Custom slots run chat commands line by line. A line without a slash is said out loud (/say). Commands that cast spells or use items are blocked by the game for add-ons.\n" ..
        "Made for every current client: Classic Era, TBC Anniversary, Titan Reforged, Mists Classic, Retail and WoW Forever.", 76)

    L:Header("Maintenance")
    local row = CreateFrame("Frame", nil, scroll.content)
    row:SetSize(740, 28)
    local wipe = UI.Button(row, "Delete ALL Aurelia data and reload", 260, 26, function()
        UI.Confirm("Delete everything", "This removes every profile and setting of Aurelia for the whole account and reloads the interface. This can't be undone.",
            function()
                AureliaDB = nil
                ReloadUI()
            end, "Delete and reload", true)
    end)
    wipe:SetPoint("LEFT", 0, 0)
    wipe.textColor = C.danger
    wipe:Refresh()
    L:Add(row, 28)

    L:Finish()
    scroll:Update()
    return {}
end)

------------------------------------------------------------------------
-- slash commands + Blizzard options panel
------------------------------------------------------------------------
local function findEmote(arg)
    arg = ns.Trim(arg):lower():gsub("^/", "")
    if ns.emoteByKey[arg] then return ns.emoteByKey[arg] end
    for _, e in ipairs(ns.emotes) do
        if e.label:lower() == arg then return e end
    end
    return nil
end

SLASH_AURELIA1 = "/aurelia"
SLASH_AURELIA2 = "/aur"
SlashCmdList["AURELIA"] = function(msg)
    if not ns.db then return end
    msg = ns.Trim(msg)
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower() or ""
    if cmd == "" or cmd == "config" or cmd == "options" or cmd == "settings" then
        S:Toggle()
    elseif cmd == "close" or cmd == "hide" then
        UI.CloseAll()
        if S.frame then S.frame:Hide() end
        if ns.Wheel then ns.Wheel:Close() end
    elseif cmd == "wheel" then
        if ns.Wheel then ns.Wheel:Toggle("click") end
    elseif cmd == "do" then
        local e = findEmote(rest)
        if not e then ns.Print("Unknown emote: " .. rest) return end
        ns.PerformEmote(e.key)
    elseif cmd == "page" then
        local r = rest:lower()
        local n = #ns.db.pages
        if r == "next" then
            ns.Wheel:ChangePage(1)
        elseif r == "prev" or r == "previous" then
            ns.Wheel:ChangePage(-1)
        elseif tonumber(r) and ns.db.pages[math.floor(tonumber(r))] then
            local i = math.floor(tonumber(r))
            ns.db.lastPage = i
            if ns.Wheel and ns.Wheel.isOpen then ns.Wheel:SetPage(i) elseif ns.Wheel then ns.Wheel.startPage = i end
            ns.Print("Wheel page: " .. ns.db.pages[i].name .. " (" .. i .. "/" .. n .. ")")
        else
            ns.Print("Usage: /aur page next | prev | 1-" .. n)
        end
    elseif cmd == "profile" then
        if rest == "" then
            ns.Print("Active profile: " .. tostring(ns.profileName) .. ". Profiles: " .. table.concat(ns.ListProfiles(), ", "))
        elseif ns.SetProfile(rest) then
            ns.Print("Profile: " .. rest)
        else
            ns.Print("No profile called \"" .. rest .. "\".")
        end
    elseif cmd == "center" then
        S:Build()
        S:CenterWindow()
        S:Open()
    elseif cmd == "minimap" then
        ns.global.minimap.hide = not ns.global.minimap.hide
        if ns.Minimap then ns.Minimap:Update() end
        ns.Print("Minimap button " .. (ns.global.minimap.hide and "hidden" or "shown") .. ".")
    elseif cmd == "list" then
        ns.Print((ns.availableCount or 0) .. " of " .. #ns.emotes .. " emotes exist in this game version." ..
            (ns.emoteTablesFound and "" or " (The client's emote list couldn't be read, so all are assumed available.)"))
    else
        ns.Print("/aur  |  /aur wheel  |  /aur do <emote>  |  /aur page next|prev|N  |  /aur profile <name>  |  /aur minimap  |  /aur center  |  /aur list")
    end
end

ns.On("LOGIN", function()
    -- entry in the Blizzard options window pointing to our own window
    local panel = CreateFrame("Frame")
    panel.name = "Aurelia"
    panel.OnCommit = function() end
    panel.OnDefault = function() end
    panel.OnRefresh = function() end
    local t = UI.Title(panel, "Aurelia", 22, C.accent)
    t:SetPoint("TOPLEFT", 16, -16)
    local d = UI.Text(panel, "All settings live in the Aurelia window.", 12, C.text)
    d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
    local btn = UI.Button(panel, "Open Aurelia settings", 220, 28, function()
        if HideUIPanel and SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then pcall(HideUIPanel, SettingsPanel) end
        if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then InterfaceOptionsFrame:Hide() end
        if GameMenuFrame and GameMenuFrame:IsShown() then GameMenuFrame:Hide() end
        S:Open()
    end)
    btn:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -14)
    pcall(function()
        if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
            local cat = Settings.RegisterCanvasLayoutCategory(panel, "Aurelia")
            Settings.RegisterAddOnCategory(cat)
        elseif InterfaceOptions_AddCategory then
            InterfaceOptions_AddCategory(panel)
        end
    end)
    if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
        pcall(function()
            AddonCompartmentFrame:RegisterAddon({
                text = "Aurelia",
                icon = ns.MEDIA .. "logo.tga",
                notCheckable = true,
                registerForAnyClick = true,
                func = function() S:Toggle() end,
            })
        end)
    end
end)
