local ADDON, ns = ...

local PREFIX = "|cffffd100[RealReminder]|r "
local REAL_CURRENCY_ID = 3469 -- Tarnished Undermine Real (a currency on Forever)
local REAL_ITEM_ID = 226404   -- the old bag-item version, used as a fallback
local REAL_NAME = "Tarnished Undermine Real"
local REAL_ICON = 133799
local FALLBACK_LINK = "|cffa335ee[" .. REAL_NAME .. "]|r"

local FADE_TIME = 1      -- the last second of the alert fades out
local BOUNCE_HEIGHT = 30 -- pixels
local BOUNCE_SPEED = 6   -- higher = faster bounces
local STICKY_LIMIT = 120 -- seconds an "until looted" alert waits before it fades anyway

-- Saved settings ---------------------------------------------------------------

ns.defaults = {
    alert = true,      -- bouncing on-screen text
    sound = true,      -- raid warning sound with the alert
    chat = true,       -- chat line on boss kill
    pickup = true,     -- chat line when Reals are gained
    onlyDroppers = true, -- stay quiet for bosses learned not to drop Reals
    bosses = {},       -- what we know about each boss, see "Which bosses drop Reals"
    untilLooted = false, -- keep the alert up until your Reals go up
    debug = false,     -- print boss-kill and Reals events to chat (/rr debug)
    duration = 6,      -- seconds the alert stays up
    fontSize = 32,
    pos = { x = 0, y = 220 }, -- offset from screen centre
    minimap = { hide = false },
    -- theme is deliberately absent: nil means "follow the character's faction"
}

local function ApplyDefaults(db, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(db[key]) ~= "table" then db[key] = {} end
            ApplyDefaults(db[key], value)
        elseif db[key] == nil then
            db[key] = value
        end
    end
end

-- Until ADDON_LOADED swaps in the saved table, run on a copy of the defaults
ns.db = {}
ApplyDefaults(ns.db, ns.defaults)

local function Say(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

function ns.Version()
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = getMeta and getMeta(ADDON, "Version")
    -- The packager fills the version in at release time; a raw checkout still has the token
    if not version or version:find("@", 1, true) then return "dev" end
    return version
end

-- Reals currency helpers -------------------------------------------------------

local function CurrencyInfo()
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, REAL_CURRENCY_ID)
        if ok and type(info) == "table" then return info end
    end
end

-- Returns a real hyperlink (clickable, shift-clickable into chat) when the client can
-- give us one: currency link first, then the old item link, then plain coloured text.
local function RealLink()
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyLink then
        local ok, link = pcall(C_CurrencyInfo.GetCurrencyLink, REAL_CURRENCY_ID, 1)
        if ok and type(link) == "string" and link ~= "" then return link end
    end

    local info = CurrencyInfo()
    if info and info.name then
        local color = "ffa335ee"
        if info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality] then
            color = ITEM_QUALITY_COLORS[info.quality].hex:gsub("^|c", "")
        end
        return "|c" .. color .. "|Hcurrency:" .. REAL_CURRENCY_ID .. "|h[" .. info.name .. "]|h|r"
    end

    local ok, _, link = pcall(GetItemInfo, REAL_ITEM_ID)
    if ok and link then return link end
    return FALLBACK_LINK
end

function ns.RealIconID()
    local info = CurrencyInfo()
    return (info and info.iconFileID) or REAL_ICON
end

local function RealCount()
    local info = CurrencyInfo()
    return info and info.quantity
end
ns.RealCount = RealCount

-- At the cap a boss can't give you a Real, so there is nothing to remind about
local REAL_CAP = 165 -- Forever's cap, used when the client doesn't report one
local function IsCapped()
    local info = CurrencyInfo()
    if not (info and info.quantity) then return false end
    local cap = (type(info.maxQuantity) == "number" and info.maxQuantity > 0) and info.maxQuantity or REAL_CAP
    return info.quantity >= cap
end

-- Themes -----------------------------------------------------------------------
-- Colours are {r, g, b}. "alert" tints the on-screen text; the rest skin the menu.

ns.themes = {
    horde = {
        name = "Horde",
        accent = { 0.80, 0.16, 0.14 },
        bg = { 0.075, 0.045, 0.045 },
        raised = { 0.14, 0.08, 0.075 },
        border = { 0.32, 0.11, 0.10 },
        text = { 0.96, 0.92, 0.88 },
        muted = { 0.62, 0.52, 0.50 },
        alert = { 1.00, 0.32, 0.24 },
    },
    alliance = {
        name = "Alliance",
        accent = { 0.20, 0.47, 0.92 },
        bg = { 0.04, 0.055, 0.09 },
        raised = { 0.075, 0.105, 0.17 },
        border = { 0.13, 0.23, 0.43 },
        text = { 0.92, 0.95, 1.00 },
        muted = { 0.52, 0.60, 0.72 },
        alert = { 0.40, 0.68, 1.00 },
    },
    midnight = {
        name = "Midnight",
        accent = { 0.56, 0.40, 0.96 },
        bg = { 0.045, 0.04, 0.07 },
        raised = { 0.095, 0.085, 0.14 },
        border = { 0.21, 0.17, 0.33 },
        text = { 0.93, 0.92, 0.98 },
        muted = { 0.56, 0.54, 0.66 },
        alert = { 0.76, 0.64, 1.00 },
    },
}
ns.themeOrder = { "horde", "alliance", "midnight" }

function ns.GetThemeKey()
    local key = ns.db.theme
    if key and ns.themes[key] then return key end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    if faction == "Horde" then return "horde" end
    if faction == "Alliance" then return "alliance" end
    return "midnight"
end

function ns.GetTheme()
    return ns.themes[ns.GetThemeKey()]
end

-- On-screen bouncing alert -----------------------------------------------------

local alert = CreateFrame("Frame", "RealReminderAlert", UIParent)
alert:SetSize(520, 60)
alert:SetFrameStrata("HIGH")
alert:SetClampedToScreen(true)
alert:SetMovable(true)
alert:Hide()

local text = alert:CreateFontString(nil, "OVERLAY")
text:SetFont(STANDARD_TEXT_FONT, ns.defaults.fontSize, "THICKOUTLINE")
text:SetPoint("CENTER", alert, "CENTER", 0, 0)

-- Shown under the alert while the settings menu is open
local hint = alert:CreateFontString(nil, "OVERLAY")
hint:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
hint:SetPoint("TOP", alert, "BOTTOM", 0, 4)
hint:SetTextColor(1, 1, 1, 0.8)
hint:SetText("Drag to move")
hint:Hide()

-- While the settings menu is open the alert is a preview: it stays up and can be dragged
local previewing = false
local elapsed = 0
-- A boss-kill alert shown with "until looted" on: ignores the duration and stays up
-- until Reals are gained, the alert is right-clicked, /rr hide is typed, you leave
-- the dungeon or STICKY_LIMIT runs out
local sticky = false

alert:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + dt
    -- abs(sin) gives a ball-style bounce off the baseline
    local y = math.abs(math.sin(elapsed * BOUNCE_SPEED)) * BOUNCE_HEIGHT
    text:SetPoint("CENTER", self, "CENTER", 0, y)

    -- A Real that never comes (no drop after all, or looted by someone else's roll) must
    -- not leave the alert stuck: after STICKY_LIMIT it falls back to fading out
    if sticky and elapsed >= STICKY_LIMIT then
        sticky = false
        elapsed = math.max(ns.db.duration - FADE_TIME, 0)
    end

    if previewing or sticky then
        self:SetAlpha(1)
        return
    end

    local duration = ns.db.duration
    if elapsed >= duration then
        self:Hide()
        return
    end
    local remaining = duration - elapsed
    self:SetAlpha(remaining < FADE_TIME and (remaining / FADE_TIME) or 1)
end)

local function SavePosition()
    local x, y = alert:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    if not (x and parentX) then return end
    ns.db.pos.x = math.floor(x - parentX + 0.5)
    ns.db.pos.y = math.floor(y - parentY + 0.5)
end

-- Invisible button sized to the text. Click = tooltip, shift-click = put the link
-- in your chat box, and (while previewing) drag = move the alert.
local currentLink
local button = CreateFrame("Button", nil, alert)
button:RegisterForClicks("AnyUp")
button:RegisterForDrag("LeftButton")
button:SetPoint("TOPLEFT", text, "TOPLEFT", 0, 0)
button:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", 0, 0)
button:SetScript("OnClick", function(_, mouseButton)
    if mouseButton == "RightButton" and sticky then
        ns.DismissAlert()
        return
    end
    if not currentLink or not currentLink:find("|H", 1, true) then return end
    if IsModifiedClick and IsModifiedClick("CHATLINK") then
        if not (ChatEdit_InsertLink and ChatEdit_InsertLink(currentLink)) and ChatFrame_OpenChat then
            ChatFrame_OpenChat(currentLink)
        end
    elseif SetItemRef then
        local linkData = currentLink:match("|H(.-)|h")
        if linkData then pcall(SetItemRef, linkData, currentLink, mouseButton) end
    end
end)
button:SetScript("OnDragStart", function()
    if previewing then alert:StartMoving() end
end)
button:SetScript("OnDragStop", function()
    alert:StopMovingOrSizing()
    SavePosition()
    ns.ApplySettings() -- re-anchor to the saved offset
end)

-- Pushes the saved settings onto the alert frame; safe to call any time
function ns.ApplySettings()
    local db = ns.db
    alert:ClearAllPoints()
    alert:SetPoint("CENTER", UIParent, "CENTER", db.pos.x, db.pos.y)
    text:SetFont(STANDARD_TEXT_FONT, db.fontSize, "THICKOUTLINE")
    local color = ns.GetTheme().alert
    text:SetTextColor(color[1], color[2], color[3])
    if not db.alert then
        sticky = false
        alert:Hide()
    end
    -- Switching "until looted" off lets a waiting alert time out as usual
    if not db.untilLooted then sticky = false end
end

-- Takes down a waiting "until looted" alert; a timed alert is left to time out
function ns.DismissAlert()
    if not sticky then return end
    sticky = false
    if not previewing then alert:Hide() end
end

local function ShowAlert(isTest)
    local db = ns.db
    if db.sound then pcall(PlaySound, 8959) end -- raid warning sound
    if not db.alert then return end

    currentLink = RealLink()
    text:SetText("|T" .. ns.RealIconID() .. ":0|t Loot your " .. currentLink .. "!")
    elapsed = 0
    -- Test alerts always time out, so the test button never leaves one stuck on screen
    sticky = db.untilLooted and not isTest or false
    alert:SetAlpha(1)
    alert:Show()
end

function ns.SetPreview(enable)
    previewing = enable and true or false
    hint:SetShown(previewing)
    if not previewing and not sticky then alert:Hide() end
end

function ns.ResetPosition()
    ns.db.pos.x = ns.defaults.pos.x
    ns.db.pos.y = ns.defaults.pos.y
    ns.ApplySettings()
end

-- Looted-today tracking ----------------------------------------------------------
-- A boss only gives its Real once per daily reset, so once a Real has been looted
-- from a boss we stay quiet for that boss until the reset. Stored per character.
-- A gain of Reals is credited to the most recent boss kill, if it was recent enough.

local CREDIT_WINDOW = 5 * 60 -- seconds after a kill in which a Real gain counts as that boss's

local charDB                  -- RealReminderCharDB once loaded
local pendingBoss, pendingAt  -- last boss killed whose Real has not been seen yet

local function SecondsUntilReset()
    local sources = {
        C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset,
        GetQuestResetTime,
    }
    for index = 1, 2 do
        local source = sources[index]
        if source then
            local ok, seconds = pcall(source)
            -- Both can report nonsense right at login; only trust a value inside one day
            if ok and type(seconds) == "number" and seconds > 0 and seconds <= 86400 then
                return seconds
            end
        end
    end
    -- No usable reset time from the client: fall back to local midnight
    local now = date("*t")
    return 86400 - (now.hour * 3600 + now.min * 60 + now.sec)
end

-- Today's looted bosses as { [bossName] = true }, emptied once the reset has passed
local function LootedToday()
    if not charDB then return {} end
    local now = time()
    if type(charDB.looted) ~= "table" or type(charDB.resetAt) ~= "number" or now >= charDB.resetAt then
        charDB.looted = {}
        charDB.resetAt = now + SecondsUntilReset()
    end
    return charDB.looted
end

function ns.LootedTodayList()
    local names = {}
    for name in pairs(LootedToday()) do names[#names + 1] = name end
    table.sort(names)
    return names
end

function ns.ClearLootedToday()
    if charDB then charDB.looted = {} end
    pendingBoss, pendingAt = nil, nil
end

-- Boss kill detection ----------------------------------------------------------

-- With /rr debug on, prints an event and its arguments so we can see what the client sends
local function Debug(label, ...)
    if not ns.db.debug then return end
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    Say("|cff999999debug " .. label .. ": " .. table.concat(parts, ", ") .. "|r")
end

-- Which bosses drop Reals ---------------------------------------------------------
-- Not every boss drops a Real. Bosses.lua holds a built-in list taken from the
-- ForeverDungeonJournal addon's data. A boss on neither built-in list is unknown and
-- stays quiet, the way NovaInstanceTracker does it: guessing caused false alarms and
-- "until looted" alerts that could never clear. The one thing learned from play is a
-- Real gain credited to a kill, which marks that boss as a dropper for good.
-- The player can override any boss to always or never remind.
-- Stored account-wide in RealReminderDB.bosses as { [bossName] = record }, where a
-- record is { kills, drops, mode } and mode is nil (follow the list), "always" or "never".
-- Records saved by earlier test builds may also carry a "misses" count, which is now ignored.

-- The built-in lists (Bosses.lua) use the dungeon journal's names, which are not always
-- the name the client gives on a kill. Kill names seen in game -> built-in name:
local ALIASES = {
    ["Ras Frostwhisperer"] = "Ras Frostwhisper",
    ["Ravasaur Hunters"] = "Izha'Rel and Tor'Rel",
    ["Tor'Rel"] = "Izha'Rel and Tor'Rel",
}

-- "drops", "nodrop" or nil (not in the built-in lists)
local builtIn
local function BuiltInStatus(name)
    if not builtIn then
        builtIn = {}
        for boss in pairs(ns.NO_REAL_BOSSES or {}) do builtIn[boss:lower()] = "nodrop" end
        for boss in pairs(ns.REAL_BOSSES or {}) do builtIn[boss:lower()] = "drops" end
    end
    local key = (ALIASES[name] or name):lower()
    if builtIn[key] then return builtIn[key] end
    -- The game sometimes drops a title the journal keeps: "Kirtonos" for "Kirtonos the Herald"
    for boss, status in pairs(builtIn) do
        if boss:sub(1, #key + 1) == key .. " " then return status end
    end
end

local function BossRecord(name)
    local record = ns.db.bosses[name]
    if type(record) ~= "table" then
        record = { kills = 0, drops = 0 }
        ns.db.bosses[name] = record
    end
    return record
end

-- What has been learned about a boss, ignoring the player's override:
-- "drops", "nodrop" or "unknown"
-- A Real actually seen from a boss beats the built-in list.
function ns.LearnedStatus(name)
    local record = ns.db.bosses[name]
    if type(record) == "table" and (record.drops or 0) > 0 then return "drops" end
    return BuiltInStatus(name) or "unknown"
end

-- True when the boss's status comes from the built-in list rather than from play
function ns.IsBuiltIn(name)
    local record = ns.db.bosses[name]
    if type(record) == "table" and (record.drops or 0) > 0 then return false end
    return BuiltInStatus(name) ~= nil
end

-- The player's override: "learn" (follow the list), "always" or "never"
function ns.BossMode(name)
    local record = ns.db.bosses[name]
    return type(record) == "table" and record.mode or "learn"
end

function ns.SetBossMode(name, mode)
    BossRecord(name).mode = (mode == "always" or mode == "never") and mode or nil
end

-- Wipes everything learned about a boss, override included
function ns.ForgetBoss(name)
    ns.db.bosses[name] = nil
end

-- Every boss killed so far, sorted by name
function ns.BossList()
    local names = {}
    for name in pairs(ns.db.bosses) do names[#names + 1] = name end
    table.sort(names)
    return names
end

-- Finds a boss by name, ignoring case: one killed so far, else one from the built-in lists
function ns.FindBoss(query)
    query = query:lower()
    for name in pairs(ns.db.bosses) do
        if name:lower() == query then return name end
    end
    for _, list in ipairs({ ns.REAL_BOSSES or {}, ns.NO_REAL_BOSSES or {} }) do
        for name in pairs(list) do
            if name:lower() == query then return name end
        end
    end
end

local function WantsReminder(name)
    local mode = ns.BossMode(name)
    if mode == "always" then return true end
    if mode == "never" then return false end
    if not ns.db.onlyDroppers then return true end
    return ns.LearnedStatus(name) == "drops"
end

-- Bosses looted on this character before learning existed are droppers
local function LearnFromLootedToday()
    for name in pairs(LootedToday()) do
        local record = BossRecord(name)
        if (record.drops or 0) < 1 then record.drops = 1 end
    end
end

-- Reminding ----------------------------------------------------------------------

local function Remind(bossName, isTest)
    if ns.db.chat then
        local who = (bossName and bossName ~= "") and bossName or "Boss"
        Say("|cff00ff00" .. who .. " is dead - loot your|r " .. RealLink() .. "|cff00ff00!|r")
    end
    ShowAlert(isTest)
end

local lastKillAt = 0
ns.lastBoss = nil -- the most recent named boss, for /rr mute with no name

local function OnBossKill(bossName)
    -- ENCOUNTER_END and BOSS_KILL can both fire for the same kill
    local now = GetTime()
    if now - lastKillAt < 5 then
        Debug("skipped", bossName, "same kill reported twice")
        return
    end
    lastKillAt = now

    if not bossName or bossName == "" then
        Remind(nil)
        return
    end
    ns.lastBoss = bossName
    local record = BossRecord(bossName)
    record.kills = (record.kills or 0) + 1

    -- Its Real is already looted today, so this kill can't drop one: nothing to learn,
    -- and the boss killed before it may still be waiting for its Real
    if LootedToday()[bossName] then
        Debug("skipped", bossName, "already looted today")
        return
    end

    pendingBoss, pendingAt = bossName, now

    if not WantsReminder(bossName) then
        local status = ns.LearnedStatus(bossName)
        Debug("skipped", bossName, ns.BossMode(bossName) == "never" and "muted"
            or (status == "unknown" and "not on the Real list") or "does not drop Reals")
        return
    end
    if IsCapped() then
        Debug("skipped", bossName, "Reals are at the cap")
        return
    end
    Remind(bossName)
end

function ns.Test()
    Remind("Test Boss", true)
end

-- Reals pickup tracking --------------------------------------------------------

local lastCount -- nil until we have a baseline, so logging in never counts as a pickup

local function CheckCount()
    local count = RealCount()
    if not count then return end
    if lastCount and count > lastCount then
        -- Reals come off the corpse, so only a gain soon after a kill, inside a dungeon,
        -- is credited to it; anything else (a quest, a mail) must not make a boss a dropper
        local inInstance = IsInInstance and IsInInstance()
        if pendingBoss and inInstance and GetTime() - pendingAt <= CREDIT_WINDOW then
            LootedToday()[pendingBoss] = true
            local record = BossRecord(pendingBoss)
            record.drops = (record.drops or 0) + 1
            Debug("credited", pendingBoss, "marked as looted today and as a Real dropper")
        elseif pendingBoss then
            Debug("not credited", pendingBoss, inInstance and "Real came too long after the kill"
                or "not in a dungeon")
        end
        pendingBoss, pendingAt = nil, nil
        ns.DismissAlert()

        if ns.db.pickup then
            local gained = count - lastCount
            Say("|cff00ff00+" .. gained .. "|r " .. RealLink() .. " - you now have |cffffd100" .. count .. "|r.")
        end
    end
    lastCount = count
end

-- Events -----------------------------------------------------------------------

local frame = CreateFrame("Frame")

-- Registering an event the client doesn't know throws, so guard each one
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD",
    "CURRENCY_DISPLAY_UPDATE", "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL",
}) do
    pcall(frame.RegisterEvent, frame, event)
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ENCOUNTER_START" or event == "ENCOUNTER_END" or event == "BOSS_KILL" then
        Debug(event, ...)
    elseif event == "CURRENCY_DISPLAY_UPDATE" then
        local currencyID = ...
        if currencyID == nil or currencyID == REAL_CURRENCY_ID then Debug(event, ...) end
    end
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        if type(RealReminderDB) ~= "table" then RealReminderDB = {} end
        RealReminderDB.clickable = nil -- setting removed in v0.4.0
        RealReminderDB.skipLooted = nil -- always on since v0.5.0
        ApplyDefaults(RealReminderDB, ns.defaults)
        ns.db = RealReminderDB
        if type(RealReminderCharDB) ~= "table" then RealReminderCharDB = {} end
        charDB = RealReminderCharDB
        LearnFromLootedToday()
        ns.ApplySettings()
    elseif event == "PLAYER_LOGIN" then
        if ns.InitMinimap then ns.InitMinimap() end
        -- A failure here must never stop the addon itself from working
        if ns.InitGameOptions then pcall(ns.InitGameOptions) end
        Say("loaded. Type /rr for settings.")
    elseif event == "PLAYER_ENTERING_WORLD" then
        lastCount = RealCount() or lastCount
        -- A loading screen means you left (or reloaded); the Real is not coming now
        ns.DismissAlert()
        pendingBoss, pendingAt = nil, nil
        if ns.RefreshMinimapIcon then ns.RefreshMinimapIcon() end
    elseif event == "CURRENCY_DISPLAY_UPDATE" then
        local currencyID = ...
        -- The event sometimes fires with no ID; only skip when it names a different currency
        if currencyID == nil or currencyID == REAL_CURRENCY_ID then
            CheckCount()
            if ns.RefreshMinimapIcon then ns.RefreshMinimapIcon() end
        end
    elseif event == "ENCOUNTER_END" then
        local _, encounterName, _, _, success = ...
        if success == 1 or success == true then
            OnBossKill(encounterName)
        end
    elseif event == "BOSS_KILL" then
        local _, encounterName = ...
        OnBossKill(encounterName)
    end
end)

SLASH_REALREMINDER1 = "/rr"
SLASH_REALREMINDER2 = "/real"
SLASH_REALREMINDER3 = "/reals"
SLASH_REALREMINDER4 = "/realreminder"
local STATUS_TEXT = {
    drops = "|cff00ff00drops Reals|r",
    nodrop = "|cff999999no Reals|r",
    unknown = "|cff999999not on the list (quiet)|r",
}

function ns.BossStatusText(name)
    local mode = ns.BossMode(name)
    if mode == "always" then return "|cff00ff00always remind|r" end
    if mode == "never" then return "|cffff6060muted|r" end
    return STATUS_TEXT[ns.LearnedStatus(name)]
end

-- /rr mute|unmute|learn [boss]: with no name, acts on the last boss killed
local function SetModeCommand(mode, query)
    local name = query ~= "" and ns.FindBoss(query) or (query == "" and ns.lastBoss)
    if not name then
        Say(query == "" and "No boss killed yet this session. Type the boss's name after the command."
            or ("No boss called \"" .. query .. "\" yet. Type /rr bosses to see the list."))
        return
    end
    ns.SetBossMode(name, mode)
    Say(name .. ": " .. ns.BossStatusText(name))
    if ns.RefreshBossList then ns.RefreshBossList() end
end

SlashCmdList["REALREMINDER"] = function(input)
    input = (input or ""):match("^%s*(.-)%s*$")
    local command, rest = input:match("^(%S*)%s*(.-)$")
    local msg = command:lower()
    if msg == "test" then
        ns.Test()
    elseif msg == "" or msg == "config" or msg == "options" then
        if ns.ToggleOptions then ns.ToggleOptions() end
    elseif msg == "today" then
        local names = ns.LootedTodayList()
        if #names == 0 then
            Say("No Reals looted from bosses yet today.")
        else
            Say("Looted today: " .. table.concat(names, ", "))
        end
    elseif msg == "reset" then
        ns.ClearLootedToday()
        Say("Today's looted list cleared. Every boss will remind you again.")
    elseif msg == "hide" then
        ns.DismissAlert()
    elseif msg == "mute" then
        SetModeCommand("never", rest)
    elseif msg == "unmute" then
        SetModeCommand("always", rest)
    elseif msg == "learn" then
        SetModeCommand("learn", rest)
    elseif msg == "bosses" then
        local names = ns.BossList()
        if #names == 0 then
            Say("No bosses killed yet.")
        else
            for _, name in ipairs(names) do Say(name .. ": " .. ns.BossStatusText(name)) end
        end
    elseif msg == "debug" then
        ns.db.debug = not ns.db.debug
        Say("Debug " .. (ns.db.debug and "on: boss-kill and Reals events will be printed to chat." or "off."))
    else
        Say("/rr, /real or /reals - open settings")
        Say("/rr test - fire a test reminder")
        Say("/rr today - list the bosses you have looted a Real from today")
        Say("/rr reset - clear that list")
        Say("/rr hide - take down an alert that is waiting for you to loot")
        Say("/rr bosses - list the bosses you have killed and whether they drop Reals")
        Say("/rr mute [boss] - never remind for a boss (no name: the last boss killed)")
        Say("/rr unmute [boss] - always remind for a boss")
        Say("/rr learn [boss] - back to following the built-in list")
        Say("/rr debug - print boss-kill and Reals events to chat")
    end
end
