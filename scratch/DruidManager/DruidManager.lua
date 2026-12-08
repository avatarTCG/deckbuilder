--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes
	All rights reserved.
]]
local _, DruidManager = ...
DruidManager = LibStub("AceAddon-3.0"):NewAddon(DruidManager, "DruidManager", "AceConsole-3.0", "AceEvent-3.0", "AceHook-3.0")
_G.DruidManager = DruidManager

local L = LibStub("AceLocale-3.0"):GetLocale("DruidManager")

local defaults = {
	profile = {
		tooltip = "enabled",
		buttonlock = true,
		outofrange = "button",
		colors = { range = { r = 0.8, g = 0.1, b = 0.1 }, mana = { r = 0.5, g = 0.5, b = 1.0 } },
		selfcastmodifier = true,
		focuscastmodifier = true,
		selfcastrightclick = false,
		spelling = true,
		snapping = true,
		mouseovermod = "NONE"
	}
}

DruidManager.CONFIG_VERSION = 3

function DruidManager:OnInitialize()
	self.db = LibStub("AceDB-3.0"):New("DruidManagerDB", defaults)
	self.db.RegisterCallback(self, "OnProfileChanged", "UpdateModuleConfigs")
	self.db.RegisterCallback(self, "OnProfileCopied", "UpdateModuleConfigs")
	self.db.RegisterCallback(self, "OnProfileReset", "UpdateModuleConfigs")

	self:SetupOptions()
	self.Locked = true
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "CombatLockdown")

	BINDING_HEADER_DruidManager = "DruidManager"
	BINDING_HEADER_BT4STANCE = L["Stance Bar"]
	for k = 1, 10 do
		_G[("BINDING_NAME_CLICK BT4StanceButton%d:LeftButton"):format(k)] = ("%s %s"):format(L["Stance Bar"], L["Button %s"]:format(k))
	end

	if EditModeManagerFrame then
		EventRegistry:RegisterCallback("EditMode.Enter", function() self:Unlock(true) end)
		EventRegistry:RegisterCallback("EditMode.Exit", function() self:Lock() end)
	end
end

function DruidManager:UpdateModuleConfigs()
	local unlock = false
	if not self.Locked then
		self:Lock()
		unlock = true
	end

	for k, v in LibStub("AceAddon-3.0"):IterateModulesOfAddon(self) do
		v:ToggleModule()
		if v:IsEnabled() and type(v.ApplyConfig) == "function" then
			v:ApplyConfig()
		end
	end

	if unlock then
		self:Unlock()
	end
end

function DruidManager:CombatLockdown()
	self:Lock()
	LibStub("AceConfigDialog-3.0"):Close("DruidManager")
end

function DruidManager:ToggleLock()
	if self.Locked then
		self:Unlock()
	else
		self:Lock()
	end
end

local getSnap, setSnap

do
	function getSnap()
		return DruidManager.db.profile.snapping
	end

	function setSnap(value)
		DruidManager.Bar:ForAll("StopDragging")
		DruidManager.db.profile.snapping = value
		LibStub("AceConfigRegistry-3.0"):NotifyChange("DruidManager")
	end
end

function DruidManager:ShowUnlockDialog()
	if not self.unlock_dialog then
		local f = CreateFrame("Frame", "DruidManagerDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetFrameStrata("DIALOG")
		f:SetToplevel(true)
		f:EnableMouse(true)
		f:SetMovable(true)
		f:SetClampedToScreen(true)
		f:SetSize(360, 110)
		f:SetPoint("TOP", 0, -50)
		f:Hide()
		f:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true,
			insets = { left = 11, right = 12, top = 12, bottom = 11 },
			tileSize = 32,
			edgeSize = 32,
		})
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", function(frame) frame:StartMoving() end)
		f:SetScript("OnDragStop", function(frame) frame:StopMovingOrSizing() end)

		local header = f:CreateTexture(nil, "ARTWORK")
		header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
		header:SetSize(256, 64)
		header:SetPoint("TOP", 0, 12)

		local title = f:CreateFontString("ARTWORK")
		title:SetFontObject("GameFontNormal")
		title:SetPoint("TOP", header, "TOP", 0, -14)
		title:SetText(L["DruidManager"])

		local desc = f:CreateFontString("ARTWORK")
		desc:SetFontObject("GameFontHighlight")
		desc:SetJustifyV("TOP")
		desc:SetJustifyH("LEFT")
		desc:SetPoint("TOPLEFT", 18, -32)
		desc:SetPoint("BOTTOMRIGHT", -18, 48)
		desc:SetText(L["Bars unlocked. Move them now and click Lock when you are done."])

		local snapping = CreateFrame("CheckButton", "DruidManagerSnapping", f, "UICheckButtonTemplate")
		_G[snapping:GetName() .. "Text"]:SetText(L["Bar Snapping"])
		snapping:SetScript("OnShow", function(frame) frame:SetChecked(getSnap()) end)
		snapping:SetScript("OnClick", function(frame) setSnap(frame:GetChecked()) end)
		snapping:SetPoint("BOTTOMLEFT", 14, 10)

		local lockBars = CreateFrame("Button", "DruidManagerDialogLock", f, "UIPanelButtonTemplate")
		lockBars:SetSize(150, 22)
		_G[lockBars:GetName() .. "Text"]:SetText(L["Lock"])
		lockBars:SetScript("OnClick", function() DruidManager:Lock() end)
		lockBars:SetPoint("BOTTOMRIGHT", -14, 14)

		self.unlock_dialog = f
	end
	self.unlock_dialog:Show()
end

function DruidManager:HideUnlockDialog()
	if self.unlock_dialog then
		self.unlock_dialog:Hide()
	end
end

function DruidManager:Unlock(fromEditMode)
	if InCombatLockdown() then return end
	if self.Locked then
		self.Locked = false
		DruidManager.Bar:ForAll("Unlock")
		if not fromEditMode then
			self:ShowUnlockDialog()
		end
	end
end

function DruidManager:Lock()
	if not self.Locked then
		self.Locked = true
		DruidManager.Bar:ForAll("Lock")
		self:HideUnlockDialog()
	end
end

DruidManager.Util = {}

function DruidManager.Util:Merge(target, source)
	if type(target) ~= "table" then target = {} end
	for k, v in pairs(source) do
		if type(v) == "table" then
			target[k] = self:Merge(target[k], v)
		elseif target[k] == nil then
			target[k] = v
		end
	end
	return target
end

DruidManager.modulePrototype = {}

function DruidManager.modulePrototype:ToggleModule(info, value)
	if value ~= nil then
		self.db.profile.enabled = value
	else
		value = self.db.profile.enabled
	end
	if value and not self:IsEnabled() then
		self:Enable()
	elseif not value and self:IsEnabled() then
		self:Disable()
	end
end

function DruidManager.modulePrototype:ToggleOptions()
	if self.options then
		self.options.args = self:IsEnabled() and self.optionobject.table or self.disabledoptions
	end
end

function DruidManager.modulePrototype:OnDisable()
	if not self.bar then return end
	self.bar.config = self.db.profile
	self.bar:Disable()
	self:ToggleOptions()
end

DruidManager:SetDefaultModulePrototype(DruidManager.modulePrototype)
