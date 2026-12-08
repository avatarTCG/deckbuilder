local _, DruidManager = ...

local buildVersion = select(4, GetBuildInfo())

-- game types
DruidManager.GameType = {}
DruidManager.GameType.MainlineStandard = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE) and buildVersion > 120000
DruidManager.GameType.Forever          = buildVersion >= 16001 and buildVersion < 20000 -- TODO: clean this up once it gets its own project id
DruidManager.GameType.ClassicEra       = (WOW_PROJECT_ID == WOW_PROJECT_CLASSIC)
DruidManager.GameType.ClassicBCC       = (WOW_PROJECT_ID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC)
DruidManager.GameType.ClassicWrath     = (WOW_PROJECT_ID == WOW_PROJECT_WRATH_CLASSIC)
DruidManager.GameType.ClassicCata      = (WOW_PROJECT_ID == WOW_PROJECT_CATACLYSM_CLASSIC)
DruidManager.GameType.ClassicMists     = (WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC)

-- compound game types
DruidManager.GameType.Mainline         = DruidManager.GameType.MainlineStandard or DruidManager.GameType.Forever
DruidManager.GameType.Classic          = not DruidManager.GameType.Mainline

-- version features
DruidManager.Features = {}
DruidManager.Features.ModernArtwork = DruidManager.GameType.Mainline
DruidManager.Features.ModernButtonBorder = DruidManager.GameType.Mainline
DruidManager.Features.MainlineBarLayout = DruidManager.GameType.Mainline
DruidManager.Features.ButtonSpellCastVFX = DruidManager.GameType.Mainline

-- bag features
DruidManager.Features.Keyring    = (DruidManager.GameType.ClassicEra or DruidManager.GameType.ClassicBCC or DruidManager.GameType.Forever) and (KeyRingButton ~= nil)
DruidManager.Features.ReagentBag = DruidManager.GameType.Mainline and (CharacterReagentBag0Slot ~= nil)

-- #region safety metatables
local gameTypeSafetyMT = {
    __index = function(t, k)
        error("Attempt to access unknown game type: " .. tostring(k), 2)
    end,
    __newindex = function(t, k, v)
        error("Attempt to set unknown game type: " .. tostring(k), 2)
    end
}
setmetatable(DruidManager.GameType, gameTypeSafetyMT)

local featureSafetyMT = {
    __index = function(t, k)
        error("Attempt to access unknown feature: " .. tostring(k), 2)
    end,
    __newindex = function(t, k, v)
        error("Attempt to set unknown feature: " .. tostring(k), 2)
    end
}
setmetatable(DruidManager.Features, featureSafetyMT)
-- #endregion
