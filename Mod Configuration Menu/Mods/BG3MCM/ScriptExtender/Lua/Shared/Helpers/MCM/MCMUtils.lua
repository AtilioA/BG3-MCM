-- REFACTOR: This file should be split into multiple files, and the functions should be moved to the appropriate files.
-- ---@class HelperMCMUtils: Helper
-- MCMUtils = _Class:Create("HelperMCMUtils", Helper)

MCMUtils = {}

-- Bits of a peer ID that are not part of the user ID
local USER_ID_MASK = 0xffff0000

MCMUtils.NPAKMWarned = false

--- Returns true when running on the client while in the main menu, where net sends have no host to receive them
---@return boolean
-- bg3-lint: allow BG3-MOVABLE -- shared predicate; false on the server. FIXME: only client branches of shared Store code call this; move it with them to a Client/ extension
function MCMUtils.IsClientMainMenu()
    if not Ext.IsClient() then return false end

    return Ext.Utils.GetGameState() == Ext.Enums.ClientGameState["Menu"]
end

--- Sorts the mods by name and returns a sorted array of mod GUIDs, with MCM placed first
---@param mods table<string, unknown> The table of mods to sort
---@return string[] The sorted array of mod GUIDs
function MCMUtils.SortModsByName(mods)
    if not Ext.IsClient() then
        MCMWarn(0, "SortModsByName is client-only. Returning no mods.")
        return {}
    end
    -- Create an array for the UUIDs, to be sorted
    ---@type string[]
    local sortedUuids = {}
    for uuid in pairs(mods) do
        table.insert(sortedUuids, uuid)
    end

    -- Sort the sortedUuids, placing MCM first
    table.sort(sortedUuids, function(a, b)
        if a == ModuleUUID then
            return true
        elseif b == ModuleUUID then
            return false
        else
            local modAName = MCMClientState:GetModName(a)
            local modBName = MCMClientState:GetModName(b)
            return modAName < modBName
        end
    end)

    return sortedUuids
end

--- Wrap a function so it only runs when the condition function returns true.
---@param conditionFunc fun(): boolean
---@param func fun(...)
---@return fun(...)
function MCMUtils.ConditionalWrapper(conditionFunc, func)
    return function(...)
        if conditionFunc() then func(...) end
    end
end

-- Returns the character that the user is controlling
function MCMUtils.GetUserCharacter(userId)
    for _, entity in pairs(Ext.Entity.GetAllEntitiesWithComponent("ClientControl")) do
        if entity.UserReservedFor and entity.UserReservedFor.UserID == userId and entity.Uuid then
            return entity.Uuid.EntityUuid
        end
    end

    return nil
end

-- Thanks to Aahz for this function
function MCMUtils.PeerToUserID(u)
    -- all this for userid+1 usually smh
    return (u & USER_ID_MASK) | 0x0001
end

---@param module? Guid
function MCMUtils.SyncModVars(module)
    ---@type table<string, any>|nil
    local ModVars = Ext.Vars.GetModVariables(module or ModuleUUID)
    -- Redundant but worky :catyep:
    if ModVars then
        for varName, _data in pairs(ModVars) do
            ModVars[varName] = ModVars[varName]
        end
        Ext.Vars.DirtyModVariables(module or ModuleUUID)
        Ext.Vars.SyncModVariables()
    end
end

--- Formats the mod version table to a string, omitting trailing zeros.
---@param ModuleUUID string The UUID of the mod
---@return string The formatted version string
function MCMUtils.FormatModVersion(ModuleUUID)
    if not ModuleUUID then return "" end

    local mod = Ext.Mod.GetMod(ModuleUUID)
    if not mod or not mod.Info.ModVersion then return "" end

    local rawVersion = mod.Info.ModVersion
    local lastIndex = #rawVersion

    while lastIndex > 1 and rawVersion[lastIndex] == 0 do
        lastIndex = lastIndex - 1
    end

    -- Build a new table with only the necessary numbers
    ---@type integer[]
    local parts = {}
    for i = 1, lastIndex do
        parts[i] = rawVersion[i]
    end

    return table.concat(parts, ".")
end

return MCMUtils
