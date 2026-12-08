local ADDON_NAME = ...
local BUTTON_COUNT = 12
local BUTTON_SIZE = 45
local BUTTON_GAP = 4
local BAR_PADDING = 8
local DRAG_HANDLE_HEIGHT = 10
local ACTION_PAGE = 11
local BEAR_FORM_STANCE = 1

DruidManager = DruidManager or {}

local function CreateActionBar()
    if DruidManager.actionBar then
        DruidManager.actionBar:Show()
        return
    end

    local barWidth = BUTTON_COUNT * BUTTON_SIZE
        + (BUTTON_COUNT - 1) * BUTTON_GAP
        + BAR_PADDING * 2
    local barHeight = BUTTON_SIZE + BAR_PADDING * 2 + DRAG_HANDLE_HEIGHT

    local bar = CreateFrame("Frame", "DruidManagerActionBar", UIParent)
    bar:SetSize(barWidth, barHeight)
    bar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    bar:SetFrameStrata("MEDIUM")

    bar:EnableMouse(true)
    bar:SetMovable(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", bar.StartMoving)
    bar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end)

    local buttons = {}
    for slot = 1, BUTTON_COUNT do
        local button = CreateFrame(
            "CheckButton",
            "DruidManagerActionButton" .. slot,
            bar,
            "ActionBarButtonTemplate"
        )
        button:SetID(slot)
        button:SetAttribute("actionpage", ACTION_PAGE)
        button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
        button:SetPoint(
            "BOTTOMLEFT",
            bar,
            "BOTTOMLEFT",
            BAR_PADDING + (slot - 1) * (BUTTON_SIZE + BUTTON_GAP),
            BAR_PADDING
        )
        button:UpdateAction(true)
        buttons[slot] = button
    end

    DruidManager.buttons = buttons
    DruidManager.actionBar = bar
    DruidManager.actionPage = ACTION_PAGE

    -- Use a secure visibility driver so the bar also hides and shows correctly
    -- during combat. Bear Form is stance 1 for the Druid shapeshift bar.
    RegisterStateDriver(bar, "visibility", "[form:" .. BEAR_FORM_STANCE .. "] show; hide")
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, _, addonName)
    if addonName == ADDON_NAME then
        CreateActionBar()
    end
end)
