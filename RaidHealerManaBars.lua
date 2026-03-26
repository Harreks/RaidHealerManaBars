local barDefaults = {
    point = 'TOP',
    x = 0,
    y = -600,
    height = 30,
    width = 250,
    classColor = true,
    onlyInsideRaid = false,
    color = { r = 0, g = 0, b = 0.7 }
}

local activeProfile = nil
local barsContainer = CreateFrame('Frame', 'RaidHealerManaBars', UIParent)
barsContainer.activeBarAmount = 0
barsContainer.barList = {}
barsContainer.unitBarMap = {}

local function DarkenClassColor(color)
    local factor = 0.7
    local newColor = {
        r = color.r * factor,
        g = color.g * factor,
        b = color.b * factor
    }
    return newColor
end

local exampleColors = {
    [1] = DarkenClassColor(C_ClassColor.GetClassColor('SHAMAN')),
    [2] = DarkenClassColor(C_ClassColor.GetClassColor('PALADIN')),
    [3] = DarkenClassColor(C_ClassColor.GetClassColor('PRIEST')),
    [4] = DarkenClassColor(C_ClassColor.GetClassColor('EVOKER')),
}

local function ChangeBarsWidth(width)
    barsContainer:SetWidth(width)
    for _, wrapper in ipairs(barsContainer.barList) do
        wrapper.bar:SetWidth(width)
    end
end

local function ChangeBarsHeight(height)
    barsContainer:SetHeight(height * #barsContainer.barList)
    for index, wrapper in ipairs(barsContainer.barList) do
        wrapper.bar:SetHeight(height)
        wrapper.bar:ClearAllPoints()
        local offset = (height * (index - 1)) * -1
        wrapper.bar:SetPoint('TOP', barsContainer, 'TOP', 0, offset)
    end
end

local function UpdateBar(unit)
    local unitCurrentMana = UnitPower(unit, Enum.PowerType.Mana)
    local unitPercentMana = format("%.0f", UnitPowerPercent(unit, Enum.PowerType.Mana, false, CurveConstants.ScaleTo100))
    local unitBarIndex = barsContainer.unitBarMap[unit]
    local barWrapper = barsContainer.barList[unitBarIndex]
    barWrapper.bar:SetValue(unitCurrentMana)
    barWrapper.percent:SetText(unitPercentMana)
end

local function CreateBar()
    local newBar = {}
    local barCount = #barsContainer.barList
    local index = barCount + 1
    local color = barDefaults.color
    local offset, width, height
    if activeProfile then
        offset = barCount * RaidHealerManaBarsDB[activeProfile].height * -1
        width = RaidHealerManaBarsDB[activeProfile].width
        height = RaidHealerManaBarsDB[activeProfile].height
    else
        offset = barCount * barDefaults.height * -1
        width = barDefaults.width
        height = barDefaults.height
    end

    newBar.bar = CreateFrame("StatusBar", nil, barsContainer)
    newBar.bar:SetPoint("TOP", barsContainer, "TOP", 0, offset)
    newBar.bar:SetSize(width, height)
    newBar.bar:SetStatusBarTexture("Interface/Buttons/WHITE8x8")
    newBar.bar:SetStatusBarColor(color.r, color.g, color.b, 1)

    newBar.background = newBar.bar:CreateTexture(nil, "BACKGROUND")
    newBar.background:SetAllPoints(newBar.bar)
    newBar.background:SetColorTexture(0, 0, 0, 1)

    newBar.name = newBar.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    newBar.name:SetPoint("LEFT", newBar.bar, "LEFT", 5, 0)
    newBar.name:SetShadowColor(0, 0, 0, 1)
    newBar.name:SetShadowOffset(-1, -1)
    newBar.name:SetScale(1.3)

    newBar.percent = newBar.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    newBar.percent:SetPoint("RIGHT", newBar.bar, "RIGHT", -5, 0)
    newBar.percent:SetShadowColor(0, 0, 0, 1)
    newBar.percent:SetShadowOffset(-1, -1)
    newBar.percent:SetScale(1.3)

    newBar.active = false
    newBar.bar:Hide()

    barsContainer.barList[index] = newBar
    return index
end

local function AssignBarToUnit(unit)
    local foundBar = false
    local selectedBarIndex
    local unitMaxMana = UnitPowerMax(unit, Enum.PowerType.Mana)
    local unitName = UnitName(unit)

    for index, bar in pairs(barsContainer.barList) do
        if not bar.active then
            selectedBarIndex = index
            foundBar = true
            break
        end
    end

    if not foundBar then
        selectedBarIndex = CreateBar()
    end

    local selectedBar = barsContainer.barList[selectedBarIndex]
    selectedBar.bar:SetMinMaxValues(0, unitMaxMana)
    if barDefaults.classColor then
        local unitClass = UnitClassBase(unit)
        if unitClass then
            local classColor = DarkenClassColor(C_ClassColor.GetClassColor(unitClass))
            selectedBar.bar:SetStatusBarColor(classColor.r, classColor.g, classColor.b, 1)
        end
    end
    selectedBar.name:SetText(unitName)
    barsContainer.unitBarMap[unit] = selectedBarIndex
    UpdateBar(unit)
    barsContainer.activeBarAmount = barsContainer.activeBarAmount + 1
    if activeProfile then
        barsContainer:SetHeight(RaidHealerManaBarsDB[activeProfile].height * barsContainer.activeBarAmount)
    else
        barsContainer:SetHeight(barDefaults.height * barsContainer.activeBarAmount)
    end
    selectedBar.active = true
    selectedBar.bar:Show()
end

local function SetupManaBars()
    barsContainer.activeBarAmount = 0
    barsContainer.unitBarMap = {}
    for _, barWrapper in pairs(barsContainer.barList) do
        barWrapper.active = false
        barWrapper.bar:Hide()
    end

    if IsInGroup() then
        if IsInRaid() then
            local groupSize = GetNumGroupMembers()
            for i = 1, groupSize do
                local unit = 'raid' .. i
                local unitRole = UnitGroupRolesAssigned(unit)
                if unitRole == "HEALER" then
                    AssignBarToUnit(unit)
                end
            end
        elseif activeProfile and RaidHealerManaBarsDB[activeProfile] and not RaidHealerManaBarsDB[activeProfile].onlyInsideRaid then
            for i = 1, 4 do
                local unit = 'party' .. i
                local unitRole = UnitGroupRolesAssigned(unit)
                if unitRole == "HEALER" then
                    AssignBarToUnit(unit)
                end
            end
            if UnitGroupRolesAssigned('player') == "HEALER" then
                AssignBarToUnit('player')
            end
        end

    end
end

local loginTrack = CreateFrame("Frame")
loginTrack:RegisterEvent('PLAYER_LOGIN')
loginTrack:SetScript("OnEvent", function()
    RaidHealerManaBarsDB = RaidHealerManaBarsDB or {}

    local function EditModePositionChanged(_, layout, point, x, y)
        RaidHealerManaBarsDB[layout].point = point
        RaidHealerManaBarsDB[layout].x = x
        RaidHealerManaBarsDB[layout].y = y
    end

    SetupManaBars()

    local events = {
        "UNIT_POWER_UPDATE",
        "GROUP_ROSTER_UPDATE",
        "PLAYER_ROLES_ASSIGNED"
    }

    for _, event in ipairs(events) do
        barsContainer:RegisterEvent(event)
    end

    barsContainer:SetScript("OnEvent", function(self, event, unit, powerType)
        if event == "UNIT_POWER_UPDATE" and powerType == "MANA" and barsContainer.unitBarMap[unit] then
            UpdateBar(unit)
        elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" then
            SetupManaBars()
        end
    end)

    local LEM = LibStub('LibEditMode')

    LEM:RegisterCallback('enter', function()
        barsContainer.activeBarAmount = 0
        barsContainer.unitBarMap = {}
        for _, barWrapper in pairs(barsContainer.barList) do
            barWrapper.active = false
            barWrapper.bar:Hide()
        end
        barsContainer:SetHeight(RaidHealerManaBarsDB[activeProfile].height * 4)

        for i = 1, 4 do
            if not barsContainer.barList[i] then
                CreateBar()
            end
            local barWrapper = barsContainer.barList[i]
            barWrapper.bar:Show()
            local placeholderName = 'Player' .. i
            barWrapper.name:SetText(placeholderName)
            barWrapper.bar:SetMinMaxValues(0, 100)
            local percent = 125 - (25 * i)
            barWrapper.bar:SetValue(percent)
            barWrapper.percent:SetText(percent)
            local color = exampleColors[i]
            barWrapper.bar:SetStatusBarColor(color.r, color.g, color.b, 1)
        end

    end)

    LEM:RegisterCallback('exit', function()
        SetupManaBars()
    end)

    LEM:RegisterCallback('layout', function(layout)
        activeProfile = layout
        if not RaidHealerManaBarsDB[layout] then
            RaidHealerManaBarsDB[layout] = CopyTable(barDefaults)
        end
        barsContainer:SetPoint(RaidHealerManaBarsDB[layout].point, RaidHealerManaBarsDB[layout].x, RaidHealerManaBarsDB[layout].y)
        barsContainer:SetSize(RaidHealerManaBarsDB[layout].width, RaidHealerManaBarsDB[layout].height * barsContainer.activeBarAmount)
        ChangeBarsWidth(RaidHealerManaBarsDB[layout].width)
        ChangeBarsHeight(RaidHealerManaBarsDB[layout].height)
    end)

    LEM:AddFrame(barsContainer, EditModePositionChanged, barDefaults)

    LEM:AddFrameSettings(barsContainer, {
        {
            name = 'Bar Width',
            kind = LEM.SettingType.Slider,
            default = barDefaults.width,
            get = function(layout)
                return RaidHealerManaBarsDB[layout].width
            end,
            set = function(layout, value)
                RaidHealerManaBarsDB[layout].width = value
                ChangeBarsWidth(value)
            end,
            minValue = 30,
            maxValue = 300,
            valueStep = 1
        },
        {
            name = 'Bar Height',
            kind = LEM.SettingType.Slider,
            default = barDefaults.height,
            get = function(layout)
                return RaidHealerManaBarsDB[layout].height
            end,
            set = function(layout, value)
                RaidHealerManaBarsDB[layout].height = value
                ChangeBarsHeight(value)
            end,
            minValue = 5,
            maxValue = 40,
            valueStep = 1
        },
        {
            name = 'Show Only In Raid',
            kind = LEM.SettingType.Checkbox,
            default = barDefaults.onlyInsideRaid,
            get = function(layout)
                return RaidHealerManaBarsDB[layout].onlyInsideRaid
            end,
            set = function(layout, value)
                RaidHealerManaBarsDB[layout].onlyInsideRaid = value
            end
        }
    })

end)