---@class BlueprintSection
---@field private SectionName string
---@field private SectionId string
---@field private SectionDescription string
---@field private VisibleIf VisibleIfDefinition|string
---@field private Options table
---@field private Tabs BlueprintTab[]
---@field Settings BlueprintSetting[]
---@field private Handles? table
---@field New fun(self: BlueprintSection, options: table): BlueprintSection
---@field GetLocaName fun(self: BlueprintSection): string|nil
---@field GetId fun(self: BlueprintSection): string
---@field GetDescription fun(self: BlueprintSection): string|nil
---@field GetVisibleIf fun(self: BlueprintSection): VisibleIfDefinition|string
---@field GetTabs fun(self: BlueprintSection): BlueprintTab[]
---@field GetSettings fun(self: BlueprintSection): BlueprintSetting[]
---@field SetSectionName fun(self: BlueprintSection, value: unknown)
---@field GetOptions fun(self: BlueprintSection): table
---@field GetHandles fun(self: BlueprintSection): table|nil
---@field SetSectionDescription fun(self: BlueprintSection, value: unknown)
---@field AddSetting fun(self: BlueprintSection, settingOptions: BlueprintSectionSettingOptions): BlueprintSection
BlueprintSection = _Class:Create("BlueprintSection", nil, {
    SectionName = "",
    SectionId = "",
    SectionDescription = "",
    VisibleIf = "",
    Options = {},
    Tabs = {},
    Settings = {},
    Handles = {},
})

--- Constructor for the BlueprintSection class.
---@param options { SectionId?: string, SectionName?: string, SectionDescription?: string, VisibleIf?: VisibleIfDefinition|string, Options?: table, Tabs?: table[], Settings?: table[], Handles?: table }
--- @return BlueprintSection
function BlueprintSection:New(options)
    local instance = _MetaClass.New(self, {})
    instance.SectionId = options.SectionId or ""
    instance.SectionName = options.SectionName or ""
    instance.SectionDescription = options.SectionDescription or ""
    instance.VisibleIf = options.VisibleIf or ""
    instance.Options = options.Options or {}
    instance.Handles = options.Handles

    instance.Tabs = _MetaClass.FromList(BlueprintTab, options.Tabs or {})
    instance.Settings = _MetaClass.FromList(BlueprintSetting, options.Settings or {})
    return instance
end

--- Get the localized section name.
---@return string|nil
function BlueprintSection:GetLocaName()
    return VCString:ResolveBlueprintText(self.Handles and self.Handles.NameHandle, self.SectionName)
end

--- Get the section ID.
---@return string
function BlueprintSection:GetId()
    return self.SectionId
end

--- Get the localized section description.
---@return string|nil
function BlueprintSection:GetDescription()
    return VCString:ResolveBlueprintText(self.Handles and self.Handles.DescriptionHandle, self.SectionDescription)
end

---@return VisibleIfDefinition|string
function BlueprintSection:GetVisibleIf()
    return self.VisibleIf
end

--- Get nested tabs of the BlueprintSection.
--- @return BlueprintTab[]
function BlueprintSection:GetTabs()
    return self.Tabs
end

---@return BlueprintSetting[] settings The settings of the section
function BlueprintSection:GetSettings()
    return self.Settings
end

--- Set the section name.
---@param value unknown
function BlueprintSection:SetSectionName(value)
    self.SectionName = value
end

--- Get the section options.
---@return table
function BlueprintSection:GetOptions()
    return self.Options
end

--- Get the localization handles.
---@return table|nil
function BlueprintSection:GetHandles()
    return self.Handles
end

--- Set the section description.
---@param value unknown
function BlueprintSection:SetSectionDescription(value)
    self.SectionDescription = value
end

---@class BlueprintSectionSettingOptions
---@field Name string
---@field Type string
---@field Default MCMSettingValue
---@field Description string
---@field Options? table<string, unknown>
---@field BlueprintSection? string

---@param settingOptions BlueprintSectionSettingOptions
---@return BlueprintSection
function BlueprintSection:AddSetting(settingOptions)
    local setting = BlueprintSetting:New({
        Name = settingOptions.Name,
        Type = settingOptions.Type,
        Default = settingOptions.Default,
        Description = settingOptions.Description,
        BlueprintSection = settingOptions.BlueprintSection or self.SectionName,
        Options = settingOptions.Options or {},
    })
    table.insert(self.Settings, setting)
    BlueprintShape.InvalidateCache()
    return self
end
