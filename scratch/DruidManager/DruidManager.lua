-- DruidManager: standalone secure action bars for WoW Forever.
-- The button/page architecture is based on Bartender4's StateBar and
-- ActionBar flow, implemented here without a Bartender or LibActionButton
-- runtime dependency.

local ADDON_NAME = ...
local BAR_IDS = { 2, 3, 4, 5 }
local BUTTONS_PER_BAR = 12
local ACTIONS_PER_PAGE = 12

-- Keep form page state IDs away from Bartender's reserved vehicle/possess
-- states (notably 11). Each bar has its own Cat/Bear state and action slots.
local FIRST_CUSTOM_STATE = 13

-- Blizzard bar id -> source frames, binding commands, and its normal slots.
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
    enabledBars = { [2] = false, [3] = false, [4] = false, [5] = false },
}

local _, playerClass = UnitClass("player")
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

local function GetBarStates(barID)
    local catState = FIRST_CUSTOM_STATE + ((barID - 2) * 2)
    return catState, catState + 1
end

local function GetBarActions(barID, buttonIndex)
    local catState, bearState = GetBarStates(barID)
    local catAction = (catState - 1) * ACTIONS_PER_PAGE + buttonIndex
    local bearAction = (bearState - 1) * ACTIONS_PER_PAGE + buttonIndex
    local normalAction = BARS[barID].firstAction + buttonIndex - 1
    return normalAction, catAction, bearAction
end

-- Bartender's action buttons refresh their visual state after secure
-- UpdateState. Keep the action-button template's own scripts and run its
-- standard refresh routines rather than replacing those handlers.
local function RefreshButton(button)
    local action = button:GetAttribute("action")
    button.action = action

    if ActionButton_Update then
        ActionButton_Update(button)
    else
        local icon = button.icon or button.Icon
        local texture = action and GetActionTexture(action)
        if icon then
            icon:SetTexture(texture)
            if texture then icon:Show() else icon:Hide() end
        end
        if button.Count then
            local count = action and HasAction(action) and GetActionCount(action) or 0
            button.Count:SetText(count and count > 1 and count or "")
        end
        if button.cooldown and action and HasAction(action) and ActionButton_UpdateCooldown then
            ActionButton_UpdateCooldown(button)
        elseif button.cooldown then
            button.cooldown:Hide()
        end
    end
end

local function RefreshHotkey(button, barID, buttonIndex)
    local hotkey = button.HotKey or button.HotKeyText
    if not hotkey then
        return
    end

    local keys = { GetBindingKey(BARS[barID].bindingPrefix .. buttonIndex) }
    local labels = {}
    for _, key in ipairs(keys) do
        if key and key ~= "" then
            labels[#labels + 1] = GetBindingText(key, "KEY_")
        end
    end
    if #labels > 0 then
        hotkey:SetText(table.concat(labels, ", "))
        hotkey:Show()
    else
        hotkey:SetText(RANGE_INDICATOR or "")
        hotkey:Hide()
    end
end

local function CreateButton(header, barID, buttonIndex)
    local buttonName = "DruidManagerBar" .. barID .. "Button" .. buttonIndex
    local button = CreateFrame(
        "CheckButton",
        buttonName,
        header,
        "ActionButtonTemplate, SecureActionButtonTemplate"
    )
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:RegisterForDrag("LeftButton", "RightButton")

    local normalAction, catAction, bearAction = GetBarActions(barID, buttonIndex)
    local catState, bearState = GetBarStates(barID)

    -- Bartender's LAB buttons use a state -> type/action map. This native
    -- secure equivalent uses action-<state> attributes and a restricted child
    -- update to activate the appropriate action slot on a page transition.
    button:SetAttribute("type", "action")
    button:SetAttribute("state", "0")
    button:SetAttribute("action-0", normalAction)
    button:SetAttribute("action-" .. catState, catAction)
    button:SetAttribute("action-" .. bearState, bearAction)
    button:SetAttribute("action", normalAction)
    button:SetAttribute("_childupdate-state", [[
        local state = tostring(message)
        self:SetAttribute("state", state)
        self:SetAttribute("type", "action")
        self:SetAttribute("action", self:GetAttribute("action-" .. state))
        self:CallMethod("RefreshActionButton")
    ]])
    button.RefreshActionButton = RefreshButton

    -- Preserve the ActionButtonTemplate's handlers for click, drag/drop,
    -- cooldowns, tooltips, and usability. Hook only for our custom action slots.
    button:HookScript("OnEvent", function(self, event)
        if event == "ACTIONBAR_SLOT_CHANGED"
            or event == "ACTIONBAR_UPDATE_COOLDOWN"
            or event == "ACTIONBAR_UPDATE_USABLE"
            or event == "PLAYER_ENTERING_WORLD"
        then
            RefreshButton(self)
        end
    end)
    button:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
    button:RegisterEvent("ACTIONBAR_UPDATE_COOLDOWN")
    button:RegisterEvent("ACTIONBAR_UPDATE_USABLE")
    button:RegisterEvent("PLAYER_ENTERING_WORLD")
    button:HookScript("OnAttributeChanged", function(self, attribute)
        if attribute == "action" then
            RefreshButton(self)
        end
    end)

    local sourceButton = _G[BARS[barID].buttonPrefix .. buttonIndex]
    if sourceButton then
        button:SetSize(sourceButton:GetSize())
        button:SetPoint("CENTER", sourceButton, "CENTER")
        button:SetFrameLevel(sourceButton:GetFrameLevel() + 2)
    else
        button:SetSize(36, 36)
        button:SetPoint("TOPLEFT", header, "TOPLEFT", (buttonIndex - 1) * 38, 0)
        print(ADDON_NAME .. ": Could not find " .. BARS[barID].buttonPrefix .. buttonIndex .. ".")
    end

    button:Show()
    RefreshButton(button)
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

    ClearOverrideBindings(header)
    local bindingPrefix = BARS[barID].bindingPrefix
    for buttonIndex = 1, BUTTONS_PER_BAR do
        local button = header.buttons[buttonIndex]
        if button then
            local command = bindingPrefix .. buttonIndex
            for keyIndex = 1, select("#", GetBindingKey(command)) do
                local key = select(keyIndex, GetBindingKey(command))
                if key and key ~= "" then
                    SetOverrideBindingClick(header, false, key, button:GetName(), "LeftButton")
                end
            end
            RefreshHotkey(button, barID, buttonIndex)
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
    header:SetFrameStrata("HIGH")

    for buttonIndex = 1, BUTTONS_PER_BAR do
        header.buttons[buttonIndex] = CreateButton(header, barID, buttonIndex)
    end

    -- This is Bartender StateBar's essential page flow: a page state is
    -- received by the secure header, stored, then sent to all child buttons.
    header:SetAttribute("_onstate-page", [[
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
    -- Hide (do not merely set alpha to zero): invisible Blizzard buttons must
    -- not intercept mouse input or drag-and-drop over the custom replacements.
    frame:SetShown(visible and originalBarShown[barID] or false)
end

local function ConfigureBar(barID, enabled)
    local header = CreateCustomBar(barID)
    UnregisterStateDriver(header, "page")

    if enabled and playerClass == "DRUID" then
        local catState, bearState = GetBarStates(barID)
        -- Forever's Druid bonusbar indexes match Bartender's stance map:
        -- cat=1 and bear=3. The normal state is zero.
        local driver = ("[bonusbar:1]%d;[bonusbar:3]%d;0"):format(catState, bearState)
        RegisterStateDriver(header, "page", driver)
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
                button:SetAttribute("action-0", normalAction)
                button:SetAttribute("action", normalAction)
                button:SetAttribute("state", "0")
                RefreshButton(button)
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
