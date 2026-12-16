---@class ListV2Validator: Validator
ListV2Validator = _Class:Create("ListV2Validator", Validator)

-- TODO: refactor validator to allow removing only incorrect elements instead of resetting the entire list
--- Validates a list_v2 setting value.
---@param _config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function ListV2Validator.Validate(_config, value)
    if type(value) ~= "table" then
        MCMWarn(1, "Value must be a table")
        return false
    end

    if value.enabled == nil or type(value.enabled) ~= "boolean" then
        MCMWarn(1, "list_v2's 'enabled' must be a boolean")
        return false
    end

    if not value.elements or type(value.elements) ~= "table" or not table.isArray(value.elements) then
        MCMWarn(1, "list_v2's 'elements' must be an array table.")
        return false
    end

    ---@cast value ListV2SettingValue
    for _key, element in ipairs(value.elements) do
        if
            type(element) ~= "table"
            or element.enabled == nil
            or type(element.enabled) ~= "boolean"
            or element.name == nil
            or type(element.name) ~= "string"
            or element.name == ""
        then
            MCMWarn(0, "Each list_v2 element must be a table with a non-empty 'name' string and an 'enabled' boolean")
            return false
        end
    end

    return true
end
