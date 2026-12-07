---@class BlueprintTab
---@field private TabId string
---@field private TabName string
---@field private TabDescription string
---@field private VisibleIf VisibleIfDefinition|string
---@field private Tabs? BlueprintTab[]
---@field private Sections? BlueprintSection[]
---@field private Settings? BlueprintSetting[]
---@field private Handles? table
BlueprintTab = _Class:Create("BlueprintTab", nil, {
    TabId = "",
    TabName = "",
    TabDescription = "",
    VisibleIf = "",
    Tabs = {},
    Sections = {},
    Settings = {},
    Handles = {},
})

--- Returns an existing class instance as-is, or constructs one from a raw options table.
---@param item table
---@param class any
---@return any
local function reuseInstanceOrNew(item, class)
    if getmetatable(item) == class then return item end
    return class:New(item)
end

--- Constructor for the BlueprintTab class.
---@param options { TabId?: string, TabName?: string, TabDescription?: string, VisibleIf?: VisibleIfDefinition|string, Tabs?: table[], Sections?: table[], Settings?: table[], Handles?: table }
--- @return BlueprintTab
function BlueprintTab:New(options)
    local self = setmetatable({}, BlueprintTab)
    ---@cast self BlueprintTab
    self.TabId = options.TabId or ""
    self.TabName = options.TabName or ""
    self.TabDescription = options.TabDescription or ""
    self.VisibleIf = options.VisibleIf or ""
    self.Tabs = {}
    self.Sections = {}
    self.Settings = {}
    self.Handles = options.Handles

    if options.Tabs then
        for _, tabOptions in ipairs(options.Tabs) do
            table.insert(self.Tabs, reuseInstanceOrNew(tabOptions, BlueprintTab))
        end
    end

    if options.Sections then
        for _, sectionOptions in ipairs(options.Sections) do
            table.insert(self.Sections, reuseInstanceOrNew(sectionOptions, BlueprintSection))
        end
    end

    if options.Settings then
        for _, settingOptions in ipairs(options.Settings) do
            table.insert(self.Settings, reuseInstanceOrNew(settingOptions, BlueprintSetting))
        end
    end

    return self
end

--- Get the TabId of the BlueprintTab.
--- @return string
function BlueprintTab:GetId()
    return self.TabId
end

--- Get the TabName of the BlueprintTab.
--- @return string
function BlueprintTab:GetTabName()
    return self.TabName
end

--- Get the localized TabName of the BlueprintTab.
--- @return string|nil
function BlueprintTab:GetLocaName()
    return VCString:ResolveBlueprintText(self.Handles and self.Handles.NameHandle, self.TabName)
end

--- Get the TabDescription of the BlueprintTab.
--- @return string|nil
function BlueprintTab:GetTabDescription()
    return VCString:ResolveBlueprintText(self.Handles and self.Handles.DescriptionHandle, self.TabDescription)
end

---@return VisibleIfDefinition|string
function BlueprintTab:GetVisibleIf()
    return self.VisibleIf
end

--- Get nested tabs of the BlueprintTab.
--- @return BlueprintTab[]
function BlueprintTab:GetTabs()
    return self.Tabs
end

--- Get the Sections of the BlueprintTab.
--- @return BlueprintSection[] sections
function BlueprintTab:GetSections()
    return self.Sections
end

--- Get the Settings of the BlueprintTab.
--- @return BlueprintSetting[] settings
function BlueprintTab:GetSettings()
    return self.Settings
end

--- Add a new BlueprintSection to the BlueprintTab.
--- @param sectionOptions table
--- @return BlueprintTab
function BlueprintTab:AddSection(sectionOptions)
    local section = BlueprintSection:New(sectionOptions)
    table.insert(self.Sections, section)
    BlueprintShape:InvalidateCache()
    return self
end

--- Add a new BlueprintSetting to the BlueprintTab.
--- @param settingOptions table
--- @return BlueprintTab
function BlueprintTab:AddSetting(settingOptions)
    local setting = BlueprintSetting:New(settingOptions)
    table.insert(self.Settings, setting)
    BlueprintShape:InvalidateCache()
    return self
end

--- Get the Handles of the BlueprintTab.
--- @return table
function BlueprintTab:GetHandles()
    return self.Handles
end

--- Set the Handles of the BlueprintTab.
--- @param handles table
function BlueprintTab:SetHandles(handles)
    self.Handles = handles
end

--- Get all settings under this tab, including those in sections.
--- @return BlueprintSetting[]
function BlueprintTab:GetAllSettings()
    return BlueprintShape:GetAllSettingsOrdered(self)
end
