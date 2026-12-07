-- DruidManager: custom secure Cat/Bear action bars for WoW Forever.
-- Action buttons, state mappings, drag/drop, visual updates, and bindings use
-- Bartender4's LibActionButton-1.0 implementation directly.

local ADDON_NAME = ...
local BAR_IDS = { 2, 3, 4, 5 }
local BUTTONS_PER_BAR = 12
local ACTIONS_PER_PAGE = 12
local FIRST_CUSTOM_PAGE = 11

-- Visible Blizzard bar -> source frames, Blizzard binding commands, and
-- original action slots, matching Bartender4's bar mapping.
local BARS = {
    [2] = {
        buttonPrefix = "MultiBarBottomLeftButton",
        barFrame = "MultiBarBottomLeft",
        bindingPrefix = "MULTIACTIONBAR1BUTTON",
        firstAction = 61,
    },
    [3] = {
        buttonPrefix = "MultiBarBottomRightButton",
        barFrame = "MultiBarBottomRight",
        bindingPrefix = "MULTIACTIONBAR2BUTTON",
        firstAction = 49,
    },
    [4] = {
        buttonPrefix = "MultiBarRightButton",
        barFrame = "MultiBarRight",
        bindingPrefix = "MULTIACTIONBAR3BUTTON",
        firstAction = 25,
    },
    [5] = {
        buttonPrefix = "MultiBarLeftButton",
        barFrame = "MultiBarLeft",
        bindingPrefix = "MULTIACTIONBAR4BUTTON",
        firstAction = 37,
    },
}

local defaults = {
    enabledBars = {
        [2] = false,
        [3] = false,
        [4] = false,
        [5] = false,
    },
}

local _, playerClass = UnitClass("player")
local LAB = LibStub("LibActionButton-1.0")
local headers = {}
local originalBarShown = {}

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

local function GetBarPages(barID)
    local catPage = FIRST_CUSTOM_PAGE + ((barID - 2) * 2)
    return catPage, catPage + 1
end

local function CreateButton(header, barID, buttonIndex)
    -- LAB creates the SecureActionButton, secure click/drag wrappers, action
    -- state bookkeeping, button visuals/events, and drag/drop synchronization.
    local buttonID = (barID - 1) * BUTTONS_PER_BAR + buttonIndex
    local buttonName = "DruidManagerBar" .. barID .. "Button" .. buttonIndex
    local button = LAB:CreateButton(buttonID, buttonName, header, nil)

    local catPage, bearPage = GetBarPages(barID)
    local normalAction = BARS[barID].firstAction + buttonIndex - 1
    local catAction = ((catPage - 1) * ACTIONS_PER_PAGE) + buttonIndex
    local bearAction = ((bearPage - 1) * ACTIONS_PER_PAGE) + buttonIndex

    -- Match Bartender4 ActionBar: initialize state 0, then define the action
    -- for each page through LAB:SetState. LAB handles secure propagation and
    -- updates the button's internal state, texture, cooldown, and drag data.
    button:SetState(0, "action", normalAction)
    button:SetState(catPage, "action", catAction)
    button:SetState(bearPage, "action", bearAction)

    local sourceButton = _G[BARS[barID].buttonPrefix .. buttonIndex]
    if sourceButton then
        button:SetSize(sourceButton:GetSize())
        button:SetPoint("CENTER", sourceButton, "CENTER")
    else
        button:SetSize(36, 36)
        button:SetPoint("TOPLEFT", header, "TOPLEFT", (buttonIndex - 1) * 38, 0)
        print(ADDON_NAME .. ": Could not find " .. BARS[barID].buttonPrefix .. buttonIndex .. ".")
    end

    button:Show()
    button:SetAttribute("statehidden", nil)
    button:UpdateAction()
    return button
end

local function ReassignBindings(barID)
    if InCombatLockdown() then
        return
    end

    local header = headers[barID]
    if not header then
        return
    end

    -- Bartender4's ReassignBindings pattern: preserve the user's Blizzard
    -- bindings and override them to LAB's Keybind click handler on our buttons.
    ClearOverrideBindings(header)
    local bindingPrefix = BARS[barID].bindingPrefix
    for buttonIndex = 1, BUTTONS_PER_BAR do
        local button = header.buttons[buttonIndex]
        if button then
            local command = bindingPrefix .. buttonIndex
            for keyIndex = 1, select("#", GetBindingKey(command)) do
                local key = select(keyIndex, GetBindingKey(command))
                if key and key ~= "" then
                    SetOverrideBindingClick(header, false, key, button:GetName(), "Keybind")
                end
            end
        end
    end

    -- LAB normally updates its own HotKey text from click bindings; these
    -- buttons mirror Blizzard commands, so refresh display from those commands.
    for buttonIndex = 1, BUTTONS_PER_BAR do
        local button = header.buttons[buttonIndex]
        local hotkey = button and button.HotKey
        if hotkey then
            local keys = { GetBindingKey(bindingPrefix .. buttonIndex) }
            local labels = {}
            for _, key in ipairs(keys) do
                labels[#labels + 1] = GetBindingText(key, "KEY_")
            end
            if #labels > 0 then
                hotkey:SetText(table.concat(labels, ", "))
                hotkey:Show()
            else
                hotkey:SetText(RANGE_INDICATOR or "")
                hotkey:Hide()
            end
        end
    end
end

local function CreateCustomBar(barID)
    if headers[barID] then
        return headers[barID]
    end

    local header = CreateFrame(
        "Frame",
        "DruidManagerBar" .. barID .. "Header",
        UIParent,
        "SecureHandlerStateTemplate"
    )
    header.buttons = {}

    for buttonIndex = 1, BUTTONS_PER_BAR do
        header.buttons[buttonIndex] = CreateButton(header, barID, buttonIndex)
    end

    -- Same Bartender4 StateBar flow: the page state is stored on the header,
    -- then propagated through the "state" child-update channel. LAB buttons
    -- install _childupdate-state and apply their configured state action.
    header:SetAttribute("_onstate-page", [[
        if newstate == "possess" or newstate == "dragon" or newstate == "11" then
            if HasVehicleActionBar() then
                newstate = GetVehicleBarIndex()
            elseif HasOverrideActionBar() then
                newstate = GetOverrideBarIndex()
            elseif HasTempShapeshiftActionBar() then
                newstate = GetTempShapeshiftBarIndex()
            elseif HasBonusActionBar() then
                newstate = GetBonusBarIndex()
            else
                newstate = nil
            end
            if not newstate then
                newstate = 0
            end
        end
        self:SetAttribute("state", newstate)
        control:ChildUpdate("state", newstate)
    ]])

    headers[barID] = header
    return header
end

local function SetOriginalBarVisible(barID, visible)
    local frame = _G[BARS[barID].barFrame]
    if not frame then
        return
    end

    if originalBarShown[barID] == nil then
        originalBarShown[barID] = frame:IsShown()
    end
    frame:SetShown(visible and originalBarShown[barID] or false)
end

local function ConfigureBar(barID, enabled)
    local header = CreateCustomBar(barID)
    UnregisterStateDriver(header, "page")

    if enabled and playerClass == "DRUID" then
        local catPage, bearPage = GetBarPages(barID)
        -- The page driver is deliberately expressed like Bartender's page
        -- driver; it produces exactly the states mapped above on the LAB buttons.
        RegisterStateDriver(header, "page", ("[bonusbar:1]%d;[bonusbar:3]%d;0"):format(catPage, bearPage))
        header:Show()
        SetOriginalBarVisible(barID, false)
        ReassignBindings(barID)
    else
        header:Hide()
        ClearOverrideBindings(header)
        SetOriginalBarVisible(barID, true)
        if not InCombatLockdown() then
            for buttonIndex = 1, BUTTONS_PER_BAR do
                local button = header.buttons[buttonIndex]
                local normalAction = BARS[barID].firstAction + buttonIndex - 1
                button:SetState(0, "action", normalAction)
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
    local label = checkbox.Text or _G[checkbox:GetName() .. "Text"]
    if label then
        label:SetText(text)
    end
end

local function RegisterOptionsPanel(panel)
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
    description:SetText("Choose which bars get separate Cat and Bear action pages.")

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
        SetCheckboxLabel(checkbox, "Enable custom form pages for Action Bar " .. barID)
        checkbox.tooltipText = "Replace this Blizzard bar with a secure DruidManager bar."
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
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("UPDATE_BINDINGS")
loader:RegisterEvent("PLAYER_REGEN_ENABLED")
loader:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON_NAME then
            return
        end
        DruidManagerDB = CopyDefaults(defaults, DruidManagerDB)
        CreateOptions()
    elseif event == "PLAYER_LOGIN" then
        DruidManager_ApplySettings()
    elseif event == "UPDATE_BINDINGS" or event == "PLAYER_REGEN_ENABLED" then
        if not InCombatLockdown() then
            for _, barID in ipairs(BAR_IDS) do
                if DruidManagerDB and DruidManagerDB.enabledBars[barID] then
                    ReassignBindings(barID)
                end
            end
        end
    end
end)
