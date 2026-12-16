---@enum KeybindingSortMode
KeybindingSortMode = {
    ALPHABETICAL = "alphabetical",
    BLUEPRINT = "blueprint",
    DEFAULT = "blueprint",
}

---@class Blueprint
---@field private ModUUID string|nil
---@field private SchemaVersion? number
---@field private Optional boolean|string
---@field private ModName? string
---@field private ModDescription? string
---@field private Tabs BlueprintTab[]
---@field private Settings BlueprintSetting[]
---@field private Sections BlueprintSection[]
---@field private Handles? table
---@field private KeybindingSortMode? KeybindingSortMode
---@field private ListFolder? string
---@field private HiddenFromList boolean|string
---@field GetModUUID fun(self: Blueprint): string|nil
---@field GetSchemaVersion fun(self: Blueprint): number|nil
---@field GetOptional fun(self: Blueprint): boolean|string
---@field GetKeybindingSortMode fun(self: Blueprint): KeybindingSortMode|nil
---@field GetHiddenFromList fun(self: Blueprint): boolean|string
---@field GetListFolder fun(self: Blueprint): string|nil
---@field GetModName fun(self: Blueprint): string|nil
---@field SetModName fun(self: Blueprint, value: string|nil)
---@field GetModDescription fun(self: Blueprint): string|nil
---@field GetHandles fun(self: Blueprint): table|nil
---@field GetTabs fun(self: Blueprint): BlueprintTab[]
---@field SetTabs fun(self: Blueprint, value: BlueprintTab[])
---@field GetSettings fun(self: Blueprint): BlueprintSetting[]
---@field GetSections fun(self: Blueprint): BlueprintSection[]
---@field SetSections fun(self: Blueprint, value: BlueprintSection[])
---@field SetSettings fun(self: Blueprint, value: BlueprintSetting[])
---@field New fun(self: Blueprint, options: PreprocessedBlueprintData|table): Blueprint
---@field AddSection fun(self: Blueprint, name: string, description: string): BlueprintSection
---@field AddSetting fun(self: Blueprint, settingOptions: table): Blueprint
---@field GetAllSettings fun(self: Blueprint): table<BlueprintSettingId, BlueprintSetting>
---@field GetAllSettingsOrdered fun(self: Blueprint): BlueprintSetting[]
---@field GetSettingById fun(self: Blueprint, settingId: string): BlueprintSetting|nil
---@field RetrieveDefaultValueForSetting fun(self: Blueprint, settingId: string): MCMSettingValue
---@field GetDefaultSettingsFromBlueprint fun(blueprint: Blueprint): table<string, any>
Blueprint = _Class:Create("Blueprint", nil, {
    ModUUID = nil,
    ModName = nil,
    ModDescription = nil,
    SchemaVersion = nil,
    Optional = false,
    Tabs = {},
    Sections = {},
    Settings = {},
    Handles = {},
    KeybindingSortMode = KeybindingSortMode.DEFAULT,
    HiddenFromList = false,
})

--- Get the mod UUID.
---@return string|nil
function Blueprint:GetModUUID()
    return self.ModUUID
end

--- Get the blueprint schema version.
---@return number|nil
function Blueprint:GetSchemaVersion()
    return self.SchemaVersion
end

--- Get whether the mod is optional.
---@return boolean|string
function Blueprint:GetOptional()
    return self.Optional
end

--- Get the keybinding sort mode.
---@return KeybindingSortMode|nil
function Blueprint:GetKeybindingSortMode()
    return self.KeybindingSortMode
end

--- Author default for mod-list visibility
---@return boolean|string hiddenFromList Whether the mod entry starts in Hidden mods
function Blueprint:GetHiddenFromList()
    return self.HiddenFromList
end

--- Author-suggested mod-list folder.
---@return string|nil
function Blueprint:GetListFolder()
    return self.ListFolder
end

--- Get the mod name, falling back to the mod's metadata.
---@return string|nil
function Blueprint:GetModName()
    local modName = self.ModName
    if not modName or modName == "" then
        if self.ModUUID then
            local modData = Ext.Mod.GetMod(self.ModUUID)
            if modData and modData.Info then modName = modData.Info.Name end
        end
    end

    return VCString:ResolveBlueprintText(self.Handles and self.Handles.NameHandle, modName)
end

--- Set the mod name.
---@param value string|nil
function Blueprint:SetModName(value)
    self.ModName = value
end

--- Get the mod description, falling back to the mod's metadata.
---@return string|nil
function Blueprint:GetModDescription()
    local modDescription = self.ModDescription
    if not modDescription then
        if self.ModUUID then
            local modData = Ext.Mod.GetMod(self.ModUUID)
            if modData and modData.Info then modDescription = modData.Info.Description end
        end
    end

    local resolved = VCString:ResolveBlueprintText(self.Handles and self.Handles.DescriptionHandle, modDescription)
    if resolved == nil then return nil end

    return VCString:ReplaceBrWithNewlines(resolved)
end

--- Get the localization handles.
---@return table|nil
function Blueprint:GetHandles()
    return self.Handles
end

--- Returns the tabs of the blueprint, if any.
---@return BlueprintTab[] tabs The tabs of the blueprint
function Blueprint:GetTabs()
    return self.Tabs
end

--- Set the tabs.
---@param value BlueprintTab[]
function Blueprint:SetTabs(value)
    self.Tabs = value
    BlueprintShape.InvalidateCache()
end

--- Returns the settings of the blueprint, if any.
---@return BlueprintSetting[] settings The settings of the blueprint
function Blueprint:GetSettings()
    return self.Settings
end

--- Returns the sections of the blueprint, if any.
---@return BlueprintSection[] sections The sections of the blueprint
function Blueprint:GetSections()
    return self.Sections
end

--- Set the sections.
---@param value BlueprintSection[]
function Blueprint:SetSections(value)
    self.Sections = value
    BlueprintShape.InvalidateCache()
end

--- Set the settings.
---@param value BlueprintSetting[]
function Blueprint:SetSettings(value)
    self.Settings = value
    BlueprintShape.InvalidateCache()
end

--- Constructor for the Blueprint class.
---@param options PreprocessedBlueprintData|table
--- @return Blueprint
function Blueprint:New(options)
    local instance = _MetaClass.New(self, {})
    instance.ModUUID = options.ModUUID
    instance.SchemaVersion = options.SchemaVersion or nil
    instance.Optional = options.Optional or false
    instance.ModName = options.ModName or nil
    instance.ModDescription = options.ModDescription or nil
    instance.Handles = options.Handles or nil
    instance.KeybindingSortMode = options.KeybindingSortMode or KeybindingSortMode.DEFAULT
    instance.ListFolder = options.ListFolder
    instance.HiddenFromList = options.HiddenFromList or false

    instance.Tabs = _MetaClass.FromList(BlueprintTab, options.Tabs or {})
    instance.Settings = _MetaClass.FromList(BlueprintSetting, options.Settings or {})
    instance.Sections = _MetaClass.FromList(BlueprintSection, options.Sections or {})

    -- Denormalize ownership onto every setting so they carry mod UUID; needed for many operations that don't have access to the blueprint itself.
    -- Uses the uncached traversal so constructing a blueprint does not populate the shape index cache.
    BlueprintShape:ForEachElement(instance, function(element, elementType)
        if elementType == "setting" then element:SetModUUID(instance:GetModUUID()) end
    end)

    return instance
end

--- Create a new section in the blueprint
---@param name string The name of the section
---@param description string The description of the section
---@return BlueprintSection section The newly created section
function Blueprint:AddSection(name, description)
    local section = BlueprintSection:New({
        SectionName = name,
        SectionDescription = description,
    })

    table.insert(self.Sections, section)
    BlueprintShape.InvalidateCache()

    return section
end

--- Add a new setting at blueprint root level.
---@param settingOptions table
---@return Blueprint
function Blueprint:AddSetting(settingOptions)
    local setting = BlueprintSetting:New(settingOptions)
    setting:SetModUUID(self.ModUUID)
    table.insert(self.Settings, setting)
    BlueprintShape.InvalidateCache()
    return self
end

--- Get all settings by ID.
---@return table<BlueprintSettingId, BlueprintSetting>
function Blueprint:GetAllSettings()
    return BlueprintShape:GetAllSettings(self)
end

--- Get all settings as an ordered array, preserving blueprint order.
--- This is useful for keybindings where order matters.
---@return BlueprintSetting[]
function Blueprint:GetAllSettingsOrdered()
    return BlueprintShape:GetAllSettingsOrdered(self)
end

---@param settingId string
---@return BlueprintSetting|nil
function Blueprint:GetSettingById(settingId)
    return BlueprintShape:GetSettingById(self, settingId)
end

--- Retrieve the default value for a setting by name
---@param settingId string The name/key of the setting to retrieve the default value for
---@return MCMSettingValue setting.Default The default value for the setting
function Blueprint:RetrieveDefaultValueForSetting(settingId)
    return BlueprintShape:RetrieveDefaultValueForSetting(self, settingId)
end

--- Retrieve all the default values for all the settings in the blueprint
--- @param blueprint Blueprint The blueprint to use for the settings
--- @return table<string, any> settings The plain settings table with default values
function Blueprint.GetDefaultSettingsFromBlueprint(blueprint)
    ---@type table<string, MCMSettingValue>
    local settings = {}

    BlueprintShape:ForEachSetting(blueprint, function(setting)
        settings[setting:GetId()] = setting:GetDefault()
    end)

    return settings
end
