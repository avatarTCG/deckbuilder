-- DruidManager: standalone secure Cat/Bear action bars for WoW Forever.
-- The secure state flow and per-button action mapping follow Bartender4's
-- StateBar/ActionBar semantics, without a Bartender runtime dependency.

local ADDON_NAME = ...
local BAR_IDS = { 2, 3, 4, 5 }
local BUTTONS_PER_BAR = 12
local ACTIONS_PER_PAGE = 12
local CAT_STATE = 7
local BEAR_STATE = 9
local MAX_ACTION_PAGE = 18

-- Visible Blizzard bar -> source frames, binding commands, and normal slots.
local BARS = {
    [2] = { buttonPrefix = "MultiBarBottomLeftButton", barFrame = "MultiBarBottomLeft", bindingPrefix = "MULTIACTIONBAR1BUTTON", firstAction = 61 },
    [3] = { buttonPrefix = "MultiBarBottomRightButton", barFrame = "MultiBarBottomRight", bindingPrefix = "MULTIACTIONBAR2BUTTON", firstAction = 49 },
    [4] = { buttonPrefix = "MultiBarRightButton", barFrame = "MultiBarRight", bindingPrefix = "MULTIACTIONBAR3BUTTON", firstAction = 25 },
    [5] = { buttonPrefix = "MultiBarLeftButton", barFrame = "MultiBarLeft", bindingPrefix = "MULTIACTIONBAR4BUTTON", firstAction = 37 },
}

local defaults = { enabledBars = { [2] = false, [3] = false, [4] = false, [5] = false } }
local _, playerClass = UnitClass("player")
local headers, originalBarShown = {}, {}

local function CopyDefaults(source, target)
    if type(target) ~= "table" then target = {} end
    for key, value in pairs(source) do
        if type(value) == "table" then
            target[key] = CopyDefaults(value, target[key])
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

local function GetActionForState(barID, buttonIndex, state)
    state = tonumber(state) or 0
    if state == 0 then
        return BARS[barID].firstAction + buttonIndex - 1
    end
    -- Bartender ActionBar:SetState(k, "action", (k - 1) * 12 + offsetid)
    -- uses the received state as the actual action page. Cat/Bear states 7/9
    -- therefore mean action pages 7/9 (slots 73-84 and 97-108), not new pages
    -- 11-18. This deliberate shared mapping matches Bartender's semantics.
    if state >= 1 and state <= MAX_ACTION_PAGE then
        return (state - 1) * ACTIONS_PER_PAGE + buttonIndex
    end
end

local function RefreshButton(button)
    button.action = button:GetAttribute("action") or 0
    if ActionButton_Update then
        ActionButton_Update(button)
        return
    end
    local action = button.action
    local icon = button.icon or button.Icon
    local texture = action > 0 and GetActionTexture(action)
    if icon then
        icon:SetTexture(texture)
        if texture then icon:Show() else icon:Hide() end
    end
    if button.Count then
        local count = action > 0 and HasAction(action) and GetActionCount(action) or 0
        button.Count:SetText(count and count > 1 and count or "")
    end
    if button.cooldown and action > 0 and HasAction(action) and ActionButton_UpdateCooldown then
        ActionButton_UpdateCooldown(button)
    elseif button.cooldown then
        button.cooldown:Hide()
    end
end

local function RefreshHotkey(button, barID, buttonIndex)
    local hotkey = button.HotKey or button.HotKeyText
    if not hotkey then return end
    local keys = { GetBindingKey(BARS[barID].bindingPrefix .. buttonIndex) }
    local labels = {}
    for _, key in ipairs(keys) do
        if key and key ~= "" then labels[#labels + 1] = GetBindingText(key, "KEY_") end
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
    local name = "DruidManagerBar" .. barID .. "Button" .. buttonIndex
    local button = CreateFrame("CheckButton", name, header,
        "ActionButtonTemplate, SecureActionButtonTemplate")
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:RegisterForDrag("LeftButton", "RightButton")

    button:SetAttribute("type", "action")
    button:SetAttribute("state", "0")
    -- Match Bartender's standard state/action table for every action page.
    for page = 1, MAX_ACTION_PAGE do
        button:SetAttribute("action-" .. page, (page - 1) * ACTIONS_PER_PAGE + buttonIndex)
    end
    local normalAction = BARS[barID].firstAction + buttonIndex - 1
    button:SetAttribute("action-0", normalAction)
    button:SetAttribute("action", normalAction)

    -- Bartender's LAB secure UpdateState resolves the state's type/action and
    -- then asks the insecure side to refresh the button visuals. Implement the
    -- same split with a restricted child update and a whitelisted CallMethod.
    button:SetAttribute("_childupdate-state", [[
        local state = tostring(message)
        local action = self:GetAttribute("action-" .. state)
        self:SetAttribute("state", state)
        self:SetAttribute("type", "action")
        self:SetAttribute("action", action)
        self:CallMethod("RefreshActionButton")
    ]])
    button.RefreshActionButton = RefreshButton

    -- Keep ActionButtonTemplate's original event/script handlers intact.
    button:HookScript("OnEvent", function(self, event)
        if event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_UPDATE_COOLDOWN"
            or event == "ACTIONBAR_UPDATE_USABLE" or event == "PLAYER_ENTERING_WORLD" then
            RefreshButton(self)
        end
    end)
    button:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
    button:RegisterEvent("ACTIONBAR_UPDATE_COOLDOWN")
    button:RegisterEvent("ACTIONBAR_UPDATE_USABLE")
    button:RegisterEvent("PLAYER_ENTERING_WORLD")
    button:HookScript("OnAttributeChanged", function(self, attribute)
        if attribute == "action" then RefreshButton(self) end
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
    if InCombatLockdown() then return end
    local header = headers[barID]
    if not header then return end
    ClearOverrideBindings(header)
    local prefix = BARS[barID].bindingPrefix
    for index = 1, BUTTONS_PER_BAR do
        local button = header.buttons[index]
        if button then
            local command = prefix .. index
            for keyIndex = 1, select("#", GetBindingKey(command)) do
                local key = select(keyIndex, GetBindingKey(command))
                if key and key ~= "" then
                    SetOverrideBindingClick(header, false, key, button:GetName(), "Keybind")
                end
            end
            RefreshHotkey(button, barID, index)
        end
    end
end

local function CreateCustomBar(barID)
    if headers[barID] then return headers[barID] end
    local header = CreateFrame("Frame", "DruidManagerBar" .. barID .. "Header",
        UIParent, "SecureHandlerStateTemplate")
    header.buttons = {}
    header:SetFrameStrata("HIGH")
    header:SetAttribute("state", "0")

    for index = 1, BUTTONS_PER_BAR do
        header.buttons[index] = CreateButton(header, barID, index)
    end

    -- Bartender StateBar's _onstate-page additionally translates possess and
    -- vehicle states before propagating the numeric state to child buttons.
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
            if not newstate then newstate = 12 end
        end
        self:SetAttribute("state", newstate)
        control:ChildUpdate("state", newstate)
    ]])
    headers[barID] = header
    return header
end

local function SetOriginalBarVisible(barID, visible)
    local frame = _G[BARS[barID].barFrame]
    if not frame then return end
    if originalBarShown[barID] == nil then originalBarShown[barID] = frame:IsShown() end
    frame:SetShown(visible and originalBarShown[barID] or false)
end

local function ConfigureBar(barID, enabled)
    local header = CreateCustomBar(barID)
    UnregisterStateDriver(header, "page")
    if enabled and playerClass == "DRUID" then
        -- This is the Forever stance mapping in Bartender's ActionBars config:
        -- Cat uses state 7 when bonusbar 1 applies; Bear state 9 on bonusbar 3.
        header:SetAttribute("state-page", "0")
        RegisterStateDriver(header, "page", "[bonusbar:1]7;[bonusbar:3]9;0")
        header:Show()
        SetOriginalBarVisible(barID, false)
        ReassignBindings(barID)
    else
        header:Hide()
        ClearOverrideBindings(header)
        SetOriginalBarVisible(barID, true)
        if not InCombatLockdown() then
            for index = 1, BUTTONS_PER_BAR do
                local button = header.buttons[index]
                local normalAction = BARS[barID].firstAction + index - 1
                button:SetAttribute("action-0", normalAction)
                button:SetAttribute("action", normalAction)
                button:SetAttribute("state", "0")
                RefreshButton(button)
            end
        end
    end
end

function DruidManager_ApplySettings()
    if InCombatLockdown() then return false end
    for _, barID in ipairs(BAR_IDS) do
        ConfigureBar(barID, DruidManagerDB.enabledBars[barID])
    end
    return true
end

-- Run /druidmanagerdebug in-game to report the Blizzard form index, secure
-- page state, and first button's selected action for each enabled custom bar.
SLASH_DRUIDMANAGERDEBUG1 = "/druidmanagerdebug"
SlashCmdList.DRUIDMANAGERDEBUG = function()
    local formIndex = GetShapeshiftForm and GetShapeshiftForm() or "unavailable"
    local bonusIndex = GetBonusBarIndex and GetBonusBarIndex() or "unavailable"
    print(("DruidManager debug: form=%s bonusbar=%s"):format(tostring(formIndex), tostring(bonusIndex)))
    for _, barID in ipairs(BAR_IDS) do
        local header = headers[barID]
        if header and DruidManagerDB and DruidManagerDB.enabledBars[barID] then
            local button = header.buttons[1]
            print(("bar %d: header state=%s, button state=%s, action=%s, Cat action=%s, Bear action=%s"):format(
                barID,
                tostring(header:GetAttribute("state")),
                tostring(button:GetAttribute("state")),
                tostring(button:GetAttribute("action")),
                tostring(button:GetAttribute("action-" .. CAT_STATE)),
                tostring(button:GetAttribute("action-" .. BEAR_STATE))))
        end
    end
end

local function SetCheckboxLabel(checkbox, text)
    local label = checkbox.Text or _G[checkbox:GetName() .. "Text"]
    if label then label:SetText(text) end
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
        local checkbox = CreateFrame("CheckButton", "DruidManagerActionBar" .. barID .. "Check",
            panel, "InterfaceOptionsCheckButtonTemplate")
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
        if name ~= ADDON_NAME then return end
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
