local PREFIX = "|cffffd100[RealReminder]|r "
local REAL_ITEM_ID = 226404 -- Tarnished Undermine Real
local FALLBACK_LINK = "|cffa335ee[Tarnished Undermine Real]|r"

local SHOW_TIME = 6      -- seconds the alert stays up
local FADE_TIME = 1      -- of which the last second fades out
local BOUNCE_HEIGHT = 30 -- pixels
local BOUNCE_SPEED = 6   -- higher = faster bounces

local function Say(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

-- Returns a clickable item link if the client has the item cached, else plain coloured text
local function RealLink()
    local ok, _, link = pcall(GetItemInfo, REAL_ITEM_ID)
    if ok and link then return link end
    return FALLBACK_LINK
end

local function RealIcon()
    local icon
    if C_Item and C_Item.GetItemIconByID then
        icon = C_Item.GetItemIconByID(REAL_ITEM_ID)
    elseif GetItemIcon then
        icon = GetItemIcon(REAL_ITEM_ID)
    end
    if icon then return "|T" .. icon .. ":0|t " end
    return ""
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

local function ShowAlert()
    text:SetText(RealIcon() .. "Loot your " .. RealLink() .. "|cffffd100!|r")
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
        pcall(GetItemInfo, REAL_ITEM_ID) -- warm the item cache so the link is ready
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
