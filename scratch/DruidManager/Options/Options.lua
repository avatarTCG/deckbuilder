--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes
	All rights reserved.
]]
local _, DruidManager = ...
local L = LibStub("AceLocale-3.0"):GetLocale("DruidManager")
local AceConfigDialog = LibStub("AceConfigDialog-3.0")

local function generateOptions()
	local options = {
		type = "group",
		name = "DruidManager - Class Bars",
		childGroups = "tree",
		plugins = {},
		args = {
			lock = {
				order = 1,
				type = "toggle",
				name = L["Lock"],
				desc = L["Lock all bars."],
				get = function() return DruidManager.Locked end,
				set = function(_, value) DruidManager[value and "Lock" or "Unlock"](DruidManager) end,
				width = "half",
			},
			classbars = {
				order = 10,
				type = "group",
				name = L["Class Bars"] or "Class Bars",
				args = {},
			},
		},
	}

	DruidManager.options = options
	options.plugins.profiles = { profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(DruidManager.db) }

	for _, module in DruidManager:IterateModules() do
		if module.SetupOptions then
			module:SetupOptions()
		end
	end
	return options
end

local function getOptions()
	if not DruidManager.options then
		return generateOptions()
	end
	return DruidManager.options
end

function DruidManager:ChatCommand(input)
	if InCombatLockdown() then
		self:Print(L["Cannot access options during combat."])
		return
	end
	if not input or input:trim() == "" then
		AceConfigDialog:Open("DruidManager")
	else
		LibStub("AceConfigCmd-3.0").HandleCommand(DruidManager, "bt", "DruidManager", input)
	end
end

function DruidManager:SetupOptions()
	LibStub("AceConfig-3.0"):RegisterOptionsTable("DruidManager", getOptions)
	AceConfigDialog:SetDefaultSize("DruidManager", 560, 500)
	self:RegisterChatCommand("bt", "ChatCommand")
	self:RegisterChatCommand("bt4", "ChatCommand")
	self:RegisterChatCommand("bartender", "ChatCommand")
	self:RegisterChatCommand("DruidManager", "ChatCommand")
end

function DruidManager:RegisterActionBarOptions(id, table)
	if not self.options then
		error("Options table has not been created yet, respond to the callback!", 2)
	end
	self.options.args.classbars.args[id] = table
end

local optionParent = {}

function optionParent:NewCategory(category, data)
	self.table[category] = data
end

local ov
function optionParent:AddElement(category, element, data, ...)
	local level = self.table[category]
	for i = 1, select("#", ...) do
		local key = select(i, ...)
		if not (level.args[key] and level.args[key].args) then
			error(("Sub-Level Key %s does not exist in options group or is no sub-group."):format(key), ov and 3 or 2)
		end
		level = level.args[key]
	end
	level.args[element] = data
end

function optionParent:AddElementGroup(category, data, ...)
	ov = true
	for key, value in pairs(data) do
		self:AddElement(category, key, value, ...)
	end
	ov = nil
end

function DruidManager:NewOptionObject(otbl)
	local object = { table = otbl or {} }
	for key, value in pairs(optionParent) do
		object[key] = value
	end
	return object
end
