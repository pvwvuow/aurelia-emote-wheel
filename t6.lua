dofile("tests/common.lua")
local W, db = ns.Wheel, ns.db
local function cursorAt(angleDeg, dist)
  local f = W.frame; local es = f:GetEffectiveScale(); local cx, cy = f:GetCenter()
  local a = math.rad(angleDeg)
  CURSOR[1] = (cx + math.cos(a) * dist) * es; CURSOR[2] = (cy + math.sin(a) * dist) * es
end
for _, cfg in ipairs({ {0,false}, {45,false}, {-90,true}, {180,true}, {35,false} }) do
  db.look.rotation, db.look.reverse = cfg[1], cfg[2]
  for _, n in ipairs({ 3, 4, 5, 8, 12, 16 }) do
    db.lastPage = 1; db.pages[1].n = n
    for i = 1, n do db.pages[1].slots[i] = db.pages[1].slots[i] or { t = "emote", key = "wave" } end
    W:Open("click"); for k = 1, 10 do W.frame._scripts.OnUpdate(W.frame, 0.05) end
    for i = 1, n do
      cursorAt(ns.SlotAngle(i, n), 130); W.frame._scripts.OnUpdate(W.frame, 0.01)
      assert(W.view.hover == i, string.format("rot=%d rev=%s n=%d slot %d got %s", cfg[1], tostring(cfg[2]), n, i, tostring(W.view.hover)))
    end
    W:Close()
  end
end
db.look.rotation, db.look.reverse = 0, false
-- slot 1 on top, slot 2 clockwise (right side)
assert(math.abs(ns.SlotAngle(1, 12) - 90) < 1e-9 and math.abs(ns.SlotAngle(4, 12) - 0) < 1e-9)
print("geometry ok")

-- corrupt saved variables must never crash the addon at load
local junk = {
  { dbVersion = "x", profiles = "no", chars = 5, global = false },
  { profiles = { Default = { pages = "bad", look = { radius = "huge", colors = { ring = "red", hover = { "a", {}, 3 } } }, sound = 7, position = 5 } } },
  { profiles = { Default = { pages = { { n = 1e9, name = {}, slots = { [1] = { t = "emote", key = {} }, [2] = { t = "custom", cmd = 5 }, [3] = { t = "page", page = "x" }, [99] = 5, foo = {} } }, "str", 5 } } }, chars = { ["Tester-Realm"] = 5 } },
  { profiles = { Default = { mode = 5, useTarget = {}, cooldown = -3, lastPage = 99, look = { scale = 0, radius = -5, theme = 3, labels = 9 } } }, chars = { ["Tester-Realm"] = "Default" } },
  { profiles = {}, chars = { ["Tester-Realm"] = "Ghost" } },
}
for i, j in ipairs(junk) do
  AureliaDB = j
  local ok, err = pcall(ns.InitDB)
  assert(ok, "InitDB junk " .. i .. ": " .. tostring(err))
  local ok2, err2 = pcall(function()
    W.frame:Hide()
    W:Open("click"); for k = 1, 5 do W.frame._scripts.OnUpdate(W.frame, 0.05) end; W:Close()
    ns.Settings:Open("wheel"); ns.Settings:SelectTab("appearance"); ns.Settings:SelectTab("profiles"); ns.Settings.frame:Hide()
  end)
  assert(ok2, "use after junk " .. i .. ": " .. tostring(err2))
  ASSERT_NO_ERRORS("junk " .. i)
end
print("corrupt data ok")

-- import of structurally hostile payloads
local function ser(v, out)
  local t = type(v)
  if t == "number" then out[#out+1] = "n" .. v .. ";"
  elseif t == "string" then out[#out+1] = "s" .. #v .. ":" .. v
  elseif t == "boolean" then out[#out+1] = v and "T" or "F"
  else out[#out+1] = "{"; for k, x in pairs(v) do ser(k, out); ser(x, out) end; out[#out+1] = "}" end
end
local function b64(s)
  local B = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  local out = {}
  for i = 1, #s, 3 do
    local a, b, c = s:byte(i, i + 2)
    local n = a * 65536 + (b or 0) * 256 + (c or 0)
    local c1, c2, c3, c4 = math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64
    out[#out+1] = B:sub(c1+1,c1+1)..B:sub(c2+1,c2+1)..(b and B:sub(c3+1,c3+1) or "=")..(c and B:sub(c4+1,c4+1) or "=")
  end
  return table.concat(out)
end
local function pack(t) local o = {} ser(t, o) return "AUR1:" .. b64(table.concat(o)) end
AureliaDB = nil; ns.InitDB()
local hostile = {
  { pages = { { name = string.rep("A", 5000), n = 99, slots = { [1] = { t = "custom", cmd = string.rep("/s x\n", 2000), icon = {} } } } }, look = { radius = 1e300, colors = { hover = { 5, -5, "x", 2 } } } },
  { pages = {}, look = "nope", mode = "evil" },
  { pages = { { n = 12, slots = { [1] = { t = "emote", key = "wave", extra = { deep = { deep = { deep = { deep = { deep = { deep = { deep = { deep = { deep = { deep = {} } } } } } } } } } } } } } } },
}
for i, h in ipairs(hostile) do
  local p, err = ns.ParseImport(pack(h))
  if p then
    assert(#p.pages >= 1 and p.look.radius <= 320 and p.look.radius >= 70, "sanitised radius " .. tostring(p.look.radius))
    for _, pg in ipairs(p.pages) do assert(pg.n >= 3 and pg.n <= 16 and #pg.name <= 40) for _, s in pairs(pg.slots) do assert(#(s.cmd or "") <= 1500) end end
    for _, c in pairs(p.look.colors) do for k = 1, 4 do assert(type(c[k]) == "number" and c[k] >= 0 and c[k] <= 1) end end
    print("hostile", i, "accepted & clamped")
  else
    print("hostile", i, "rejected:", err)
  end
end
print("T6 OK")
