---@class ColorValidator: Validator
ColorValidator = _Class:Create("ColorValidator", Validator)

-- A color is a table of four components: r, g, b and a
local COLOR_COMPONENT_COUNT = 4

--- Checks whether a value is a valid color component.
---@param value unknown
---@return boolean
local function validateColorValue(value)
    return type(value) == "number" and value >= 0 and value <= 1
end

--- Checks whether a value is a four-component color table.
---@param value unknown
---@return boolean
local function validateColorTable(value)
    if type(value) ~= "table" or #value ~= COLOR_COMPONENT_COUNT then return false end

    for i = 1, COLOR_COMPONENT_COUNT do
        if not validateColorValue(value[i]) then return false end
    end

    return true
end

--- Validates a color setting value.
---@param _config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function ColorValidator.Validate(_config, value)
    local isValidColorTable = validateColorTable(value)

    return isValidColorTable
end
