--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local _, DruidManager = ...
local L = LibStub("AceLocale-3.0"):GetLocale("DruidManager")
-- register module
local MicroMenuMod = DruidManager:NewModule("MicroMenu", "AceHook-3.0", "AceEvent-3.0")

-- fetch upvalues
local Bar = DruidManager.Bar.prototype
local ButtonBar = DruidManager.ButtonBar.prototype

local BT_MICRO_BUTTONS
if DruidManager.GameType.ClassicMists then
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"SpellbookMicroButton",
		"TalentMicroButton",
		"AchievementMicroButton",
		"QuestLogMicroButton",
		"SocialsMicroButton",
		"GuildMicroButton",
		"PVPMicroButton",
		"LFGMicroButton",
		"CollectionsMicroButton",
		"EJMicroButton",
		--"HelpMicroButton",
		"StoreMicroButton",
		"MainMenuMicroButton",
	}
elseif DruidManager.GameType.ClassicBCC then
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"SpellbookMicroButton",
		"TalentMicroButton",
		"QuestLogMicroButton",
		"SocialsMicroButton",
		--"GuildMicroButton", -- social and guild share a spot
		"WorldMapMicroButton",
		"MainMenuMicroButton",
		"HelpMicroButton",
	}
elseif DruidManager.GameType.Classic then
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"SpellbookMicroButton",
		"TalentMicroButton",
		"QuestLogMicroButton",
		"SocialsMicroButton",
		--"GuildMicroButton", -- social and guild share a spot
		"WorldMapMicroButton",
		"MainMenuMicroButton",
		"HelpMicroButton",
	}
elseif DruidManager.GameType.Forever then
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"ProfessionMicroButton",
		"SpellbookMicroButton",
		"TalentMicroButton",
		"LegacyMicroButton",
		"QuestLogMicroButton",
		--"HousingMicroButton",
		"GuildMicroButton",
		"LFDMicroButton",
		"CollectionsMicroButton",
		--"EJMicroButton",
		"HelpMicroButton",
		"StoreMicroButton",
		"MainMenuMicroButton",
	}
else
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"ProfessionMicroButton",
		"PlayerSpellsMicroButton",
		"AchievementMicroButton",
		"QuestLogMicroButton",
		"HousingMicroButton",
		"GuildMicroButton",
		"LFDMicroButton",
		"CollectionsMicroButton",
		"EJMicroButton",
		"HelpMicroButton",
		"StoreMicroButton",
		"MainMenuMicroButton",
	}
end


local HelpAndStoreSameButton = HelpMicroButton and StoreMicroButton and tContains(BT_MICRO_BUTTONS, "StoreMicroButton") and tContains(BT_MICRO_BUTTONS, "HelpMicroButton")

-- create prototype information
local MicroMenuBar = setmetatable({}, {__index = ButtonBar})

local defaults = { profile = DruidManager.Util:Merge({
	enabled = true,
	vertical = false,
	visibility = {
		possess = false,
	},
	padding = (DruidManager.GameType.ClassicEra or DruidManager.GameType.ClassicMists) and -3 or (DruidManager.GameType.Classic and -4 or 1),
	position = {
		scale = DruidManager.GameType.Classic and 0.8 or 1.0,
	},
}, DruidManager.ButtonBar.defaults) }

function MicroMenuMod:OnInitialize()
	self.db = DruidManager.db:RegisterNamespace("MicroMenu", defaults)
	self:SetEnabledState(self.db.profile.enabled)
end

function MicroMenuMod:OnEnable()
	if not self.bar then
		self.bar = setmetatable(DruidManager.ButtonBar:Create("MicroMenu", self.db.profile, L["Micro Menu"], true), {__index = MicroMenuBar})
		local buttons = {}

		-- guild and social share a spot
		if DruidManager.GameType.Classic then
			tDeleteItem(BT_MICRO_BUTTONS, "GuildMicroButton")
		end

		-- these are handled below, if both are in here it'll error
		if HelpAndStoreSameButton then
			tDeleteItem(BT_MICRO_BUTTONS, "HelpMicroButton")
		end

		for i=1, #BT_MICRO_BUTTONS do
			local button = _G[BT_MICRO_BUTTONS[i]]
			if button then
				table.insert(buttons, button)
			end
		end
		self.bar.buttons = buttons

		-- check if its owned by the UI on initial load
		local parent = MicroMenu:GetParent()
		self.ownedByUI = not (parent == UIParent or parent == DruidManager.UIHider or parent == MicroMenuContainer)

		if not self.ownedByUI then
			for i,v in pairs(buttons) do
				v:SetParent(self.bar)
			end
		end

		MicroMenuMod.button_count = #buttons

		for i,v in pairs(buttons) do
			v:SetFrameLevel(self.bar:GetFrameLevel() + 1)
			v.ClearSetPoint = self.bar.ClearSetPoint
		end
	end

	self:SecureHook("UpdateMicroButtons", "MicroMenuBarShow")
	self:SecureHook(MicroMenu, "SetParent", "MicroMenuSetParent")
	self:SecureHook("ActionBarController_UpdateAll")
	self:RegisterEvent("PET_BATTLE_CLOSE")

	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()

	self:MicroMenuBarShow()
end

function MicroMenuMod:ApplyConfig()
	self.bar:ApplyConfig(self.db.profile)
end

function MicroMenuMod:RestoreMicroButtonParent()
	MicroMenu:SetParent(UIParent)
end

function MicroMenuMod:PET_BATTLE_CLOSE()
	self:RestoreMicroButtonParent()
	self:MicroMenuBarShow()
end

function MicroMenuMod:ActionBarController_UpdateAll()
	if self.ownedByUI and ActionBarController_GetCurrentActionBarState() == LE_ACTIONBAR_STATE_MAIN and not C_PetBattles.IsInBattle() then
		self:RestoreMicroButtonParent()
		self:MicroMenuBarShow()
	end
end

function MicroMenuMod:MicroMenuSetParent(_, parent)
	if parent == UIParent or parent == MicroMenuContainer or parent == DruidManager.UIHider then
		for i,v in pairs(self.bar.buttons) do
			v:SetParent(self.bar)
		end

		self.ownedByUI = false
		self:MicroMenuBarShow()
		return
	end

	for i,v in pairs(self.bar.buttons) do
		v:SetParent(MicroMenu)
	end

	self.ownedByUI = true
	MicroMenu.oldGridSettings = nil -- reset grid settings so that layout always runs
end

function MicroMenuMod:MicroMenuBarShow()
	-- Only "fix" button anchors if another frame that uses the MicroButtonBar isn't active.
	if not self.ownedByUI then
		self.bar:UpdateButtonLayout()
	end
end

MicroMenuBar.button_width = 32
MicroMenuBar.button_height = 40
MicroMenuBar.vpad_offset = 0
if DruidManager.GameType.Mainline then
	MicroMenuBar.hpad_offset = -8
end
function MicroMenuBar:ApplyConfig(config)
	ButtonBar.ApplyConfig(self, config)

	if not self.config.position.x then
		self:ClearSetPoint("CENTER", -105, 30)
		self:SavePosition()
	end

	self:UpdateButtonLayout()
end

function MicroMenuBar:UpdateButtonLayout()
	ButtonBar.UpdateButtonLayout(self)

	if HelpAndStoreSameButton then
		HelpMicroButton:SetParent(self)
		HelpMicroButton:ClearAllPoints()
		HelpMicroButton:SetAllPoints(StoreMicroButton)
		-- If the StoreButton is hidden we want to replace it with the Help button
		if not StoreMicroButton:IsShown() then
			HelpMicroButton:Show()
		else
			HelpMicroButton:Hide()
		end
	end

	if DruidManager.GameType.Classic and GuildMicroButton then
		GuildMicroButton:SetParent(self)
		GuildMicroButton:ClearAllPoints()
		GuildMicroButton:SetAllPoints(SocialsMicroButton)
	end
end

if not DruidManager.GameType.Classic then
	local QueueStatusMod = DruidManager:NewModule("QueueStatusButtonBar", "AceHook-3.0")

	-- create prototype information
	local QueueStatusBar = setmetatable({}, {__index = Bar})

	local queuedefaults = { profile = DruidManager.Util:Merge({
		enabled = true,
		visibility = {
			possess = false,
		},
		position = {
			x = -315,
			y = 150,
			point = "BOTTOMRIGHT",
		},
	}, DruidManager.Bar.defaults) }

	function QueueStatusMod:OnInitialize()
		self.db = DruidManager.db:RegisterNamespace("QueueStatus", queuedefaults)
		self:SetEnabledState(self.db.profile.enabled)
	end

	function QueueStatusMod:OnEnable()
		if not self.bar then
			self.bar = setmetatable(DruidManager.Bar:Create("QueueStatus", self.db.profile, L["Queue Status"], 1), {__index = QueueStatusBar})
			self.bar:SetSize(45, 45)
			self.bar.content = QueueStatusButton
			self.bar.content:SetParent(self.bar)
		end
		if QueueStatusButton.UpdatePosition then
			self:SecureHook(QueueStatusButton, "UpdatePosition", "UpdateLayout")
		end
		self.bar:Enable()
		self:ToggleOptions()
		self:ApplyConfig()
	end

	function QueueStatusMod:ApplyConfig()
		self.bar:ApplyConfig(self.db.profile)
	end

	function QueueStatusMod:UpdateLayout()
		self.bar:PerformLayout()
	end

	function QueueStatusBar:ApplyConfig(config)
		Bar.ApplyConfig(self, config)

		self:PerformLayout()
	end

	QueueStatusBar.width = 45
	QueueStatusBar.height = 45

	function QueueStatusBar:PerformLayout()
		local bar = self.content
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
	end
end
