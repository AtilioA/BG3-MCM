---@class ModConfigData
---@field blueprint Blueprint
---@field settingsValues? table<string, any>

---@class ModConfig
---@field mods table<string, ModConfigData> Blueprint and settings values for each mod, keyed by modUUID
---@field profileManager ProfileManager A table of profile data
---@field MCMParamsFilename string
---@field CheckMCMDependency fun(modUUID: string, blueprint: Blueprint)
---@field GetSettingsFilePath fun(self: ModConfig, modUUID: GUIDSTRING, profileName?: string): string
---@field BuildSettingsJSON fun(blueprint: Blueprint, settings: table<string, any>|nil): table
---@field SaveSettingsForMod fun(self: ModConfig, modUUID: GUIDSTRING)
---@field SaveAllSettings fun(self: ModConfig)
---@field UpdateAllSettingsForMod fun(self: ModConfig, modUUID: unknown, settings: unknown)
---@field GetMCMParamsFilePath fun(self: ModConfig): string
---@field LoadMCMParams fun(): table
---@field GetProfiles fun(self: ModConfig): ProfileManager
---@field LoadSettings fun(self: ModConfig, prepareOnly?: boolean, profileName?: string): boolean, table<string, table>
---@field GetSettings fun(self: ModConfig): table<string, ModConfigData>
---@field LoadSettingsForMod fun(self: ModConfig, modUUID: string, blueprint: Blueprint, prepareOnly?: boolean, profileName?: string): table|nil
---@field HandleLoadedSettings fun(self: ModConfig, modUUID: string, blueprint: Blueprint, settings: table, settingsFilePath: string, prepareOnly?: boolean): table|nil
---@field HandleMissingSettings fun(self: ModConfig, modUUID: string, blueprint: Blueprint, settingsFilePath: string, prepareOnly?: boolean): table|nil
---@field SubmitBlueprint fun(self: ModConfig, data: table, modUUID: string): nil
---@field LoadBlueprints fun(self: ModConfig): nil
---@field LoadBlueprintForMod fun(self: ModConfig, uuid: string): nil
---@field HandleLoadBlueprintError fun(modData: Module, err: unknown|nil)
-- The ModConfig class orchestrates the management of mod configuration values within MCM.
-- It provides methods for loading settings, saving settings, updating settings, calling validation, and managing the overall configuration *state* of the mods.
-- It relies on helper classes such as the JsonLayer and ProfileManager to handle the details of working with JSON files and managing user profiles.
--
-- ModConfig is responsible for:
--- Loading and managing the configuration data for each mod
--- Handling the loading, saving, and updating of mod settings
--- Interfacing with the ProfileManager to manage user profiles
--- Submitting and loading mod blueprints
--- Ensuring the consistency and integrity of the mod settings
ModConfig = _Class:Create("ModConfig", nil, {
    mods = {},
    profileManager = ProfileManager,
})

ModConfig.MCMParamsFilename = "mcm_params.json"

-- Mod versions are a vec4: major, minor, patch, build
local VERSION_MAJOR_INDEX = 1
local VERSION_MINOR_INDEX = 2
local VERSION_PATCH_INDEX = 3
local VERSION_BUILD_INDEX = 4
local DEBUG_LEVEL_DETAIL = 3

-- -- NOTE: When introducing new (breaking) versions of the config file, add a new function to parse the new version and update the version number in the config file?
-- -- local versionHandlers = {
-- --   [1] = parseVersion1Config,
-- --   [2] = parseVersion2Config,
-- -- }

--- Checks if a mod that has a blueprint has added MCM as a dependency. If it has not and MCM is not optional, a warning is logged.
-- bg3-lint: allow BG3-MOVABLE -- shared config loading calls it; only the client logs the warning. FIXME: call it only from the client load path and move it to a Client/ ModConfig extension
---@param modUUID string
---@param blueprint Blueprint
function ModConfig.CheckMCMDependency(modUUID, blueprint)
    -- Avoid unnecessary verbosity.
    if Ext.IsServer() or modUUID == ModuleUUID or InvalidMods.IsModInvalid(modUUID) or blueprint:GetOptional() then
        return
    end

    local modData = Ext.Mod.GetMod(modUUID)
    if not modData then return end
    local modDependencies = modData.Dependencies
    local modVersion = string.format(
        "%d.%d.%d.%d",
        modData.Info.ModVersion[VERSION_MAJOR_INDEX],
        modData.Info.ModVersion[VERSION_MINOR_INDEX],
        modData.Info.ModVersion[VERSION_PATCH_INDEX],
        modData.Info.ModVersion[VERSION_BUILD_INDEX]
    )
    if not modDependencies then
        MCMWarn(
            0,
            string.format(
                "Mod '%s' %s does not have any dependencies. Please contact %s to add MCM as a dependency, or add `\"Optional\": true` to the blueprint.\nSee https://wiki.bg3.community/en/Tutorials/General/Basic/adding-mod-dependencies for more information.",
                modData.Info.Name,
                modVersion,
                modData.Info.Author
            )
        )
        return
    end

    for _, dependency in pairs(modDependencies) do
        if dependency.ModuleUUID == ModuleUUID then return end
    end
    MCMWarn(
        0,
        string.format(
            "Mod '%s' %s requires MCM but does not have MCM as a dependency. Please contact %s to add MCM as a dependency in the meta.lsx file, or add `\"Optional\": true` to the blueprint.\nSee https://wiki.bg3.community/en/Tutorials/General/Basic/adding-mod-dependencies for more information.",
            modData.Info.Name,
            modVersion,
            modData.Info.Author
        )
    )
end

--- SECTION: FILE HANDLING
--- Generates the full path to a settings file, starting from the Script Extender folder.
--- @param modUUID GUIDSTRING The mod's UUID to get the path for.
--- @param profileName? string Profile to read, or the current profile when omitted.
--- @return string
function ModConfig:GetSettingsFilePath(modUUID, profileName)
    return self.profileManager:GetModProfileSettingsPath(modUUID, profileName) .. "/settings.json"
end

---@param blueprint Blueprint
---@param settings table<string, any>|nil
---@return table
function ModConfig.BuildSettingsJSON(blueprint, settings)
    settings = settings or {}
    local updatedSettings = {}

    BlueprintShape:ForEachSetting(blueprint, function(setting, containerPath)
        local settingId = setting:GetId()
        local updatedSetting = settings[settingId]
        if updatedSetting == nil then updatedSetting = setting:GetDefault() end
        BlueprintShape.SetNestedSettingValue(updatedSettings, containerPath, settingId, updatedSetting)
    end)

    return updatedSettings
end

--- Save the settings for a mod to the settings file with tab and section information.
--- @param modUUID GUIDSTRING The mod's UUID to save the settings for.
function ModConfig:SaveSettingsForMod(modUUID)
    local mod = self.mods[modUUID]
    local updatedSettings = ModConfig.BuildSettingsJSON(mod.blueprint, mod.settingsValues)
    JsonLayer.SaveJSONFile(self:GetSettingsFilePath(modUUID), updatedSettings)
end

--- Save the settings for all mods to the settings files.
function ModConfig:SaveAllSettings()
    for modUUID, _settingsTable in pairs(self.mods) do
        self:SaveSettingsForMod(modUUID)
    end
end

--- Update the settings for a mod and save them to the settings file.
function ModConfig:UpdateAllSettingsForMod(modUUID, settings)
    self.mods[modUUID].settingsValues = settings
    -- TODO: Validate and sanitize data
    self:SaveSettingsForMod(modUUID)
end

--- SECTION: MCM CONFIG/PROFILE HANDLING

--- Load the MCM params file from the mod's SE directory.
function ModConfig:GetMCMParamsFilePath()
    local mcmFolder = assert(Ext.Mod.GetMod(ModuleUUID)).Info.Directory
    return mcmFolder .. "/" .. self.MCMParamsFilename
end

--- Check whether parsed MCM params data has a valid Profiles feature shape.
---@param data any
---@return boolean
local function isValidMCMParams(data)
    if type(data) ~= "table" or type(data.Features) ~= "table" or type(data.Features.Profiles) ~= "table" then
        return false
    end

    ---@cast data { Features: { Profiles: { Profiles: string[], SelectedProfile: string, DefaultProfile: string } } }
    local profiles = data.Features.Profiles
    if
        not VCString:IsStringArray(profiles.Profiles)
        or #profiles.Profiles == 0
        or type(profiles.SelectedProfile) ~= "string"
        or profiles.SelectedProfile == ""
        or type(profiles.DefaultProfile) ~= "string"
        or profiles.DefaultProfile == ""
    then
        return false
    end

    local hasSelected = false
    for _, name in ipairs(profiles.Profiles) do
        if name == profiles.SelectedProfile then
            hasSelected = true
            break
        end
    end
    return hasSelected
end

---Loads the MCM params file from the specified file path, used to load the profiles.
---@return table data parsed MCM params data, or a copy of the default config if missing or invalid.
function ModConfig.LoadMCMParams()
    --- Load MCM params from a file, or create defaults if missing or invalid.
    ---@param paramsFilepath string
    ---@return table
    local function loadMCMParamsFromFile(paramsFilepath)
        local configFileContent = Ext.IO.LoadFile(paramsFilepath)
        if not configFileContent or configFileContent == "" then
            MCMWarn(1, "MCM config file not found: %s. Creating default config.", paramsFilepath)
            local defaultConfig = table.deepcopy(ProfileManager.DefaultConfig)
            JsonLayer.SaveJSONFile(paramsFilepath, defaultConfig)
            return defaultConfig
        end

        -- Expects malformed JSON; the parse failure is reported as a warning below.
        local success, data = pcall(Ext.Json.Parse, configFileContent)
        if not success or not isValidMCMParams(data) then
            local defaultConfig = table.deepcopy(ProfileManager.DefaultConfig)
            if Ext.IO.SaveFile(paramsFilepath .. ".bak", configFileContent) then
                MCMWarn(
                    0,
                    "Invalid MCM config file: %s. Backed up to %s.bak and restoring defaults.",
                    paramsFilepath,
                    paramsFilepath
                )
                JsonLayer.SaveJSONFile(paramsFilepath, defaultConfig)
            else
                MCMWarn(
                    0,
                    "Invalid MCM config file: %s. Backup failed; using in-memory defaults without overwriting file.",
                    paramsFilepath
                )
            end
            return defaultConfig
        end

        return data
    end

    local paramsFilepath = ModConfig:GetMCMParamsFilePath()
    return loadMCMParamsFromFile(paramsFilepath)
end

---Get the ProfileManager instance used by ModConfig
---@return ProfileManager self.profileManager The ProfileManager instance
function ModConfig:GetProfiles()
    return self.profileManager
end

--- SECTION: SETTINGS HANDLING
--- Load the settings for each mod from the settings file.
---@param prepareOnly? boolean Validate and return values without changing settings state or writing settings files.
---@param profileName? string Profile to read when preparing a switch.
---@return boolean success
---@return table<string, table> prepared
function ModConfig:LoadSettings(prepareOnly, profileName)
    ---@type table<string, table>
    local prepared = {}
    ---@type string[]
    local failed = {}
    for modUUID, mod in pairs(self.mods) do
        -- Invalid settings belong to this mod; continue loading the other mods.
        ---@type boolean
        local ok, result = pcall(self.LoadSettingsForMod, self, modUUID, mod.blueprint, prepareOnly, profileName)
        if ok and (prepareOnly ~= true or type(result) == "table") then
            if prepareOnly then prepared[modUUID] = result end
        else
            local errMsg = tostring(result)
            if ok then errMsg = "invalid prepared settings" end
            MCMWarn(0, "Failed to load settings for mod %s: %s", modUUID, errMsg)
            failed[#failed + 1] = modUUID
        end
    end
    if not prepareOnly then
        for _, modUUID in ipairs(failed) do
            self.mods[modUUID] = nil
        end
    end
    return #failed == 0, prepared
end

--- Recursively compares two decoded JSON values for structural equality.
---@param a any
---@param b any
---@return boolean
local function valuesEqual(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    ---@cast a table<any, any>
    ---@cast b table<any, any>
    for k, v in pairs(a) do
        if not valuesEqual(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

--- Load the blueprint for each mod and try to load the settings from the settings file.
--- If the settings file does not exist, the default values from the blueprint are used and the settings file is created.
---@return table<string, ModConfigData> self.mods The settings for each mod
function ModConfig:GetSettings()
    -- Load the base MCM configuration file, which contains the profiles
    local profileManager = ProfileManager.Create(self.LoadMCMParams())
    if profileManager then self.profileManager = profileManager end

    -- Get settings for each mod given the profile
    self:LoadBlueprints()
    BlueprintPreprocessing:SanitizeBlueprints(self.mods)
    self:LoadSettings()

    return self.mods
end

--- Load the settings for a mod from the settings file.
---@param modUUID string The UUID of the mod
---@param blueprint Blueprint The blueprint for the mod
---@param prepareOnly? boolean
---@param profileName? string
---@return table|nil
function ModConfig:LoadSettingsForMod(modUUID, blueprint, prepareOnly, profileName)
    local settingsFilePath = self:GetSettingsFilePath(modUUID, profileName)
    local settings = JsonLayer.LoadJSONFile(settingsFilePath)
    if settings then
        return self:HandleLoadedSettings(modUUID, blueprint, settings, settingsFilePath, prepareOnly)
    else
        return self:HandleMissingSettings(modUUID, blueprint, settingsFilePath, prepareOnly)
    end
end

--- Handle the loaded settings for a mod. If a setting is missing from the settings file, it is added with the default value from the blueprint.
---@param modUUID string The UUID of the mod
---@param blueprint Blueprint The blueprint for the mod
---@param settings table The table with all settings for the mod
---@param settingsFilePath string The file path of the settings.json file
---@param prepareOnly? boolean
---@return table|nil
function ModConfig:HandleLoadedSettings(modUUID, blueprint, settings, settingsFilePath, prepareOnly)
    MCMSuccess(1, "Loaded settings for mod: %s", modUUID)
    local repairedSettings = LoadedSettingsRepair:Repair(blueprint, settings)
    assert(type(repairedSettings) == "table", string.format("Invalid loaded settings for mod %s.", modUUID))
    if prepareOnly then return repairedSettings end

    local rebuiltSettings = ModConfig.BuildSettingsJSON(blueprint, repairedSettings)
    if not valuesEqual(settings, rebuiltSettings) then JsonLayer.SaveJSONFile(settingsFilePath, rebuiltSettings) end

    self.mods[modUUID].settingsValues = repairedSettings

    MCMSuccess(2, self.mods[modUUID].settingsValues)
end

--- Handle the missing settings for a mod. If the settings file is missing, the default settings from the blueprint are saved to the file.
---@param modUUID string The UUID of the mod
---@param blueprint Blueprint The blueprint for the mod
---@param settingsFilePath string The file path of the settings.json file
---@param prepareOnly? boolean
---@return table|nil
function ModConfig:HandleMissingSettings(modUUID, blueprint, settingsFilePath, prepareOnly)
    local defaultSettingsJSON = Blueprint.GetDefaultSettingsFromBlueprint(blueprint)
    if prepareOnly then return defaultSettingsJSON end
    self.mods[modUUID].settingsValues = defaultSettingsJSON
    if MCMPrinter:IsEnabled("warn", 1) then
        MCMWarn(
            1,
            "Settings file not found for mod '%s', trying to save default settings to JSON file '%s'",
            assert(Ext.Mod.GetMod(modUUID)).Info.Name,
            settingsFilePath
        )
    end
    JsonLayer.SaveJSONFile(settingsFilePath, ModConfig.BuildSettingsJSON(blueprint, defaultSettingsJSON))
end

--- SECTION: BLUEPRINT HANDLING
--- Submit the blueprint data to the ModConfig instance
---@param data table The mod blueprint data to submit
---@param modUUID string The UUID of the mod that the blueprint data belongs to
---@return nil
function ModConfig:SubmitBlueprint(data, modUUID)
    self.mods[modUUID] = {
        blueprint = Blueprint:New(DataPreprocessing:PreprocessData(data, modUUID)),
    }

    local modBlueprint = self.mods[modUUID].blueprint
    ModConfig.CheckMCMDependency(modUUID, modBlueprint)

    if MCMPrinter:IsEnabled("success", 2) then
        MCMSuccess(2, "Blueprint for mod '%s' is ready to be used.", assert(Ext.Mod.GetMod(modUUID)).Info.Name)
    end
end

--- Load settings files for each mod in the load order, if they exist. The settings file should be named "MCM_blueprint.json" and be located in the mod's directory, alongside the mod's meta.lsx file.
--- If the file is found, the data is submitted to the ModConfig instance.
--- If the file is not found, a warning is logged. If the file is found but cannot be parsed, an error is logged.
---@return nil
function ModConfig:LoadBlueprints()
    for _, uuid in pairs(Ext.Mod.GetLoadOrder()) do
        self:LoadBlueprintForMod(uuid)
    end
end

--- Load the blueprint for a mod and submit it to the ModConfig instance.
---@param uuid string The UUID of the mod to load the blueprint for
---@return nil
function ModConfig:LoadBlueprintForMod(uuid)
    local modData = Ext.Mod.GetMod(uuid)
    if not modData then return end
    MCMDebug(DEBUG_LEVEL_DETAIL, "Checking mod: %s", modData.Info.Name)

    -- Expects blueprint load and submit errors; HandleLoadBlueprintError reports them.
    local status, err = pcall(function()
        local blueprintData = JsonLayer:LoadBlueprintForMod(modData, true)
        if blueprintData == nil then
            MCMWarn(DEBUG_LEVEL_DETAIL, "Blueprint file not found for mod: %s", modData.Info.Name)
            return
        end
        ---@cast blueprintData table
        self:SubmitBlueprint(blueprintData, modData.Info.ModuleUUID)
    end)

    if not status then ModConfig.HandleLoadBlueprintError(modData, err) end
end

--- Handle errors that occur when loading a blueprint for a mod.
---@param modData Module The mod data for the mod that the blueprint was being loaded for
---@param err unknown|nil The error that occurred when loading the blueprint (thrown by JsonLayer)
function ModConfig.HandleLoadBlueprintError(modData, err)
    local mcmMod = Ext.Mod.GetMod(ModuleUUID)
    local mcmAuthor = (mcmMod and mcmMod.Info and mcmMod.Info.Author) or "the mod author"
    if not err then
        MCMWarn(
            0,
            "An unexpected blueprint error occurred for mod: %s. Please contact %s about this issue.",
            modData.Info.Name,
            mcmAuthor
        )
        return
    end

    if err.code == "JSONParseError" then
        MCMWarn(0, err.message)
    elseif err.code == "FileNotFoundError" then
        MCMWarn(DEBUG_LEVEL_DETAIL, err.message)
    else
        -- Handle other unexpected errors (which ones lol)
        MCMWarn(
            0,
            "An unexpected blueprint error occurred for mod: %s. Please contact %s about this issue:\n%s",
            modData.Info.Name,
            mcmAuthor,
            err
        )
    end
end
