---@class BlueprintSection
---@field private SectionName string
---@field private SectionId string
---@field private SectionDescription string
---@field private VisibleIf VisibleIfDefinition|string
---@field private Options table
---@field private Tabs? BlueprintTab[]
---@field private Settings BlueprintSetting[]
---@field private Handles? table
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

--- Returns an existing class instance as-is, or constructs one from a raw options table.
---@param item table
---@param class any
---@return any
local function reuseInstanceOrNew(item, class)
    if getmetatable(item) == class then return item end
    return class:New(item)
end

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
    self.Tabs = {}
    self.Settings = {}
    self.Handles = options.Handles

    if options.Tabs then
        for _, tabOptions in ipairs(options.Tabs) do
            table.insert(self.Tabs, reuseInstanceOrNew(tabOptions, BlueprintTab))
        end
    end

    if options.Settings then
        for _, settingOptions in ipairs(options.Settings) do
            table.insert(self.Settings, reuseInstanceOrNew(settingOptions, BlueprintSetting))
        end
    end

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
