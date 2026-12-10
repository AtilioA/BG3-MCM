---@class BlueprintSetting
---@field private Id string
---@field private OldId string
---@field private Name string
---@field Type string
---@field private VisibleIf VisibleIfDefinition|string
---@field Default MCMSettingValue
---@field private Description string
---@field private Tooltip string
---@field private Section string
---@field private Options table
---@field private Handles table
---@field private ModUUID string|nil UUID of the mod that owns this setting; added by the Blueprint at construction
---@field GetId fun(self: BlueprintSetting): string
---@field GetType fun(self: BlueprintSetting): string
---@field New fun(self: BlueprintSetting, options: table): BlueprintSetting
---@field GetName fun(self: BlueprintSetting): string
---@field GetLocaName fun(self: BlueprintSetting): string|nil
---@field GetModUUID fun(self: BlueprintSetting): string|nil
---@field SetModUUID fun(self: BlueprintSetting, modUUID: unknown)
---@field GetOldId fun(self: BlueprintSetting): string
---@field GetVisibleIf fun(self: BlueprintSetting): VisibleIfDefinition|string
---@field GetDefault fun(self: BlueprintSetting): MCMSettingValue
---@field GetDescription fun(self: BlueprintSetting): string|nil
---@field GetTooltip fun(self: BlueprintSetting): string|nil
---@field GetSection fun(self: BlueprintSetting): string
---@field GetOptions fun(self: BlueprintSetting): table
---@field GetHandles fun(self: BlueprintSetting): table
---@field GetSortOrder fun(self: BlueprintSetting): unknown
---@field SetSortOrder fun(self: BlueprintSetting, value: unknown)
---@field SetName fun(self: BlueprintSetting, value: unknown)
---@field SetId fun(self: BlueprintSetting, value: unknown)
---@field SetType fun(self: BlueprintSetting, value: unknown)
---@field SetDefault fun(self: BlueprintSetting, value: unknown)
---@field SetDescription fun(self: BlueprintSetting, value: unknown)
---@field SetTooltip fun(self: BlueprintSetting, value: unknown)
---@field SetSection fun(self: BlueprintSetting, value: unknown)
---@field SetOptions fun(self: BlueprintSetting, value: unknown)
---@field SetHandles fun(self: BlueprintSetting, value: unknown)
---@field GetValue fun(self: BlueprintSetting): MCMSettingValue
---@field SetValue fun(self: BlueprintSetting, _value: MCMSettingValue)
---@field ResetToDefault fun(self: BlueprintSetting)
BlueprintSetting = _Class:Create("BlueprintSetting", nil, {
    Id = "",
    OldId = "",
    Name = "",
    Type = "",
    VisibleIf = "",
    Default = nil,
    Description = "",
    Tooltip = "",
    Section = "General",
    Options = {},
    Handles = {},
    ModUUID = nil,
})

--- Constructor for the BlueprintSetting class.
--- @param options table
--- @return BlueprintSetting
function BlueprintSetting:New(options)
    local self = setmetatable({}, BlueprintSetting)
    ---@cast self BlueprintSetting

    if options.Id ~= nil then self.Id = options.Id end

    if options.OldId ~= nil then
        self.OldId = options.OldId
    else
        self.OldId = ""
    end

    if options.Name ~= nil then
        self.Name = options.Name
    else
        self.Name = ""
    end

    if options.Type ~= nil then
        self.Type = options.Type
    else
        self.Type = ""
    end

    self.VisibleIf = options.VisibleIf or ""

    self.Default = options.Default

    if options.Description ~= nil then
        self.Description = options.Description
    else
        self.Description = ""
    end

    if options.Tooltip ~= nil then
        self.Tooltip = options.Tooltip
    else
        self.Tooltip = ""
    end

    self.Options = options.Options or {}
    self.Handles = options.Handles or {}
    self.ModUUID = options.ModUUID

    return self
end

function BlueprintSetting:GetName()
    return self.Name
end

function BlueprintSetting:GetLocaName()
    if not self.Name then return self:GetId() end

    return VCString:ResolveBlueprintText(self.Handles and self.Handles.NameHandle, self.Name)
end

function BlueprintSetting:GetId()
    return self.Id
end

--- UUID of the mod that owns this setting, stamped by the Blueprint at construction.

---@return string
function BlueprintSetting:GetModUUID()
    return self.ModUUID
end

function BlueprintSetting:SetModUUID(modUUID)
    self.ModUUID = modUUID
end

function BlueprintSetting:GetOldId()
    return self.OldId
end

function BlueprintSetting:GetType()
    return self.Type
end

---@return VisibleIfDefinition|string
function BlueprintSetting:GetVisibleIf()
    return self.VisibleIf
end

---@return MCMSettingValue
function BlueprintSetting:GetDefault()
    if type(self.Default) == "table" then return table.deepcopy(self.Default) end
    return self.Default
end

-- REVIEW: GetLoca- or just always use handle logic? I don't see a reason to offer a way to not use handles
function BlueprintSetting:GetDescription()
    return VCString:ResolveBlueprintText(self.Handles and self.Handles.DescriptionHandle, self.Description or "")
end

function BlueprintSetting:GetTooltip()
    return VCString:ResolveBlueprintText(self.Handles and self.Handles.TooltipHandle, self.Tooltip or "")
end

function BlueprintSetting:GetSection()
    return self.Section
end

function BlueprintSetting:GetOptions()
    return self.Options
end

function BlueprintSetting:GetHandles()
    return self.Handles
end

function BlueprintSetting:GetSortOrder()
    return self.Options and self.Options.SortOrder
end

function BlueprintSetting:SetSortOrder(value)
    self.Options = self.Options or {}
    self.Options.SortOrder = value
end

function BlueprintSetting:SetName(value)
    self.Name = value
end

function BlueprintSetting:SetId(value)
    self.Id = value
    BlueprintShape:InvalidateCache()
end

function BlueprintSetting:SetType(value)
    self.Type = value
end

function BlueprintSetting:SetDefault(value)
    self.Default = value
end

function BlueprintSetting:SetDescription(value)
    self.Description = value
end

function BlueprintSetting:SetTooltip(value)
    self.Tooltip = value
end

function BlueprintSetting:SetSection(value)
    self.Section = value
end

function BlueprintSetting:SetOptions(value)
    self.Options = value
end

function BlueprintSetting:SetHandles(value)
    self.Handles = value
end

-- --- Create a new BlueprintSetting instance
-- ---@param settingData table The setting data from the MCM blueprint
-- function BlueprintSetting:New(settingData)
--     local obj = _Class:New(self)
--     obj:Init(settingData)
--     return obj
-- end

--- Get the current value of the setting
---@return MCMSettingValue
function BlueprintSetting:GetValue()
    return self.Default
end

--- Set the value of the setting
---@param _value MCMSettingValue
function BlueprintSetting:SetValue(_value) end

--- Reset the setting to its default value
function BlueprintSetting:ResetToDefault() end
