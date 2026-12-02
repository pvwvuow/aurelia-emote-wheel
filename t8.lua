dofile("tests/common.lua")
local W, S = ns.Wheel, ns.Settings
for _, mode in ipairs({"cursor", "center", "fixed"}) do
  ns.db.position.mode = mode
  for _, off in ipairs({false, true}) do
    ns.db.look.showBackdrop = not off; ns.db.look.showSigil = not off; ns.db.look.showPointer = not off; ns.db.look.clampScreen = not off
    assert(W:Open("click")); W:OnUpdate(0.05); W:Close()
  end
end
ns.db.look.colors.backdrop[4] = 0
assert(W:Open("click")); W:Close()
S:Open("appearance")
-- the appearance sliders for the disc exist and work
local n = 0
for _, f in ipairs(ALL_FRAMES) do
  if f._kind == "Slider" and f._scripts.OnValueChanged then
    f:SetValue(f:GetValue() == 0 and 0.5 or 0); n = n + 1
  end
end
print("sliders poked", n)
-- sanitize accepts center mode and keeps it
ns.db.position.mode = "center"; ns.Sanitize(ns.db); assert(ns.db.position.mode == "center")
ns.db.position.mode = "bogus"; ns.Sanitize(ns.db); assert(ns.db.position.mode == "cursor")
ASSERT_NO_ERRORS("t8")
print("T8 OK")
