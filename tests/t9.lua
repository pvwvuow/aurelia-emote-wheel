dofile("tests/common.lua")
local old = ns.CopyTable(ns.db)
old.look = { theme = "obsidian", scale = 1.3, radius = 200, showBackdrop = true, showRing = true, showHub = true, showSlotBg = true,
  colors = { backdrop = {0,0,0,0.8}, ring = {1,1,1,0.2}, slot = {0.1,0.1,0.1,0.9}, hover = {1,0,0,1}, text = {1,1,1,1}, icon = {1,1,1,1} } }
ns.Sanitize(old)
assert(old.look.design == 2 and old.look.showBackdrop == false, "backdrop off after migration")
assert(old.look.scale == 1.3 and old.look.radius == 125, "kept scale, reset radius")
assert(old.look.colors.shade and old.look.colors.iconHover and old.look.colors.sigil, "new colors present")
assert(old.look.theme == "gilded")
-- every theme sane
for _, t in ipairs(ns.THEMES) do for _, k in ipairs({"shade","hover","text","icon","iconHover","sigil","backdrop"}) do assert(#t.colors[k] == 4, t.key .. k) end end
-- wheel open/hover/animate on the new view
local W = ns.Wheel
assert(W:Open("click"))
for i = 1, 30 do W:OnUpdate(0.02); W.view:Animate(0.02) end
W:Close()
-- preview demo cycles without error
ns.Settings:Open("appearance")
local v = ns.Settings.appearanceView
for i = 1, 200 do v:Animate(0.1) end
assert(v.hover ~= nil, "demo hovers something")
ASSERT_NO_ERRORS("t9")
print("T9 OK")
