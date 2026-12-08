--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local _, DruidManager = ...
local L = LibStub("AceLocale-3.0"):GetLocale("DruidManager")

local VehicleBarMod = DruidManager:GetModule("Vehicle", true)
if not VehicleBarMod then return end

-- fetch upvalues
local Bar = DruidManager.Bar.prototype

function VehicleBarMod:SetupOptions()
	if not self.options then
		self.optionobject = Bar:GetOptionObject()
		local enabled = {
			type = "toggle",
			order = 1,
			name = L["Enabled"],
			desc = L["Enable the Vehicle Bar"],
			get = function() return self.db.profile.enabled end,
			set = "ToggleModule",
			handler = self,
			width = "full",
		}
		self.optionobject:AddElement("general", "enabled", enabled)

		self.disabledoptions = {
			general = {
				type = "group",
				name = L["General Settings"],
				cmdInline = true,
				order = 1,
				args = {
					enabled = enabled,
				}
			}
		}
		self.options = {
			order = 30,
			type = "group",
			name = L["Vehicle Bar"],
			desc = L["The Vehicle Bar contains the \"Leave Vehicle\" button"],
			childGroups = "tab",
		}
		DruidManager:RegisterBarOptions("Vehicle", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionobject.table or self.disabledoptions
end
