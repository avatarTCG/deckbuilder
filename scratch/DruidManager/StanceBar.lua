--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local _, DruidManager = ...
local L = LibStub("AceLocale-3.0"):GetLocale("DruidManager")
local StanceBarMod = DruidManager:NewModule("StanceBar", "AceEvent-3.0")

local ButtonBar = DruidManager.ButtonBar.prototype
local StanceBar = setmetatable({}, { __index = ButtonBar })
local StanceButtonPrototype = CreateFrame("CheckButton")
local StanceButton_MT = { __index = StanceButtonPrototype }

local Masque = LibStub("Masque", true)
local KeyBound = LibStub("LibKeyBound-1.0")

local defaults = { profile = DruidManager.Util:Merge({
	enabled = true,
	position = { scale = 1.5 },
	hidehotkey = true,
}, DruidManager.ButtonBar.defaults) }

function StanceBarMod:OnInitialize()
	self.db = DruidManager.db:RegisterNamespace("StanceBar", defaults)
	self:SetEnabledState(self.db.profile.enabled)
end

function StanceBarMod:OnEnable()
	if not self.bar then
		self.bar = setmetatable(DruidManager.ButtonBar:Create("StanceBar", self.db.profile, L["Stance Bar"]), { __index = StanceBar })
		self.bar:SetScript("OnEvent", StanceBar.OnEvent)
	end
	self.bar:Enable()
	self:ToggleOptions()
	self.bar:RegisterEvent("PLAYER_ENTERING_WORLD")
	self.bar:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
	self.bar:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
	self.bar:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	self.bar:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
	self.bar:RegisterEvent("UPDATE_SHAPESHIFT_USABLE")
	self.bar:RegisterEvent("UPDATE_SHAPESHIFT_COOLDOWN")
	self.bar:RegisterEvent("PLAYER_REGEN_ENABLED")
	self:RegisterEvent("UPDATE_BINDINGS", "ReassignBindings")
	self:ReassignBindings()
	self:ApplyConfig()
end

StanceBarMod.button_count = 10

function StanceBarMod:ApplyConfig()
	if not self:IsEnabled() then return end
	self.bar:ApplyConfig(self.db.profile)
end

function StanceBarMod:ReassignBindings()
	if InCombatLockdown() or not self.bar or not self.bar.buttons then return end
	ClearOverrideBindings(self.bar)
	for i = 1, min(#self.bar.buttons, 10) do
		local button = ("SHAPESHIFTBUTTON%d"):format(i)
		local realButton = ("BT4StanceButton%d"):format(i)
		for k = 1, select("#", GetBindingKey(button)) do
			local key = select(k, GetBindingKey(button))
			SetOverrideBindingClick(self.bar, false, key, realButton)
		end
	end
end

function StanceButtonPrototype:Update()
	if not self:IsShown() then return end
	local id = self:GetID()
	local texture, isActive, isCastable = GetShapeshiftFormInfo(id)
	self.icon:SetTexture(texture)
	self.cooldown:SetShown(texture ~= nil)
	local start, duration, enable = GetShapeshiftFormCooldown(id)
	CooldownFrame_Set(self.cooldown, start, duration, enable)
	self:SetChecked(isActive)
	self.icon:SetVertexColor(isCastable and 1 or 0.4, isCastable and 1 or 0.4, isCastable and 1 or 0.4)
	self:UpdateHotkeys()
end

function StanceButtonPrototype:UpdateHotkeys()
	local key = self:GetHotkey() or ""
	if key == "" or self.parent.config.hidehotkey then
		self.hotkey:Hide()
	else
		self.hotkey:SetText(key)
		self.hotkey:Show()
	end
end

function StanceButtonPrototype:GetHotkey()
	local key = GetBindingKey(format("SHAPESHIFTBUTTON%d", self:GetID())) or GetBindingKey("CLICK " .. self:GetName() .. ":LeftButton")
	return key and KeyBound:ToShortKey(key)
end

function StanceButtonPrototype:GetBindings()
	local keys = ""
	for _, binding in ipairs({ format("SHAPESHIFTBUTTON%d", self:GetID()), "CLICK " .. self:GetName() .. ":LeftButton" }) do
		for i = 1, select("#", GetBindingKey(binding)) do
			local hotKey = select(i, GetBindingKey(binding))
			if keys ~= "" then keys = keys .. ", " end
			keys = keys .. GetBindingText(hotKey, "KEY_")
		end
	end
	return keys
end

function StanceButtonPrototype:SetKey(key)
	SetBinding(key, format("SHAPESHIFTBUTTON%d", self:GetID()))
end

function StanceButtonPrototype:ClearBindings()
	for _, binding in ipairs({ format("SHAPESHIFTBUTTON%d", self:GetID()), "CLICK " .. self:GetName() .. ":LeftButton" }) do
		while GetBindingKey(binding) do
			SetBinding(GetBindingKey(binding), nil)
		end
	end
end

local actionTmpl = "Stance Button %d (%s)"
function StanceButtonPrototype:GetActionName()
	local id = self:GetID()
	local spellID = select(4, GetShapeshiftFormInfo(id))
	local name = spellID and C_Spell.GetSpellName(spellID) or ""
	return format(actionTmpl, id, name)
end

function StanceButtonPrototype:ClearSetPoint(...)
	self:ClearAllPoints()
	self:SetPoint(...)
end

local function onEnter(self, ...)
	if not (DruidManager.db.profile.tooltip == "nocombat" and InCombatLockdown()) and DruidManager.db.profile.tooltip ~= "disabled" then
		self:OnEnter(...)
	end
	KeyBound:Set(self)
end

function StanceBarMod:CreateStanceButton(id)
	local button = setmetatable(CreateFrame("CheckButton", "BT4StanceButton" .. id, self.bar, "StanceButtonTemplate"), StanceButton_MT)
	button.parent = self.bar
	button:SetID(id)
	button.icon = _G[button:GetName() .. "Icon"]
	button.cooldown = _G[button:GetName() .. "Cooldown"]
	button.hotkey = _G[button:GetName() .. "HotKey"]
	button.normalTexture = button:GetNormalTexture()
	button.normalTexture:SetTexture("")
	button.OnEnter = button:GetScript("OnEnter")
	button:SetScript("OnEnter", onEnter)
	if Masque then
		button.MasqueButtonData = { Button = button }
		self.bar.MasqueGroup:AddButton(button, button.MasqueButtonData, "Action")
	end
	return button
end

function StanceBar:ApplyConfig(config)
	ButtonBar.ApplyConfig(self, config)
	if not self.config.position.x then
		self:ClearSetPoint("CENTER", -55, -10)
		self:SavePosition()
	end
	self:UpdateStanceButtons()
	self:ForAll("ApplyStyle", self.config.style)
end

StanceBar.button_width = 30
StanceBar.button_height = 30

function StanceBar:UpdateStanceButtons()
	local buttons = self.buttons or {}
	local numStances = GetNumShapeshiftForms()
	local updateBindings = numStances > #buttons
	for i = #buttons + 1, numStances do
		buttons[i] = StanceBarMod:CreateStanceButton(i)
	end
	for i = 1, numStances do
		buttons[i]:Show()
		buttons[i]:Update()
	end
	for i = numStances + 1, #buttons do
		buttons[i]:Hide()
	end
	self.numbuttons = numStances
	StanceBarMod.button_count = numStances
	if StanceBarMod.optionobject then
		StanceBarMod.optionobject.table.general.args.rows.max = max(numStances, 1)
	end
	self.buttons = buttons
	self:UpdateButtonLayout()
	if updateBindings then StanceBarMod:ReassignBindings() end
	self.disabled = numStances == 0 and true or nil
	self:SetClickThrough()
end

function StanceBar:OnEvent(event)
	if event == "UPDATE_SHAPESHIFT_COOLDOWN" then
		self:ForAll("Update")
	elseif event == "PLAYER_REGEN_ENABLED" then
		if self.updateStateOnCombatLeave and not InCombatLockdown() then
			self.updateStateOnCombatLeave = nil
			self:UpdateStanceButtons()
		end
	elseif InCombatLockdown() then
		self.updateStateOnCombatLeave = true
		self:ForAll("Update")
	else
		self:UpdateStanceButtons()
	end
end
