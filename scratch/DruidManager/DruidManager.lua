-- DruidManager: custom secure Cat/Bear action bars for WoW Forever.
-- Form changes are handled by secure state drivers, while buttons use their
-- own state-specific action slots instead of changing Blizzard bar buttons.

local ADDON_NAME = ...
local BAR_IDS = { 2, 3, 4, 5 }
local BUTTONS_PER_BAR = 12

-- Visible Blizzard bar -> its button frames, binding commands, and default
-- action slots. This follows Bartender4's Blizzard bar mapping.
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

-- Each custom bar gets separate Cat/Bear pages, following Bartender's
-- per-button action-state mapping. Pages 11-18 occupy action slots 121-216.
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

local function GetCustomPageActions(barID, buttonIndex)
    local catPage = FIRST_CUSTOM_PAGE + ((barID - 2) * 2)
    local bearPage = catPage + 1
    local catAction = ((catPage - 1) * ACTIONS_PER_PAGE) + buttonIndex
    local bearAction = ((bearPage - 1) * ACTIONS_PER_PAGE) + buttonIndex
    return catAction, bearAction
end

local function GetButtonHotkey(button, barID, buttonIndex)
    local keys = { GetBindingKey(BARS[barID].bindingPrefix .. buttonIndex) }
    local hotkey = button.HotKey or button.HotKeyText
    if not hotkey then
        return
    end

    if #keys == 0 then
        hotkey:SetText(RANGE_INDICATOR or "")
        hotkey:Hide()
        return
    end

    local keyTexts = {}
    for _, key in ipairs(keys) do
        keyTexts[#keyTexts + 1] = GetBindingText(key, "KEY_")
    end
    hotkey:SetText(table.concat(keyTexts, ", "))
    hotkey:Show()
end

local function RefreshButton(button)
    local action = button:GetAttribute("action")
    button.action = action

    local icon = button.icon or button.Icon
    if icon then
        local texture = action and GetActionTexture(action)
        if texture then
            icon:SetTexture(texture)
            icon:Show()
        else
            icon:SetTexture(nil)
            icon:Hide()
        end
    end

    if button.Count and action and HasAction(action) then
        local count = GetActionCount(action)
        button.Count:SetText(count and count > 1 and count or "")
    elseif button.Count then
        button.Count:SetText("")
    end

    if button.cooldown and action and HasAction(action) and ActionButton_UpdateCooldown then
        ActionButton_UpdateCooldown(button)
    elseif button.cooldown then
        button.cooldown:Hide()
    end
end

local function CreateButton(header, barID, buttonIndex)
    local name = "DruidManagerBar" .. barID .. "Button" .. buttonIndex
    local button = CreateFrame(
        "CheckButton",
        name,
        header,
        "ActionButtonTemplate, SecureActionButtonTemplate"
    )
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:RegisterForDrag("LeftButton", "RightButton")
    button:SetAttribute("type", "action")

    local normalAction = BARS[barID].firstAction + buttonIndex - 1
    local catAction, bearAction = GetCustomPageActions(barID, buttonIndex)
    button:SetAttribute("action-normal", normalAction)
    button:SetAttribute("action-cat", catAction)
    button:SetAttribute("action-bear", bearAction)
    button:SetAttribute("action", normalAction)

    -- Bartender-style child state: the header propagates its secure form state
    -- and each custom secure button selects its corresponding action slot.
    button:SetAttribute("_childupdate-form", [[
        local action = self:GetAttribute("action-" .. message)
        self:SetAttribute("action", action)
        self:CallMethod("RefreshActionButton")
    ]])
    button.RefreshActionButton = RefreshButton

    button:SetScript("OnEvent", function(self)
        RefreshButton(self)
    end)
    for _, event in ipairs({
        "ACTIONBAR_SLOT_CHANGED",
        "ACTIONBAR_UPDATE_COOLDOWN",
        "ACTIONBAR_UPDATE_USABLE",
        "PLAYER_ENTERING_WORLD",
    }) do
        button:RegisterEvent(event)
    end

    button:SetScript("OnShow", RefreshButton)
    button:SetScript("OnAttributeChanged", function(self, attribute)
        if attribute == "action" then
            RefreshButton(self)
        end
    end)

    -- Use Blizzard's standard action-button drag handlers. The button.action
    -- field is refreshed whenever its secure form state changes, so drops and
    -- pickups target the currently displayed action slot rather than the
    -- overlapping Blizzard button.
    if ActionButton_OnDragStart then
        button:SetScript("OnDragStart", ActionButton_OnDragStart)
    end
    if ActionButton_OnReceiveDrag then
        button:SetScript("OnReceiveDrag", ActionButton_OnReceiveDrag)
    end

    local sourceButton = _G[BARS[barID].buttonPrefix .. buttonIndex]
    if sourceButton then
        button:ClearAllPoints()
        button:SetPoint("CENTER", sourceButton, "CENTER")
        button:SetSize(sourceButton:GetSize())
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
        local customButton = header.buttons[buttonIndex]
        if customButton then
            local command = bindingPrefix .. buttonIndex
            for keyIndex = 1, select("#", GetBindingKey(command)) do
                local key = select(keyIndex, GetBindingKey(command))
                if key and key ~= "" then
                    SetOverrideBindingClick(header, false, key, customButton:GetName(), "LeftButton")
                end
            end
            GetButtonHotkey(customButton, barID, buttonIndex)
            local sourceButton = _G[BARS[barID].buttonPrefix .. buttonIndex]
            if sourceButton and sourceButton.HotKey then
                -- Keep the visible Blizzard bar's hint synchronized too. It is
                -- revealed when the custom replacement is disabled.
                sourceButton.HotKey:SetText(customButton.HotKey and customButton.HotKey:GetText() or "")
                sourceButton.HotKey:SetShown(customButton.HotKey and customButton.HotKey:IsShown() or false)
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

    header:SetAttribute("_onstate-form", [[
        control:ChildUpdate("form", newstate)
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

    -- Alpha-zero frames still receive mouse and drag events. Hide the original
    -- bar completely so it cannot steal drops from the custom buttons.
    if visible then
        frame:SetShown(originalBarShown[barID])
    else
        frame:Hide()
    end
end

local function ConfigureBar(barID, enabled)
    local header = CreateCustomBar(barID)
    UnregisterStateDriver(header, "form")

    if enabled and playerClass == "DRUID" then
        RegisterStateDriver(header, "form", "[bonusbar:1]cat;[bonusbar:3]bear;normal")
        header:Show()
        SetOriginalBarVisible(barID, false)
        ReassignBindings(barID)
    else
        header:Hide()
        ClearOverrideBindings(header)
        SetOriginalBarVisible(barID, true)
        if not InCombatLockdown() then
            local normalState = "normal"
            for buttonIndex = 1, BUTTONS_PER_BAR do
                local button = header.buttons[buttonIndex]
                local normalAction = BARS[barID].firstAction + buttonIndex - 1
                button:SetAttribute("action", normalAction)
                button:SetAttribute("action-" .. normalState, normalAction)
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
