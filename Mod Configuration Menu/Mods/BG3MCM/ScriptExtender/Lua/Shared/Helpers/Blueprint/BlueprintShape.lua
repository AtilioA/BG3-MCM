---@class BlueprintShapeEntry
---@field id BlueprintSettingId|nil
---@field setting BlueprintSetting
---@field containerPath BlueprintSettingPath

---@class BlueprintShape
BlueprintShape = _Class:Create("BlueprintShape", nil)

local EMPTY_LIST = {}

---@param values BlueprintSettingPath|nil
---@return BlueprintSettingPath
local function copyPath(values)
    ---@type BlueprintSettingPath
    local copy = {}
    for index, value in ipairs(values or EMPTY_LIST) do
        copy[index] = value
    end
    return copy
end

---@param path BlueprintSettingPath
---@param id string|nil
---@return BlueprintSettingPath
local function appendPath(path, id)
    local nextPath = copyPath(path)
    if id and id ~= "" then table.insert(nextPath, id) end
    return nextPath
end

---@param element any
---@return string|nil
local function getElementId(element)
    if not element then return nil end

    if element.GetId then return element:GetId() end

    return element.Id or element.TabId or element.SectionId
end

---@param element any
---@return BlueprintTab[]
function BlueprintShape.GetTabs(element)
    if not element then return EMPTY_LIST end

    if element.GetTabs then return element:GetTabs() or EMPTY_LIST end

    return element.Tabs or EMPTY_LIST
end

---@param element any
---@return BlueprintSection[]
function BlueprintShape.GetSections(element)
    if not element then return EMPTY_LIST end

    if element.GetSections then return element:GetSections() or EMPTY_LIST end

    return element.Sections or EMPTY_LIST
end

---@param element any
---@return BlueprintSetting[]
function BlueprintShape.GetSettings(element)
    if not element then return EMPTY_LIST end

    if element.GetSettings then return element:GetSettings() or EMPTY_LIST end

    return element.Settings or EMPTY_LIST
end

---@param blueprint Blueprint
---@param callback fun(element: any, elementType: string)
function BlueprintShape:ForEachElement(blueprint, callback)
    --- Visit an element and its nested sections, tabs, and settings.
    ---@param element any
    ---@param elementType string
    local function visitElement(element, elementType)
        callback(element, elementType)

        for _, section in ipairs(self.GetSections(element)) do
            visitElement(section, "section")
        end

        for _, tab in ipairs(self.GetTabs(element)) do
            visitElement(tab, "tab")
        end

        for _, setting in ipairs(self.GetSettings(element)) do
            callback(setting, "setting")
        end
    end

    visitElement(blueprint, "blueprint")
end

---@param blueprint Blueprint
---@param callback fun(tab: BlueprintTab)
function BlueprintShape:ForEachTab(blueprint, callback)
    --- Visit tabs and their nested tabs and sections.
    ---@param tabs BlueprintTab[]
    local function visitTabs(tabs)
        for _, tab in ipairs(tabs or {}) do
            callback(tab)
            visitTabs(self.GetTabs(tab))

            for _, section in ipairs(self.GetSections(tab)) do
                visitTabs(self.GetTabs(section))
            end
        end
    end

    visitTabs(self.GetTabs(blueprint))

    for _, section in ipairs(self.GetSections(blueprint)) do
        visitTabs(self.GetTabs(section))
    end
end

---@param blueprint Blueprint
---@param callback fun(section: BlueprintSection)
function BlueprintShape:ForEachSection(blueprint, callback)
    --- Visit sections under an element.
    ---@param element any
    local function visitElement(element)
        for _, section in ipairs(self.GetSections(element)) do
            callback(section)
            visitElement(section)
        end

        for _, tab in ipairs(self.GetTabs(element)) do
            visitElement(tab)
        end
    end

    visitElement(blueprint)
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@return BlueprintCacheIndex
function BlueprintShape:_BuildIndex(blueprint)
    ---@type BlueprintCacheIndex
    local index = {
        byId = {},
        entries = {},
        containerPathById = {},
        hasAnySettings = false,
    }

    ---@param element Blueprint|BlueprintTab|BlueprintSection
    ---@param path BlueprintSettingPath
    local function visitElement(element, path)
        for _, setting in ipairs(self.GetSettings(element)) do
            local settingId = getElementId(setting)
            if settingId then
                index.byId[settingId] = setting
                index.containerPathById[settingId] = path
            end
            table.insert(index.entries, {
                id = settingId,
                setting = setting,
                containerPath = path,
            })
            index.hasAnySettings = true
        end

        for _, section in ipairs(self.GetSections(element)) do
            visitElement(section, appendPath(path, getElementId(section)))
        end

        for _, tab in ipairs(self.GetTabs(element)) do
            visitElement(tab, appendPath(path, getElementId(tab)))
        end
    end

    visitElement(blueprint, {})
    return index
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@return BlueprintCacheIndex
function BlueprintShape:GetIndex(blueprint)
    --- Build the shape index for a root element.
    ---@param root Blueprint|BlueprintTab|BlueprintSection
    ---@return BlueprintCacheIndex
    local function buildIndex(root)
        return self:_BuildIndex(root)
    end

    return BlueprintCache:GetOrBuild(blueprint, buildIndex)
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@param callback fun(setting: BlueprintSetting, containerPath: BlueprintSettingPath)
function BlueprintShape:ForEachSetting(blueprint, callback)
    local index = self:GetIndex(blueprint)
    for _, entry in ipairs(index.entries) do
        callback(entry.setting, entry.containerPath)
    end
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@return table<BlueprintSettingId, BlueprintSetting>
function BlueprintShape:GetAllSettings(blueprint)
    ---@type table<BlueprintSettingId, BlueprintSetting>
    local settings = {}
    local index = self:GetIndex(blueprint)

    for id, setting in pairs(index.byId) do
        settings[id] = setting
    end

    return settings
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@return BlueprintSetting[]
function BlueprintShape:GetAllSettingsOrdered(blueprint)
    local settings = {}
    local index = self:GetIndex(blueprint)

    for _, entry in ipairs(index.entries) do
        table.insert(settings, entry.setting)
    end

    return settings
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@return boolean
function BlueprintShape:HasAnySettings(blueprint)
    return self:GetIndex(blueprint).hasAnySettings
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@param settingId BlueprintSettingId
---@return BlueprintSetting|nil
function BlueprintShape:GetSettingById(blueprint, settingId)
    return self:GetIndex(blueprint).byId[settingId]
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@param settingId BlueprintSettingId
---@return boolean
function BlueprintShape:IsSettingId(blueprint, settingId)
    return self:GetIndex(blueprint).byId[settingId] ~= nil
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@param settingId BlueprintSettingId
---@return BlueprintSettingPath|nil
function BlueprintShape:GetPathForSetting(blueprint, settingId)
    local path = self:GetIndex(blueprint).containerPathById[settingId]
    if not path then return nil end

    return copyPath(path)
end

---@param blueprint Blueprint|BlueprintTab|BlueprintSection
---@param settingId BlueprintSettingId
---@return MCMSettingValue
function BlueprintShape:RetrieveDefaultValueForSetting(blueprint, settingId)
    local setting = self:GetSettingById(blueprint, settingId)

    if not setting then
        MCMWarn(1, "Setting with ID %s not found in blueprint. Returning nil as default value.", settingId)
        return nil
    end

    return setting:GetDefault()
end

function BlueprintShape.InvalidateCache()
    BlueprintCache:InvalidateAll()
end

---@param output table<string, any>
---@param path BlueprintSettingPath
---@param key string
---@param value MCMSettingValue
function BlueprintShape.SetNestedSettingValue(output, path, key, value)
    ---@type table<string, any>
    local target = output

    for _, pathKey in ipairs(path or {}) do
        ---@cast target table<string, table<string, any>>
        if type(target[pathKey]) ~= "table" then target[pathKey] = {} end
        ---@type table<string, any>
        local nextTarget = target[pathKey]
        target = nextTarget
    end

    ---@cast target table<string, any>
    target[key] = value
end

return BlueprintShape
