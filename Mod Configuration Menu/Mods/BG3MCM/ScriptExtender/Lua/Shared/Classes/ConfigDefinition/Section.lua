---@class BlueprintSection
---@field private SectionName string
---@field private SectionId string
---@field private SectionDescription string
---@field private VisibleIf VisibleIfDefinition|string
---@field private Options table
---@field private Tabs? BlueprintTab[]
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
    local self = setmetatable({}, BlueprintSection)
    ---@cast self BlueprintSection
    self.SectionId = options.SectionId or ""
    self.SectionName = options.SectionName or ""
    self.SectionDescription = options.SectionDescription or ""
    self.VisibleIf = options.VisibleIf or ""
    self.Options = options.Options or {}
    self.Handles = options.Handles

    self.Tabs = _MetaClass.FromList(BlueprintTab, options.Tabs)
    self.Settings = _MetaClass.FromList(BlueprintSetting, options.Settings)
    return self
end

function BlueprintSection:GetLocaName()
    return VCString:ResolveBlueprintText(self.Handles and self.Handles.NameHandle, self.SectionName)
end

function BlueprintSection:GetId()
    return self.SectionId
end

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

function BlueprintSection:SetSectionName(value)
    self.SectionName = value
end

function BlueprintSection:GetOptions()
    return self.Options
end

function BlueprintSection:GetHandles()
    return self.Handles
end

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
    BlueprintShape:InvalidateCache()
    return self
end
