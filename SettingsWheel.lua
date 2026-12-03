local ADDON, ns = ...
local UI = ns.UI
local C = UI.C
local S = ns.Settings

local floor, max, min = math.floor, math.max, math.min

S.wheelPage = 1
S.wheelSel = 1

local function pages() return ns.db.pages end
local function curPage()
    local p = pages()
    if S.wheelPage > #p then S.wheelPage = #p end
    if S.wheelPage < 1 then S.wheelPage = 1 end
    return p[S.wheelPage]
end
local function pagesChanged() ns.Fire("PAGES_CHANGED") end

-- keep "jump to page" slots pointing at the right page after pages move/delete
local function remapPageRefs(map)
    for _, p in ipairs(pages()) do
        for i = 1, ns.MAX_SLOTS do
            local s = p.slots[i]
            if s and s.t == "page" then
                local target = map[s.page]
                if target == false then
                    p.slots[i] = nil
                elseif target then
                    s.page = target
                end
            end
        end
    end
end

local TYPE_ITEMS = {
    { value = "empty", text = "Nothing (empty slot)" },
    { value = "emote", text = "An emote" },
    { value = "custom", text = "Custom text or command" },
    { value = "page", text = "Jump to another page" },
}

------------------------------------------------------------------------
-- Wheel editor tab
------------------------------------------------------------------------
S:RegisterTab(2, "wheel", "Wheel", function(pane)
    local api = {}

    ---------------- left: pages --------------------------------------
    local lhead = UI.Title(pane, "Pages", 16, C.accent)
    lhead:SetPoint("TOPLEFT", 0, 0)
    local list = UI.Scroll(pane, 178, 290)
    list:SetPoint("TOPLEFT", 0, -22)
    local listBg = UI.Box(pane, 178, 290, C.panel, C.line)
    listBg:SetPoint("TOPLEFT", 0, -22)
    listBg:SetFrameLevel(max(0, list:GetFrameLevel() - 1))
    local rows = {}

    local function refreshList()
        local p = pages()
        for i, page in ipairs(p) do
            local r = rows[i]
            if not r then
                r = CreateFrame("Button", nil, list.content)
                r:SetSize(160, 24)
                r.hl = UI.Solid(r, "BACKGROUND", C.hover)
                r.hl:SetAllPoints()
                r.hl:Hide()
                r.text = UI.Text(r, "", 12, C.text)
                r.text:SetPoint("LEFT", 8, 0)
                r.text:SetPoint("RIGHT", -8, 0)
                r.text:SetWordWrap(false)
                r:SetScript("OnClick", function(self)
                    S.wheelPage = self.index
                    S.wheelSel = 1
                    api.refresh()
                end)
                r:SetScript("OnEnter", function(self) self.hl:Show() end)
                r:SetScript("OnLeave", function(self) if S.wheelPage ~= self.index then self.hl:Hide() end end)
                rows[i] = r
            end
            r.index = i
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", list.content, "TOPLEFT", 0, -(i - 1) * 24)
            r.text:SetText(i .. ".  " .. (page.name ~= "" and page.name or "(unnamed)"))
            local sel = (i == S.wheelPage)
            if sel then r.hl:Show() else r.hl:Hide() end
            local col = sel and C.accent or C.text
            r.text:SetTextColor(col[1], col[2], col[3], 1)
            r:Show()
        end
        for i = #p + 1, #rows do rows[i]:Hide() end
        list.content:SetHeight(max(10, #p * 24))
        list:Update()
    end

    local function mkBtn(label, x, y, w, fn, tip)
        local b = UI.Button(pane, label, w or 85, 24, fn)
        b:SetPoint("TOPLEFT", x, y)
        if tip then UI.Tip(b, label, tip) end
        return b
    end

    mkBtn("Add page", 0, -320, 87, function()
        local p = pages()
        if #p >= ns.MAX_PAGES then UI.Notice("Pages", "The wheel can have up to " .. ns.MAX_PAGES .. " pages.") return end
        local at = S.wheelPage + 1
        local map = {}
        for i = at, #p do map[i] = i + 1 end
        remapPageRefs(map)
        table.insert(p, at, ns.NewPage("Page " .. (#p + 1), 12))
        if ns.db.lastPage >= at then ns.db.lastPage = ns.db.lastPage + 1 end
        S.wheelPage, S.wheelSel = at, 1
        pagesChanged()
    end)
    mkBtn("Duplicate", 91, -320, 87, function()
        local p = pages()
        if #p >= ns.MAX_PAGES then UI.Notice("Pages", "The wheel can have up to " .. ns.MAX_PAGES .. " pages.") return end
        local copy = ns.CopyTable(curPage())
        copy.name = ns.Cut((copy.name or "Page") .. " copy", 40)
        local at = S.wheelPage + 1
        local map = {}
        for i = at, #p do map[i] = i + 1 end
        remapPageRefs(map)
        table.insert(p, at, copy)
        if ns.db.lastPage >= at then ns.db.lastPage = ns.db.lastPage + 1 end
        S.wheelPage = at
        pagesChanged()
    end)
    mkBtn("Move up", 0, -348, 87, function()
        local p = pages()
        local i = S.wheelPage
        if i <= 1 then return end
        p[i], p[i - 1] = p[i - 1], p[i]
        remapPageRefs({ [i] = i - 1, [i - 1] = i })
        if ns.db.lastPage == i then ns.db.lastPage = i - 1 elseif ns.db.lastPage == i - 1 then ns.db.lastPage = i end
        S.wheelPage = i - 1
        pagesChanged()
    end)
    mkBtn("Move down", 91, -348, 87, function()
        local p = pages()
        local i = S.wheelPage
        if i >= #p then return end
        p[i], p[i + 1] = p[i + 1], p[i]
        remapPageRefs({ [i] = i + 1, [i + 1] = i })
        if ns.db.lastPage == i then ns.db.lastPage = i + 1 elseif ns.db.lastPage == i + 1 then ns.db.lastPage = i end
        S.wheelPage = i + 1
        pagesChanged()
    end)
    local del = mkBtn("Delete page", 0, -376, 178, function()
        local p = pages()
        if #p <= 1 then UI.Notice("Pages", "The wheel needs at least one page.") return end
        local idx = S.wheelPage
        UI.Confirm("Delete page", "Delete \"" .. tostring(p[idx].name) .. "\" with all its slots? This can't be undone.", function()
            local map = { [idx] = false }
            for i = idx + 1, #p do map[i] = i - 1 end
            table.remove(p, idx)
            remapPageRefs(map)
            if ns.db.lastPage == idx then ns.db.lastPage = 1 elseif ns.db.lastPage > idx then ns.db.lastPage = ns.db.lastPage - 1 end
            if S.wheelPage > #p then S.wheelPage = #p end
            S.wheelSel = 1
            pagesChanged()
        end, "Delete", true)
    end)
    del.textColor = C.danger
    del:Refresh()

    local hint = UI.Text(pane, "Order matters: the wheel opens on the page you used last, and the mouse wheel moves through this list.", 11, C.dim)
    hint:SetPoint("TOPLEFT", 0, -410)
    hint:SetWidth(178)
    hint:SetJustifyV("TOP")

    ---------------- middle: preview ----------------------------------
    local nameLabel = UI.Text(pane, "Page name", 12, C.text)
    nameLabel:SetPoint("TOPLEFT", 198, 0)
    local nameEdit = UI.Edit(pane, 330, 26, false, 40)
    nameEdit:SetPoint("TOPLEFT", 198, -20)
    nameEdit.onChange = function(t)
        local pg = curPage()
        pg.name = ns.Cut(t, 40)
        refreshList()
        api.view:Refresh()
    end
    nameEdit.onCommit = function(t)
        local pg = curPage()
        if ns.Trim(t) == "" then
            pg.name = "Page " .. S.wheelPage
            nameEdit:SetValue(pg.name)
            refreshList()
            api.view:Refresh()
        end
    end

    local box = UI.Box(pane, 330, 330, { 0.012, 0.014, 0.020, 1 }, C.line)
    box:SetPoint("TOPLEFT", 198, -54)
    UI.Corners(box, C.accent, 10, 1)
    local view = ns.NewWheelView(box, { preview = true, maxSize = 322 })
    view.frame:SetPoint("CENTER", box, "CENTER", 0, 0)
    api.view = view
    view.onSlotClick = function(i)
        S.wheelSel = i
        api.refresh()
    end

    local countDD = UI.Dropdown(pane, "Slots on this page", 200, function()
        local items = {}
        for n = ns.MIN_SLOTS, ns.MAX_SLOTS do items[#items + 1] = { value = n, text = n .. " slots" } end
        return items
    end, function() return curPage().n end, function(v)
        curPage().n = v
        if S.wheelSel > v then S.wheelSel = v end
        pagesChanged()
    end)
    countDD:SetPoint("TOPLEFT", 198, -392)

    local testBtn = UI.Button(pane, "Try this page", 120, 26, function()
        if not ns.Wheel then return end
        ns.Wheel:Close()
        ns.Wheel:Open("click", S.wheelPage, "settings")
    end)
    testBtn:SetPoint("TOPLEFT", 408, -412)
    UI.Tip(testBtn, "Try this page", "Opens the real wheel on this page, around your cursor.")

    ---------------- right: slot editor -------------------------------
    local ed = UI.Box(pane, 262, 508, C.panel, C.line)
    ed:SetPoint("TOPLEFT", 534, 0)
    local edTitle = UI.Title(ed, "", 16, C.accent)
    edTitle:SetPoint("TOPLEFT", 12, -10)
    local edSub = UI.Text(ed, "Click a slot in the preview to edit it.", 11, C.dim)
    edSub:SetPoint("TOPLEFT", 12, -32)
    edSub:SetWidth(238)

    local function slot() return curPage().slots[S.wheelSel] end
    local function setSlot(t)
        curPage().slots[S.wheelSel] = t
        pagesChanged()
    end

    local typeDD = UI.Dropdown(ed, "What this slot does", 238, TYPE_ITEMS, function()
        local s = slot()
        return s and s.t or "empty"
    end, function(v)
        local s = slot()
        local cur = s and s.t or "empty"
        if v == cur then return end
        if v == "empty" then
            setSlot(nil)
        elseif v == "emote" then
            setSlot({ t = "emote", key = "wave" })
            ns.OpenEmotePicker(function(key) setSlot({ t = "emote", key = key }) end, "Choose an emote for slot " .. S.wheelSel, "wave")
        elseif v == "custom" then
            setSlot({ t = "custom", name = "", icon = "", cmd = "" })
        elseif v == "page" then
            local target = (S.wheelPage % #pages()) + 1
            setSlot({ t = "page", page = target })
        end
    end)
    typeDD:SetPoint("TOPLEFT", 12, -58)

    -- emote group
    local gEmote = CreateFrame("Frame", nil, ed)
    gEmote:SetPoint("TOPLEFT", 12, -112)
    gEmote:SetSize(238, 300)
    local eIconBox = UI.Box(gEmote, 72, 72, C.bg, C.line)
    eIconBox:SetPoint("TOPLEFT", 0, 0)
    local eIcon = eIconBox:CreateTexture(nil, "ARTWORK")
    eIcon:SetSize(60, 60)
    eIcon:SetPoint("CENTER")
    local eName = UI.Text(gEmote, "", 14, C.text)
    eName:SetPoint("TOPLEFT", eIconBox, "TOPRIGHT", 10, -6)
    eName:SetWidth(150)
    local eSlash = UI.Text(gEmote, "", 12, C.accent)
    eSlash:SetPoint("TOPLEFT", eName, "BOTTOMLEFT", 0, -4)
    local eAvail = UI.Text(gEmote, "", 11, C.dim)
    eAvail:SetPoint("TOPLEFT", eSlash, "BOTTOMLEFT", 0, -4)
    eAvail:SetWidth(150)
    local eChoose = UI.Button(gEmote, "Choose another emote...", 238, 26, function()
        local s = slot()
        ns.OpenEmotePicker(function(key) setSlot({ t = "emote", key = key }) end,
            "Choose an emote for slot " .. S.wheelSel, s and s.key)
    end)
    eChoose:SetPoint("TOPLEFT", 0, -86)
    local ePerform = UI.Button(gEmote, "Perform it now", 238, 26, function()
        local s = slot()
        if s and s.key then
            ns.PerformEmote(s.key)
        end
    end)
    ePerform:SetPoint("TOPLEFT", 0, -118)

    -- custom group
    local gCustom = CreateFrame("Frame", nil, ed)
    gCustom:SetPoint("TOPLEFT", 12, -112)
    gCustom:SetSize(238, 360)
    local cl1 = UI.Text(gCustom, "Name shown on the wheel", 12, C.text)
    cl1:SetPoint("TOPLEFT", 0, 0)
    local cName = UI.Edit(gCustom, 238, 26, false, 40)
    cName:SetPoint("TOPLEFT", 0, -18)
    cName.onChange = function(t)
        local s = slot()
        if s and s.t == "custom" then
            s.name = ns.Cut(t, 40)
            view:Refresh()
        end
    end
    local cl2 = UI.Text(gCustom, "Icon", 12, C.text)
    cl2:SetPoint("TOPLEFT", 0, -56)
    local cIcon = UI.Edit(gCustom, 130, 26, false, 200)
    cIcon:SetPoint("TOPLEFT", 0, -74)
    cIcon:SetPlaceholder("emote, path or ID")
    local cIconTex
    cIcon.onChange = function(t)
        local s = slot()
        if s and s.t == "custom" then
            s.icon = ns.Cut(t, 200)
            view:Refresh()
            if cIconTex then cIconTex:SetTexture(ns.ResolveIcon(s.icon)) end
        end
    end
    local cPick = UI.Button(gCustom, "Pick", 52, 26, function()
        ns.OpenEmotePicker(function(key)
            local s = slot()
            if s and s.t == "custom" then
                s.icon = key
                pagesChanged()
            end
        end, "Pick an icon for slot " .. S.wheelSel)
    end)
    cPick:SetPoint("LEFT", cIcon, "RIGHT", 4, 0)
    UI.Tip(cPick, "Pick an icon", "Use the icon of any emote. You can also type a game icon name (INV_Misc_Bell_01), a path or a file ID.")
    local cIconBox = UI.Box(gCustom, 46, 26, C.bg, C.line)
    cIconBox:SetPoint("LEFT", cPick, "RIGHT", 4, 0)
    cIconTex = cIconBox:CreateTexture(nil, "ARTWORK")
    cIconTex:SetSize(22, 22)
    cIconTex:SetPoint("CENTER")
    local cl3 = UI.Text(gCustom, "What it does (one command per line)", 12, C.text)
    cl3:SetPoint("TOPLEFT", 0, -114)
    local cCmd = UI.Edit(gCustom, 238, 110, true, 1500)
    cCmd:SetPoint("TOPLEFT", 0, -132)
    cCmd.onChange = function(t)
        local s = slot()
        if s and s.t == "custom" then s.cmd = ns.Cut(t, 1500) end
    end
    local cHelp = UI.Text(gCustom, "Lines starting with / run as chat commands, for example:\n/dance\n/s Hello everyone!\nA line without a slash is simply said.\nCommands that cast spells are blocked by the game.", 11, C.dim)
    cHelp:SetPoint("TOPLEFT", 0, -250)
    cHelp:SetWidth(238)
    cHelp:SetJustifyV("TOP")
    local cRun = UI.Button(gCustom, "Run it now", 238, 26, function()
        local s = slot()
        if s and s.t == "custom" then ns.RunCommandText(s.cmd) end
    end)
    cRun:SetPoint("TOPLEFT", 0, -318)

    -- page group
    local gPage = CreateFrame("Frame", nil, ed)
    gPage:SetPoint("TOPLEFT", 12, -112)
    gPage:SetSize(238, 200)
    local pDD = UI.Dropdown(gPage, "Jump to", 238, function()
        local items = {}
        for i, p in ipairs(pages()) do items[#items + 1] = { value = i, text = i .. ".  " .. p.name } end
        return items
    end, function()
        local s = slot()
        return s and s.page or 1
    end, function(v)
        local s = slot()
        if s and s.t == "page" then
            s.page = v
            pagesChanged()
        end
    end)
    pDD:SetPoint("TOPLEFT", 0, 0)
    local pHelp = UI.Text(gPage, "Choosing this slot switches the wheel to that page and keeps it open. Good for building small folders.", 11, C.dim)
    pHelp:SetPoint("TOPLEFT", 0, -56)
    pHelp:SetWidth(238)
    pHelp:SetJustifyV("TOP")

    -- bottom buttons
    local function swapWith(delta)
        local pg = curPage()
        local n = pg.n
        local a = S.wheelSel
        local b = ((a - 1 + delta) % n) + 1
        pg.slots[a], pg.slots[b] = pg.slots[b], pg.slots[a]
        S.wheelSel = b
        pagesChanged()
    end
    local sw1 = UI.Button(ed, "< Move", 74, 26, function() swapWith(-1) end)
    sw1:SetPoint("BOTTOMLEFT", 12, 12)
    UI.Tip(sw1, "Move this slot", "Swaps it with the previous slot (counter-clockwise).")
    local sw2 = UI.Button(ed, "Move >", 74, 26, function() swapWith(1) end)
    sw2:SetPoint("LEFT", sw1, "RIGHT", 8, 0)
    UI.Tip(sw2, "Move this slot", "Swaps it with the next slot (clockwise).")
    local clr = UI.Button(ed, "Clear", 74, 26, function() setSlot(nil) end)
    clr:SetPoint("LEFT", sw2, "RIGHT", 8, 0)

    ---------------- refresh ----------------------------------------
    local function refreshEditor()
        local pg = curPage()
        if S.wheelSel > pg.n then S.wheelSel = pg.n end
        if S.wheelSel < 1 then S.wheelSel = 1 end
        local s = slot()
        local t = s and s.t or "empty"
        -- another slot than last time: a text field that still has the keyboard would keep showing
        -- the old slot's text and write it into the new one, so typing stops here
        local ident = s or (S.wheelPage .. ":" .. S.wheelSel)
        if api.lastSlot ~= ident then
            api.lastSlot = ident
            cName:Blur(); cIcon:Blur(); cCmd:Blur()
        end
        edTitle:SetText("Slot " .. S.wheelSel .. " of " .. pg.n)
        edSub:SetText("Slot 1 is at the top by default and the numbers go clockwise (Appearance tab can rotate or flip this).")
        typeDD:Refresh()
        gEmote:Hide(); gCustom:Hide(); gPage:Hide()
        if t == "emote" then
            local d = ns.ResolveSlot(s)
            eIcon:SetTexture(d.icon)
            eIcon:SetVertexColor(1, 1, 1, d.avail and 1 or 0.35)
            eName:SetText(d.label)
            eSlash:SetText(d.emote and d.emote.slash or "")
            eAvail:SetText(d.avail and "Works in this game version" or "Not in this game version")
            ePerform:SetDisabled(not d.avail)
            gEmote:Show()
        elseif t == "custom" then
            if not cName.edit:HasFocus() then cName:SetValue(s.name or "") end
            if not cIcon.edit:HasFocus() then cIcon:SetValue(type(s.icon) == "number" and tostring(s.icon) or (s.icon or "")) end
            if not cCmd.edit:HasFocus() then cCmd:SetValue(s.cmd or "") end
            cIconTex:SetTexture(ns.ResolveIcon(s.icon))
            gCustom:Show()
        elseif t == "page" then
            pDD:Refresh()
            gPage:Show()
        end
        clr:SetDisabled(t == "empty")
    end

    function api.refresh()
        local pg = curPage()
        if api.lastPage ~= pg then
            -- another page than last time: same care for the page-name field, and a page that was
            -- left with an empty name gets its number back
            local old = api.lastPage
            api.lastPage = pg
            nameEdit:Blur()
            if old and ns.Trim(old.name or "") == "" then
                for i, p in ipairs(pages()) do
                    if p == old then old.name = "Page " .. i end
                end
            end
        end
        refreshList()
        if not nameEdit.edit:HasFocus() then nameEdit:SetValue(pg.name) end
        countDD:Refresh()
        view.pageIndex = S.wheelPage
        view:Refresh()
        view:SetSelected(S.wheelSel)
        refreshEditor()
    end
    return api
end)

------------------------------------------------------------------------
-- Library tab
------------------------------------------------------------------------
S:RegisterTab(4, "library", "Library", function(pane)
    local api = {}
    local sel

    local grid = ns.NewEmoteGrid(pane, 560, 440, {
        cell = 60,
        onClick = function(e)
            sel = e
            api.refreshDetails()
        end,
    })
    grid.scroll:SetPoint("TOPLEFT", 0, -58)
    local bar = ns.NewEmoteFilterBar(pane, grid, 560)
    bar:SetPoint("TOPLEFT", 0, 0)
    local count = UI.Text(pane, "", 11, C.dim, "RIGHT")
    count:SetPoint("TOPRIGHT", pane, "TOPLEFT", 560, -8)
    grid.onCount = function(n)
        count:SetText(n .. " shown")
    end
    local total = UI.Text(pane, "", 11, C.dim)
    total:SetPoint("TOPLEFT", 0, -500)

    local det = UI.Box(pane, 216, 508, C.panel, C.line)
    det:SetPoint("TOPLEFT", 580, 0)
    local iconBox = UI.Box(det, 112, 112, C.bg, C.line)
    iconBox:SetPoint("TOP", 0, -14)
    local icon = iconBox:CreateTexture(nil, "ARTWORK")
    icon:SetSize(96, 96)
    icon:SetPoint("CENTER")
    local nm = UI.Text(det, "Select an emote", 16, C.text, "CENTER")
    nm:SetPoint("TOP", iconBox, "BOTTOM", 0, -12)
    nm:SetWidth(196)
    local slash = UI.Text(det, "", 13, C.accent, "CENTER")
    slash:SetPoint("TOP", nm, "BOTTOM", 0, -6)
    local meta = UI.Text(det, "", 11, C.dim, "CENTER")
    meta:SetPoint("TOP", slash, "BOTTOM", 0, -8)
    meta:SetWidth(196)
    meta:SetJustifyV("TOP")
    local perform = UI.Button(det, "Perform now", 196, 26, function()
        if sel then ns.PerformEmote(sel.key) end
    end)
    perform:SetPoint("TOP", meta, "BOTTOM", 0, -16)
    local assign = UI.Button(det, "Put it in the selected slot", 196, 26, function()
        if not sel then return end
        local pg = ns.db.pages[S.wheelPage] or ns.db.pages[1]
        S.wheelPage = ns.db.pages[S.wheelPage] and S.wheelPage or 1
        if S.wheelSel > pg.n then S.wheelSel = 1 end
        pg.slots[S.wheelSel] = { t = "emote", key = sel.key }
        ns.Fire("PAGES_CHANGED")
        S:SelectTab("wheel")
    end)
    assign:SetPoint("TOP", perform, "BOTTOM", 0, -8)
    local assignNote = UI.Text(det, "", 11, C.dim, "CENTER")
    assignNote:SetPoint("TOP", assign, "BOTTOM", 0, -6)
    assignNote:SetWidth(196)
    local copy = UI.Button(det, "Show the /command to copy", 196, 26, function()
        if sel then UI.TextDialog("Copy command", "Press Ctrl+C to copy.", sel.slash, nil) end
    end)
    copy:SetPoint("TOP", assignNote, "BOTTOM", 0, -10)

    function api.refreshDetails()
        grid:SetSelected(sel and sel.key or nil)
        if not sel then
            icon:SetTexture(nil)
            nm:SetText("Select an emote")
            slash:SetText("")
            meta:SetText("Click any icon to see its details, try it, or put it on your wheel.")
            perform:SetDisabled(true)
            assign:SetDisabled(true)
            copy:SetDisabled(true)
            assignNote:SetText("")
            return
        end
        icon:SetTexture(sel.icon)
        icon:SetVertexColor(1, 1, 1, sel.avail and 1 or 0.35)
        nm:SetText(sel.label)
        slash:SetText(sel.slash)
        local cat = ns.catByKey[sel.cat]
        local lines = { cat and cat.label or "" }
        lines[#lines + 1] = sel.avail and "Exists in this game version" or "Not in this game version"
        if sel.retail then lines[#lines + 1] = "Newer clients only" end
        meta:SetText(table.concat(lines, "\n"))
        perform:SetDisabled(not sel.avail)
        assign:SetDisabled(false)
        copy:SetDisabled(false)
        local pg = ns.db.pages[S.wheelPage] or ns.db.pages[1]
        assignNote:SetText("Page \"" .. pg.name .. "\", slot " .. math.min(S.wheelSel, pg.n))
    end

    function api.refresh()
        total:SetText((ns.availableCount or 0) .. " of " .. #ns.emotes .. " emotes exist in this game version." ..
            (ns.emoteTablesFound and "" or "  (client list unreadable, assuming all)"))
        grid:Refresh()
        api.refreshDetails()
    end
    return api
end)
