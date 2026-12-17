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
    clickable = true,  -- alert text reacts to clicks
    sound = true,      -- raid warning sound with the alert
    chat = true,       -- chat line on boss kill
    pickup = true,     -- chat line when Reals are gained
    duration = 6,      -- seconds the alert stays up
    fontSize = 32,
    pos = { x = 0, y = 220 }, -- offset from screen centre
    minimap = { hide = false },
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
ns.Say = Say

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
ns.RealLink = RealLink

function ns.RealIconID()
    local info = CurrencyInfo()
    return (info and info.iconFileID) or REAL_ICON
end

local function RealCount()
    local info = CurrencyInfo()
    return info and info.quantity
end
ns.RealCount = RealCount

-- On-screen bouncing alert -----------------------------------------------------

local alert = CreateFrame("Frame", "RealReminderAlert", UIParent)
alert:SetSize(520, 60)
alert:SetFrameStrata("HIGH")
alert:SetClampedToScreen(true)
alert:Hide()

-- Only visible while the alert is unlocked for moving
local moveBackground = alert:CreateTexture(nil, "BACKGROUND")
moveBackground:SetAllPoints(alert)
moveBackground:SetColorTexture(0, 0, 0, 0.6)
moveBackground:Hide()

local text = alert:CreateFontString(nil, "OVERLAY")
text:SetFont(STANDARD_TEXT_FONT, ns.defaults.fontSize, "THICKOUTLINE")
text:SetPoint("CENTER", alert, "CENTER", 0, 0)
text:SetTextColor(1, 0.82, 0)

local moving = false
local elapsed = 0

alert:SetScript("OnUpdate", function(self, dt)
    if moving then return end

    elapsed = elapsed + dt
    local duration = ns.db.duration
    if elapsed >= duration then
        self:Hide()
        return
    end
    -- abs(sin) gives a ball-style bounce off the baseline
    local y = math.abs(math.sin(elapsed * BOUNCE_SPEED)) * BOUNCE_HEIGHT
    text:SetPoint("CENTER", self, "CENTER", 0, y)

    local remaining = duration - elapsed
    self:SetAlpha(remaining < FADE_TIME and (remaining / FADE_TIME) or 1)
end)

-- Invisible button sized to the text so the alert itself can be clicked:
-- click = tooltip, shift-click = put the link in your chat box.
local currentLink
local button = CreateFrame("Button", nil, alert)
button:RegisterForClicks("AnyUp")
button:SetPoint("TOPLEFT", text, "TOPLEFT", 0, 0)
button:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", 0, 0)
button:SetScript("OnClick", function(_, mouseButton)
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

local function SavePosition()
    local x, y = alert:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    if not (x and parentX) then return end
    ns.db.pos.x = math.floor(x - parentX + 0.5)
    ns.db.pos.y = math.floor(y - parentY + 0.5)
end

alert:SetMovable(true)
alert:RegisterForDrag("LeftButton")
alert:SetScript("OnDragStart", function(self)
    if moving then self:StartMoving() end
end)
alert:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SavePosition()
    ns.ApplySettings() -- re-anchor to the saved offset
end)

-- Pushes the saved settings onto the alert frame; safe to call any time
function ns.ApplySettings()
    local db = ns.db
    alert:ClearAllPoints()
    alert:SetPoint("CENTER", UIParent, "CENTER", db.pos.x, db.pos.y)
    text:SetFont(STANDARD_TEXT_FONT, db.fontSize, "THICKOUTLINE")
    button:SetShown(db.clickable and not moving)
end

local function ShowAlert()
    if moving then return end
    local db = ns.db
    if db.sound then pcall(PlaySound, 8959) end -- raid warning sound
    if not db.alert then return end

    currentLink = RealLink()
    text:SetText("|T" .. ns.RealIconID() .. ":0|t Loot your " .. currentLink .. "|cffffd100!|r")
    elapsed = 0
    alert:SetAlpha(1)
    alert:Show()
end

function ns.IsMoving()
    return moving
end

-- Unlocked: the alert stays on screen with a dark backing and can be dragged
function ns.SetMoveMode(enable)
    moving = enable and true or false
    alert:EnableMouse(moving)
    moveBackground:SetShown(moving)
    if moving then
        text:SetPoint("CENTER", alert, "CENTER", 0, 0)
        text:SetText("RealReminder - drag me")
        alert:SetAlpha(1)
        alert:Show()
    else
        alert:Hide()
    end
    ns.ApplySettings()
end

function ns.ResetPosition()
    ns.db.pos.x = ns.defaults.pos.x
    ns.db.pos.y = ns.defaults.pos.y
    ns.ApplySettings()
end

-- Boss kill detection ----------------------------------------------------------

local lastReminder = 0

local function Remind(bossName)
    -- ENCOUNTER_END and BOSS_KILL can both fire for the same kill
    local now = GetTime()
    if now - lastReminder < 5 then return end
    lastReminder = now

    if ns.db.chat then
        local who = (bossName and bossName ~= "") and bossName or "Boss"
        Say("|cff00ff00" .. who .. " is dead - loot your|r " .. RealLink() .. "|cff00ff00!|r")
    end
    ShowAlert()
end

function ns.Test()
    lastReminder = 0
    Remind("Test Boss")
end

-- Reals pickup tracking --------------------------------------------------------

local lastCount -- nil until we have a baseline, so logging in never counts as a pickup

local function CheckCount()
    local count = RealCount()
    if not count then return end
    if lastCount and count > lastCount and ns.db.pickup then
        local gained = count - lastCount
        Say("|cff00ff00+" .. gained .. "|r " .. RealLink() .. " - you now have |cffffd100" .. count .. "|r.")
    end
    lastCount = count
end

-- Events -----------------------------------------------------------------------

local frame = CreateFrame("Frame")

-- Registering an event the client doesn't know throws, so guard each one
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD",
    "CURRENCY_DISPLAY_UPDATE", "ENCOUNTER_END", "BOSS_KILL",
}) do
    pcall(frame.RegisterEvent, frame, event)
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        if type(RealReminderDB) ~= "table" then RealReminderDB = {} end
        ApplyDefaults(RealReminderDB, ns.defaults)
        ns.db = RealReminderDB
        ns.ApplySettings()
    elseif event == "PLAYER_LOGIN" then
        if ns.InitMinimap then ns.InitMinimap() end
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
SLASH_REALREMINDER2 = "/realreminder"
SlashCmdList["REALREMINDER"] = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "test" then
        ns.Test()
    elseif msg == "" or msg == "config" or msg == "options" then
        if ns.ToggleOptions then ns.ToggleOptions() end
    else
        Say("/rr - open settings")
        Say("/rr test - fire a test reminder")
    end
end
