function FIND(label, kind, mode)
  for i = #ALL_FRAMES, 1, -1 do
    local f = ALL_FRAMES[i]
    if f._kind == (kind or "Button") and f:IsVisible() then
      local t = f.text and f.text._text
      if mode == "label" then t = f.label and f.label._text end
      if t == label then return f end
    end
  end
end
function CLICK(label, btn)
  local b = FIND(label)
  assert(b, "no visible button '" .. label .. "'")
  assert(b._scripts.OnClick, "button without OnClick: " .. label)
  b._scripts.OnClick(b, btn or "LeftButton")
  ASSERT_NO_ERRORS("click " .. label)
end
function EDIT_WITH_PLACEHOLDER(ph)
  for _, f in ipairs(ALL_FRAMES) do
    if f.edit and f.placeholder and f.placeholder._text == ph and f:IsVisible() then return f end
  end
end
function TYPE(box, text)
  assert(box, "no edit box")
  box.edit:SetText(text)
  box.edit._scripts.OnTextChanged(box.edit, true)
end
function pickDropdownItem(itemText)
  -- finds any visible dropdown whose menu contains itemText
  for i = #ALL_FRAMES, 1, -1 do
    local f = ALL_FRAMES[i]
    if f.button and f.GetItems and f:IsVisible() then
      local found
      for _, it in ipairs(f:GetItems()) do if it.text == itemText then found = true end end
      if found then
        if AureliaMenu and AureliaMenu:IsShown() then AureliaMenu:Hide() end
        f.button._scripts.OnClick(f.button, "LeftButton")
        for _, row in ipairs(AureliaMenu.rows) do
          if row:IsShown() and row.text._text == itemText then row._scripts.OnClick(row); ASSERT_NO_ERRORS("menu " .. itemText) return true end
        end
        -- not in visible rows (scrolled): select directly
        for _, it in ipairs(f:GetItems()) do if it.text == itemText then AureliaMenu:Hide(); f.setter(it.value); f:Refresh(); return true end end
      end
    end
  end
  error("dropdown item not found: " .. itemText)
end
