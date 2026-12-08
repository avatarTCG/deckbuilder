local ADDON_NAME = ...
local BUTTON_COUNT = 12
local BUTTON_SIZE = 36
local BUTTON_GAP = 4
local BAR_PADDING = 10

DruidManager = DruidManager or {}

local function UpdateButton(button)
    local texture = GetActionTexture(button.actionSlot)
    if texture then
        button.icon:SetTexture(texture)
        button.icon:SetAlpha(1)
    else
        button.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        button.icon:SetAlpha(0.35)
    end
end

local function CreateActionBar()
    if DruidManager.actionBar then
        DruidManager.actionBar:Show()
        return
    end

    local barWidth = BUTTON_COUNT * BUTTON_SIZE
        + (BUTTON_COUNT - 1) * BUTTON_GAP
        + BAR_PADDING * 2
    local barHeight = BUTTON_SIZE + BAR_PADDING * 2

    local bar = CreateFrame("Frame", "DruidManagerActionBar", UIParent)
    bar:SetSize(barWidth, barHeight)
    bar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    bar:SetFrameStrata("MEDIUM")

    -- Use textures rather than SetBackdrop so the bar remains visible on clients
    -- where the frame backdrop API is unavailable.
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(bar)
    background:SetTexture("Interface\\Buttons\\WHITE8X8")
    background:SetVertexColor(0.04, 0.04, 0.04, 0.9)

    local buttons = {}
    for slot = 1, BUTTON_COUNT do
        local button = CreateFrame(
            "Button",
            "DruidManagerActionButton" .. slot,
            bar,
            "SecureActionButtonTemplate"
        )
        button.actionSlot = slot
        button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
        button:SetPoint(
            "LEFT",
            bar,
            "LEFT",
            BAR_PADDING + (slot - 1) * (BUTTON_SIZE + BUTTON_GAP),
            0
        )
        button:SetAttribute("type", "action")
        button:SetAttribute("action", slot)
        button:RegisterForClicks("AnyUp")

        local buttonBackground = button:CreateTexture(nil, "BACKGROUND")
        buttonBackground:SetAllPoints(button)
        buttonBackground:SetTexture("Interface\\Buttons\\WHITE8X8")
        buttonBackground:SetVertexColor(0.18, 0.18, 0.18, 1)

        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
        button.icon = icon

        UpdateButton(button)
        buttons[slot] = button
    end

    bar:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
    bar:SetScript("OnEvent", function(_, _, changedSlot)
        if changedSlot and buttons[changedSlot] then
            UpdateButton(buttons[changedSlot])
        else
            for _, button in ipairs(buttons) do
                UpdateButton(button)
            end
        end
    end)

    bar:SetMovable(true)
    bar:RegisterForDrag("LeftButton")
    bar:EnableMouse(true)
    bar:SetScript("OnDragStart", bar.StartMoving)
    bar:SetScript("OnDragStop", bar.StopMovingOrSizing)
    bar:Show()

    DruidManager.actionBar = bar
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, _, addonName)
    if addonName == ADDON_NAME then
        CreateActionBar()
    end
end)
