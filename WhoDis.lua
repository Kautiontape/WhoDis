-- WHO DIS?! (a /who assistant)
--
-- It looks up the sender of a first whisper, a group invite or a request to
-- join your group, unless they're on your friends list or the whisper answers
-- one of yours, and copies the answer to any /who from chat into a small window. It also adds a "Who" entry to the
-- right-click menu of a player's portrait or name, in chat and in the roster
-- lists. Every search is the same exact-name /who the game sends when you
-- shift-click a name.
--
-- Menu entries are added with Blizzard's Menu.ModifyMenu, so no menu is
-- replaced. A search is only ever sent from a click or a key press: the game
-- drops a SendWho that an addon starts on its own. So an automatic search
-- waits for your next key press or click.
--
-- /whodis opens the settings. /whodis test queues a search for your target,
-- /whodis check shows the search it would send, /whodis debug logs each
-- step of a search to chat.

local issecretvalue = issecretvalue or function() return false end

local RESULT_WINDOW = 10      -- seconds after a search that chat lines are read as its answer

local debugOn = false
local lastSent = -math.huge   -- GetTime() of the last search, ours or anyone's
local lastFilter              -- what that search asked for

local function Chat(msg)
    print("|cff0cd29fWHO DIS?!|r " .. msg)
end

local function Show(v)
    if issecretvalue(v) then return "(hidden by the game)" end
    return (tostring(v):gsub("|", "||"))   -- as text, so links and colors stay readable
end

-------------------------------------------------------------------------------
--  Settings, saved in WhoDisDB. Only a value that was changed is stored.
-------------------------------------------------------------------------------
local DEFAULTS = {
    menu = true,       -- Who on right-click menus
    whisper = true,    -- look up the sender of a first whisper
    invite = true,     -- ... of a group invite
    request = true,    -- ... of a request to join your group
    popup = true,      -- copy Who answers into the window
    timeout = 10,      -- seconds the window stays; 0: until it's clicked
}
local MAX_TIMEOUT = 600

local function Opt(key)
    local value = WhoDisDB and WhoDisDB[key]
    if value == nil then return DEFAULTS[key] end
    return value
end

local function SetOpt(key, value)
    WhoDisDB = WhoDisDB or {}
    WhoDisDB[key] = value
end

-------------------------------------------------------------------------------
--  The search
-------------------------------------------------------------------------------

-- The exact-name filter, "x-First-Surname". Menus give a name in two parts (a
-- portrait), or whole ("First Surname", sometimes with "-Realm" in the guild
-- list). Forever names are unique across the region, so a realm is dropped.
-- nil for a name the game hides from addons (a secret value): it can't be read,
-- and passing it to SendWho from here would be an error.
local function ExactFilter(name, surname)
    if issecretvalue(name) or issecretvalue(surname) then return end
    if type(name) ~= "string" then return end
    if type(surname) == "string" then name = name .. " " .. surname end
    name = name:gsub("%-[^%s%-]*%d[^%s%-]*$", "")   -- "-CamWoWUS1Realm2PvP": only realms have digits
    local first, last = name:match("^([^%s%-]+)[%s%-]*([^%s%-]*)")
    if not first then return end
    return WHO_TAG_EXACT .. C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator(
        NameUtil.GetFullNameWithoutRealm(first, last))
end

-- Looked up on every click, so another addon's wrapper (OlympusMute) still runs.
local function Search(filter)
    C_FriendList.SendWho(filter, Enum.SocialWhoOrigin.Chat)
end

hooksecurefunc(C_FriendList, "SendWho", function(filter, origin)
    lastSent = GetTime()
    lastFilter = not issecretvalue(filter) and type(filter) == "string" and filter or nil
    if debugOn then Chat(("search sent: %s (origin %s)"):format(Show(filter), Show(origin))) end
end)

-------------------------------------------------------------------------------
--  The menus
-------------------------------------------------------------------------------
local MENUS = {
    "PLAYER", "PARTY", "RAID_PLAYER", "RAID", "FOCUS",      -- portraits and group frames
    "FRIEND",                                               -- chat names, friends list, Who list
    "COMMUNITIES_GUILD_MEMBER", "COMMUNITIES_WOW_MEMBER",   -- guild and community rosters
    "CHAT_ROSTER", "RECENT_ALLY",
}

local function AddWho(_, root, data)
    if not Opt("menu") or type(data) ~= "table" then return end
    local unit = data.unit
    if issecretvalue(unit) or (unit and not UnitIsPlayer(unit)) then return end
    local filter = ExactFilter(data.name, data.surname)
    if not filter then return end
    root:CreateDivider()
    root:CreateButton(WHO or "Who", Search, filter)
end

for _, which in ipairs(MENUS) do
    Menu.ModifyMenu("MENU_UNIT_" .. which, AddWho)
end

-------------------------------------------------------------------------------
--  The window: Who answers, newest last. A click anywhere on it closes it, a
--  drag moves it, and it closes by itself after the timeout.
-------------------------------------------------------------------------------
local MAX_ROWS = 6
local POPUP_WIDTH = 440
local BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil

local popup
local rows = {}

local function HidePopup()
    rows = {}
    if popup then popup:Hide() end
end

-- A saved place is where a drag left it, measured from the screen. The default
-- is measured from the UI, which can be smaller than the screen.
local function PlacePopup()
    if not popup then return end
    popup:ClearAllPoints()
    local at = WhoDisDB and WhoDisDB.point
    if at then
        popup:SetPoint(at[1], nil, at[2], at[3], at[4])
    else
        popup:SetPoint("TOP", UIParent, "TOP", 0, -180)
    end
end

local function BuildPopup()
    local f = CreateFrame("Button", "WhoDisPopup", UIParent, BACKDROP)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 } })
        f:SetBackdropColor(0, 0, 0, 0.9)
    end
    f:SetWidth(POPUP_WIDTH)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForClicks("AnyUp")
    f:RegisterForDrag("LeftButton")

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetText("WHO DIS?!")
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
    f.text:SetWidth(POPUP_WIDTH - 24)
    f.text:SetJustifyH("LEFT")
    f.text:SetSpacing(3)

    -- The release that ends a drag must not also close the window.
    f:SetScript("OnDragStart", function(self)
        self.dragging = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.dragging, self.droppedAt = nil, GetTime()
        local point, _, relativePoint, x, y = self:GetPoint(1)
        SetOpt("point", { point, relativePoint, x, y })
    end)
    f:SetScript("OnClick", function(self)
        if self.dragging or (self.droppedAt and GetTime() - self.droppedAt < 0.2) then return end
        HidePopup()
    end)
    f:SetScript("OnUpdate", function(self)
        if self.expires and not self.dragging and GetTime() >= self.expires then HidePopup() end
    end)
    return f
end

-- `stay`: no timeout, for the sample the settings show.
local function ShowPopup(stay)
    if not popup then
        popup = BuildPopup()
        PlacePopup()
    end
    popup.text:SetText(table.concat(rows, "\n"))
    popup:SetHeight(popup.text:GetStringHeight() + 44)
    local timeout = Opt("timeout")
    popup.expires = not stay and timeout > 0 and GetTime() + timeout or nil
    popup:Show()
end

-- The same line again (the game can list one player twice, and every chat
-- window that shows system lines gets its own copy) moves to the end.
local function AddRow(text)
    if not Opt("popup") then return end
    for i, row in ipairs(rows) do
        if row == text then table.remove(rows, i) break end
    end
    rows[#rows + 1] = text
    if #rows > MAX_ROWS then table.remove(rows, 1) end
    ShowPopup()
end

local function SamplePopup()
    rows = { "Drag this window to move it.", "Click it to close it." }
    ShowPopup(true)
end

-------------------------------------------------------------------------------
--  Automatic searches. An event can't send one (see the top of the file), so
--  it waits in a queue and goes out on the next key press or click in the
--  world, usually within a second while you play.
-------------------------------------------------------------------------------
local GAP = 5          -- seconds between two searches: the server refuses one that comes too soon
local TRIES = 2        -- sends per search; the second is for one the server refused
local KEEP = 120       -- seconds a search may wait for a key press or click
local RECENT = 300     -- an invite looks its sender up again after this many seconds
local MAX_QUEUE = 5    -- a burst of whispers from strangers keeps only the newest

local queue = {}       -- { filter, at, tries, sent }, oldest first
local asked = {}       -- filter -> GetTime() of its last automatic search
local written = {}     -- filter -> true once you've whispered that player this session

local function Enqueue(filter, why)
    queue[#queue + 1] = { filter = filter, at = GetTime(), tries = 0 }
    if #queue > MAX_QUEUE then table.remove(queue, 1) end
    if debugOn then Chat(("queued %s (%s): it goes out on your next key press or click"):format(Show(filter), why)) end
end

-- Someone on your friends list needs no lookup: a friend, or a character of a
-- Battle.net friend. Found by the GUID the event gave, when it's readable, and
-- by name in the friends list either way.
local function Plain(v)
    if not issecretvalue(v) then return v end
end

local function IsFriend(filter, guid)
    if Plain(guid) and type(guid) == "string" and guid ~= "" then
        if Plain(C_FriendList.IsFriend(guid)) or Plain(C_BattleNet.GetGameAccountInfoByGUID(guid)) then
            return true
        end
    end
    for i = 1, C_FriendList.GetNumFriends() or 0 do
        local info = C_FriendList.GetFriendInfoByIndex(i)
        if info and ExactFilter(info.name) == filter then return true end
    end
    return false
end

-- `key`: the setting that turns this kind of search on. `again`: look the
-- player up even when it was done earlier this session, unless that was in the
-- last RECENT seconds.
local function Queue(name, guid, key, why, again)
    if not Opt(key) then return end
    local filter = ExactFilter(name)
    if not filter or filter == ExactFilter(UnitNameUnmodified("player")) then return end
    if IsFriend(filter, guid) then
        if debugOn then Chat(("skipped %s (%s): on your friends list"):format(Show(filter), why)) end
        return
    end
    -- A whisper from someone you wrote to first is a reply, not a stranger.
    if key == "whisper" and written[filter] then
        if debugOn then Chat(("skipped %s (%s): you whispered them first"):format(Show(filter), why)) end
        return
    end
    local now, before = GetTime(), asked[filter]
    if before and not (again and now - before >= RECENT) then return end
    asked[filter] = now
    Enqueue(filter, why)
end

-- Runs on every key press and every click in the world.
local function Pump()
    local job = queue[1]
    if not job then return end
    local now = GetTime()
    while job and (job.tries >= TRIES or now - job.at > KEEP) do
        table.remove(queue, 1)
        job = queue[1]
    end
    if not job or now - lastSent < GAP then return end
    job.tries, job.sent = job.tries + 1, now
    Search(job.filter)
end

local function Answered()
    if queue[1] and queue[1].sent then table.remove(queue, 1) end
end

-------------------------------------------------------------------------------
--  Reading the answer. A short answer is printed to chat, on this client
--  without a chat event for the player lines, so every line added to a chat
--  window in the seconds after a search is looked at:
--    |Hplayer:First Surname|h[First Surname]|h: Level 20 Human Warrior <Guild> - Zone
--    0 players total
--  A longer answer opens the game's own Who list and isn't copied.
-------------------------------------------------------------------------------
local TOTAL = "^" .. (WHO_NUM_RESULTS or "%d players total"):gsub("%p", "%%%0"):gsub("%%%%d", "(%%d+)") .. "$"

-- "x-First-Surname" as "First Surname"; any other search as it was typed.
local function Asked()
    if not lastFilter then return "?" end
    if lastFilter:sub(1, #WHO_TAG_EXACT) ~= WHO_TAG_EXACT then return lastFilter end
    return (lastFilter:sub(#WHO_TAG_EXACT + 1):gsub("%-", " "))
end

local function OnChatLine(msg)
    if GetTime() - lastSent > RESULT_WINDOW then return end
    if issecretvalue(msg) or type(msg) ~= "string" then return end
    local at = msg:find("|Hplayer:", 1, true)
    if at then
        -- Only a color code and a timestamp may come before the name.
        local before = msg:sub(1, at - 1):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if #before > 16 or before:find("[^%d:%.%s%[%]APMapm]") then return end
        -- A Who line has a bare link. A chat line's link carries ":lineID:CHANNEL".
        local line = msg:match("^|Hplayer:[^:|]+|h%[[^%]]*%]|h: .+", at)
        if not line then return end
        if debugOn then Chat("answer read from chat") end
        Answered()
        AddRow((line:gsub("|r$", "")))
    else
        local body = msg:gsub("^|c%x%x%x%x%x%x%x%x", ""):gsub("|r$", "")
        local total = body:match(TOTAL) or body:match("^(%d+) players? total$")
        if not total then return end
        Answered()
        if total == "0" then AddRow(Asked() .. ": " .. body) end
    end
end

local hooked = {}
local function HookChatFrames()
    local list = {}
    for _, frame in ipairs(type(CHAT_FRAMES) == "table" and CHAT_FRAMES or {}) do
        list[#list + 1] = type(frame) == "string" and _G[frame] or frame
    end
    if #list == 0 then
        for i = 1, NUM_CHAT_WINDOWS or 10 do list[#list + 1] = _G["ChatFrame" .. i] end
    end
    for _, frame in ipairs(list) do
        if type(frame) == "table" and frame.AddMessage and not hooked[frame] then
            hooked[frame] = true
            hooksecurefunc(frame, "AddMessage", function(_, msg) OnChatLine(msg) end)
        end
    end
end

-------------------------------------------------------------------------------
--  Events, and the key presses and clicks that send a queued search
-------------------------------------------------------------------------------
local function OnEvent(self, event, ...)
    if event == "CHAT_MSG_WHISPER" then
        local _, sender, _, _, _, flag = ...
        if not issecretvalue(flag) and (flag == "GM" or flag == "DEV") then return end
        Queue(sender, (select(12, ...)), "whisper", "whisper")
    elseif event == "CHAT_MSG_WHISPER_INFORM" then
        local _, target = ...
        local filter = ExactFilter(target)
        if filter then written[filter] = true end
    elseif event == "PARTY_INVITE_REQUEST" then
        -- The inviter's GUID is the 8th value, or the 7th without isCrossShard.
        local guid = select(8, ...)
        if type(guid) ~= "string" then guid = select(7, ...) end
        Queue((...), guid, "invite", "group invite", true)
    elseif event == "GROUP_INVITE_CONFIRMATION" then
        local invite = GetNextPendingInviteConfirmation()
        if invite then
            local _, name, guid = GetInviteConfirmationInfo(invite)
            Queue(name, guid, "request", "request to join", true)
        end
    elseif event == "CHAT_MSG_SYSTEM" then
        OnChatLine((...))
    elseif event == "WHO_LIST_UPDATE" then
        Answered()
    elseif event == "PLAYER_LOGIN" then
        HookChatFrames()
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent(event)
        self.Listen()
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", OnEvent)
for _, event in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "PARTY_INVITE_REQUEST",
        "GROUP_INVITE_CONFIRMATION", "CHAT_MSG_SYSTEM", "WHO_LIST_UPDATE", "PLAYER_LOGIN" }) do
    events:RegisterEvent(event)
end

-- A frame that takes key presses swallows them unless it passes them on, and
-- the game refuses that setting in combat. So it's set first, and the frame
-- only starts taking keys once the game confirms it.
function events.Listen()
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local keys = CreateFrame("Frame")
    keys:SetPropagateKeyboardInput(true)
    if keys:GetPropagateKeyboardInput() then
        keys:EnableKeyboard(true)
        keys:SetScript("OnKeyDown", Pump)
    end
    WorldFrame:HookScript("OnMouseDown", Pump)
end
events.Listen()

-------------------------------------------------------------------------------
--  The settings window, opened by /whodis
-------------------------------------------------------------------------------
local CHECKS = {
    { "menu", "Who on right-click menus" },
    { "whisper", "Look up a player who whispers you for the first time" },
    { "invite", "Look up a player who invites you to a group" },
    { "request", "Look up a player who asks to join your group" },
    { "popup", "Show Who answers in a window" },
}

local settings

local function Label(parent, font, text)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
    label:SetText(text)
    return label
end

local function BuildSettings()
    local f = CreateFrame("Frame", "WhoDisSettings", UIParent, BACKDROP)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 8, right = 8, top = 8, bottom = 8 } })
    end
    f:SetSize(430, 290)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    CreateFrame("Button", nil, f, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -4, -4)
    Label(f, "GameFontNormal", "WHO DIS?!  |cff808080(a /who assistant)|r"):SetPoint("TOP", 0, -16)

    f.checks = {}
    for i, check in ipairs(CHECKS) do
        local key, text = check[1], check[2]
        local box = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        box:SetPoint("TOPLEFT", 18, -12 - i * 28)
        local label = box.Text or box.text or box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:ClearAllPoints()
        label:SetPoint("LEFT", box, "RIGHT", 2, 1)
        label:SetText(text)
        box:SetScript("OnClick", function(self)
            SetOpt(key, self:GetChecked() and true or false)
            if key == "popup" and not Opt("popup") then HidePopup() end
        end)
        f.checks[key] = box
    end

    local y = -12 - (#CHECKS + 1) * 28 - 6
    local before = Label(f, "GameFontHighlight", "Close the window after")
    before:SetPoint("TOPLEFT", 26, y)
    local seconds = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    seconds:SetSize(36, 20)
    seconds:SetPoint("LEFT", before, "RIGHT", 10, 0)
    seconds:SetAutoFocus(false)
    seconds:SetNumeric(true)
    seconds:SetMaxLetters(3)
    Label(f, "GameFontHighlight", "seconds (0: only when clicked)"):SetPoint("LEFT", seconds, "RIGHT", 6, 0)
    local function Save(self)
        local n = math.min(tonumber(self:GetText()) or DEFAULTS.timeout, MAX_TIMEOUT)
        SetOpt("timeout", n)
        self:SetText(tostring(n))
    end
    seconds:SetScript("OnEnterPressed", function(self) Save(self); self:ClearFocus() end)
    seconds:SetScript("OnEditFocusLost", Save)
    seconds:SetScript("OnEscapePressed", function(self) self:SetText(tostring(Opt("timeout"))); self:ClearFocus() end)
    f.seconds = seconds

    f.show = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.show:SetSize(150, 22)
    f.show:SetPoint("TOPLEFT", 22, y - 34)
    f.show:SetText("Show the window")
    f.show:SetScript("OnClick", SamplePopup)
    f.reset = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.reset:SetSize(150, 22)
    f.reset:SetPoint("LEFT", f.show, "RIGHT", 8, 0)
    f.reset:SetText("Reset its position")
    f.reset:SetScript("OnClick", function()
        SetOpt("point", nil)
        PlacePopup()
        SamplePopup()
    end)
    Label(f, "GameFontDisableSmall", "Drag the window to move it. Click it to close it.")
        :SetPoint("TOPLEFT", f.show, "BOTTOMLEFT", 4, -8)

    f:SetScript("OnShow", function(self)
        for key, box in pairs(self.checks) do box:SetChecked(Opt(key)) end
        self.seconds:SetText(tostring(Opt("timeout")))
    end)
    f:Hide()   -- a new frame starts shown; hidden first so that showing it fills it in
    return f
end

local function ToggleSettings()
    settings = settings or BuildSettings()
    if settings:IsShown() then settings:Hide() else settings:Show() end
end

-------------------------------------------------------------------------------
--  /whodis debug: log each step of a search, ours or the game's shift-click.
--  Its own events and hooks wait until it's first turned on.
-------------------------------------------------------------------------------
local debugFrame

local function YesNo(v) return v and "yes" or "no" end

local function OnLinkClick(link, _, button)
    if not debugOn then return end
    if not issecretvalue(link) and not (type(link) == "string" and link:find("^player")) then return end
    Chat(("clicked %s with %s: link modifier %s, shift %s, chat box active %s"):format(
        Show(link), Show(button), YesNo(IsModifiedClick("CHATLINK")), YesNo(IsShiftKeyDown()),
        YesNo(ChatFrameUtil.GetActiveWindow())))
end

local function OnMenuTag(_, tag)
    if debugOn then Chat("menu opened: " .. Show(tag)) end
end

local function OnDebugEvent(_, event, arg1, arg2)
    if event == "WHO_LIST_UPDATE" then
        local shown, total = C_FriendList.GetNumWhoResults()
        Chat(("WHO_LIST_UPDATE: %s shown, %s total"):format(Show(shown), Show(total)))
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if type(arg2) == "string" and not issecretvalue(arg2) and arg2:find("SendWho", 1, true) then
            Chat(("%s: %s called %s"):format(event, Show(arg1), arg2))
        end
    elseif GetTime() - lastSent <= RESULT_WINDOW then
        Chat(("%s: %s"):format(event, Show(event == "UI_ERROR_MESSAGE" and arg2 or arg1)))
    end
end

local function SetDebug(on)
    debugOn = on
    if on and not debugFrame then
        debugFrame = CreateFrame("Frame")
        debugFrame:SetScript("OnEvent", OnDebugEvent)
        hooksecurefunc("SetItemRef", OnLinkClick)
        EventRegistry:RegisterCallback("Menu.OpenMenuTag", OnMenuTag, debugFrame)
    end
    if on then
        for _, event in ipairs({ "WHO_LIST_UPDATE", "CHAT_MSG_SYSTEM", "UI_ERROR_MESSAGE",
                "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
            debugFrame:RegisterEvent(event)
        end
    elseif debugFrame then
        debugFrame:UnregisterAllEvents()
    end
    Chat("debug " .. (on and "on. Shift-click a name in chat, then use the Who entry on one." or "off."))
end

-------------------------------------------------------------------------------
--  Slash command
-------------------------------------------------------------------------------
local function Check()
    local unit = UnitIsPlayer("target") and "target" or "player"
    local filter = ExactFilter(UnitNameUnmodified(unit))
    Chat(("%s would search for %s"):format(unit == "target" and "your target" or "your own name",
        filter and Show(filter) or "nothing (name hidden by the game)"))
end

-- Queues a search the way a whisper would, to try the automatic path alone.
local function Test()
    local filter = ExactFilter(UnitNameUnmodified(UnitIsPlayer("target") and "target" or "player"))
    if not filter then return Chat("nothing to search for (name hidden by the game).") end
    Enqueue(filter, "test")
    Chat(("queued %s. Press a key or click in the world: the Who line should follow."):format(Show(filter)))
end

SLASH_WHODIS1 = "/whodis"
SlashCmdList.WHODIS = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "" then
        ToggleSettings()
    elseif msg == "check" then
        Check()
    elseif msg == "debug" then
        SetDebug(not debugOn)
    elseif msg == "test" then
        Test()
    else
        Chat("right-click a player's portrait or name and choose Who. /whodis opens the settings.")
        Chat("/whodis check: show the search for your target. /whodis test: queue it as a whisper would.")
        Chat("/whodis debug: log each step to chat.")
    end
end
