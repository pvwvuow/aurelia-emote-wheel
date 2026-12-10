-- chat lines and emotes go through whatever the client really has; the emote call's answer is not taken for a refusal, bad saved data is survived
dofile("tests/mock.lua")
SETUP_EMOTES({"huzzah"})
-- an emote whose only matching command is its 8th alias (the game has no fixed number of aliases)
EMOTE900_TOKEN = "HAPPYDANCE"
for j = 1, 7 do _G["EMOTE900_CMD" .. j] = "/alias" .. j end
EMOTE900_CMD8 = "/huzzah"
UNDEF = {}
-- saved data with junk in it
AureliaDB = { profiles = { Default = { mode = "click" }, Broken = "text", [5] = {} }, chars = { ["Tester-Realm"] = "Broken", [7] = true }, global = { minimap = "x" } }
ns = LOAD_ADDON(".")
FIRE_EVENT("ADDON_LOADED", "Aurelia")
FIRE_EVENT("PLAYER_LOGIN")
RUN_TIMERS()
ASSERT_NO_ERRORS("login with junk data")
assert(ns.profileName == "Default" and ns.db.mode == "click", "fell back to a good profile")
assert(AureliaDB.profiles.Broken == nil and AureliaDB.profiles[5] == nil, "junk profiles dropped")
assert(type(ns.global.minimap) == "table" and ns.global.minimap.angle == 215, "minimap data repaired")
local function wait(t) NOW = NOW + (t or 1) end

-- aliases beyond the 6th are read
assert(ns.emoteByKey.huzzah.avail and ns.emoteByKey.huzzah.token == "HAPPYDANCE", "8th alias found")

-- 1) current clients: the edit box sends itself
local eb = DEFAULT_CHAT_FRAME.editBox
eb:SetText("typing something")
SENT = {}
assert(ns.RunSlash("/dance") == true)
assert(#SENT == 1 and SENT[1] == "/dance", "sent through the edit box method")
assert(eb:GetText() == "typing something", "what the player was typing is put back")
-- 2) older clients: only the global function
rawset(eb, "SendText", false)
ChatEdit_SendText = function(box) SENT[#SENT + 1] = "old:" .. box:GetText() end
assert(ns.RunSlash("/wave") == true and SENT[#SENT] == "old:/wave", "sent through the old global")
-- 3) neither: reported as not run, no error
ChatEdit_SendText = nil
assert(ns.RunSlash("/wave") == false, "nothing to send with")
-- 4) a send that errors is survived and the text is still put back
rawset(eb, "SendText", function() error("boom") end)
assert(ns.RunSlash("/x") == false and eb:GetText() == "typing something")
rawset(eb, "SendText", nil) -- back to the mixin method of the fake client
eb.SendText = function(self) SENT[#SENT + 1] = self:GetText() end

-- plain text: the chat API when there is one, otherwise "/s"
SENT = {}
assert(ns.RunCommandText("hello there\n/cheer\n\n   ") == true)
assert(#SENT == 2 and SENT[1] == "/s hello there" and SENT[2] == "/cheer", "no chat API: /s through the edit box")
local said = {}
C_ChatInfo.SendChatMessage = function(text, kind) said[#said + 1] = { text, kind } end
SENT = {}
assert(ns.RunCommandText("hello there\n/cheer") == true)
assert(#said == 1 and said[1][1] == "hello there" and said[1][2] == "SAY" and #SENT == 1 and SENT[1] == "/cheer", "chat API used for plain text")
-- the game blocks add-on chat: plain text is not sent (and says so), commands still run
C_ChatInfo.InChatMessagingLockdown = function() return true end
assert(ns.ChatLocked() == true)
said, SENT = {}, {}
local c0 = #CHAT
assert(ns.RunCommandText("hello\n/cheer") == true)
assert(#said == 0 and #SENT == 1, "plain text held back")
assert(#CHAT == c0 + 1 and CHAT[#CHAT]:find("right now"), "the player is told")
C_ChatInfo.InChatMessagingLockdown = function() error("secret") end
assert(ns.ChatLocked() == false, "a failing check is not a lock")
C_ChatInfo.InChatMessagingLockdown = nil

-- the emote call answers false: some clients (Classic, Forever) do that even after doing the emote, so it is no
-- refusal. Nothing is printed, nothing else is tried (that would do the emote twice) and the cooldown starts.
local calls = 0
C_ChatInfo.PerformEmote = function() calls = calls + 1 return false end
DoEmote = function() error("must not be used once the emote call ran") end
wait(); c0 = #CHAT; SENT = {}
assert(ns.PerformEmote("wave") == true and calls == 1 and #SENT == 0, "a false answer is not a refusal")
assert(#CHAT == c0, "no refusal message after an emote that was done")
assert(ns.PerformEmote("wave") == false and calls == 1, "the cooldown started")
-- the emote call errors: the older function is used
C_ChatInfo.PerformEmote = function() error("broken") end
local old = 0
DoEmote = function() old = old + 1 end
wait(); SENT = {}
assert(ns.PerformEmote("wave") == true and old == 1 and #SENT == 0, "falls back to DoEmote")
C_ChatInfo.PerformEmote = function(tok, target) PERFORMED[#PERFORMED + 1] = { tok, target } return true end
wait()
assert(ns.PerformEmote("wave") == true and old == 1, "a true answer is used as it is")
-- no emote API at all: the typed command is used
C_ChatInfo.PerformEmote = nil; DoEmote = nil
wait(); SENT = {}
assert(ns.PerformEmote("dance") == true and SENT[1] == "/dance", "falls back to the typed command")

-- names are never cut in the middle of a letter
assert(ns.Cut("abc", 5) == "abc" and ns.Cut("abcdef", 3) == "abc")
local cyr = "\208\159\209\128\208\184\208\178\208\181\209\130" -- 6 Cyrillic letters, 12 bytes
assert(ns.Cut(cyr, 5) == cyr:sub(1, 4), "cut on a letter boundary")
assert(ns.Cut(cyr, 4) == cyr:sub(1, 4))
local clean = ns.CleanSlot({ t = "custom", name = string.rep(cyr, 10), icon = "", cmd = "" })
assert(#clean.name <= 40 and #clean.name % 2 == 0, "sanitised name is whole letters")
-- long character-realm names can have their own profile
assert(ns.CreateProfile(string.rep("x", 45), false), "45 letters are fine")
assert(not ns.CreateProfile(string.rep("x", 65), false))
ASSERT_NO_ERRORS("t15")
print("T15 OK")
