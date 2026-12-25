---@class HelperDataPreprocessing
DataPreprocessing = _Class:Create("HelperDataPreprocessing", nil)

local MAX_CHECKBOX_COLUMNS = 3

-- TODO: modularize this when the MCM schema has been defined
--- Validate the settings based on the blueprint and collect any invalid settings
---@param blueprint Blueprint The blueprint data
---@param settings table<string, any> The settings data
---@return string[] invalidSettings The IDs of the invalid settings
function DataPreprocessing:ValidateSettings(blueprint, settings)
    local invalidSettings = {}

    BlueprintShape:ForEachSetting(blueprint, function(setting)
        if not self.ValidateSetting(setting, settings[setting:GetId()]) then
            table.insert(invalidSettings, setting:GetId())
        end
    end)

    return invalidSettings
end

--- Validate a single setting based on its type
---@param setting BlueprintSetting The setting to validate
---@param value MCMSettingValue The value of the setting
---@return boolean True if the setting is valid, false otherwise
function DataPreprocessing.ValidateSetting(setting, value)
    local validator = SettingValidators[setting:GetType()]
    MCMDebug(2, "Validating setting: %s with value: %s using validator: %s", setting:GetId(), value, setting:GetType())

    if not validator then
        local currentModUUID = BlueprintPreprocessing.currentmodUUID
        local currentMod = currentModUUID and Ext.Mod.GetMod(currentModUUID)
        local currentModName = (currentMod and currentMod.Info and currentMod.Info.Name) or tostring(currentModUUID)
        local currentModAuthor = (currentMod and currentMod.Info and currentMod.Info.Author) or "the mod author"
        MCMWarn(
            0,
            "No validator found for setting type: %s. Please contact %s about this issue (mod %s).",
            setting:GetType(),
            currentModAuthor,
            currentModName
        )
        return false
    end

    if not validator(setting, value) then return false end

    return true
end

--- Attempt to fix invalid settings by resetting them to default values
---@param blueprint Blueprint The blueprint data
---@param config table<string, any> All the settings for the mod as a flat table of settingId -> value pairs
---@return table<string, any> config The updated config table
function DataPreprocessing.ValidateAndFixSettings(blueprint, config)
    DataPreprocessing:FixInvalidSettings(blueprint, config, DataPreprocessing:ValidateSettings(blueprint, config))

    return config
end

--- Reset list of settings to their default values
---@param blueprint Blueprint The blueprint data
---@param config table<string, any> All the settings for the mod as a flat table of settingId -> value pairs
---@param invalidSettings string[] The IDs of the settings
---@return nil The config table is updated in place
function DataPreprocessing:FixInvalidSettings(blueprint, config, invalidSettings)
    for _, settingID in ipairs(invalidSettings) do
        local setting = BlueprintShape:GetSettingById(blueprint, settingID)
        local defaultValue = blueprint:RetrieveDefaultValueForSetting(settingID)
        if setting and self.ValidateSetting(setting, defaultValue) then
            MCMWarn(
                0,
                "Invalid value for setting '%s' (value: %s), resetting it to default value from the blueprint (%s).",
                settingID,
                Ext.DumpExport(config[settingID]),
                Ext.DumpExport(defaultValue)
            )
            config[settingID] = defaultValue
        else
            MCMWarn(
                0,
                "Invalid value for setting '%s' (value: %s). The blueprint default (%s) is also invalid, so the setting could not be repaired. Please contact the mod author about this issue.",
                settingID,
                Ext.DumpExport(config[settingID]),
                Ext.DumpExport(defaultValue)
            )
        end
    end
end

--- Return a string value, or nil with a warning if it is not a string.
---@param value unknown
---@param fieldName string
---@param contextLabel string
---@return string|nil
local function sanitizeOptionalString(value, fieldName, contextLabel)
    if type(value) ~= "string" then
        if value ~= nil then MCMWarn(0, "Ignoring invalid %s for %s", fieldName, contextLabel) end
        return nil
    end
    return value
end

--- Return a handles table value, or the default if invalid or missing.
---@param value unknown
---@param contextLabel string
---@param defaultTable table|nil
---@return table|nil
local function sanitizeHandles(value, contextLabel, defaultTable)
    if type(value) ~= "table" then
        if value ~= nil then MCMWarn(0, "Ignoring invalid Handles for %s", contextLabel) end
        return defaultTable
    end
    return value
end

---@alias LegacyBooleanString "true"|"false"
---@type LegacyBooleanString
local LEGACY_BOOL_TRUE = "true"
---@type LegacyBooleanString
local LEGACY_BOOL_FALSE = "false"

---@param value boolean|string|nil
---@return boolean|string|nil
local function coerceLegacyBoolean(value)
    if value == LEGACY_BOOL_TRUE then
        return true
    elseif value == LEGACY_BOOL_FALSE then
        return false
    end
    return value
end

---@param tbl table<string, any>|nil
local function coerceLegacyBooleanOptions(tbl)
    if type(tbl) ~= "table" then return end
    for key, value in pairs(tbl) do
        if
            LegacyCompat.CoercedBooleanFields[tostring(key)]
            and (value == LEGACY_BOOL_TRUE or value == LEGACY_BOOL_FALSE)
        then
            tbl[key] = value == LEGACY_BOOL_TRUE
        end
    end
end

---@param modUUID string|nil
---@return string modDisplayName
---@return string contactSuffix
local function formatModAttribution(modUUID)
    ---@type Module|nil
    local mod = nil
    if modUUID then mod = Ext.Mod.GetMod(modUUID) end
    ---@type ModuleInfo|nil
    local info = nil
    if mod then info = mod.Info end
    local modName = tostring(modUUID)
    if info and info.Name and info.Name ~= "" then modName = "'" .. info.Name .. "'" end
    local contactSuffix = ""
    if info and info.Author and info.Author ~= "" then
        contactSuffix = " Please contact " .. info.Author .. " about this issue."
    end
    return modName, contactSuffix
end

---@type table<string, boolean>
local warnedUnknownKeys = {}

---@param tbl table<string|integer, any>|nil
---@param allowedKeys table<string, boolean>|nil
---@param scopeLabel string
---@param modUUID string|nil
local function warnUnknownKeys(tbl, allowedKeys, scopeLabel, modUUID)
    if type(tbl) ~= "table" or type(allowedKeys) ~= "table" then return end
    ---@type string|nil
    local modName = nil
    ---@type string|nil
    local contactSuffix = nil
    for key, _ in pairs(tbl) do
        if type(key) ~= "string" or not allowedKeys[key] then
            local keyStr = tostring(key)
            local warnKey = tostring(modUUID) .. "|" .. scopeLabel .. "|" .. keyStr
            if not warnedUnknownKeys[warnKey] then
                warnedUnknownKeys[warnKey] = true
                if not modName then
                    modName, contactSuffix = formatModAttribution(modUUID)
                end
                MCMWarn(0, "Unknown blueprint key '%s' in %s for mod %s.%s", keyStr, scopeLabel, modName, contactSuffix)
            end
        end
    end
end

---@param setting table
---@param settingLabel string
---@param modUUID string|nil
local function checkSettingUnknownKeys(setting, settingLabel, modUUID)
    warnUnknownKeys(setting, BlueprintContract.AllowedKeys.Setting, settingLabel, modUUID)

    if type(setting.Handles) == "table" then
        warnUnknownKeys(
            setting.Handles,
            BlueprintContract.AllowedKeys.SettingHandles,
            settingLabel .. " Handles",
            modUUID
        )
        if type(setting.Handles.EventButtonHandles) == "table" then
            warnUnknownKeys(
                setting.Handles.EventButtonHandles,
                BlueprintContract.AllowedKeys.EventButtonHandles,
                settingLabel .. " EventButtonHandles",
                modUUID
            )
            if type(setting.Handles.EventButtonHandles.ConfirmDialogHandles) == "table" then
                warnUnknownKeys(
                    setting.Handles.EventButtonHandles.ConfirmDialogHandles,
                    BlueprintContract.AllowedKeys.ConfirmDialogHandles,
                    settingLabel .. " ConfirmDialogHandles",
                    modUUID
                )
            end
        end
    end

    if type(setting.Options) == "table" then
        local canonicalType = LegacyCompat.CanonicalTypeAliases[setting.Type] or setting.Type
        local allowedOptionKeys = BlueprintContract.AllowedKeys.OptionsByType[canonicalType]
        if allowedOptionKeys then
            warnUnknownKeys(setting.Options, allowedOptionKeys, settingLabel .. " Options", modUUID)
        end
        if canonicalType == "event_button" then
            if type(setting.Options.ConfirmDialog) == "table" then
                warnUnknownKeys(
                    setting.Options.ConfirmDialog,
                    BlueprintContract.AllowedKeys.ConfirmDialog,
                    settingLabel .. " Options.ConfirmDialog",
                    modUUID
                )
            end
            if type(setting.Options.Icon) == "table" then
                warnUnknownKeys(
                    setting.Options.Icon,
                    BlueprintContract.AllowedKeys.Icon,
                    settingLabel .. " Options.Icon",
                    modUUID
                )
                if type(setting.Options.Icon.Size) == "table" then
                    warnUnknownKeys(
                        setting.Options.Icon.Size,
                        BlueprintContract.AllowedKeys.IconSize,
                        settingLabel .. " Options.Icon.Size",
                        modUUID
                    )
                end
            end
        end
    end
end

---@param settings table<string, any>[]|nil
---@param modUUID string|nil
---@return BlueprintSetting[]
function DataPreprocessing.PreprocessSettings(settings, modUUID)
    local processedSettings = {}
    local effectiveModUUID = modUUID or BlueprintPreprocessing.currentmodUUID

    for _, setting in ipairs(settings or {}) do
        local settingLabel = "setting " .. tostring(setting.Id)
        checkSettingUnknownKeys(setting, settingLabel, effectiveModUUID)
        coerceLegacyBooleanOptions(setting.Options)
        table.insert(
            processedSettings,
            BlueprintSetting:New({
                Id = setting.Id,
                OldId = setting.OldId,
                Name = sanitizeOptionalString(setting.Name, "Name", settingLabel),
                VisibleIf = setting.VisibleIf,
                Type = setting.Type,
                Default = setting.Default,
                Description = sanitizeOptionalString(setting.Description, "Description", settingLabel),
                Tooltip = sanitizeOptionalString(setting.Tooltip, "Tooltip", settingLabel),
                Options = setting.Options,
                Handles = sanitizeHandles(setting.Handles, settingLabel, nil),
            })
        )
    end

    return processedSettings
end

---@param target BlueprintTab[]
---@param rawTabs table[]|nil
---@param modUUID string
function DataPreprocessing:AppendTabs(target, rawTabs, modUUID)
    for _, rawTab in ipairs(rawTabs or {}) do
        table.insert(target, self:PreprocessTab(rawTab, modUUID) or BlueprintTab:New({}))
    end
end

---@param target BlueprintSection[]
---@param rawSections table[]|nil
---@param modUUID string
function DataPreprocessing:AppendSections(target, rawSections, modUUID)
    for _, rawSection in ipairs(rawSections or {}) do
        table.insert(target, self:PreprocessSection(rawSection, modUUID) or BlueprintSection:New({}))
    end
end

---@param tabData table<string, any>
---@param modUUID string
---@return BlueprintTab|nil
function DataPreprocessing:PreprocessTab(tabData, modUUID)
    local tabId = tabData.TabId or tabData.Id
    local tabLabel = "tab " .. tostring(tabId)
    warnUnknownKeys(tabData, BlueprintContract.AllowedKeys.Tab, tabLabel, modUUID)
    if type(tabData.Handles) == "table" then
        warnUnknownKeys(tabData.Handles, BlueprintContract.AllowedKeys.TabHandles, tabLabel .. " Handles", modUUID)
    end

    if not tabId or not (tabData.TabName or tabData.Name) then return nil end

    local tab = BlueprintTab:New({
        TabId = tabId,
        TabName = sanitizeOptionalString(tabData.TabName or tabData.Name, "TabName", tabLabel),
        TabDescription = sanitizeOptionalString(
            tabData.TabDescription or tabData.Description,
            "TabDescription",
            tabLabel
        ),
        VisibleIf = tabData.VisibleIf,
        Tabs = {},
        Sections = {},
        Settings = {},
        Handles = sanitizeHandles(tabData.Handles, tabLabel, {}),
    })

    tab.Settings = DataPreprocessing.PreprocessSettings(tabData.Settings, modUUID)

    self:AppendTabs(tab:GetTabs(), tabData.Tabs, modUUID)
    self:AppendSections(tab:GetSections(), tabData.Sections, modUUID)

    return tab
end

--- Ignore unsupported grid options without rejecting the rest of the section.
---@param options table<string, any>
---@param settings BlueprintSetting[]
---@param sectionLabel string
---@param modUUID string
local function validateCheckboxColumns(options, settings, sectionLabel, modUUID)
    if type(options) ~= "table" or options.CheckboxColumns == nil then return end

    local columns = options.CheckboxColumns
    if columns ~= 2 and columns ~= MAX_CHECKBOX_COLUMNS then
        options.CheckboxColumns = nil
        MCMWarn(0, "[%s] %s: Options.CheckboxColumns must be 2 or 3; using the vertical layout.", modUUID, sectionLabel)
        return
    end

    for _, setting in ipairs(settings) do
        local settingType = setting:GetType()
        if (LegacyCompat.CanonicalTypeAliases[settingType] or settingType) ~= "checkbox" then
            options.CheckboxColumns = nil
            MCMWarn(
                0,
                "[%s] %s: Options.CheckboxColumns requires a checkbox-only section; using the vertical layout.",
                modUUID,
                sectionLabel
            )
            return
        end
    end
end

---@param sectionData table<string, any>
---@param modUUID string
---@return BlueprintSection|nil
function DataPreprocessing:PreprocessSection(sectionData, modUUID)
    local sectionId = sectionData.SectionId or sectionData.Id
    local sectionLabel = "section " .. tostring(sectionId)
    warnUnknownKeys(sectionData, BlueprintContract.AllowedKeys.Section, sectionLabel, modUUID)
    if type(sectionData.Options) == "table" then
        warnUnknownKeys(
            sectionData.Options,
            BlueprintContract.AllowedKeys.SectionOptions,
            sectionLabel .. " Options",
            modUUID
        )
        coerceLegacyBooleanOptions(sectionData.Options)
    end
    if type(sectionData.Handles) == "table" then
        warnUnknownKeys(
            sectionData.Handles,
            BlueprintContract.AllowedKeys.SectionHandles,
            sectionLabel .. " Handles",
            modUUID
        )
    end

    if not sectionId or not (sectionData.SectionName or sectionData.Name) then return nil end

    local section = BlueprintSection:New({
        SectionId = sectionId,
        SectionName = sanitizeOptionalString(sectionData.SectionName or sectionData.Name, "SectionName", sectionLabel),
        SectionDescription = sanitizeOptionalString(
            sectionData.SectionDescription or sectionData.Description,
            "SectionDescription",
            sectionLabel
        ),
        VisibleIf = sectionData.VisibleIf,
        Options = sectionData.Options,
        Tabs = {},
        Settings = {},
        Handles = sanitizeHandles(sectionData.Handles, sectionLabel, {}),
    })

    section.Settings = DataPreprocessing.PreprocessSettings(sectionData.Settings, modUUID)
    validateCheckboxColumns(section:GetOptions(), section.Settings, sectionLabel, modUUID)

    self:AppendTabs(section:GetTabs(), sectionData.Tabs, modUUID)

    return section
end

--- Entry point function to preprocess data including SchemaVersion and ModName.
---@param data table<string, any> The full item data to preprocess
---@param modUUID string The UUID of the mod that the item data belongs to
---@return PreprocessedBlueprintData The preprocessed data
function DataPreprocessing:PreprocessData(data, modUUID)
    local modLabel = "mod " .. modUUID
    warnUnknownKeys(data, BlueprintContract.AllowedKeys.Root, "root", modUUID)
    if type(data.Handles) == "table" then
        warnUnknownKeys(data.Handles, BlueprintContract.AllowedKeys.TopLevelHandles, modLabel .. " Handles", modUUID)
    end

    ---@type string|nil
    local listFolder = data.ListFolder
    if type(listFolder) == "string" then
        listFolder = listFolder:match("^%s*(.-)%s*$") --[[@as string]]
    end
    if listFolder ~= nil and (type(listFolder) ~= "string" or listFolder:match("^%s*$")) then
        MCMWarn(0, "Ignoring invalid ListFolder for mod %s", modUUID)
        listFolder = nil
    end
    ---@type PreprocessedBlueprintData
    local preprocessedData = {
        ListFolder = listFolder,
        ModUUID = modUUID,
        SchemaVersion = data.SchemaVersion,
        Optional = coerceLegacyBoolean(data.Optional),
        ModName = sanitizeOptionalString(data.ModName, "ModName", modLabel),
        ModDescription = sanitizeOptionalString(data.ModDescription, "ModDescription", modLabel),
        KeybindingSortMode = data.KeybindingSortMode or KeybindingSortMode.DEFAULT,
        HiddenFromList = coerceLegacyBoolean(data.HiddenFromList),
        Handles = sanitizeHandles(data.Handles, modLabel, nil),
        Tabs = {},
        Sections = {},
        Settings = {},
    }

    self:AppendTabs(preprocessedData.Tabs, data.Tabs, modUUID)
    self:AppendSections(preprocessedData.Sections, data.Sections, modUUID)
    preprocessedData.Settings = DataPreprocessing.PreprocessSettings(data.Settings, modUUID)

    return preprocessedData
end
