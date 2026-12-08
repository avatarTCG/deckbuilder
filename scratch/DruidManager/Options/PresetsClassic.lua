--[[
	Copyright (c) 2009, CMTitan
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	Based on Nevcairiel's RepXPBar.lua
	All rights to be transferred to Nevcairiel upon inclusion into DruidManager.
	All rights reserved, otherwise.
]]
local _, DruidManager = ...
-- fetch upvalues
local L = LibStub("AceLocale-3.0"):GetLocale("DruidManager")
local Bar = DruidManager.Bar.prototype

local WoWBCC = DruidManager.GameType.ClassicBCC
local WoWCata = DruidManager.GameType.ClassicCata
local WoWMists = DruidManager.GameType.ClassicMists

local PresetsMod = DruidManager:NewModule("Presets")

PresetsMod.showXPBar = true
PresetsMod.showStatusBar = true

function PresetsMod:ToggleModule(info, val)
	-- We are always enabled. Period.
	if not self:IsEnabled() then
		self:Enabled()
	end
end

local function SetBarLocation(config, point, x, y)
	config.position.point = point
	config.position.x = x
	config.position.y = y
end

local function BuildSingleProfile()
	local dy, config
	dy = 0
	if not PresetsMod.showXPBar then
		dy = dy - 7
	end

	local actionButtonScale = 1.0

	DruidManager.db.profile.blizzardVehicle = false
	DruidManager.db.profile.outofrange = "hotkey"
	DruidManager.db.profile.focuscastmodifier = false

	config = DruidManager.db:GetNamespace("ActionBars").profile
	config.actionbars[1].padding = 6
	config.actionbars[1].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[1], "BOTTOM", -256, 41.75 )
	config.actionbars[2].position.scale = actionButtonScale
	config.actionbars[2].enabled = false
	config.actionbars[3].padding = 5
	config.actionbars[3].rows = 12
	config.actionbars[3].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[3], "BOTTOMRIGHT", -42, 610 )
	config.actionbars[4].padding = 5
	config.actionbars[4].rows = 12
	config.actionbars[4].position.scale = actionButtonScale
	config.actionbars[5].position.scale = actionButtonScale
	config.actionbars[6].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[4], "BOTTOMRIGHT", -82, 610 )
	SetBarLocation( config.actionbars[5], "BOTTOM", -232, 94 + dy )
	SetBarLocation( config.actionbars[6], "BOTTOM", -232, 132 + dy )

	config = DruidManager.db:GetNamespace("BagBar").profile
	config.enabled = false
	DruidManager:GetModule("BagBar"):Disable()
	config = DruidManager.db:GetNamespace("MicroMenu").profile
	config.enabled = false
	DruidManager:GetModule("MicroMenu"):Disable()
	config = DruidManager.db:GetNamespace("StanceBar").profile
	config.enabled = false
	DruidManager:GetModule("StanceBar"):Disable()

	if PresetsMod.showXPBar then
		if DruidManager:GetModule("StatusTrackingBar", true) then
			config = DruidManager.db:GetNamespace("StatusTrackingBar").profile
			config.enabled = true
			config.scale = 0.5
			DruidManager:GetModule("StatusTrackingBar"):Enable()
			SetBarLocation( config, "BOTTOM", -258, 58)
		end
	end

	config = DruidManager.db:GetNamespace("BlizzardArt").profile
	config.enabled = true
	config.artLayout = "ONEBAR"
	DruidManager:GetModule("BlizzardArt"):Enable()
	SetBarLocation( config, "BOTTOM", -256, 47 )

	config = DruidManager.db:GetNamespace("PetBar").profile
	SetBarLocation( config, "BOTTOM", -164, 164 + dy )
end

local function BuildDoubleProfile()
	local dy, config
	dy = 0
	if not PresetsMod.showXPBar then
		dy = dy - 13
	end

	local actionButtonScale = 1.0

	DruidManager.db.profile.blizzardVehicle = true
	DruidManager.db.profile.outofrange = "hotkey"
	DruidManager.db.profile.focuscastmodifier = false

	config = DruidManager.db:GetNamespace("ActionBars").profile
	config.actionbars[1].padding = 6
	config.actionbars[1].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[1], "BOTTOM", -510, 41.75 )
	config.actionbars[2].padding = 6
	config.actionbars[2].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[2], "BOTTOM", 3, 41.75 )
	config.actionbars[3].padding = 5
	config.actionbars[3].rows = 12
	config.actionbars[3].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[3], "BOTTOMRIGHT", -42, 610 )
	config.actionbars[4].padding = 5
	config.actionbars[4].rows = 12
	config.actionbars[4].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[4], "BOTTOMRIGHT", -82, 610 )
	config.actionbars[5].padding = 6
	config.actionbars[5].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[5], "BOTTOM", 3, 102 + dy )
	config.actionbars[6].padding = 6
	config.actionbars[6].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[6], "BOTTOM", -510, 102 + dy )

	config = DruidManager.db:GetNamespace("BagBar").profile
	config.enabled = false
	DruidManager:GetModule("BagBar"):Disable()

	config = DruidManager.db:GetNamespace("MicroMenu").profile
	config.enabled = false
	DruidManager:GetModule("MicroMenu"):Disable()

	if PresetsMod.showXPBar then
		if DruidManager:GetModule("StatusTrackingBar", true) then
			config = DruidManager.db:GetNamespace("StatusTrackingBar").profile
			config.enabled = true
			config.scale = 1
			DruidManager:GetModule("StatusTrackingBar"):Enable()
			SetBarLocation( config, "BOTTOM", -519, 72)
		end
	end

	config = DruidManager.db:GetNamespace("BlizzardArt").profile
	config.enabled = true
	config.artLayout = "TWOBAR"
	DruidManager:GetModule("BlizzardArt"):Enable()
	SetBarLocation( config, "BOTTOM", -512, 47 )

	config = DruidManager.db:GetNamespace("PetBar").profile
	if GetNumShapeshiftForms() > 0 then
		SetBarLocation( config, "BOTTOM", -120, 135 + dy )
		config = DruidManager.db:GetNamespace("StanceBar").profile
		config.position.scale = 1.0
		SetBarLocation( config, "BOTTOM", -460, 135 + dy )
	else
		SetBarLocation( config, "BOTTOM", -460, 135 + dy )
	end
end

local function BuildBlizzardProfile()
	local dy, config
	dy = 0
	if not PresetsMod.showXPBar then
		dy = dy - 13
	end

	local showKeyRing = KeyRingButton and GetCVarBool("showKeyring") or nil
	local actionButtonScale = 1.0

	DruidManager.db.profile.blizzardVehicle = true
	DruidManager.db.profile.outofrange = "hotkey"
	DruidManager.db.profile.focuscastmodifier = false

	config = DruidManager.db:GetNamespace("ActionBars").profile
	config.actionbars[1].padding = 6
	config.actionbars[1].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[1], "BOTTOM", -510, 41.75 )
	config.actionbars[2].enabled = false
	config.actionbars[2].position.scale = actionButtonScale
	config.actionbars[3].padding = 5
	config.actionbars[3].rows = 12
	config.actionbars[3].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[3], "BOTTOMRIGHT", -82, 610 )
	config.actionbars[4].padding = 5
	config.actionbars[4].rows = 12
	config.actionbars[4].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[4], "BOTTOMRIGHT", -42, 610 )
	config.actionbars[5].padding = 6
	config.actionbars[5].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[5], "BOTTOM", 3, 110 + dy )
	config.actionbars[6].padding = 6
	config.actionbars[6].position.scale = actionButtonScale
	SetBarLocation( config.actionbars[6], "BOTTOM", -510, 110 + dy )

	config = DruidManager.db:GetNamespace("BagBar").profile
	config.onebag = false
	config.keyring = showKeyRing
	config.verticalAlignment = "CENTER"
	if WoWMists then
		config.keyring = false
		config.padding = 2
		config.scale = 0.9
		SetBarLocation( config, "BOTTOM", 346, 38)
	elseif WoWCata then
		config.keyring = false
		config.padding = 4
		config.scale = 0.9
		SetBarLocation( config, "BOTTOM", 346, 38)
	elseif WoWBCC then
		config.padding = 5
		SetBarLocation( config, "BOTTOM", 272, 42)
	elseif GetClassicExpansionLevel() >= 2 --[[Wrath]] then
		config.padding = 4
		SetBarLocation( config, "BOTTOM", 304, 42)
	else
		config.padding = 5
		SetBarLocation( config, "BOTTOM", 272, 42)
	end

	config = DruidManager.db:GetNamespace("MicroMenu").profile
	config.position.scale = 1.0
	config.padding = WoWMists and -4 or -3
	SetBarLocation( config, "BOTTOM", 33, 42)

	if PresetsMod.showXPBar then
		if DruidManager:GetModule("StatusTrackingBar", true) then
			config = DruidManager.db:GetNamespace("StatusTrackingBar").profile
			config.enabled = true
			config.scale = 1
			DruidManager:GetModule("StatusTrackingBar"):Enable()
			SetBarLocation( config, "BOTTOM", -519, 72)
		end
	end

	config = DruidManager.db:GetNamespace("BlizzardArt").profile
	config.enabled = true
	DruidManager:GetModule("BlizzardArt"):Enable()
	SetBarLocation( config, "BOTTOM", -512, 47 )

	config = DruidManager.db:GetNamespace("PetBar").profile
	if GetNumShapeshiftForms() > 0 then
		SetBarLocation( config, "BOTTOM", -120, 143 + dy )

		config = DruidManager.db:GetNamespace("StanceBar").profile
		config.position.scale = 1.0
		SetBarLocation( config, "BOTTOM", -460, 143 + dy )
	else
		SetBarLocation( config, "BOTTOM", -460, 143 + dy )
	end
end

function PresetsMod:ResetProfile(type)
	if not type then type = PresetsMod.defaultType end
	DruidManager.db:ResetProfile()
	if type == "BLIZZARD" or type == "DEFAULT"then
		BuildBlizzardProfile()
	elseif type == "DOUBLE" then
		BuildDoubleProfile()
	elseif type == "SINGLE" then
		BuildSingleProfile()
	end
	DruidManager:UpdateModuleConfigs()
end

function PresetsMod:OnEnable()
	DruidManager.finishedLoading = true
	if self.applyBlizzardOnEnable then
		self:ResetProfile("DEFAULT")
		self.applyBlizzardOnEnable = nil
	end
end

function PresetsMod:SetupOptions()
	if not self.options then
		PresetsMod.defaultType = "BLIZZARD"
		self.showStatusBar = true
		self.showXPBar = true
		local otbl = {
			message1 = {
				order = 1,
				type = "description",
				name = L["You can use the preset defaults as a starting point for setting up your interface. Just choose your preferences here and click the button below to reset your profile to the preset default. Note that not all defaults show all bars."]
			},
			message2 = {
				order = 2,
				type = "description",
				name = L["|cffff0000WARNING|cffffffff: Pressing the button will reset your complete profile! If you're not sure about this, create a new profile and use that to experiment."],
			},
			preset = {
				order = 10,
				type = "select",
				name = L["Presets"],
				values = { BLIZZARD = L["Blizzard interface"], DOUBLE = L["Two bars wide"], SINGLE = L["Three bars stacked"], ZRESET = L["Full reset"] },
				get = function() return PresetsMod.defaultType end,
				set = function(info, val) PresetsMod.defaultType = val end
			},
			nl1 = {
				order = 11,
				type = "description",
				name = ""
			},
			xpbar = {
				order = 20,
				type = "toggle",
				width = "full",
				name = L["XP Bar"],
				get = function() return PresetsMod.showXPBar end,
				set = function(info, val) PresetsMod.showXPBar = val end,
				disabled = function() return PresetsMod.defaultType == "ZRESET" end,
			},
			nl2 = {
				order = 36,
				type = "description",
				name = ""
			},
			button = {
				order = 40,
				type = "execute",
				name = L["Apply Preset"],
				func = function() PresetsMod:ResetProfile() end,
			}
		}
		self.optionobject = DruidManager:NewOptionObject( otbl )
		self.options = {
			order = 99,
			type = "group",
			name = L["Presets"],
			desc = L["Configure all of Bartender to preset defaults"],
			childGroups = "tab",
		}
		DruidManager:RegisterModuleOptions("Presets", self.options)
	end
	self.options.args = self.optionobject.table
end
