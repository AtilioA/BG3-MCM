---Localization handles of a setting. Keys match BlueprintContract.AllowedKeys.SettingHandles.
---@class BlueprintSettingHandles
---@field NameHandle? string
---@field DescriptionHandle? string
---@field TooltipHandle? string
---@field ChoicesHandles? string[]
---@field EventButtonHandles? { LabelHandle?: string, ConfirmDialogHandles?: table<string, string> }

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
---@field private Handles BlueprintSettingHandles
---@field private ModUUID string|nil UUID of the mod that owns this setting; added by the Blueprint at construction
---@field GetId fun(self: BlueprintSetting): string
---@field GetType fun(self: BlueprintSetting): string
---@field New fun(self: BlueprintSetting, options: table): BlueprintSetting
---@field GetName fun(self: BlueprintSetting): string
---@field GetLocaName fun(self: BlueprintSetting): string|nil
---@field GetModUUID fun(self: BlueprintSetting): string|nil
---@field SetModUUID fun(self: BlueprintSetting, modUUID: string|nil)
---@field GetOldId fun(self: BlueprintSetting): string
---@field GetVisibleIf fun(self: BlueprintSetting): VisibleIfDefinition|string
---@field GetDefault fun(self: BlueprintSetting): MCMSettingValue
---@field GetDescription fun(self: BlueprintSetting): string|nil
---@field GetTooltip fun(self: BlueprintSetting): string|nil
---@field GetSection fun(self: BlueprintSetting): string
---@field GetOptions fun(self: BlueprintSetting): table
---@field GetHandles fun(self: BlueprintSetting): BlueprintSettingHandles
---@field GetSortOrder fun(self: BlueprintSetting): unknown
---@field SetSortOrder fun(self: BlueprintSetting, value: unknown)
---@field SetName fun(self: BlueprintSetting, value: string)
---@field SetId fun(self: BlueprintSetting, value: string)
---@field SetType fun(self: BlueprintSetting, value: string)
---@field SetDefault fun(self: BlueprintSetting, value: MCMSettingValue)
---@field SetDescription fun(self: BlueprintSetting, value: string)
---@field SetTooltip fun(self: BlueprintSetting, value: string)
---@field SetSection fun(self: BlueprintSetting, value: string)
---@field SetOptions fun(self: BlueprintSetting, value: table)
---@field SetHandles fun(self: BlueprintSetting, value: BlueprintSettingHandles)
---@field GetValue fun(self: BlueprintSetting): MCMSettingValue
---@field SetValue fun(_value: MCMSettingValue)
---@field ResetToDefault fun()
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
    local instance = _MetaClass.New(self, {})

    if options.Id ~= nil then instance.Id = options.Id end

    if options.OldId ~= nil then
        instance.OldId = options.OldId
    else
        instance.OldId = ""
    end

    if options.Name ~= nil then
        instance.Name = options.Name
    else
        instance.Name = ""
    end

    if options.Type ~= nil then
        instance.Type = options.Type
    else
        instance.Type = ""
    end

    instance.VisibleIf = options.VisibleIf or ""

    instance.Default = options.Default

    if options.Description ~= nil then
        instance.Description = options.Description
    else
        instance.Description = ""
    end

    if options.Tooltip ~= nil then
        instance.Tooltip = options.Tooltip
    else
        instance.Tooltip = ""
    end

    instance.Options = options.Options or {}
    instance.Handles = options.Handles or {}
    instance.ModUUID = options.ModUUID

    return instance
end

--- Get the setting name.
---@return string
function BlueprintSetting:GetName()
    return self.Name
end

--- Get the localized setting name.
---@return string|nil
function BlueprintSetting:GetLocaName()
    if not self.Name then return self:GetId() end

    return VCString:ResolveBlueprintText(self.Handles and self.Handles.NameHandle, self.Name)
end

--- Get the setting ID.
---@return string
function BlueprintSetting:GetId()
    return self.Id
end

--- UUID of the mod that owns this setting, stamped by the Blueprint at construction.

---@return string|nil
function BlueprintSetting:GetModUUID()
    return self.ModUUID
end

--- Set the owning mod UUID.
---@param modUUID string|nil
function BlueprintSetting:SetModUUID(modUUID)
    self.ModUUID = modUUID
end

--- Get the previous setting ID.
---@return string
function BlueprintSetting:GetOldId()
    return self.OldId
end

--- Get the setting type.
---@return string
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

--- Get the localized setting tooltip.
---@return string|nil
function BlueprintSetting:GetTooltip()
    return VCString:ResolveBlueprintText(self.Handles and self.Handles.TooltipHandle, self.Tooltip or "")
end

--- Get the section name.
---@return string
function BlueprintSetting:GetSection()
    return self.Section
end

--- Get the setting options.
---@return table
function BlueprintSetting:GetOptions()
    return self.Options
end

--- Get the localization handles.
---@return BlueprintSettingHandles
function BlueprintSetting:GetHandles()
    return self.Handles
end

--- Get the sort order.
---@return unknown
function BlueprintSetting:GetSortOrder()
    return self.Options and self.Options.SortOrder
end

--- Set the sort order.
---@param value unknown
function BlueprintSetting:SetSortOrder(value)
    self.Options = self.Options or {}
    self.Options.SortOrder = value
end

--- Set the setting name.
---@param value string
function BlueprintSetting:SetName(value)
    self.Name = value
end

--- Set the setting ID.
---@param value string
function BlueprintSetting:SetId(value)
    self.Id = value
    BlueprintShape.InvalidateCache()
end

--- Set the setting type.
---@param value string
function BlueprintSetting:SetType(value)
    self.Type = value
end

--- Set the default value.
---@param value MCMSettingValue
function BlueprintSetting:SetDefault(value)
    self.Default = value
end

--- Set the setting description.
---@param value string
function BlueprintSetting:SetDescription(value)
    self.Description = value
end

--- Set the setting tooltip.
---@param value string
function BlueprintSetting:SetTooltip(value)
    self.Tooltip = value
end

--- Set the section name.
---@param value string
function BlueprintSetting:SetSection(value)
    self.Section = value
end

--- Set the setting options.
---@param value table
function BlueprintSetting:SetOptions(value)
    self.Options = value
end

--- Set the localization handles.
---@param value BlueprintSettingHandles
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
function BlueprintSetting.SetValue(_value) end

--- Reset the setting to its default value
function BlueprintSetting.ResetToDefault() end
