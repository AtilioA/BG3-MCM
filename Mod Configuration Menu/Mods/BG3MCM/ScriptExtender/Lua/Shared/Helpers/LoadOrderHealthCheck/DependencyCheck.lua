-- This module is responsible for checking the dependencies of all available mods.
-- It verifies if the required versions of dependencies are met and logs warnings if they are not.
-- This ensures that all mods function correctly and that users are informed of any compatibility issues.
-- No, this is not *really* related to MCM, but it is useful and it's a popular mod, so I'm including it here.

---@class DependencyCheck: _Class
---@field issues DependencyCheckResult[] A list of issues with mod dependencies
DependencyCheck = _Class:Create("DependencyCheck", nil, {})

-- Mod versions are a vec4: major, minor, patch, build
local VERSION_COMPONENT_COUNT = 4
local DEBUG_LEVEL_DETAIL = 3

---@class DependencyCheckResult
---@field id string
---@field severity NotificationSeverity
---@field modName string
---@field dependencyName string
---@field resultMessage string

--- Checks if the loaded version is compatible with the required version.
---@param loadedDependencyVersion vec4 The loaded mod version.
---@param requiredVersion vec4 The required mod version.
---@return boolean True if compatible, false otherwise.
local function isDependencyVersionCompatible(loadedDependencyVersion, requiredVersion)
    for i = 1, VERSION_COMPONENT_COUNT do
        if loadedDependencyVersion[i] < requiredVersion[i] then
            return false
        elseif loadedDependencyVersion[i] > requiredVersion[i] then
            return true
        end
    end
    return true
end

--- Checks if the two given versions are equal.
--- @param version1 vec4 The first version.
--- @param version2 vec4 The second version.
--- @return boolean True if the versions are equal, false otherwise.
local function areVersionsEqual(version1, version2)
    for i = 1, VERSION_COMPONENT_COUNT do
        if version1[i] ~= version2[i] then return false end
    end

    return true
end

--- Check whether the loaded dependency has version info, recording an issue if it does not.
---@param mod Module The mod that requires the dependency.
---@param dependency ModuleInfo The required dependency.
---@param loadedDependencyMod Module The loaded dependency mod.
---@param issues table The table to record issues in.
---@return boolean
local function checkIfDependencyHasVersionInfo(mod, dependency, loadedDependencyMod, issues)
    if not areVersionsEqual(loadedDependencyMod.Info.ModVersion, { 0, 0, 0, 0 }) then return false end

    ---@type Module|nil
    local depMod = Ext.Mod.GetMod(dependency.ModuleUUIDString)
    ---@type { Name?: string, Author?: string }
    local dependencyInfo = {}
    if depMod and depMod.Info then dependencyInfo = depMod.Info end

    local issueID = string.format(
        "Dependency_Missing_Version_Info_%s_Requires_%s",
        mod.Info.ModuleUUID,
        dependency.ModuleUUIDString
    )
    local resultMessage = VCString:InterpolateLocalizedMessage(
        "h5ab91d6d4bd04b9696355aa0c34b5be63740",
        dependencyInfo.Name,
        mod.Info.Name,
        dependencyInfo.Author,
        dependencyInfo.Name
    )

    table.insert(issues, {
        id = issueID,
        modName = mod.Info.Name,
        dependencyName = dependency.Name,
        resultMessage = resultMessage,
        severity = "warning",
    })
    return true
end

--- Checks if the loaded mod version is compatible with the required dependency version.
---@param mod Module The mod that requires the dependency.
---@param dependency ModuleInfo The required dependency.
---@param loadedDependencyMod Module The loaded dependency mod.
---@param issues table The table to record issues in.
local function checkVersionCompatibility(mod, dependency, loadedDependencyMod, issues)
    local mainModVersion = mod.Info.ModVersion
    local loadedDependencyVersion = loadedDependencyMod.Info.ModVersion
    local requiredVersion = dependency.ModVersion

    -- Necessary due to old/broken meta.lsx
    if checkIfDependencyHasVersionInfo(mod, dependency, loadedDependencyMod, issues) then return end

    MCMDebug(
        DEBUG_LEVEL_DETAIL,
        "Checking version compatibility for mod '%s' with dependency '%s'.",
        mod.Info.Name,
        dependency.Name
    )

    -- This is unfortunately necessary due to an MMT bug
    local versionsEqual = areVersionsEqual(mainModVersion, requiredVersion)
    local versionCompatible = isDependencyVersionCompatible(loadedDependencyVersion, requiredVersion)

    if not versionsEqual and not versionCompatible then
        local requiredVersionStr = table.concat(requiredVersion, ".")
        local loadedVersionStr = table.concat(loadedDependencyVersion, ".")
        local issueID = string.format(
            "Dependency_Version_Issue_%s_Requires_%s_%s_Loaded_%s",
            mod.Info.ModuleUUID,
            dependency.ModuleUUIDString,
            requiredVersionStr,
            loadedVersionStr
        )
        local resultMessage = VCString:InterpolateLocalizedMessage(
            "h1c39894da62148389dbf1bddaf761a4bf56f",
            mod.Info.Name,
            dependency.Name,
            requiredVersionStr,
            loadedVersionStr
        )
        table.insert(issues, {
            id = issueID,
            modName = mod.Info.Name,
            dependencyName = dependency.Name,
            resultMessage = resultMessage,
            severity = "error",
        })
    end
end

--- Records an issue for a missing dependency.
---@param mod Module The mod that requires the dependency.
---@param dependency ModuleInfo The missing dependency.
---@param issues table The table to record issues in.
local function recordMissingDependency(mod, dependency, issues)
    local issueID = string.format("Missing_Dependency_%s_Requires_%s", mod.Info.ModuleUUID, dependency.ModuleUUIDString)
    local resultMessage =
        VCString:InterpolateLocalizedMessage("h81ddeda4ecc14ac3a2c27dbaaea487be2ge7", mod.Info.Name, dependency.Name)
    MCMWarn(1, "Missing dependency recorded: %s", resultMessage)
    table.insert(issues, {
        id = issueID,
        modName = mod.Info.Name,
        dependencyName = dependency.Name,
        resultMessage = resultMessage,
        severity = "error",
    })
end

--- Checks the dependencies of a mod and records any issues.
---@param mod Module The mod to check dependencies for.
---@param dependency ModuleInfo The list of dependencies to check.
---@param issues table The table to record issues in.
local function checkDependency(mod, dependency, issues)
    -- Ignore the dependency if it is listed in the ignored mods
    local ignoredMods = IgnoredModDependencies.Mods
    local ignoredMod = ignoredMods[dependency.ModuleUUIDString]
    if ignoredMod then
        MCMDebug(
            2,
            "Ignoring dependency '%s' for mod '%s' as it is listed in ignored mods | Reason: %s.",
            dependency.Name,
            mod.Info.Name,
            ignoredMod.Reason
        )
        return
    end

    local loadedDependencyMod = Ext.Mod.GetMod(dependency.ModuleUUIDString)

    if not loadedDependencyMod then
        recordMissingDependency(mod, dependency, issues)
    else
        checkVersionCompatibility(mod, dependency, loadedDependencyMod, issues)
    end
end

---@param mod Module The mod to check dependencies for.
---@param dependencies ModuleInfo[] The list of dependencies to check.
---@param issues table The table to record issues in.
local function checkModDependencies(mod, dependencies, issues)
    for _, dependency in ipairs(dependencies) do
        checkDependency(mod, dependency, issues)
    end
end

--- Checks mod dependencies and returns a list of issues.
---@return DependencyCheckResult[] issues A list of issues with mod dependencies.
function DependencyCheck.EvaluateLoadOrderDependencies()
    local issues = {}

    ---@type ModManager|nil
    local modManager = Ext.Mod.GetModManager()
    ---@type Module[]
    local availableMods = {}
    if modManager then availableMods = modManager.AvailableMods or {} end

    MCMPrint(1, "Evaluating load order dependencies for available mods.")
    for _, mod in ipairs(availableMods) do
        if ModValidation.IsModRelevant(mod) and mod.Dependencies then
            checkModDependencies(mod, mod.Dependencies, issues)
        end
    end

    MCMPrint(1, "Dependency evaluation complete. Issues found: %d", #issues)
    return issues
end

return DependencyCheck
