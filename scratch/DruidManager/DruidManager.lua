local ADDON_NAME = ...
local BUTTON_COUNT = 12
local BUTTON_SIZE = 45
local BUTTON_GAP = 4
local BAR_PADDING = 8
local DRAG_HANDLE_HEIGHT = 10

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

    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(bar)
    background:SetTexture("Interface\\Buttons\\WHITE8X8")
    background:SetVertexColor(0.04, 0.04, 0.04, 0.9)

    -- Keep a narrow, dedicated drag area so clicks on action buttons are never
    -- consumed by the movable bar frame.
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
        -- Use Blizzard's action-bar button template, not a decorative icon and
        -- a bare secure button. The template supplies action-slot calculation,
        -- secure click handling, cooldowns, tooltips, and drag/drop behavior.
        local button = CreateFrame(
            "CheckButton",
            "DruidManagerActionButton" .. slot,
            bar,
            "ActionBarButtonTemplate"
        )
        button:SetID(slot)
        button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
        button:SetPoint(
            "BOTTOMLEFT",
            bar,
            "BOTTOMLEFT",
            BAR_PADDING + (slot - 1) * (BUTTON_SIZE + BUTTON_GAP),
            BAR_PADDING
        )

        -- The template initializes while the button ID is still zero. Refresh
        -- once the ID is assigned so its icon and action state use this slot.
        button:UpdateAction(true)
        buttons[slot] = button
    end

    -- Expose the button list for future addon features and keep a reference to
    -- the frame so reloads or later settings can find the bar.
    DruidManager.buttons = buttons
    DruidManager.actionBar = bar
    bar:Show()
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, _, addonName)
    if addonName == ADDON_NAME then
        CreateActionBar()
    end
end)
