local ADDON, ns = ...
local UI = ns.UI
local C = UI.C
local floor, max = math.floor, math.max

------------------------------------------------------------------------
-- reusable emote grid (search + category filter). Used by the picker popup
-- and by the Library tab.
------------------------------------------------------------------------
function ns.NewEmoteGrid(parent, w, h, opts)
    opts = opts or {}
    local g = { filter = { cat = "all", text = "", hideUnavail = false }, buttons = {}, cell = opts.cell or 56 }
    g.scroll = UI.Scroll(parent, w, h)
    g.frame = g.scroll
    local content = g.scroll.content
    local cell = g.cell
    local cols = max(1, floor((w - 18) / cell))
    g.cols = cols

    local function makeButton(i)
        local b = CreateFrame("Button", nil, content)
        b:SetSize(cell - 4, cell - 4)
        b.bg = UI.Solid(b, "BACKGROUND", C.panel)
        b.bg:SetAllPoints()
        UI.Border(b, C.line)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(cell - 18, cell - 18)
        b.icon:SetPoint("CENTER")
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", function(self)
            self:SetBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
            UI.EmoteTooltip(self, self.emote)
        end)
        b:SetScript("OnLeave", function(self)
            g:StyleButton(self)
            if GameTooltip then GameTooltip:Hide() end
        end)
        b:SetScript("OnClick", function(self, btn)
            if opts.onClick and self.emote then opts.onClick(self.emote, btn) end
        end)
        g.buttons[i] = b
        return b
    end

    function g:StyleButton(b)
        local e = b.emote
        if not e then return end
        local sel = (self.selected == e.key)
        if sel then
            b:SetBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
            b.bg:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], 1)
        else
            b:SetBorderColor(C.line[1], C.line[2], C.line[3], 1)
            b.bg:SetColorTexture(C.panel[1], C.panel[2], C.panel[3], 1)
        end
        b.icon:SetVertexColor(1, 1, 1, e.avail and 1 or 0.28)
    end

    function g:Matches(e)
        local f = self.filter
        if f.cat ~= "all" and e.cat ~= f.cat then return false end
        if f.hideUnavail and not e.avail then return false end
        if f.text ~= "" and not e.search:find(f.text, 1, true) then
            local cat = ns.catByKey[e.cat]
            if not (cat and cat.label:lower():find(f.text, 1, true)) then return false end
        end
        return true
    end

    function g:Refresh()
        local list = {}
        for _, e in ipairs(ns.emotes) do
            if self:Matches(e) then list[#list + 1] = e end
        end
        self.list = list
        for i, e in ipairs(list) do
            local b = self.buttons[i] or makeButton(i)
            b.emote = e
            local row = floor((i - 1) / cols)
            local col = (i - 1) % cols
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", content, "TOPLEFT", 2 + col * cell, -(2 + row * cell))
            b.icon:SetTexture(e.icon)
            self:StyleButton(b)
            b:Show()
        end
        for i = #list + 1, #self.buttons do self.buttons[i]:Hide() end
        local rows = math.ceil(#list / cols)
        content:SetHeight(max(10, rows * cell + 6))
        self.scroll:Update()
        if self.onCount then self.onCount(#list) end
    end

    function g:SetFilter(key, value)
        self.filter[key] = value
        self:Refresh()
    end

    function g:SetSelected(key)
        self.selected = key
        for _, b in ipairs(self.buttons) do
            if b:IsShown() then self:StyleButton(b) end
        end
    end

    return g
end

function ns.CategoryItems()
    local items = { { value = "all", text = "All categories" } }
    for _, c in ipairs(ns.CATEGORIES) do items[#items + 1] = { value = c.key, text = c.label } end
    return items
end

------------------------------------------------------------------------
-- search + filter bar (shared by popup and library)
------------------------------------------------------------------------
-- The category and the "hide" box are saved with the settings (the Library page; they used to be forgotten at every
-- start). keep = false: they last as long as the window (the popup picker, which starts on every category).
function ns.NewEmoteFilterBar(parent, grid, width, keep)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width, 50)
    local function kept()
        if keep == false then return nil end
        local t = ns.global and ns.global.library
        return type(t) == "table" and t or nil
    end
    local k0 = kept()
    if k0 then
        if type(k0.cat) == "string" and (k0.cat == "all" or ns.catByKey[k0.cat]) then grid.filter.cat = k0.cat end
        grid.filter.hideUnavail = k0.hideUnavail and true or false
    end
    local search = UI.Edit(bar, 200, 26)
    search:SetPoint("TOPLEFT", 0, 0)
    search:SetPlaceholder("Search emotes...")
    search.onChange = function(t)
        grid:SetFilter("text", ns.Trim(t):lower())
    end
    local cat = UI.Dropdown(bar, nil, 170, ns.CategoryItems(),
        function() return grid.filter.cat end,
        function(v)
            grid:SetFilter("cat", v)
            local k = kept(); if k then k.cat = v end
        end)
    cat:SetPoint("LEFT", search, "RIGHT", 10, 0)
    cat:Refresh()
    local hide = UI.Check(bar, "Hide emotes this client doesn't have",
        function() return grid.filter.hideUnavail end,
        function(v)
            grid:SetFilter("hideUnavail", v)
            local k = kept(); if k then k.hideUnavail = v and true or false end
        end)
    hide:SetPoint("TOPLEFT", 0, -30)
    hide:Refresh()
    bar.search, bar.cat, bar.hide = search, cat, hide
    function bar:Reset()
        search:SetValue("")
        grid.filter.text = ""
        grid.filter.cat = "all"
        cat:Refresh()
        hide:Refresh()
    end
    return bar
end

------------------------------------------------------------------------
-- popup picker
------------------------------------------------------------------------
local picker
function ns.OpenEmotePicker(onPick, title, selectedKey)
    if not picker then
        local p = UI.Window(UIParent, 620, 480)
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p:SetFrameLevel(60)
        p:SetPoint("CENTER", 0, 20)
        p:EnableMouse(true)
        p:SetToplevel(true)
        p:SetMovable(true)
        p:RegisterForDrag("LeftButton")
        p:SetScript("OnDragStart", function(self) self:StartMoving() end)
        p:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        p.title = UI.Title(p, "Choose an emote", 18, C.accent)
        p.title:SetPoint("TOPLEFT", 16, -12)
        p.count = UI.Text(p, "", 11, C.dim, "RIGHT")
        p.count:SetPoint("TOPRIGHT", -44, -16)
        local px = UI.IconButton(p, "close", 12, function() p:Hide() end, 28)
        px:SetPoint("TOPRIGHT", -6, -6)
        px:SetFrameLevel(p:GetFrameLevel() + 10)
        UI.Tip(px, "Close", "You can also press Esc.")
        p.grid = ns.NewEmoteGrid(p, 588, 336, {
            onClick = function(e)
                local f = p.onPick
                p:Hide()
                if f then f(e.key, e) end
            end,
        })
        p.grid.scroll:SetPoint("TOPLEFT", 16, -90)
        p.grid.onCount = function(n) p.count:SetText(n .. " emotes") end
        p.bar = ns.NewEmoteFilterBar(p, p.grid, 588, false)
        p.bar:SetPoint("TOPLEFT", 16, -40)
        p.close = UI.Button(p, "Cancel", 100, 26, function() p:Hide() end)
        p.close:SetPoint("BOTTOMRIGHT", -16, 14)
        p.hint = UI.Text(p, "Click an emote to use it. Dimmed ones don't exist in this game version.", 11, C.dim)
        p.hint:SetPoint("BOTTOMLEFT", 16, 20)
        _G.AureliaPicker = p
        p:Hide()
        UI.RegisterSpecial("AureliaPicker", 60)
        picker = p
    end
    picker.onPick = onPick
    picker.title:SetText(title or "Choose an emote")
    picker.bar:Reset()
    picker.grid.selected = selectedKey
    picker.grid:Refresh()
    picker.grid.scroll:ScrollToTop()
    picker:Show()
    picker:Raise()
end
