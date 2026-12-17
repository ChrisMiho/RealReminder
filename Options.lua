local ADDON, ns = ...

-- Minimap icon -------------------------------------------------------------------
-- LibDataBroker + LibDBIcon are optional: if they failed to load, the addon still
-- works and the minimap checkbox is simply disabled.

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local DBIcon = LibStub and LibStub("LibDBIcon-1.0", true)

function ns.HasMinimap()
    return (LDB and DBIcon) and true or false
end

function ns.InitMinimap()
    if not ns.HasMinimap() or ns.minimapRegistered then return end

    local launcher = LDB:NewDataObject(ADDON, {
        type = "launcher",
        text = ADDON,
        icon = ns.RealIconID(),
        OnClick = function(_, mouseButton)
            if mouseButton == "RightButton" then
                ns.Test()
            else
                ns.ToggleOptions()
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("RealReminder")
            local count = ns.RealCount()
            if count then
                tooltip:AddLine("Reals: |cffffffff" .. count .. "|r")
            end
            tooltip:AddLine(" ")
            tooltip:AddLine("|cffffffffLeft-click|r to open settings")
            tooltip:AddLine("|cffffffffRight-click|r to test the reminder")
        end,
    })

    DBIcon:Register(ADDON, launcher, ns.db.minimap)
    ns.minimapRegistered = true
    ns.launcher = launcher
end

-- Currency data is often not ready at login, so the icon starts as a placeholder.
-- Setting the field makes LibDataBroker tell the minimap button to redraw.
function ns.RefreshMinimapIcon()
    if not ns.launcher then return end
    local icon = ns.RealIconID()
    if ns.launcher.icon ~= icon then ns.launcher.icon = icon end
end

local function SetMinimapShown(shown)
    ns.db.minimap.hide = not shown
    if not ns.minimapRegistered then return end
    if shown then DBIcon:Show(ADDON) else DBIcon:Hide(ADDON) end
end

-- Settings window ----------------------------------------------------------------

local options

local function MakeCheckbox(parent, label, get, set)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(24, 24)

    local labelText = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    labelText:SetPoint("LEFT", check, "RIGHT", 2, 0)
    labelText:SetText(label)

    check:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
    end)
    check.Refresh = function(self)
        self:SetChecked(get())
    end
    return check
end

-- Built by hand rather than from a slider template, because the stock templates
-- differ between client versions.
local function MakeSlider(parent, label, minValue, maxValue, get, set)
    local slider = CreateFrame("Slider", nil, parent, "BackdropTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(220, 16)
    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end

    local title = slider:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 3)

    slider:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value + 0.5)
        title:SetText(label .. ": |cffffffff" .. value .. "|r")
        if value ~= get() then set(value) end
    end)
    slider.Refresh = function(self)
        title:SetText(label .. ": |cffffffff" .. get() .. "|r")
        self:SetValue(get())
    end
    return slider
end

local function MakeButton(parent, label, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetText(label)
    button:SetScript("OnClick", onClick)
    return button
end

local function BuildOptions()
    local frame = CreateFrame("Frame", "RealReminderOptions", UIParent, "BackdropTemplate")
    frame:SetSize(320, 430)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    tinsert(UISpecialFrames, "RealReminderOptions") -- close with Escape

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -20)
    title:SetText("RealReminder |cff808080" .. ns.Version() .. "|r")

    local countText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    countText:SetPoint("TOP", title, "BOTTOM", 0, -6)

    local db = ns.db
    local widgets = {}
    local previous

    local function AddCheckbox(label, key, onChange)
        local check = MakeCheckbox(frame, label,
            function() return db[key] end,
            function(value)
                db[key] = value
                if onChange then onChange(value) end
                ns.ApplySettings()
            end)
        if previous then
            check:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -2)
        else
            check:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -70)
        end
        previous = check
        widgets[#widgets + 1] = check
        return check
    end

    AddCheckbox("Bouncing on-screen alert", "alert")
    AddCheckbox("Alert can be clicked (shift-click to link)", "clickable")
    AddCheckbox("Play a sound", "sound")
    AddCheckbox("Chat reminder when a boss dies", "chat")
    AddCheckbox("Chat message when you gain Reals", "pickup")

    local minimapCheck = MakeCheckbox(frame, "Show minimap icon",
        function() return not db.minimap.hide end,
        SetMinimapShown)
    minimapCheck:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -2)
    if not ns.HasMinimap() then minimapCheck:Disable() end
    widgets[#widgets + 1] = minimapCheck

    local durationSlider = MakeSlider(frame, "Alert duration (seconds)", 2, 15,
        function() return db.duration end,
        function(value) db.duration = value end)
    durationSlider:SetPoint("TOPLEFT", minimapCheck, "BOTTOMLEFT", 4, -30)
    widgets[#widgets + 1] = durationSlider

    local sizeSlider = MakeSlider(frame, "Alert text size", 16, 60,
        function() return db.fontSize end,
        function(value)
            db.fontSize = value
            ns.ApplySettings()
        end)
    sizeSlider:SetPoint("TOPLEFT", durationSlider, "BOTTOMLEFT", 0, -34)
    widgets[#widgets + 1] = sizeSlider

    local moveButton
    local function RefreshMoveButton()
        moveButton:SetText(ns.IsMoving() and "Lock alert" or "Move alert")
    end

    local testButton = MakeButton(frame, "Test", 84, function()
        if ns.IsMoving() then
            ns.SetMoveMode(false)
            RefreshMoveButton()
        end
        ns.Test()
    end)
    testButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 22, 50)

    moveButton = MakeButton(frame, "Move alert", 96, function()
        ns.SetMoveMode(not ns.IsMoving())
        RefreshMoveButton()
    end)
    moveButton:SetPoint("LEFT", testButton, "RIGHT", 4, 0)

    local resetButton = MakeButton(frame, "Reset position", 96, ns.ResetPosition)
    resetButton:SetPoint("LEFT", moveButton, "RIGHT", 4, 0)

    local closeButton = MakeButton(frame, "Close", 96, function() frame:Hide() end)
    closeButton:SetPoint("BOTTOM", frame, "BOTTOM", 0, 20)

    frame:SetScript("OnShow", function()
        local count = ns.RealCount()
        countText:SetText(count and ("You have |cffffd100" .. count .. "|r Reals") or "")
        for _, widget in ipairs(widgets) do widget:Refresh() end
        RefreshMoveButton()
    end)
    -- Never leave the alert stuck in drag mode once the window is gone
    frame:SetScript("OnHide", function()
        if ns.IsMoving() then ns.SetMoveMode(false) end
    end)

    return frame
end

function ns.ToggleOptions()
    if not options then options = BuildOptions() end
    options:SetShown(not options:IsShown())
end
