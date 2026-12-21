-- Stubbed WoW API tests for WhoDis.lua under lua5.1:
--   lua5.1 tests/harness.lua WhoDis.lua
-- The name helpers are copied from Blizzard's 1.60.1.71091 source
-- (Blizzard_FrameXMLUtil/Camelot/NameUtil.lua). The link separator is "-",
-- as other Forever addons report it.
local path = arg[1]

local SECRET = {}
function issecretvalue(v) return v == SECRET end
Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }
NameUtil = {}
function NameUtil.GetFullNameWithoutRealm(firstName, surname)
    if (firstName and firstName ~= "") and (surname and surname ~= "") then
        return firstName .. Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR .. surname
    else
        return firstName
    end
end
C_NameUtil = {
    ReplaceSurnameSeparatorWithLinkSeparator = function(s)
        assert(type(s) == "string", "ReplaceSurnameSeparator got a " .. type(s))
        return (s:gsub(" ", "-"))
    end,
}
WHO_TAG_EXACT, WHO = "x-", "Who"
Enum = { SocialWhoOrigin = { Unknown = 0, Social = 1, Chat = 2, Item = 3 } }

local sent = {}
C_FriendList = {
    SendWho = function(filter, origin)
        assert(filter ~= SECRET, "a secret reached SendWho")
        sent[#sent + 1] = { filter, origin }
    end,
    GetNumWhoResults = function() return 1, 1 end,
}
-- The friends list: friends by GUID and by listed name, and the characters of
-- Battle.net friends by GUID.
local friendGuids, friendNames, bnetGuids = {}, {}, {}
function C_FriendList.IsFriend(guid)
    assert(type(guid) == "string" and guid ~= "", "IsFriend got no GUID")
    return friendGuids[guid] == true
end
function C_FriendList.GetNumFriends() return #friendNames end
function C_FriendList.GetFriendInfoByIndex(i) return friendNames[i] and { name = friendNames[i] } end
C_BattleNet = {
    GetGameAccountInfoByGUID = function(guid)
        assert(type(guid) == "string" and guid ~= "", "GetGameAccountInfoByGUID got no GUID")
        return bnetGuids[guid] and { characterName = "x" } or nil
    end,
}
local units = { target = { "Anna", "Vale" }, player = { "Dana", "Reed" } }
function UnitIsPlayer(u)
    assert(u ~= SECRET, "a secret reached UnitIsPlayer")
    return units[u] ~= nil
end
-- On Forever the second value is the surname, not the realm (Camelot/NameUtil.lua).
function UnitNameUnmodified(u) if units[u] then return units[u][1], units[u][2] end end
function IsModifiedClick() return true end
function IsShiftKeyDown() return true end
ChatFrameUtil = { GetActiveWindow = function() return nil end }
local clock = 100
function GetTime() return clock end
function SetItemRef() end
local chatHooks = 0
function hooksecurefunc(t, method, hook)
    if type(t) == "string" then t, method, hook = _G, t, method end
    if method == "AddMessage" then chatHooks = chatHooks + 1 end
    local orig = t[method]
    t[method] = function(...) local r = { orig(...) }; hook(...); return unpack(r) end
end
-- Frames and font strings. A method the tests don't care about does nothing;
-- only capitalized names are methods, so a missing field (box.text) stays nil.
local noop = function() end
local stubMeta = { __index = function(_, k) if type(k) == "string" and k:find("^%u") and k ~= "Text" then return noop end end }
local function Region(r)
    r.points = {}
    function r:SetPoint(...) self.points[#self.points + 1] = { n = select("#", ...), ... } end
    function r:ClearAllPoints() self.points = {} end
    function r:GetPoint(i) local at = self.points[i or 1]; if at then return unpack(at, 1, at.n) end end
    function r:SetText(t) assert(type(t) == "string", "SetText got a " .. type(t)); self.shownText = t end
    function r:GetText() return self.shownText end
    function r:SetHeight(h) self.height = h end
    return setmetatable(r, stubMeta)
end
local function FontString()
    local s = Region({})
    function s:GetStringHeight() return 12 * (select(2, (self.shownText or ""):gsub("\n", "\n")) + 1) end
    return s
end

local frames, named = {}, {}
local inCombat = false
function InCombatLockdown() return inCombat end
UIParent, BackdropTemplateMixin = {}, {}
function CreateFrame(kind, name, parent, template)
    local f = Region({ kind = kind, name = name, parent = parent, template = template,
        events = {}, scripts = {}, shown = true })
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:UnregisterAllEvents() self.events = {} end
    function f:SetScript(script, fn)
        self.scripts[script] = fn
        if script == "OnEvent" then self.onEvent = fn end
    end
    function f:Show()
        if self.shown then return end
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:CreateFontString() return FontString() end
    function f:SetChecked(on) self.checked = on end
    function f:GetChecked() return self.checked end
    -- The game anchors a moved frame to the screen: `dropAt` is where a test drops it.
    function f:StartMoving() self.moving = true end
    function f:StopMovingOrSizing()
        self.moving = nil
        if self.dropAt then self.points = { { n = 5, unpack(self.dropAt, 1, 5) } } end
    end
    -- The game refuses this in combat, and the frame then keeps every key.
    function f:SetPropagateKeyboardInput(on) if not inCombat then self.propagates = on end end
    function f:GetPropagateKeyboardInput() return self.propagates == true end
    function f:EnableKeyboard(on) self.keyboard = on end
    frames[#frames + 1] = f
    if name then named[name] = f end
    return f
end
-- Two chat windows that both show system lines.
local function ChatWindow() return { lines = {}, AddMessage = function(self, msg) self.lines[#self.lines + 1] = msg end } end
ChatFrame1, ChatFrame2 = ChatWindow(), ChatWindow()
CHAT_FRAMES = { "ChatFrame1", "ChatFrame2" }
WHO_NUM_RESULTS = "%d |4player:players; total"
local worldClicks = {}
WorldFrame = { HookScript = function(_, name, fn) assert(name == "OnMouseDown"); worldClicks[#worldClicks + 1] = fn end }
local pendingInvite, inviteNames, inviteGuids = nil, {}, {}
function GetNextPendingInviteConfirmation() return pendingInvite end
function GetInviteConfirmationInfo(invite) return 1, inviteNames[invite], inviteGuids[invite] end
local tagCallback
EventRegistry = { RegisterCallback = function(_, _, fn) tagCallback = fn end }
SlashCmdList = {}
local printed = {}
function print(...) printed[#printed + 1] = table.concat({ ... }, " ") end

local menus = {}
Menu = { ModifyMenu = function(tag, fn) assert(not menus[tag], "registered twice: " .. tag); menus[tag] = fn end }

assert(loadfile(path))("WhoDis")
local auto, keys = frames[1], frames[2]
local loaded = #frames

-- Open a menu the way Blizzard does; returns the entry (or nil) and the divider count.
local function Open(which, data)
    local entry, dividers = nil, 0
    local root = {
        CreateDivider = function() dividers = dividers + 1 end,
        CreateButton = function(_, text, fn, d) entry = { text = text, click = function() return fn(d) end } end,
    }
    assert(menus["MENU_UNIT_" .. which], "no hook on " .. which)(nil, root, data)
    return entry, dividers
end

local n = 0
local function Eq(got, want, what)
    n = n + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end
local function Sends(which, data, want, what)
    sent = {}
    local entry, dividers = Open(which, data)
    Eq(entry ~= nil, true, what .. " (entry)")
    Eq(dividers, 1, what .. " (divider)")
    Eq(#sent, 0, what .. " (nothing sent before the click)")
    entry.click()
    Eq(#sent, 1, what .. " (one search)")
    Eq(sent[1][1], want, what)
    Eq(sent[1][2], 2, what .. " (same origin as a typed /who)")
end
local function Hidden(which, data, what)
    local entry, dividers = Open(which, data)
    Eq(entry, nil, what)
    Eq(dividers, 0, what .. " (no stray divider)")
end

-- Portraits: OpenMenu fills name and surname from the unit.
Sends("PLAYER", { unit = "target", name = "Anna", surname = "Vale" }, "x-Anna-Vale", "portrait, name and surname")
Sends("PLAYER", { unit = "target", name = "Anna" }, "x-Anna", "portrait, no surname yet")
Sends("PLAYER", { unit = "target", name = "Anna", surname = "" }, "x-Anna", "portrait, empty surname")
-- Chat: the name arrives whole, with a space.
Sends("FRIEND", { name = "Anna Vale" }, "x-Anna-Vale", "chat name")
Sends("FRIEND", { name = "Anna-Vale" }, "x-Anna-Vale", "name already joined for a link")
Sends("COMMUNITIES_GUILD_MEMBER", { name = "Anna Vale-CamWoWUS1Realm2PvP" }, "x-Anna-Vale", "guild name with a realm")
Sends("PARTY", { unit = "target", name = "Anna", surname = "Vale-CamWoWUS1Realm2PvP" }, "x-Anna-Vale", "unit surname with a realm")
Sends("COMMUNITIES_GUILD_MEMBER", { name = "Anna-CamWoWUS1Realm2PvP" }, "x-Anna", "realm but no surname")
Sends("FRIEND", { name = "\195\137lise d'Or" }, "x-\195\137lise-d'Or", "accent and apostrophe")

Hidden("FOCUS", { unit = "npc", name = "Hogger" }, "an NPC in the focus frame")
Hidden("PARTY", { unit = "target", name = SECRET, surname = "Vale" }, "secret name")
Hidden("PARTY", { unit = "target", name = "Anna", surname = SECRET }, "secret surname")
Hidden("PARTY", { unit = SECRET, name = "Anna" }, "secret unit")
Hidden("FRIEND", { name = "" }, "empty name")
Hidden("FRIEND", {}, "no name")
Hidden("FRIEND", nil, "no context")

for _, which in ipairs({ "SELF", "PET", "TARGET", "ENEMY_PLAYER", "BN_FRIEND", "FRIEND_OFFLINE", "DISCORD_USER" }) do
    Eq(menus["MENU_UNIT_" .. which], nil, "not on " .. which)
end

-- SendWho is looked up at click time, so another addon's wrapper still runs.
local entry = Open("FRIEND", { name = "Anna Vale" })
local wrapped
local orig = C_FriendList.SendWho
C_FriendList.SendWho = function(f, ...) wrapped = f; return orig(f, ...) end
entry.click()
Eq(wrapped, "x-Anna-Vale", "goes through a later wrapper")
C_FriendList.SendWho = orig

-- Slash command
local slash = SlashCmdList.WHODIS
local function Said(pattern)
    for _, line in ipairs(printed) do if line:find(pattern) then return true end end
    return false
end
printed = {}; slash("check"); Eq(Said("x%-Anna%-Vale"), true, "check shows the target's search")
Eq(#frames, loaded, "no debug frame until debug is on")
units.target = nil
printed = {}; slash("check"); Eq(Said("x%-Dana%-Reed"), true, "check falls back to you")
printed = {}; slash("help"); Eq(Said("/whodis debug"), true, "help")

-- Debug: logs both paths, survives secrets, and turns off again.
SetItemRef("player:Anna Vale:1:GUILD", "", "LeftButton"); Eq(Said("clicked"), false, "silent while off")
slash("debug")
printed = {}; SetItemRef("player:Anna Vale:1:GUILD", "", "LeftButton"); Eq(Said("clicked.*LeftButton"), true, "logs a name click")
printed = {}; SetItemRef("item:19019", "", "LeftButton"); Eq(#printed, 0, "ignores other links")
printed = {}; SetItemRef(SECRET, "", "LeftButton"); Eq(Said("hidden"), true, "secret link")
printed = {}; C_FriendList.SendWho("x-Anna-Vale", 3); Eq(Said("x%-Anna%-Vale"), true, "logs a search from anywhere")
local f = frames[loaded + 1]
printed = {}; f.onEvent(f, "WHO_LIST_UPDATE"); Eq(Said("WHO_LIST_UPDATE"), true, "logs the Who list")
printed = {}; f.onEvent(f, "CHAT_MSG_SYSTEM", "0 players total"); Eq(Said("0 players total"), true, "logs a system line after a search")
printed = {}; f.onEvent(f, "CHAT_MSG_SYSTEM", SECRET); Eq(Said("hidden"), true, "secret system line")
printed = {}; f.onEvent(f, "ADDON_ACTION_BLOCKED", "SomeAddon", "SendWho()"); Eq(Said("SendWho"), true, "logs a blocked search")
printed = {}; f.onEvent(f, "ADDON_ACTION_BLOCKED", "Plater", "Reload()"); Eq(#printed, 0, "ignores other blocked calls")
printed = {}; tagCallback(nil, "MENU_UNIT_FRIEND"); Eq(Said("MENU_UNIT_FRIEND"), true, "logs the menu tag")
clock = 200
printed = {}; f.onEvent(f, "CHAT_MSG_SYSTEM", "You are now AFK"); Eq(#printed, 0, "ignores system lines long after a search")
slash("debug"); printed = {}
SetItemRef("player:Anna Vale:1:GUILD", "", "LeftButton"); C_FriendList.SendWho("x-A-B", 2); tagCallback(nil, "MENU_UNIT_FRIEND")
Eq(#printed, 0, "silent once off")
Eq(next(f.events), nil, "events released once off")
slash("debug"); Eq(#frames, loaded + 1, "turning it on twice hooks once")
printed = {}; C_FriendList.SendWho("x-A-B", 2); Eq(#printed, 1, "one line per search after toggling")
slash("debug")

-- Automatic searches: queued by an event, sent by the next key press or click.
Eq(keys.propagates, true, "the key frame passes keys on")
Eq(keys.keyboard, true, "and takes them")
Eq(#worldClicks, 1, "one hook on world clicks")
for _, event in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "PARTY_INVITE_REQUEST",
        "GROUP_INVITE_CONFIRMATION", "WHO_LIST_UPDATE" }) do
    Eq(auto.events[event], true, "listens for " .. event)
end
local function Key() keys.scripts.OnKeyDown(keys, "W") end
local function Click() worldClicks[1](WorldFrame, "RightButton") end
-- The sender's GUID is a whisper's 12th value and an invite's 8th.
local function Whisper(sender, flag, guid)
    auto.onEvent(auto, "CHAT_MSG_WHISPER", "hi", sender, "", "", "", flag or "", 0, 0, "", 0, 1, guid)
end
local function Invite(name, guid) auto.onEvent(auto, "PARTY_INVITE_REQUEST", name, false, false, true, true, false, false, guid) end
local function Answer() auto.onEvent(auto, "WHO_LIST_UPDATE") end
local function Sent(want, what)
    Eq(#sent, want and 1 or 0, what .. " (searches)")
    if want then Eq(sent[1][1], want, what); Eq(sent[1][2], 2, what .. " (origin)") end
    sent = {}
end

clock = 1000; sent = {}
Key(); Click(); Sent(nil, "nothing queued, nothing sent")
Whisper("Anna Vale"); Sent(nil, "a whisper sends nothing by itself")
Key(); Sent("x-Anna-Vale", "the next key press sends it")
Key(); Click(); Sent(nil, "sent once while it waits for the answer")
Answer()
clock = 1010; Key(); Sent(nil, "answered, so not sent again")
Whisper("Anna Vale"); Key(); Sent(nil, "a second whisper from the same player")
Whisper("Anna Vale-CamWoWUS1Realm2PvP"); Key(); Sent(nil, "the same player with a realm")

-- Two strangers: the second waits out the gap between searches.
clock = 1100; Whisper("Bea Marsh"); Whisper("Cal Dunn")
Click(); Sent("x-Bea-Marsh", "a world click sends too")
Answer(); clock = 1102; Key(); Sent(nil, "the next one waits out the gap")
clock = 1105; Key(); Sent("x-Cal-Dunn", "then goes")
Answer()

-- A search of your own counts toward the gap.
clock = 1200; C_FriendList.SendWho("n-someone", 2); sent = {}
Whisper("Dee Frost"); clock = 1203; Key(); Sent(nil, "waits after your own /who")
Answer(); clock = 1206; Key(); Sent("x-Dee-Frost", "another search's answer doesn't clear a waiting one")
Answer()

-- No answer (the server refused it): one more try, then it's dropped.
clock = 1300; Whisper("Eli Hart"); Key(); Sent("x-Eli-Hart", "first try")
clock = 1303; Key(); Sent(nil, "no retry inside the gap")
clock = 1306; Key(); Sent("x-Eli-Hart", "one retry")
clock = 1320; Key(); Sent(nil, "no third try")

-- Left waiting too long (away from the keyboard): dropped.
clock = 1400; Whisper("Fay Holt"); clock = 1521; Key(); Sent(nil, "too old to send")
clock = 1522; Whisper("Fay Holt"); Key(); Sent(nil, "and not asked again by a later whisper")

-- Invites look the sender up again, unless that just happened.
clock = 1600; Invite("Anna Vale"); Key(); Sent("x-Anna-Vale", "an invite long after the whisper")
Answer()
clock = 1700; Invite("Anna Vale"); Key(); Sent(nil, "a second invite soon after")
clock = 1901; Invite("Anna Vale"); Key(); Sent("x-Anna-Vale", "an invite later on")
Answer()
clock = 2000; Whisper("Gus Wren"); Key(); Sent("x-Gus-Wren", "whisper first")
Answer(); clock = 2030; Invite("Gus Wren"); Key(); Sent(nil, "then an invite from the same player")

-- A request to join your group.
clock = 2100; pendingInvite, inviteNames.abc = "abc", "Hal Reyes"
auto.onEvent(auto, "GROUP_INVITE_CONFIRMATION"); Key(); Sent("x-Hal-Reyes", "request to join")
Answer(); pendingInvite = nil
clock = 2500; auto.onEvent(auto, "GROUP_INVITE_CONFIRMATION"); Key(); Sent(nil, "no pending request")

-- Not looked up: you, a GM, a name the game hides.
clock = 2600
Whisper("Dana Reed"); Key(); Sent(nil, "a whisper from yourself")
Whisper("Ivy Stone", "GM"); Key(); Sent(nil, "a GM")
Whisper(SECRET); Key(); Sent(nil, "a hidden sender")
Whisper("Jon Pike", SECRET); Key(); Sent("x-Jon-Pike", "a hidden flag doesn't stop it")
Answer()
Invite(SECRET); Invite(nil); Key(); Sent(nil, "an invite with no readable name")

-- Not looked up either: someone on your friends list.
clock = 2610; friendGuids["Player-1-0A"] = true
Whisper("Ria Lund", nil, "Player-1-0A"); Key(); Sent(nil, "a whisper from a friend")
Invite("Ria Lund", "Player-1-0A"); Key(); Sent(nil, "an invite from a friend")
auto.onEvent(auto, "PARTY_INVITE_REQUEST", "Ria Lund", false, false, true, true, false, "Player-1-0A")
Key(); Sent(nil, "an invite that carries the GUID one place earlier")
pendingInvite, inviteNames.ghi, inviteGuids.ghi = "ghi", "Ria Lund", "Player-1-0A"
auto.onEvent(auto, "GROUP_INVITE_CONFIRMATION"); Key(); Sent(nil, "a request to join from a friend")
pendingInvite = nil
bnetGuids["Player-1-0B"] = true
Whisper("Sol Bright", nil, "Player-1-0B"); Key(); Sent(nil, "a character of a Battle.net friend")
friendNames = { "Old Pal", "Tam Oake-CamWoWUS1Realm2PvP" }
Whisper("Tam Oake"); Key(); Sent(nil, "a friend found by name, with no GUID")
Whisper("Tam Oake", nil, SECRET); Invite("Tam Oake", SECRET); Key(); Sent(nil, "or with a hidden GUID")
slash("debug"); printed = {}; Whisper("Tam Oake")
Eq(Said("skipped x%-Tam%-Oake %(whisper%)"), true, "debug says why nothing was queued")
slash("debug")
Whisper("Uma Reel", nil, SECRET); Key(); Sent("x-Uma-Reel", "a hidden GUID doesn't stop a stranger's lookup")
Answer()
clock = 2620; friendGuids["Player-1-0A"] = nil
Whisper("Ria Lund", nil, "Player-1-0A"); Key(); Sent("x-Ria-Lund", "no longer a friend: looked up on the next whisper")
Answer()
clock = 2630; friendNames = {}
Whisper("Tam Oake", nil, "Player-1-0C"); Key(); Sent("x-Tam-Oake", "a stranger with a GUID is looked up")
Answer()

-- Nor a reply from someone you whispered first. Their invite still is.
local function WhisperTo(name) auto.onEvent(auto, "CHAT_MSG_WHISPER_INFORM", "hi", name, "", "", "", "", 0, 0, "", 0, 2, "Player-1-0D") end
clock = 2640
WhisperTo("Wyn Ash"); Key(); Sent(nil, "your own whisper sends nothing")
Whisper("Wyn Ash"); Key(); Sent(nil, "a reply to your whisper")
Whisper("Wyn Ash-CamWoWUS1Realm2PvP"); Key(); Sent(nil, "a later reply, with a realm")
slash("debug"); printed = {}; Whisper("Wyn Ash")
Eq(Said("skipped x%-Wyn%-Ash %(whisper%): you whispered them first"), true, "debug says it was a reply")
slash("debug")
WhisperTo(SECRET); WhisperTo(nil)
Whisper("Xan Moor"); Key(); Sent("x-Xan-Moor", "a whisper to a hidden name stops nobody's lookup")
Answer(); WhisperTo("Xan Moor")
clock = 2650; Invite("Wyn Ash"); Key(); Sent("x-Wyn-Ash", "an invite from someone you whispered is looked up")
Answer()

-- A burst keeps the newest few.
clock = 2700
for i = 1, 7 do Whisper("Spam Bot" .. string.char(64 + i)) end
Key(); Sent("x-Spam-BotC", "the oldest of a burst are dropped")
Answer()

-- Each kind of automatic search has its own setting.
local function Set(key, value) WhoDisDB = WhoDisDB or {}; WhoDisDB[key] = value end
clock = 2830; Key(); Sent(nil, "the rest of the burst got too old")
Set("whisper", false)
Whisper("Kit Lowe"); Key(); Sent(nil, "whispers off")
Invite("Kit Lowe"); Key(); Sent("x-Kit-Lowe", "invites still on")
Answer(); Set("whisper", nil); Set("invite", false)
clock = 2836; Invite("Lou Hale"); Key(); Sent(nil, "invites off")
Whisper("Lou Hale"); Key(); Sent("x-Lou-Hale", "whispers back on")
Answer(); Set("invite", nil); Set("request", false)
clock = 2842; pendingInvite, inviteNames.def = "def", "Mia Cole"
auto.onEvent(auto, "GROUP_INVITE_CONFIRMATION"); Key(); Sent(nil, "requests off")
Set("request", nil)
auto.onEvent(auto, "GROUP_INVITE_CONFIRMATION"); Key(); Sent("x-Mia-Cole", "requests back on")
Answer(); pendingInvite = nil

-- The menu entry has one too.
Set("menu", false); Hidden("FRIEND", { name = "Anna Vale" }, "menu entry off")
Set("menu", nil); Sends("FRIEND", { name = "Anna Vale" }, "x-Anna-Vale", "menu entry back on")
sent = {}

-- /whodis test queues the target, or you, even when a whisper wouldn't.
clock = 2850; units.target = { "Anna", "Vale" }
printed = {}; slash("test"); Eq(Said("queued x%-Anna%-Vale"), true, "test says what it queued")
Sent(nil, "test sends nothing by itself"); Key(); Sent("x-Anna-Vale", "test goes out on a key press")
Answer(); units.target = nil
clock = 2860; slash("test"); Key(); Sent("x-Dana-Reed", "test falls back to you")
Answer()
clock = 2870; units.target, friendNames = { "Anna", "Vale" }, { "Anna Vale" }
slash("test"); Key(); Sent("x-Anna-Vale", "test queues a friend too")
Answer(); units.target = nil

-- Debug names what was queued.
slash("debug"); printed = {}; clock = 2900; Whisper("Lia Voss")
Eq(Said("queued x%-Lia%-Voss %(whisper%)"), true, "debug logs a queued search")
slash("debug")

-- The window: Who lines are read from what the chat windows are given.
auto.onEvent(auto, "PLAYER_LOGIN"); auto.onEvent(auto, "PLAYER_LOGIN")
Eq(chatHooks, 2, "each chat window is hooked once")
local function Line(name, rest) return ("|Hplayer:%s|h[%s]|h: %s"):format(name, name, rest) end
local function Search(filter) C_FriendList.SendWho(filter, 2); sent = {} end
local function Popup() return named.WhoDisPopup end
local function Rows() return Popup().text:GetText() end
local ANNA = Line("Anna Vale", "Level 20 Human Warrior <Dawn Guard> - Elwynn Forest")
local BEA = Line("Bea Marsh", "Level 31 Dwarf Priest - Loch Modan")

clock = 3000
ChatFrame1:AddMessage(ANNA); Eq(Popup(), nil, "a Who line long after any search is left alone")
Search("x-Anna-Vale"); clock = 3001
ChatFrame1:AddMessage("|Hplayer:Anna Vale:77:WHISPER:ANNA VALE|h[Anna Vale]|h: Level 20 is slow"); Eq(Popup(), nil, "a chat line isn't an answer")
ChatFrame1:AddMessage("|Hplayer:Anna Vale|h[Anna Vale]|h has come online."); Eq(Popup(), nil, "nor another line with a bare link")
ChatFrame1:AddMessage("Some |Hplayer:Anna Vale|h[Anna Vale]|h: text"); Eq(Popup(), nil, "nor a link after other text")
ChatFrame1:AddMessage(SECRET); Eq(Popup(), nil, "a hidden line is skipped")
ChatFrame1:AddMessage(ANNA)
Eq(Popup() and Popup():IsShown(), true, "a Who line opens the window")
Eq(Rows(), ANNA, "with that line")
Eq(#ChatFrame1.lines, 6, "chat keeps every line")
Eq(Popup().points[1][1], "TOP", "default place"); Eq(Popup().points[1][2], UIParent, "measured from the UI")
ChatFrame2:AddMessage(ANNA); auto.onEvent(auto, "CHAT_MSG_SYSTEM", ANNA)
Eq(Rows(), ANNA, "the same line from another window or the event isn't repeated")
ChatFrame1:AddMessage("|cffffff00[12:34:56] " .. BEA .. "|r")
Eq(Rows(), ANNA .. "\n" .. BEA, "a second line is added, without its color and timestamp")
ChatFrame1:AddMessage(ANNA); Eq(Rows(), BEA .. "\n" .. ANNA, "a repeated line moves to the end")

-- A click anywhere closes it.
Popup().scripts.OnClick(Popup(), "LeftButton")
Eq(Popup():IsShown(), false, "a click closes it")
ChatFrame1:AddMessage(BEA); Eq(Rows(), BEA, "and it starts empty next time")

-- It closes by itself after the timeout.
clock = 3010.9; Popup().scripts.OnUpdate(Popup(), 0.1); Eq(Popup():IsShown(), true, "still open before the timeout")
clock = 3011; Popup().scripts.OnUpdate(Popup(), 0.1); Eq(Popup():IsShown(), false, "closed after 10 seconds")
Set("timeout", 3); Search("x-Bea-Marsh"); ChatFrame1:AddMessage(BEA)
clock = 3013.9; Popup().scripts.OnUpdate(Popup(), 0.1); Eq(Popup():IsShown(), true, "a new line restarts the timeout")
clock = 3014; Popup().scripts.OnUpdate(Popup(), 0.1); Eq(Popup():IsShown(), false, "closed after the set timeout")
Set("timeout", 0); Search("x-Bea-Marsh"); ChatFrame1:AddMessage(BEA)
clock = 3500; Popup().scripts.OnUpdate(Popup(), 0.1); Eq(Popup():IsShown(), true, "timeout 0 stays until clicked")
Popup().scripts.OnClick(Popup(), "RightButton"); Eq(Popup():IsShown(), false, "any button closes it")
Set("timeout", nil)

-- Only the newest few lines are kept.
clock = 3600; Search("n-spam")
for i = 1, 8 do ChatFrame1:AddMessage(Line("Spam Bot" .. string.char(64 + i), "Level 1 Human Rogue - Stormwind City")) end
Eq(select(2, Rows():gsub("\n", "")), 5, "six lines at most")
Eq(Rows():find("Spam BotB", 1, true), nil, "the oldest are dropped")
Eq(Popup().height, 6 * 12 + 44, "the window is as tall as its lines")

-- A drag moves it and the place is saved; the release doesn't close it.
Popup().dropAt = { "BOTTOMLEFT", nil, "BOTTOMLEFT", 300, 400 }
Popup().scripts.OnDragStart(Popup(), "LeftButton"); Eq(Popup().moving, true, "a drag moves it")
clock = 3700; Popup().scripts.OnUpdate(Popup(), 0.1); Eq(Popup():IsShown(), true, "no timeout in the middle of a drag")
Popup().scripts.OnDragStop(Popup())
Eq(table.concat(WhoDisDB.point, ","), "BOTTOMLEFT,BOTTOMLEFT,300,400", "the place is saved")
Popup().scripts.OnClick(Popup(), "LeftButton"); Eq(Popup():IsShown(), true, "the release of a drag doesn't close it")
clock = 3701; Popup().scripts.OnClick(Popup(), "LeftButton"); Eq(Popup():IsShown(), false, "a later click does")

-- Nobody found.
clock = 3800; Search("x-Zed-Quill"); ChatFrame1:AddMessage("0 |4player:players; total")
Eq(Rows(), "Zed Quill: 0 |4player:players; total", "nobody found, with who was asked for")
Popup().scripts.OnClick(Popup(), "LeftButton")
clock = 3810; Search("n-zed"); auto.onEvent(auto, "CHAT_MSG_SYSTEM", "|cffffff000 players total|r")
Eq(Rows(), "n-zed: 0 players total", "a typed search as typed, and the plain English line")
Popup().scripts.OnClick(Popup(), "LeftButton")
clock = 3820; Search("x-Anna-Vale"); ChatFrame1:AddMessage("1 |4player:players; total")
Eq(Popup():IsShown(), false, "a count that isn't zero adds nothing")

-- An answer read from chat settles a queued search, so it isn't sent again.
clock = 3900; Whisper("Nia Bell"); Key(); Sent("x-Nia-Bell", "queued search sent")
ChatFrame1:AddMessage(Line("Nia Bell", "Level 12 Gnome Mage - Dun Morogh"))
clock = 3906; Key(); Sent(nil, "answered by its chat line")
Popup().scripts.OnClick(Popup(), "LeftButton")
clock = 3910; Whisper("Oto Kerr"); Key(); Sent("x-Oto-Kerr", "another queued search")
ChatFrame1:AddMessage("0 |4player:players; total")
clock = 3916; Key(); Sent(nil, "answered by a count of zero")
Popup().scripts.OnClick(Popup(), "LeftButton")

-- A friend you search for yourself still gets a menu entry and the window.
Sends("FRIEND", { name = "Anna Vale" }, "x-Anna-Vale", "Who on a friend's menu")
clock = 3950; Search("x-Anna-Vale"); ChatFrame1:AddMessage(ANNA)
Eq(Popup():IsShown(), true, "your own search for a friend shows the window")
Popup().scripts.OnClick(Popup(), "LeftButton"); friendNames = {}

-- The window can be turned off.
Set("popup", false); clock = 4000; Search("x-Anna-Vale"); ChatFrame1:AddMessage(ANNA)
Eq(Popup():IsShown(), false, "no window while it's off")
Set("popup", nil)

-- The settings window.
local function Settings() return named.WhoDisSettings end
slash(""); Eq(Settings() and Settings():IsShown(), true, "/whodis opens the settings")
for _, key in ipairs({ "menu", "whisper", "invite", "request", "popup" }) do
    Eq(Settings().checks[key].checked, true, key .. " starts checked")
end
Eq(Settings().seconds:GetText(), "10", "the timeout box shows the default")
local function Tick(key, on) local box = Settings().checks[key]; box.checked = on; box.scripts.OnClick(box) end
Tick("whisper", false); Eq(WhoDisDB.whisper, false, "unchecking saves")
clock = 4100; Whisper("Pru Dale"); Key(); Sent(nil, "and takes effect")
Tick("whisper", true); Eq(WhoDisDB.whisper, true, "checking saves")
Tick("menu", false); Hidden("FRIEND", { name = "Anna Vale" }, "menu unchecked"); Tick("menu", true)
local box = Settings().seconds
box:SetText("25"); box.scripts.OnEnterPressed(box); Eq(WhoDisDB.timeout, 25, "the timeout is saved")
box:SetText("999"); box.scripts.OnEditFocusLost(box); Eq(WhoDisDB.timeout, 600, "capped")
Eq(box:GetText(), "600", "and the box shows the cap")
box:SetText(""); box.scripts.OnEditFocusLost(box); Eq(WhoDisDB.timeout, 10, "empty goes back to the default")
box:SetText("77"); box.scripts.OnEscapePressed(box); Eq(box:GetText(), "10", "Escape puts the saved value back")
box:SetText("0"); box.scripts.OnEnterPressed(box); Eq(WhoDisDB.timeout, 0, "zero is allowed")
Set("timeout", nil)

Settings().show.scripts.OnClick(Settings().show)
Eq(Popup():IsShown(), true, "Show the window opens it")
Eq(Rows():find("Drag", 1, true) ~= nil, true, "with a hint")
clock = 9000; Popup().scripts.OnUpdate(Popup(), 0.1); Eq(Popup():IsShown(), true, "the sample has no timeout")
Eq(Popup().points[1][2], nil, "it's where it was dropped, measured from the screen")
Eq(Popup().points[1][4], 300, "at the saved offset")
Settings().reset.scripts.OnClick(Settings().reset)
Eq(WhoDisDB.point, nil, "Reset forgets the place")
Eq(Popup().points[1][1], "TOP", "and puts it back"); Eq(#Popup().points, 1, "with one anchor")
Tick("popup", false); Eq(Popup():IsShown(), false, "unchecking the window closes it"); Tick("popup", true)
Tick("whisper", false); slash(""); Eq(Settings():IsShown(), false, "/whodis again closes the settings")
slash(""); Eq(Settings().checks.whisper.checked, false, "reopened, it shows what was saved")
Eq(Settings().checks.invite.checked, true, "and the rest as they were")
Set("whisper", nil); slash("")

-- A saved place is used by the next session's window.
Set("point", { "TOPRIGHT", "TOPRIGHT", -50, -60 })

-- Loaded in combat: no key frame until the game lets it pass keys on.
menus, frames, worldClicks, inCombat = {}, {}, {}, true
assert(loadfile(path))("WhoDis")
Eq(#frames, 1, "in combat: no key frame yet")
Eq(#worldClicks, 0, "in combat: no world hook yet")
Eq(frames[1].events.PLAYER_REGEN_ENABLED, true, "waits for combat to end")
inCombat = false
frames[1].onEvent(frames[1], "PLAYER_REGEN_ENABLED")
Eq(#frames, 2, "after combat: key frame")
Eq(type(frames[2].scripts.OnKeyDown), "function", "after combat: takes keys")
Eq(#worldClicks, 1, "after combat: world hook")
Eq(frames[1].events.PLAYER_REGEN_ENABLED, nil, "stops waiting")
frames[1].onEvent(frames[1], "CHAT_MSG_WHISPER", "hi", "Moe Finch", "", "", "", "")
sent = {}; frames[2].scripts.OnKeyDown(frames[2], "W"); Sent("x-Moe-Finch", "works after a combat load")
named = {}; ChatFrame1, ChatFrame2 = ChatWindow(), ChatWindow()
frames[1].onEvent(frames[1], "PLAYER_LOGIN"); ChatFrame2:AddMessage(ANNA)
Eq(table.concat(Popup().points[1], ",", 3, 5), "TOPRIGHT,-50,-60", "a new session opens it at the saved place")
Eq(Popup().points[1][2], nil, "measured from the screen")
WhoDisDB = nil

-- The game refuses to let the frame pass keys on: it must not take any.
menus, frames, worldClicks = {}, {}, {}
local realCreate = CreateFrame
CreateFrame = function() local fr = realCreate(); fr.SetPropagateKeyboardInput = function() end; return fr end
assert(loadfile(path))("WhoDis")
Eq(frames[2].scripts.OnKeyDown, nil, "no key script on a frame that would swallow keys")
Eq(frames[2].keyboard, nil, "and no keyboard")
Eq(#worldClicks, 1, "world clicks still work")

io.write(n, " checks passed\n")
