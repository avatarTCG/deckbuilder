local ADDON_NAME = ...

DruidManager = DruidManager or {}

local function CreateActionBar()
    if DruidManager.actionBar then
        DruidManager.actionBar:Show()
        return
    end

    local bar = CreateFrame("Frame", "DruidManagerActionBar", UIParent)
    bar:SetSize(360, 44)
    bar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)

    local backdrop = {
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    }

    if bar.SetBackdrop then
        bar:SetBackdrop(backdrop)
        bar:SetBackdropColor(0, 0, 0, 0.75)
        bar:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    end

    bar:SetMovable(true)
    bar:RegisterForDrag("LeftButton")
    bar:EnableMouse(true)
    bar:SetScript("OnDragStart", bar.StartMoving)
    bar:SetScript("OnDragStop", bar.StopMovingOrSizing)

    DruidManager.actionBar = bar
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, addonName)
    if event == "ADDON_LOADED" and addonName == ADDON_NAME then
        CreateActionBar()
    end
end)
