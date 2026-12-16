-- REVIEW: this should generally be defined in EnumWidget, and let polymorphism take over, not loosely here

---@class EnumChoicesHelper
EnumChoicesHelper = {}

---@generic T
---@param values T[]|nil
---@return T[]
local function copyArray(values)
    ---@type any[]
    local copy = {}
    ---@type any[]
    local list = values or {}
    for index, value in ipairs(list) do
        copy[index] = value
    end
    return copy
end

---@param choices unknown
---@return boolean
function EnumChoicesHelper.AreChoicesValid(choices)
    if type(choices) ~= "table" then return false end

    if not table.isArray(choices) then return false end

    ---@cast choices unknown[]

    for _, choice in ipairs(choices) do
        if type(choice) ~= "string" then return false end
    end

    return true
end

---@param choices string[]|nil
---@return string[]
function EnumChoicesHelper.CopyChoices(choices)
    return copyArray(choices)
end

---@param setting BlueprintSetting
---@param choices string[]
---@param choicesHandles? string[]  Optional parallel array of localization handles
---@return boolean
function EnumChoicesHelper.ApplyChoices(setting, choices, choicesHandles)
    if not setting or setting:GetType() ~= "enum" then return false end

    if not EnumChoicesHelper.AreChoicesValid(choices) then return false end

    local options = setting:GetOptions() or {}
    options.Choices = copyArray(choices)
    options._RuntimeChoicesInjected = true
    setting:SetOptions(options)

    local handles = setting:GetHandles() or {}
    if choicesHandles ~= nil then
        if #choicesHandles ~= #choices then
            MCMWarn(
                0,
                "choicesHandles length (%d) does not match choices length (%d). Handles will not be applied.",
                #choicesHandles,
                #choices
            )
            handles.ChoicesHandles = nil
        else
            handles.ChoicesHandles = copyArray(choicesHandles)
        end
    else
        handles.ChoicesHandles = nil
    end
    setting:SetHandles(handles)

    return true
end

---@param setting BlueprintSetting
---@param value any
---@return boolean
function EnumChoicesHelper.IsValueValid(setting, value)
    local options = setting and setting:GetOptions()
    ---@type any
    local choices = options and options.Choices
    if choices == nil then return false end

    if type(value) ~= "string" then return false end

    if options and options.Dynamic == true then return true end

    if #choices == 0 then return true end

    return table.contains(choices, value)
end

---@param setting BlueprintSetting
---@param currentValue any
---@return any
function EnumChoicesHelper.ResolveValue(setting, currentValue)
    local choices = setting:GetOptions().Choices or {}
    if #choices == 0 then return currentValue end

    if table.contains(choices, currentValue) then return currentValue end

    local defaultValue = setting:GetDefault()
    if type(defaultValue) == "string" and table.contains(choices, defaultValue) then return defaultValue end

    return choices[1]
end

return EnumChoicesHelper
