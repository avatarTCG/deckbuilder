-- DruidManager: initial settings scaffold for form-aware action bars.
-- Protected action attributes must only be configured out of combat or by
-- secure state handlers. See README.md for the paging design notes.

local ADDON_NAME = ...
local BAR_IDS = { 2, 3, 4, 5 }

local defaults = {
    enabledBars = {
        [2] = false,
        [3] = false,
        [4] = false,
        [5] = false,
    },
}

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

local function CreateOptions()
    local panel = CreateFrame("Frame", "DruidManagerOptionsPanel", InterfaceOptionsFramePanelContainer)
    panel.name = ADDON_NAME

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(ADDON_NAME)

    local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    description:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    description:SetJustifyH("LEFT")
    description:SetText("Choose which action bars should use dedicated Cat and Bear pages.")

    panel.checkButtons = {}
    local previous
    for _, barID in ipairs(BAR_IDS) do
        local checkbox = CreateFrame(
            "CheckButton",
            "DruidManagerActionBar" .. barID .. "Check",
            panel,
            "InterfaceOptionsCheckButtonTemplate"
        )
        if previous then
            checkbox:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -4)
        else
            checkbox:SetPoint("TOPLEFT", description, "BOTTOMLEFT", -4, -12)
        end
        checkbox.Text:SetText("Enable form pages for Action Bar " .. barID)
        checkbox.tooltipText = "Allow DruidManager to page this action bar in Cat and Bear form."
        checkbox:SetScript("OnClick", function(self)
            DruidManagerDB.enabledBars[barID] = self:GetChecked() and true or false
            -- Secure action-bar state cannot be reconfigured during combat.
            if InCombatLockdown() then
                self:SetChecked(not self:GetChecked())
                DruidManagerDB.enabledBars[barID] = self:GetChecked() and true or false
                print(ADDON_NAME .. ": Change action-bar options out of combat.")
            else
                DruidManager_ApplySettings()
            end
        end)
        panel.checkButtons[barID] = checkbox
        previous = checkbox
    end

    panel:SetScript("OnShow", function(self)
        for _, barID in ipairs(BAR_IDS) do
            self.checkButtons[barID]:SetChecked(DruidManagerDB.enabledBars[barID])
        end
    end)

    InterfaceOptions_AddCategory(panel)
    return panel
end

function DruidManager_ApplySettings()
    -- Form paging will be installed via secure state drivers in the next step.
    -- This function is deliberately an out-of-combat-only hook so UI options
    -- cannot mutate protected action buttons during combat.
    if InCombatLockdown() then
        return
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON_NAME then
        return
    end

    DruidManagerDB = CopyDefaults(defaults, DruidManagerDB)
    CreateOptions()
    self:UnregisterEvent("ADDON_LOADED")
end)
