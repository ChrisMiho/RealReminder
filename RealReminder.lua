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

-- Saved settings ---------------------------------------------------------------

ns.defaults = {
    alert = true,      -- bouncing on-screen text
    sound = true,      -- raid warning sound with the alert
    chat = true,       -- chat line on boss kill
    pickup = true,     -- chat line when Reals are gained
    skipLooted = true, -- stay quiet for bosses already looted today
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
-- until Reals are gained, the alert is right-clicked or /rr hide is typed
local sticky = false

alert:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + dt
    -- abs(sin) gives a ball-style bounce off the baseline
    local y = math.abs(math.sin(elapsed * BOUNCE_SPEED)) * BOUNCE_HEIGHT
    text:SetPoint("CENTER", self, "CENTER", 0, y)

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

local CREDIT_WINDOW = 30 * 60 -- seconds after a kill in which a Real gain counts as that boss's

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

local lastReminder = 0

local function Remind(bossName, isTest)
    -- ENCOUNTER_END and BOSS_KILL can both fire for the same kill
    local now = GetTime()
    if now - lastReminder < 5 then
        Debug("skipped", bossName, "already reminded in the last 5s")
        return
    end
    lastReminder = now

    local named = bossName and bossName ~= ""
    if not isTest and named then
        if ns.db.skipLooted and LootedToday()[bossName] then
            Debug("skipped", bossName, "already looted today")
            return
        end
        pendingBoss, pendingAt = bossName, now
    end

    if ns.db.chat then
        local who = named and bossName or "Boss"
        Say("|cff00ff00" .. who .. " is dead - loot your|r " .. RealLink() .. "|cff00ff00!|r")
    end
    ShowAlert(isTest)
end

function ns.Test()
    lastReminder = 0
    Remind("Test Boss", true)
end

-- Reals pickup tracking --------------------------------------------------------

local lastCount -- nil until we have a baseline, so logging in never counts as a pickup

local function CheckCount()
    local count = RealCount()
    if not count then return end
    if lastCount and count > lastCount then
        if pendingBoss and GetTime() - pendingAt <= CREDIT_WINDOW then
            LootedToday()[pendingBoss] = true
            Debug("credited", pendingBoss, "marked as looted today")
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
        ApplyDefaults(RealReminderDB, ns.defaults)
        ns.db = RealReminderDB
        if type(RealReminderCharDB) ~= "table" then RealReminderCharDB = {} end
        charDB = RealReminderCharDB
        ns.ApplySettings()
    elseif event == "PLAYER_LOGIN" then
        if ns.InitMinimap then ns.InitMinimap() end
        -- A failure here must never stop the addon itself from working
        if ns.InitGameOptions then pcall(ns.InitGameOptions) end
        Say("loaded. Type /rr for settings.")
    elseif event == "PLAYER_ENTERING_WORLD" then
        lastCount = RealCount() or lastCount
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
            Remind(encounterName)
        end
    elseif event == "BOSS_KILL" then
        local _, encounterName = ...
        Remind(encounterName)
    end
end)

SLASH_REALREMINDER1 = "/rr"
SLASH_REALREMINDER2 = "/real"
SLASH_REALREMINDER3 = "/reals"
SLASH_REALREMINDER4 = "/realreminder"
SlashCmdList["REALREMINDER"] = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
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
    elseif msg == "debug" then
        ns.db.debug = not ns.db.debug
        Say("Debug " .. (ns.db.debug and "on: boss-kill and Reals events will be printed to chat." or "off."))
    else
        Say("/rr, /real or /reals - open settings")
        Say("/rr test - fire a test reminder")
        Say("/rr today - list the bosses you have looted a Real from today")
        Say("/rr reset - clear that list")
        Say("/rr hide - take down an alert that is waiting for you to loot")
        Say("/rr debug - print boss-kill and Reals events to chat")
    end
end
