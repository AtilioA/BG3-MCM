local FONT_PIXELS = { Tiny = 24, Small = 28, Medium = 32, Default = 36, Large = 40, Big = 44 }

---@class LoadedSettingsRepair
LoadedSettingsRepair = _Class:Create("LoadedSettingsRepair", nil)

-- How long the "setting migrated" notification stays on screen
local MIGRATION_NOTIFICATION_DURATION_SEC = 10

---@param _key string
---@param value any
---@return boolean|nil
function LoadedSettingsRepair.ShouldPreserveSettingGroup(_key, value)
    --- Check whether a value is a list_v2 setting group.
    ---@param tbl unknown
    ---@return boolean
    local function isListV2SettingGroup(tbl)
        return type(tbl) == "table" and tbl.elements ~= nil and tbl.enabled ~= nil
    end

    --- Check whether a value is a keybinding_v2 setting group.
    ---@param tbl unknown
    ---@return boolean
    local function isKeybindingV2SettingGroup(tbl)
        return type(tbl) == "table" and (tbl.Keyboard ~= nil or tbl.Mouse ~= nil)
    end

    if
        isKeybindingV2SettingGroup(value)
        or isListV2SettingGroup(value)
        or table.isArray(value)
        or KeybindingManager.IsKeybindingTable(value)
    then
        return true
    end
end

---@param blueprint Blueprint
---@param rawSettings table<string, any>
---@return table<string, any>
function LoadedSettingsRepair:Repair(blueprint, rawSettings)
    assert(type(rawSettings) == "table", "Loaded settings must be a table.")
    ---@type table<string, boolean>, table<string, any>
    local listIds, containers = {}, {}
    BlueprintShape:ForEachSetting(blueprint, function(setting, path)
        ---@type table<string, any>
        local container = containers
        for _, id in ipairs(path) do
            local child = container[id] or {}
            container[id] = child
            container = child
        end
        if setting:GetType() == "list_v2" then
            listIds[setting:GetId()] = true
            listIds[setting:GetOldId()] = true
        end
    end)

    local settings = JsonLayer.FlattenSettingsJSON(rawSettings, function(key, value, path)
        ---@type table<string|integer, any>|nil
        local container = containers
        ---@cast path (string|integer)[]
        for _, part in ipairs(path) do
            ---@type any
            local child = container and container[part]
            container = child
        end
        if container then return false end
        return listIds[key] or LoadedSettingsRepair.ShouldPreserveSettingGroup(key, value)
    end)

    self.AddKeysMissingFromBlueprint(blueprint, settings)
    LoadedSettingsRepair.MigrateDeprecatedKeys(blueprint, settings)
    self.RemoveDeprecatedKeys(blueprint, settings)

    return DataPreprocessing.ValidateAndFixSettings(blueprint, settings)
end

---@param blueprint Blueprint
---@param settings table<string, any>
function LoadedSettingsRepair.MigrateDeprecatedKeys(blueprint, settings)
    MCMDebug(2, "Migrating deprecated keys for blueprint: %s", blueprint:GetModUUID())

    -- v1.44 profiles stored the six built-in names. Convert once before slider validation.
    if blueprint:GetModUUID() == ModuleUUID and type(settings.font_size) == "string" then
        settings.font_size = FONT_PIXELS[settings.font_size]
    end

    BlueprintShape:ForEachSetting(blueprint, function(setting)
        LoadedSettingsRepair.HandleListV2SettingMigration(blueprint, setting, settings)
    end)
end

---@param blueprint Blueprint
---@param setting BlueprintSetting
---@param settings table<string, any>
function LoadedSettingsRepair.HandleListV2SettingMigration(blueprint, setting, settings)
    if setting:GetType() ~= "list_v2" then return end

    local oldSetting = settings[setting:GetId()]
    if type(oldSetting) ~= "table" or not table.isArray(oldSetting) then return end

    ---@cast oldSetting any[]
    ---@type ListV2SettingValue
    local migrated = { elements = {}, enabled = true }
    for _, element in ipairs(oldSetting) do
        table.insert(migrated.elements, { name = element, enabled = true })
    end
    settings[setting:GetId()] = migrated

    NotificationManager:CreateIMGUINotification({
        id = "Migrated_listV2_setting_" .. setting:GetId() .. "for_mod_" .. blueprint:GetModUUID(),
        severity = "success",
        title = string.format("Migrated ListV2 setting %s", setting:GetLocaName()),
        message = string.format(
            "The ListV2 setting for mod %s has been migrated to the new format.",
            blueprint:GetModUUID()
        ),
        options = {
            duration = MIGRATION_NOTIFICATION_DURATION_SEC,
            displayOnceOnly = true,
        },
        modUUID = ModuleUUID,
    })

    MCMSuccess(0, "Successfully migrated ListV2 setting: %s", setting:GetId())
end

---@param blueprint Blueprint
---@param settings table<string, any>
function LoadedSettingsRepair.AddKeysMissingFromBlueprint(blueprint, settings)
    BlueprintShape:ForEachSetting(blueprint, function(setting)
        if settings[setting:GetId()] == nil then
            MCMDebug(2, "Setting missing: %s", setting:GetId())
            if settings[setting:GetOldId()] ~= nil then
                settings[setting:GetId()] = settings[setting:GetOldId()]
                MCMDebug(1, "Using old setting value for: %s", setting:GetId())
            else
                settings[setting:GetId()] = setting:GetDefault()
                MCMDebug(2, "Setting default value for: %s", setting:GetId())
            end
        end
    end)
end

---@param blueprint Blueprint
---@param settings table<string, any>
function LoadedSettingsRepair.RemoveDeprecatedKeys(blueprint, settings)
    ---@type table<string, boolean>
    local validSettings = {}

    BlueprintShape:ForEachSetting(blueprint, function(setting)
        validSettings[setting:GetId()] = true
    end)

    for key, value in pairs(settings) do
        -- Preserve the old flattening holdover (empty tables) until JSON cleanup semantics are changed
        local isFlatteningHoldover = type(value) == "table" and next(value) == nil
        if not validSettings[key] and not isFlatteningHoldover then
            MCMWarn(2, "Removing deprecated setting: %s", key)
            settings[key] = nil
        end
    end
end

return LoadedSettingsRepair
