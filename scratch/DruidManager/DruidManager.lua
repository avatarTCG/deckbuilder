-- DruidManager: secure Cat/Bear paging for Blizzard action bars 2-5.
-- Stance changes are applied by secure state handlers so they remain usable
-- during combat. Configuration changes themselves are only applied out of combat.

local ADDON_NAME = ...
local BAR_IDS = { 2, 3, 4, 5 }

-- Match Blizzard's classic action-bar slot layout. Bar numbers here are the
-- visible bars after the main action bar: 2=bottom-left, 3=bottom-right,
-- 4=right, 5=left.
local BARS = {
    [2] = { buttonPrefix = "MultiBarBottomLeftButton", firstAction = 61 },
    [3] = { buttonPrefix = "MultiBarBottomRightButton", firstAction = 25 },
    [4] = { buttonPrefix = "MultiBarRightButton", firstAction = 37 },
    [5] = { buttonPrefix = "MultiBarLeftButton", firstAction = 49 },
}

-- Reserve distinct action-slot pages for each enabled bar. Bartender's
-- ActionBar supports states through page 18; these form pages start after the
-- stock 1-10 pages so that they don't overlap Blizzard's own form pages or
-- Bartender's customary 7/9 Cat/Bear pages.
local FIRST_CUSTOM_PAGE = 11
local ACTIONS_PER_PAGE = 12

local defaults = {
    enabledBars = {
        [2] = false,
        [3] = false,
        [4] = false,
        [5] = false,
    },
}

local _, playerClass = UnitClass("player")
local stateHeaders = {}

local function CopyDefaults(source, target)
    if type(target) ~= "table" then
        target = {}
    end
    for key, value in pairs(source) do
        if type(value) == "table" then
            target[key] = CopyDefaults(value, target[key])
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

local function GetPageStarts(barID)
    local catPage = FIRST_CUSTOM_PAGE + ((barID - 2) * 2)
    local catStart = ((catPage - 1) * ACTIONS_PER_PAGE) + 1
    local bearStart = catStart + ACTIONS_PER_PAGE
    return catStart, bearStart
end

local function CreateStateHeader(barID)
    if stateHeaders[barID] then
        return stateHeaders[barID]
    end

    local bar = BARS[barID]
    local header = CreateFrame(
        "Frame",
        "DruidManagerBar" .. barID .. "State",
        UIParent,
        "SecureHandlerStateTemplate"
    )

    for buttonIndex = 1, ACTIONS_PER_PAGE do
        local button = _G[bar.buttonPrefix .. buttonIndex]
        if not button then
            print(ADDON_NAME .. ": Could not find " .. bar.buttonPrefix .. buttonIndex .. ".")
            return nil
        end
        header:SetFrameRef("button" .. buttonIndex, button)
    end

    local catStart, bearStart = GetPageStarts(barID)
    local stateSnippet = ([=[
        local state = newstate
        local firstAction
        if state == "cat" then
            firstAction = %d
        elseif state == "bear" then
            firstAction = %d
        else
            firstAction = %d
        end

        for buttonIndex = 1, 12 do
            local button = self:GetFrameRef("button" .. buttonIndex)
            if button then
                button:SetAttribute("action", firstAction + buttonIndex - 1)
            end
        end
    ]=]):format(catStart, bearStart, bar.firstAction)

    header:SetAttribute("_onstate-form", stateSnippet)
    stateHeaders[barID] = header
    return header
end

local function ConfigureBar(barID, enabled)
    local header = CreateStateHeader(barID)
    if not header then
        return
    end

    UnregisterStateDriver(header, "form")
    if enabled and playerClass == "DRUID" then
        -- These are the same Forever Druid bonusbar indexes used by
        -- Bartender4: Cat=1, Bear=3. The state transition runs securely,
        -- including while the player is in combat.
        RegisterStateDriver(header, "form", "[bonusbar:1]cat;[bonusbar:3]bear;normal")
    else
        -- Restore the bar's normal action slots when disabled or on non-Druids.
        local bar = BARS[barID]
        for buttonIndex = 1, ACTIONS_PER_PAGE do
            local button = _G[bar.buttonPrefix .. buttonIndex]
            if button then
                button:SetAttribute("action", bar.firstAction + buttonIndex - 1)
            end
        end
    end
end

function DruidManager_ApplySettings()
    if InCombatLockdown() then
        return false
    end

    for _, barID in ipairs(BAR_IDS) do
        ConfigureBar(barID, DruidManagerDB.enabledBars[barID])
    end
    return true
end

local function SetCheckboxLabel(checkbox, text)
    -- Classic checkbutton templates expose the label through a named global;
    -- newer templates may also expose it as checkbox.Text.
    local label = checkbox.Text or _G[checkbox:GetName() .. "Text"]
    if label then
        label:SetText(text)
    end
end

local function RegisterOptionsPanel(panel)
    -- WoW Forever currently uses the classic Interface Options API. Keep the
    -- Settings API path as a compatibility fallback for clients that provide it.
    if InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    elseif Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, ADDON_NAME)
        Settings.RegisterAddOnCategory(category)
    else
        print(ADDON_NAME .. ": This client does not expose an addon options API.")
    end
end

local function CreateOptions()
    local panel = CreateFrame("Frame", "DruidManagerOptionsPanel", UIParent)
    panel.name = ADDON_NAME

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(ADDON_NAME)

    local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    description:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    description:SetJustifyH("LEFT")
    description:SetText("Choose which action bars get their own Cat and Bear action pages.")

    panel.checkButtons = {}
    local previous
    for _, barID in ipairs(BAR_IDS) do
        local checkboxName = "DruidManagerActionBar" .. barID .. "Check"
        local checkbox = CreateFrame(
            "CheckButton",
            checkboxName,
            panel,
            "InterfaceOptionsCheckButtonTemplate"
        )
        if previous then
            checkbox:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -4)
        else
            checkbox:SetPoint("TOPLEFT", description, "BOTTOMLEFT", -4, -12)
        end
        SetCheckboxLabel(checkbox, "Enable form pages for Action Bar " .. barID)
        checkbox.tooltipText = "Give this bar separate Cat and Bear action slots."
        checkbox:SetScript("OnClick", function(self)
            if InCombatLockdown() then
                self:SetChecked(not self:GetChecked())
                print(ADDON_NAME .. ": Change action-bar options out of combat.")
                return
            end

            DruidManagerDB.enabledBars[barID] = self:GetChecked() and true or false
            DruidManager_ApplySettings()
        end)
        panel.checkButtons[barID] = checkbox
        previous = checkbox
    end

    panel:SetScript("OnShow", function(self)
        for _, barID in ipairs(BAR_IDS) do
            self.checkButtons[barID]:SetChecked(DruidManagerDB.enabledBars[barID])
        end
    end)

    RegisterOptionsPanel(panel)
    return panel
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON_NAME then
            return
        end
        DruidManagerDB = CopyDefaults(defaults, DruidManagerDB)
        CreateOptions()
    elseif event == "PLAYER_LOGIN" then
        DruidManager_ApplySettings()
        self:UnregisterEvent("PLAYER_LOGIN")
    end
end)
