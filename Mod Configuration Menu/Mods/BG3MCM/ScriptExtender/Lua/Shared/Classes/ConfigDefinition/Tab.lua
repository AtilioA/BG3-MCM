---@class BlueprintTab
---@field private TabId string
---@field private TabName string
---@field private TabDescription string
---@field private VisibleIf VisibleIfDefinition|string
---@field private Tabs BlueprintTab[]
---@field private Sections BlueprintSection[]
---@field Settings BlueprintSetting[]
---@field private Handles? table
---@field New fun(self: BlueprintTab, options: table): BlueprintTab
---@field GetId fun(self: BlueprintTab): string
---@field GetTabName fun(self: BlueprintTab): string
---@field GetLocaName fun(self: BlueprintTab): string|nil
---@field GetTabDescription fun(self: BlueprintTab): string|nil
---@field GetVisibleIf fun(self: BlueprintTab): VisibleIfDefinition|string
---@field GetTabs fun(self: BlueprintTab): BlueprintTab[]
---@field GetSections fun(self: BlueprintTab): BlueprintSection[]
---@field GetSettings fun(self: BlueprintTab): BlueprintSetting[]
---@field AddSection fun(self: BlueprintTab, sectionOptions: table): BlueprintTab
---@field AddSetting fun(self: BlueprintTab, settingOptions: table): BlueprintTab
---@field GetHandles fun(self: BlueprintTab): table|nil
---@field SetHandles fun(self: BlueprintTab, handles: table)
---@field GetAllSettings fun(self: BlueprintTab): BlueprintSetting[]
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

--- Constructor for the BlueprintTab class.
---@param options { TabId?: string, TabName?: string, TabDescription?: string, VisibleIf?: VisibleIfDefinition|string, Tabs?: table[], Sections?: table[], Settings?: table[], Handles?: table }
--- @return BlueprintTab
function BlueprintTab:New(options)
    local instance = _MetaClass.New(self, {})
    instance.TabId = options.TabId or ""
    instance.TabName = options.TabName or ""
    instance.TabDescription = options.TabDescription or ""
    instance.VisibleIf = options.VisibleIf or ""
    instance.Handles = options.Handles

    instance.Tabs = _MetaClass.FromList(BlueprintTab, options.Tabs or {})
    instance.Sections = _MetaClass.FromList(BlueprintSection, options.Sections or {})
    instance.Settings = _MetaClass.FromList(BlueprintSetting, options.Settings or {})
    return instance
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
    BlueprintShape.InvalidateCache()
    return self
end

--- Add a new BlueprintSetting to the BlueprintTab.
--- @param settingOptions table
--- @return BlueprintTab
function BlueprintTab:AddSetting(settingOptions)
    local setting = BlueprintSetting:New(settingOptions)
    table.insert(self.Settings, setting)
    BlueprintShape.InvalidateCache()
    return self
end

--- Get the Handles of the BlueprintTab.
--- @return table|nil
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
