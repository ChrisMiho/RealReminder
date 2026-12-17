local PREFIX = "|cffffd100[RealReminder]|r "
local REAL_CURRENCY_ID = 3469 -- Tarnished Undermine Real (a currency on Forever)
local REAL_ITEM_ID = 226404   -- the old bag-item version, used as a fallback
local REAL_NAME = "Tarnished Undermine Real"
local REAL_ICON = 133799
local FALLBACK_LINK = "|cffa335ee[" .. REAL_NAME .. "]|r"

local SHOW_TIME = 6      -- seconds the alert stays up
local FADE_TIME = 1      -- of which the last second fades out
local BOUNCE_HEIGHT = 30 -- pixels
local BOUNCE_SPEED = 6   -- higher = faster bounces

local function Say(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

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

local function RealIcon()
    local info = CurrencyInfo()
    local icon = (info and info.iconFileID) or REAL_ICON
    return "|T" .. icon .. ":0|t "
end

-- On-screen bouncing alert ---------------------------------------------------

local alert = CreateFrame("Frame", "RealReminderAlert", UIParent)
alert:SetSize(800, 60)
alert:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
alert:SetFrameStrata("HIGH")
alert:Hide()

local text = alert:CreateFontString(nil, "OVERLAY")
text:SetFont(STANDARD_TEXT_FONT, 32, "THICKOUTLINE")
text:SetPoint("CENTER", alert, "CENTER", 0, 0)
text:SetTextColor(1, 0.82, 0)

local elapsed = 0
alert:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + dt
    if elapsed >= SHOW_TIME then
        self:Hide()
        return
    end
    -- abs(sin) gives a ball-style bounce off the baseline
    local y = math.abs(math.sin(elapsed * BOUNCE_SPEED)) * BOUNCE_HEIGHT
    text:SetPoint("CENTER", self, "CENTER", 0, y)

    local remaining = SHOW_TIME - elapsed
    self:SetAlpha(remaining < FADE_TIME and (remaining / FADE_TIME) or 1)
end)

-- Invisible button sized to the text so the alert itself can be clicked:
-- click = tooltip, shift-click = put the link in your chat box.
local currentLink
local button = CreateFrame("Button", nil, alert)
button:RegisterForClicks("AnyUp")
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

local function ShowAlert()
    currentLink = RealLink()
    text:SetText(RealIcon() .. "Loot your " .. currentLink .. "|cffffd100!|r")
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", text, "TOPLEFT", 0, 0)
    button:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", 0, 0)
    elapsed = 0
    alert:SetAlpha(1)
    alert:Show()
    pcall(PlaySound, 8959) -- raid warning sound
end

-- Boss kill detection --------------------------------------------------------

local lastReminder = 0

local function Remind(bossName)
    -- ENCOUNTER_END and BOSS_KILL can both fire for the same kill
    local now = GetTime()
    if now - lastReminder < 5 then return end
    lastReminder = now

    local who = (bossName and bossName ~= "") and bossName or "Boss"
    Say("|cff00ff00" .. who .. " is dead - loot your|r " .. RealLink() .. "|cff00ff00!|r")
    ShowAlert()
end

local frame = CreateFrame("Frame")

-- Registering an event the client doesn't know throws, so guard each one
for _, event in ipairs({ "PLAYER_LOGIN", "ENCOUNTER_END", "BOSS_KILL" }) do
    pcall(frame.RegisterEvent, frame, event)
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        Say("loaded. Type /rr to test the reminder.")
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
SlashCmdList["REALREMINDER"] = function()
    lastReminder = 0
    Remind("Test Boss")
end
