local ADDON, ns = ...

-- Minimap icon -------------------------------------------------------------------
-- LibDataBroker + LibDBIcon are optional: if they failed to load, the addon still
-- works and the minimap switch is simply disabled.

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
            local looted = ns.LootedTodayList()
            if #looted > 0 then
                tooltip:AddLine(" ")
                tooltip:AddLine("Looted today:")
                for _, name in ipairs(looted) do
                    tooltip:AddLine("|cffffffff" .. name .. "|r")
                end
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

-- Settings menu ------------------------------------------------------------------
-- Drawn from flat colour textures rather than Blizzard templates, so it looks the
-- same on every client and can be re-skinned per theme. Every themed piece registers
-- a painter with Skin(); ns.ApplyTheme() repaints them all.

local WIDTH, PAD = 300, 14
local INNER = WIDTH - PAD * 2

local options
local painters = {}

local function Skin(painter)
    painters[#painters + 1] = painter
end

function ns.ApplyTheme()
    local theme = ns.GetTheme()
    for _, painter in ipairs(painters) do painter(theme) end
    ns.ApplySettings()
end

local function Colour(texture, colour, alpha)
    texture:SetColorTexture(colour[1], colour[2], colour[3], alpha or 1)
end

local function Lighten(colour, factor)
    return {
        math.min(colour[1] * factor, 1),
        math.min(colour[2] * factor, 1),
        math.min(colour[3] * factor, 1),
    }
end

local function Label(parent, size, flags)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(STANDARD_TEXT_FONT, size, flags or "")
    return label
end

local function Click()
    pcall(PlaySound, 856) -- checkbox tick
end

-- One-pixel outline; returns a function that sets its colour
local function Outline(frame, layer)
    local edges = {}
    for i = 1, 4 do edges[i] = frame:CreateTexture(nil, layer or "BORDER") end
    edges[1]:SetPoint("TOPLEFT") edges[1]:SetPoint("TOPRIGHT") edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT") edges[2]:SetPoint("BOTTOMRIGHT") edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT") edges[3]:SetPoint("BOTTOMLEFT") edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT") edges[4]:SetPoint("BOTTOMRIGHT") edges[4]:SetWidth(1)
    return function(colour, alpha)
        for i = 1, 4 do Colour(edges[i], colour, alpha) end
    end
end

local function SectionTitle(parent, label, y)
    local title = Label(parent, 10)
    title:SetPoint("TOPLEFT", PAD + 8, y)
    title:SetText(label)
    Skin(function(theme)
        title:SetTextColor(theme.accent[1], theme.accent[2], theme.accent[3])
    end)
end

local function Divider(parent, y)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 1, y)
    line:SetPoint("TOPRIGHT", -1, y)
    Skin(function(theme) Colour(line, theme.border) end)
end

-- A full-width row with the label on the left and an on/off switch on the right
local function MakeToggle(parent, label, y, get, set)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(INNER, 26)
    row:SetPoint("TOPLEFT", PAD, y)

    local hover = row:CreateTexture(nil, "BACKGROUND")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.05)
    hover:Hide()
    row:SetScript("OnEnter", function() hover:Show() end)
    row:SetScript("OnLeave", function() hover:Hide() end)

    local text = Label(row, 12)
    text:SetPoint("LEFT", 8, 0)
    text:SetText(label)

    local track = row:CreateTexture(nil, "ARTWORK")
    track:SetSize(32, 14)
    track:SetPoint("RIGHT", -8, 0)

    local knob = row:CreateTexture(nil, "OVERLAY")
    knob:SetSize(12, 10)

    local function Paint(theme)
        local on = get()
        knob:ClearAllPoints()
        if on then
            knob:SetPoint("RIGHT", track, "RIGHT", -2, 0)
            Colour(track, theme.accent)
            knob:SetColorTexture(1, 1, 1, 1)
            text:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
        else
            knob:SetPoint("LEFT", track, "LEFT", 2, 0)
            Colour(track, theme.raised)
            Colour(knob, theme.muted)
            text:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
        end
    end

    row:SetScript("OnClick", function()
        set(not get())
        Click()
        Paint(ns.GetTheme())
    end)
    Skin(Paint)
    return row
end

-- isDisabled, if given, greys the slider out and locks it whenever it returns true
local function MakeSlider(parent, label, y, minValue, maxValue, get, set, isDisabled)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(INNER, 36)
    holder:SetPoint("TOPLEFT", PAD, y)

    local name = Label(holder, 12)
    name:SetPoint("TOPLEFT", 8, 0)
    name:SetText(label)

    local value = Label(holder, 12)
    value:SetPoint("TOPRIGHT", -8, 0)

    local slider = CreateFrame("Slider", nil, holder)
    slider:SetOrientation("HORIZONTAL")
    slider:SetHeight(14)
    slider:SetPoint("BOTTOMLEFT", 8, 2)
    slider:SetPoint("BOTTOMRIGHT", -8, 2)
    slider:EnableMouse(true)
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end

    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(4)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(8, 14)
    thumb:SetColorTexture(1, 1, 1, 1)
    slider:SetThumbTexture(thumb)

    -- The filled part of the track simply stretches from the left edge to the thumb
    local fill = slider:CreateTexture(nil, "ARTWORK")
    fill:SetHeight(4)
    fill:SetPoint("LEFT")
    fill:SetPoint("RIGHT", thumb, "CENTER")

    slider:SetScript("OnValueChanged", function(_, raw)
        local rounded = math.floor(raw + 0.5)
        value:SetText(rounded)
        if rounded ~= get() then set(rounded) end
    end)

    Skin(function(theme)
        Colour(track, theme.raised)
        Colour(fill, theme.accent)
        name:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
        value:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
        value:SetText(get())
        slider:SetValue(get())
        local disabled = isDisabled and isDisabled() or false
        slider:EnableMouse(not disabled)
        holder:SetAlpha(disabled and 0.4 or 1)
    end)
    return holder
end

-- Primary buttons are filled with the accent colour; secondary ones are a quiet
-- outlined panel so they don't compete with the primary action.
local function MakeButton(parent, label, onClick, secondary)
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(28)

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    local setOutline = secondary and Outline(button)

    local text = Label(button, 12)
    text:SetPoint("CENTER")
    text:SetText(label)

    local hovered = false
    local function Paint(theme)
        if secondary then
            Colour(background, hovered and Lighten(theme.raised, 1.5) or theme.raised)
            setOutline(hovered and theme.accent or theme.border)
            text:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
        else
            Colour(background, hovered and Lighten(theme.accent, 1.25) or theme.accent)
            text:SetTextColor(1, 1, 1)
        end
    end
    button:SetScript("OnEnter", function() hovered = true Paint(ns.GetTheme()) end)
    button:SetScript("OnLeave", function() hovered = false Paint(ns.GetTheme()) end)
    button:SetScript("OnClick", function()
        Click()
        onClick()
    end)
    Skin(Paint)
    return button
end

-- One row that steps through the themes: "Theme        <  Horde  >".
-- The arrows go back and forward; clicking anywhere else on the row goes forward.
local function MakeThemeCycler(parent, y)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(INNER, 26)
    row:SetPoint("TOPLEFT", PAD, y)

    local hover = row:CreateTexture(nil, "BACKGROUND")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.05)
    hover:Hide()

    local label = Label(row, 12)
    label:SetPoint("LEFT", 8, 0)
    label:SetText("Theme")

    local function Step(direction)
        local order = ns.themeOrder
        local current = 1
        for index, key in ipairs(order) do
            if key == ns.GetThemeKey() then current = index end
        end
        ns.db.theme = order[(current - 1 + direction) % #order + 1]
        Click()
        ns.ApplyTheme()
    end

    local function Arrow(glyph, direction)
        local arrow = CreateFrame("Button", nil, row)
        arrow:SetSize(20, 26)
        local text = Label(arrow, 13)
        text:SetPoint("CENTER")
        text:SetText(glyph)
        arrow:SetScript("OnClick", function() Step(direction) end)
        arrow:SetScript("OnEnter", function()
            hover:Show()
            text:SetTextColor(1, 1, 1)
        end)
        arrow:SetScript("OnLeave", function()
            hover:Hide()
            local muted = ns.GetTheme().muted
            text:SetTextColor(muted[1], muted[2], muted[3])
        end)
        Skin(function(theme)
            text:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
        end)
        return arrow
    end

    local nextArrow = Arrow(">", 1)
    nextArrow:SetPoint("RIGHT", -2, 0)

    -- Fixed width so the arrows stay put as the name changes
    local name = Label(row, 12)
    name:SetWidth(70)
    name:SetJustifyH("CENTER")
    name:SetPoint("RIGHT", nextArrow, "LEFT", 0, 0)

    local previousArrow = Arrow("<", -1)
    previousArrow:SetPoint("RIGHT", name, "LEFT", 0, 0)

    row:SetScript("OnClick", function() Step(1) end)
    row:SetScript("OnEnter", function() hover:Show() end)
    row:SetScript("OnLeave", function() hover:Hide() end)

    Skin(function(theme)
        label:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
        name:SetText(theme.name)
        name:SetTextColor(theme.accent[1], theme.accent[2], theme.accent[3])
    end)
    return row
end

-- Boss list -----------------------------------------------------------------------
-- A panel beside the menu listing every boss killed so far and what the addon will
-- do for it. Left-click a boss to step through learn / muted / always remind;
-- right-click to forget it. The mouse wheel scrolls.

local ROWS, ROW_HEIGHT = 18, 22
local bossPanel

-- The label and which theme colour to draw it in
local function BossStatus(name)
    local mode = ns.BossMode(name)
    if mode == "never" then return "Muted", "muted" end
    if mode == "always" then return "Always remind", "accent" end
    local learned = ns.LearnedStatus(name)
    local source = ns.IsBuiltIn(name) and " (list)" or ""
    if learned == "drops" then return "Drops Reals" .. source, "accent" end
    if learned == "nodrop" then return "No Reals" .. source, "muted" end
    return "Learning", "text"
end

local NEXT_MODE = { learn = "never", never = "always", always = "learn" }

local function BuildBossPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetWidth(WIDTH)
    panel:SetPoint("TOPLEFT", parent, "TOPRIGHT", 6, 0)
    panel:SetPoint("BOTTOMLEFT", parent, "BOTTOMRIGHT", 6, 0)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    panel:Hide()

    local background = panel:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    local setOutline = Outline(panel)

    local title = Label(panel, 15)
    title:SetPoint("TOPLEFT", PAD + 6, -18)
    title:SetText("Bosses")

    local help = Label(panel, 10)
    help:SetPoint("TOPLEFT", PAD + 6, -38)
    help:SetText("Left-click: learn / mute / always.  Right-click: forget.")

    Divider(panel, -54)

    local empty = Label(panel, 11)
    empty:SetPoint("TOPLEFT", PAD + 8, -70)
    empty:SetWidth(INNER - 16)
    empty:SetJustifyH("LEFT")
    empty:SetText("No bosses yet. Every boss you kill shows up here.")

    local pageText = Label(panel, 10)
    pageText:SetPoint("BOTTOM", 0, 11)

    local offset = 0
    local rows = {}

    local function Refresh()
        local theme = ns.GetTheme()
        local names = ns.BossList()
        local maxOffset = math.max(#names - ROWS, 0)
        offset = math.min(math.max(offset, 0), maxOffset)
        empty:SetShown(#names == 0)
        for index, row in ipairs(rows) do
            local name = names[offset + index]
            row.boss = name
            if name then
                local label, colourKey = BossStatus(name)
                local colour = theme[colourKey]
                row.name:SetText(name)
                row.name:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
                row.status:SetText(label)
                row.status:SetTextColor(colour[1], colour[2], colour[3])
                row:Show()
            else
                row:Hide()
            end
        end
        if #names > ROWS then
            pageText:SetText(("%d-%d of %d  |  scroll for more"):format(
                offset + 1, math.min(offset + ROWS, #names), #names))
        else
            pageText:SetText("")
        end
    end

    for index = 1, ROWS do
        local row = CreateFrame("Button", nil, panel)
        row:SetSize(INNER, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", PAD, -62 - (index - 1) * ROW_HEIGHT)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local hover = row:CreateTexture(nil, "BACKGROUND")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 1, 1, 0.05)
        hover:Hide()
        row:SetScript("OnEnter", function() hover:Show() end)
        row:SetScript("OnLeave", function() hover:Hide() end)

        row.status = Label(row, 11)
        row.status:SetPoint("RIGHT", -8, 0)
        row.status:SetJustifyH("RIGHT")

        row.name = Label(row, 12)
        row.name:SetPoint("LEFT", 8, 0)
        row.name:SetPoint("RIGHT", row.status, "LEFT", -8, 0)
        row.name:SetJustifyH("LEFT")
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end

        row:SetScript("OnClick", function(self, mouseButton)
            if not self.boss then return end
            if mouseButton == "RightButton" then
                ns.ForgetBoss(self.boss)
            else
                ns.SetBossMode(self.boss, NEXT_MODE[ns.BossMode(self.boss)])
            end
            Click()
            Refresh()
        end)
        rows[index] = row
    end

    panel:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta * 3
        Refresh()
    end)
    panel:SetScript("OnShow", Refresh)

    Skin(function(theme)
        Colour(background, theme.bg)
        setOutline(theme.border)
        title:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
        help:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
        empty:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
        pageText:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
        if panel:IsShown() then Refresh() end
    end)

    panel.Refresh = Refresh
    return panel
end

function ns.RefreshBossList()
    if bossPanel and bossPanel:IsShown() then bossPanel.Refresh() end
end

local function BuildOptions()
    local db = ns.db

    local frame = CreateFrame("Frame", "RealReminderOptions", UIParent)
    frame:SetSize(WIDTH, 550)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    tinsert(UISpecialFrames, "RealReminderOptions") -- close with Escape

    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    local setOutline = Outline(frame)

    -- Header: accent strip, Reals icon, title, live Reals count, close button
    local strip = frame:CreateTexture(nil, "ARTWORK")
    strip:SetHeight(2)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", -1, -1)

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(26, 26)
    icon:SetPoint("TOPLEFT", PAD + 6, -14)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- trim the built-in icon border

    local title = Label(frame, 15)
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 0)
    title:SetText("RealReminder")

    local countText = Label(frame, 11)
    countText:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 10, 0)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -10, -12)
    local closeText = Label(close, 14)
    closeText:SetPoint("CENTER")
    closeText:SetText("x")
    close:SetScript("OnClick", function() frame:Hide() end)
    close:SetScript("OnEnter", function() closeText:SetTextColor(1, 1, 1) end)
    close:SetScript("OnLeave", function()
        local muted = ns.GetTheme().muted
        closeText:SetTextColor(muted[1], muted[2], muted[3])
    end)

    Skin(function(theme)
        Colour(background, theme.bg)
        setOutline(theme.border)
        Colour(strip, theme.accent)
        icon:SetTexture(ns.RealIconID())
        title:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
        countText:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
        closeText:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
    end)

    Divider(frame, -54)

    -- Cues
    SectionTitle(frame, "CUES", -66)

    local function Setting(key)
        return function() return db[key] end, function(value)
            db[key] = value
            ns.ApplySettings()
        end
    end

    MakeToggle(frame, "On-screen alert", -82, Setting("alert"))
    MakeToggle(frame, "Sound", -108, Setting("sound"))
    MakeToggle(frame, "Chat reminder on boss kill", -134, Setting("chat"))
    MakeToggle(frame, "Chat message when you gain Reals", -160, Setting("pickup"))
    MakeToggle(frame, "Skip bosses already looted today", -186, Setting("skipLooted"))
    MakeToggle(frame, "Only bosses that drop Reals", -212, Setting("onlyDroppers"))
    MakeToggle(frame, "Keep alert up until you loot", -238,
        function() return db.untilLooted end,
        function(value)
            db.untilLooted = value
            ns.ApplySettings()
            ns.ApplyTheme() -- greys the duration slider in or out
        end)
    local minimapToggle = MakeToggle(frame, "Minimap icon", -264,
        function() return not db.minimap.hide end,
        SetMinimapShown)
    if not ns.HasMinimap() then
        minimapToggle:Disable()
        minimapToggle:SetAlpha(0.4)
    end

    Divider(frame, -298)

    -- Look
    SectionTitle(frame, "LOOK", -310)

    MakeSlider(frame, "Alert duration (seconds)", -328, 2, 15,
        function() return db.duration end,
        function(value) db.duration = value end,
        function() return db.untilLooted end)
    MakeSlider(frame, "Alert text size", -370, 16, 60,
        function() return db.fontSize end,
        function(value)
            db.fontSize = value
            ns.ApplySettings()
        end)

    MakeThemeCycler(frame, -412)

    Divider(frame, -448)

    -- Footer
    local resetWidth = 104
    local test = MakeButton(frame, "Test alert", ns.Test)
    test:SetPoint("TOPLEFT", PAD, -460)
    test:SetPoint("TOPRIGHT", -(PAD + resetWidth + 7), -460)

    local reset = MakeButton(frame, "Reset position", ns.ResetPosition, true)
    reset:SetWidth(resetWidth)
    reset:SetPoint("TOPRIGHT", -PAD, -460)

    bossPanel = BuildBossPanel(frame)
    local bosses = MakeButton(frame, "Boss list", function()
        bossPanel:SetShown(not bossPanel:IsShown())
    end, true)
    bosses:SetPoint("TOPLEFT", PAD, -494)
    bosses:SetPoint("TOPRIGHT", -PAD, -494)

    local hintText = Label(frame, 10)
    hintText:SetPoint("BOTTOM", 0, 11)
    hintText:SetText("Press Test alert, then drag the alert to move it")

    Skin(function(theme)
        hintText:SetTextColor(theme.muted[1], theme.muted[2], theme.muted[3])
    end)

    frame:SetScript("OnShow", function()
        local count = ns.RealCount()
        countText:SetText(count and (count .. " Reals  |  " .. ns.Version()) or ns.Version())
        ns.ApplyTheme()
        ns.SetPreview(true)
    end)
    frame:SetScript("OnHide", function()
        ns.SetPreview(false)
    end)

    return frame
end

function ns.ToggleOptions()
    if not options then options = BuildOptions() end
    options:SetShown(not options:IsShown())
end

function ns.OpenOptions()
    if not options then options = BuildOptions() end
    options:Show()
end

-- Game menu entries --------------------------------------------------------------
-- An entry under Options > AddOns. The real menu is our own window, so the page
-- there is just a short description and a button that opens it.

function ns.InitGameOptions()
    if ns.gameOptionsRegistered then return end

    local panel = CreateFrame("Frame")
    panel.name = "RealReminder"
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("RealReminder")

    local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    description:SetWidth(520)
    description:SetJustifyH("LEFT")
    description:SetText("Reminds you to loot your Tarnished Undermine Reals when a boss dies.\n\n"
        .. "You can also open the settings with /rr, /real or /reals, or from the minimap icon.")

    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(180, 24)
    open:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -16)
    open:SetText("Open RealReminder settings")
    open:SetScript("OnClick", function()
        -- Get the game's own options window out of the way first
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then
            HideUIPanel(SettingsPanel)
        end
        ns.OpenOptions()
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    else
        return
    end
    ns.gameOptionsRegistered = true
end

-- Entry in the minimap's addon list, on clients that have one. The TOC names this
-- function in AddonCompartmentFunc, which is why it has to be a global.
function RealReminder_OnAddonCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then
        ns.Test()
    else
        ns.ToggleOptions()
    end
end
