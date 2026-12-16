-- The ProfileManager class manages the profiles for the Mod Configuration Menu system.
-- It handles loading, saving, and switching between different profiles, which allow users to have multiple configurations for their mod settings.
--
-- The ProfileManager class is responsible for:
--- Maintaining the list of available profiles
--- Keeping track of the currently selected profile
--- Loading and saving profile data to the MCM configuration file
--- Creating new profiles
--- Setting the current profile
local DEFAULT_PROFILE = "Default"

---@class ProfileManager : MetaClass
---@field DEFAULT_PROFILE string The name of the default profile
---@field DefaultProfile string The name of the default profile
---@field SelectedProfile string|nil The name of the currently selected profile
---@field Profiles string[] A list of profile names
---@field DefaultConfig table The default configuration settings
---@field Create fun(mcmParams: table|nil): ProfileManager|nil
---@field GetCurrentProfile fun(self: ProfileManager): string
---@field SaveProfileValuesToConfig fun(self: ProfileManager)
---@field SetCurrentProfile fun(self: ProfileManager, profileName: string): boolean
---@field CreateProfile fun(self: ProfileManager, profileName: string): boolean, string?
---@field DeleteProfile fun(self: ProfileManager, profileName: string): boolean
---@field GetModProfileSettingsPath fun(self: ProfileManager, modUUID: string, profileName?: string): string
ProfileManager = _Class:Create("ProfileManager", nil, {
    DefaultProfile = DEFAULT_PROFILE,
    SelectedProfile = DEFAULT_PROFILE,
    Profiles = { DEFAULT_PROFILE },
    DefaultConfig = {
        Features = {
            Profiles = {
                DefaultProfile = DEFAULT_PROFILE,
                SelectedProfile = DEFAULT_PROFILE,
                Profiles = {
                    DEFAULT_PROFILE,
                },
            },
        },
    },
})

---@type string
ProfileManager.DEFAULT_PROFILE = DEFAULT_PROFILE

---@param mcmParams table|nil
---@return ProfileManager|nil
function ProfileManager.Create(mcmParams)
    local profile = ProfileManager:New()

    if not mcmParams then
        MCMWarn(1, "MCM config file is nil.")
        return
    end

    if not mcmParams.Features or not mcmParams.Features.Profiles then
        MCMWarn(1, "Profile feature is not properly configured in the MCM config JSON.")
        return
    end

    profile.SelectedProfile = mcmParams.Features.Profiles.SelectedProfile
    profile.Profiles = mcmParams.Features.Profiles.Profiles
    profile.DefaultProfile = mcmParams.Features.Profiles.DefaultProfile

    return profile
end

--- Get the currently selected profile.
---@return string The name of the currently selected profile, or the default profile if no profile data is found.
function ProfileManager:GetCurrentProfile()
    -- Fallback to default if no profile data is found
    if not self.Profiles or type(self.Profiles) ~= "table" then
        return self.DefaultProfile or ProfileManager.DEFAULT_PROFILE
    end

    if self.SelectedProfile then return self.SelectedProfile end

    return self.DefaultProfile
end

--- Save the profile values to the MCM configuration file.
function ProfileManager:SaveProfileValuesToConfig()
    local configFilePath = ModConfig:GetMCMParamsFilePath()

    local data = ModConfig.LoadMCMParams()
    data.Features.Profiles = {
        SelectedProfile = self.SelectedProfile,
        Profiles = self.Profiles,
        DefaultProfile = self.DefaultProfile,
    }
    JsonLayer.SaveJSONFile(configFilePath, data)
end

--- Set the currently selected profile
---@param profileName string The name of the profile to set as the current profile
---@return boolean success Whether the profile was successfully set
function ProfileManager:SetCurrentProfile(profileName)
    if not profileName then
        MCMWarn(1, "Profile name is required.")
        return false
    end

    if not self.Profiles then
        MCMWarn(1, "Profile feature is not properly configured in MCM.")
        return false
    end

    if not table.contains(self.Profiles, profileName) then
        if MCMPrinter:IsEnabled("warn", 1) then
            MCMWarn(
                1,
                "Profile %s does not exist. Available profiles: %s",
                profileName,
                table.concat(self.Profiles, ", ")
            )
        end
        return false
    end

    local loaded, prepared = ModConfig:LoadSettings(true, profileName)
    if not loaded then
        MCMWarn(0, "Profile %s was not activated because some settings could not be loaded.", profileName)
        return false
    end

    self.SelectedProfile = profileName
    for modUUID, settings in pairs(prepared) do
        ModConfig.mods[modUUID].settingsValues = settings
    end

    MCMPrint(1, "Profile set to: %s", profileName)
    self:SaveProfileValuesToConfig()
    ModConfig:SaveAllSettings()

    ---@type table<string, { settingsValues: table }>
    local profileSettings = {}
    for modUUID, modSettings in pairs(ModConfig.mods or {}) do
        profileSettings[modUUID] = { settingsValues = modSettings.settingsValues or {} }
    end
    ModEventManager:Emit(EventChannels.MCM_PROFILE_ACTIVATED, {
        profileName = profileName,
        newSettings = profileSettings,
    }, Ext.IsServer())

    return true
end

--- Create a new profile and save it to the MCM params JSON file (mcm_params.json)
---@param profileName string The name of the new profile
---@return boolean success Whether the profile was successfully created
---@return string? errorMessage Error message if creation failed, nil on success
function ProfileManager:CreateProfile(profileName)
    if not self.Profiles then
        local errorMsg = "Profile feature is not properly configured in MCM."
        MCMWarn(1, errorMsg)
        return false, errorMsg
    end

    -- Validate profile name
    if not profileName or profileName == "" then
        local errorMsg = "Profile name cannot be empty"
        MCMWarn(1, errorMsg)
        return false, errorMsg
    end

    -- Check for reserved names
    if profileName == ProfileManager.DEFAULT_PROFILE then
        local errorMsg = "'Default' is a reserved profile name"
        MCMWarn(1, errorMsg)
        return false, errorMsg
    end

    -- Validate path components in the profile name
    local isValid, errorMsg = PathValidator:IsValidPathComponent(profileName)
    if not isValid then
        MCMWarn(1, "Invalid profile name '%s': %s", profileName, errorMsg)
        return false, errorMsg
    end

    if table.contains(self.Profiles, profileName) then
        local alreadyExistsErrorMsg = string.format("Profile '%s' already exists.", profileName)
        MCMWarn(1, alreadyExistsErrorMsg)
        return false, alreadyExistsErrorMsg
    end

    table.insert(self.Profiles, profileName)

    self:SaveProfileValuesToConfig()

    return true
end

--- Delete a profile and save the changes to the MCM params JSON file (mcm_params.json)
---@param profileName string The name of the profile to delete
---@return boolean Whether the profile was successfully deleted
function ProfileManager:DeleteProfile(profileName)
    if not self.Profiles then
        MCMWarn(1, "Profile feature is not properly configured in MCM.")
        return false
    end

    if not table.contains(self.Profiles, profileName) then
        MCMWarn(1, "Profile %s does not exist and cannot be deleted.", profileName)
        return false
    end

    if profileName == self.DefaultProfile then
        MCMWarn(1, "Cannot delete the default profile.")
        return false
    end

    table.remove(self.Profiles, table.indexOf(self.Profiles, profileName))

    if self.SelectedProfile == profileName then self.SelectedProfile = self.DefaultProfile end
    self:SaveProfileValuesToConfig()

    return true
end

--- Generates the full path to a settings file, starting from the Script Extender folder.
--- @param modUUID string The mod's UUID to get the path for.
--- @param profileName? string Profile to use, or the current profile when omitted.
--- @return string The full path to the settings file.
function ProfileManager:GetModProfileSettingsPath(modUUID, profileName)
    local MCMPath = assert(Ext.Mod.GetMod(ModuleUUID)).Info.Directory
    profileName = profileName or self:GetCurrentProfile()
    local profilePath = MCMPath .. "/" .. "Profiles" .. "/" .. profileName

    local modFolderName = assert(Ext.Mod.GetMod(modUUID)).Info.Directory
    return profilePath .. "/" .. modFolderName
end
