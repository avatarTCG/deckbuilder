-- DruidManager: custom secure Cat/Bear action bars for WoW Forever.
-- This follows Bartender4's StateBar/ActionBar flow: a secure page driver
-- changes the bar state, the header propagates "state" to its children, and
-- each secure action button resolves its action from its current state.

local ADDON_NAME = ...
local BAR_IDS = { 2, 3, 4, 5 }
local BUTTONS_PER_BAR = 12
local ACTIONS_PER_PAGE = 12
local FIRST_CUSTOM_PAGE = 11

-- Visible Blizzard bar -> source frames, Blizzard binding commands, and
-- original action slots. The mappings match Bartender4's ActionBars module.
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

local function RefreshActionButton(button)
    local action = button:GetAttribute("action")
    button.action = action

    local icon = button.icon or button.Icon
    local texture = action and GetActionTexture(action)
    if icon then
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

local function SetButtonHotkey(button, barID, buttonIndex)
    local hotkey = button.HotKey or button.HotKeyText
    if not hotkey then
        return
    end

    local keys = { GetBindingKey(BARS[barID].bindingPrefix .. buttonIndex) }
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

local function CreateButton(header, barID, buttonIndex)
    local button = CreateFrame(
        "CheckButton",
        "DruidManagerBar" .. barID .. "Button" .. buttonIndex,
        header,
        "ActionButtonTemplate, SecureActionButtonTemplate"
    )
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:RegisterForDrag("LeftButton", "RightButton")
    button:SetAttribute("type", "action")

    local catPage, bearPage = GetBarPages(barID)
    local normalAction = BARS[barID].firstAction + buttonIndex - 1
    local catAction = ((catPage - 1) * ACTIONS_PER_PAGE) + buttonIndex
    local bearAction = ((bearPage - 1) * ACTIONS_PER_PAGE) + buttonIndex

    -- Bartender's LAB buttons keep a type/action mapping per page state.
    -- These secure attributes are the action-button equivalent: the child
    -- state handler selects the mapped action when the header changes page.
    button:SetAttribute("action-0", normalAction)
    button:SetAttribute("action-" .. catPage, catAction)
    button:SetAttribute("action-" .. bearPage, bearAction)
    button:SetAttribute("state", "0")
    button:SetAttribute("action", normalAction)

    button:SetAttribute("_childupdate-state", [[
        local state = message
        local action = self:GetAttribute("action-" .. state)
        self:SetAttribute("state", state)
        self:SetAttribute("type", "action")
        self:SetAttribute("action", action)
        self:CallMethod("RefreshActionButton")
    ]])
    button.RefreshActionButton = RefreshActionButton

    button:SetScript("OnEvent", function(self)
        RefreshActionButton(self)
    end)
    for _, event in ipairs({
        "ACTIONBAR_SLOT_CHANGED",
        "ACTIONBAR_UPDATE_COOLDOWN",
        "ACTIONBAR_UPDATE_USABLE",
        "PLAYER_ENTERING_WORLD",
    }) do
        button:RegisterEvent(event)
    end

    button:SetScript("OnShow", RefreshActionButton)
    button:SetScript("OnAttributeChanged", function(self, attribute)
        if attribute == "action" then
            RefreshActionButton(self)
        end
    end)

    -- Blizzard drag handlers use button.action, refreshed above whenever
    -- the secure page/state changes, so drag-and-drop targets the displayed slot.
    if ActionButton_OnDragStart then
        button:SetScript("OnDragStart", ActionButton_OnDragStart)
    end
    if ActionButton_OnReceiveDrag then
        button:SetScript("OnReceiveDrag", ActionButton_OnReceiveDrag)
    end

    local sourceButton = _G[BARS[barID].buttonPrefix .. buttonIndex]
    if sourceButton then
        button:SetPoint("CENTER", sourceButton, "CENTER")
        button:SetSize(sourceButton:GetSize())
    else
        button:SetSize(36, 36)
        button:SetPoint("TOPLEFT", header, "TOPLEFT", (buttonIndex - 1) * 38, 0)
        print(ADDON_NAME .. ": Could not find " .. BARS[barID].buttonPrefix .. buttonIndex .. ".")
    end

    button:Show()
    RefreshActionButton(button)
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

    -- Match Bartender4: override each Blizzard binding command with a click
    -- binding to the corresponding custom button; do not rewrite user bindings.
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

            SetButtonHotkey(button, barID, buttonIndex)
            local sourceButton = _G[BARS[barID].buttonPrefix .. buttonIndex]
            if sourceButton and sourceButton.HotKey and button.HotKey then
                sourceButton.HotKey:SetText(button.HotKey:GetText())
                sourceButton.HotKey:SetShown(button.HotKey:IsShown())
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

    -- Bartender StateBar's page transition sets the header state then
    -- propagates that page state to the action buttons.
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
    frame:SetShown(visible and originalBarShown[barID] or false)
end

local function ConfigureBar(barID, enabled)
    local header = CreateCustomBar(barID)
    UnregisterStateDriver(header, "page")

    if enabled and playerClass == "DRUID" then
        local catPage, bearPage = GetBarPages(barID)
        -- Bartender registers a "page" driver and propagates its numeric page
        -- through the secure "state" channel. Use the same Forever bonusbar
        -- indexes and this bar's distinct Cat/Bear page IDs.
        local driver = ("[bonusbar:1]%d;[bonusbar:3]%d;0"):format(catPage, bearPage)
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
                RefreshActionButton(button)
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
