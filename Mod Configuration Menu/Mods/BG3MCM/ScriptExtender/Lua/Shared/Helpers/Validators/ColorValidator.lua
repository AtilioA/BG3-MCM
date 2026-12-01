---@class ColorValidator: Validator
ColorValidator = _Class:Create("ColorValidator", Validator)

-- A color is a table of four components: r, g, b and a
local COLOR_COMPONENT_COUNT = 4

local function validateColorValue(value)
    return type(value) == "number" and value >= 0 and value <= 1
end

local function validateColorTable(value)
    if type(value) ~= "table" or #value ~= COLOR_COMPONENT_COUNT then return false end

    for i = 1, COLOR_COMPONENT_COUNT do
        if not validateColorValue(value[i]) then return false end
    end

    return true
end

function ColorValidator.Validate(config, value)
    local isValidColorTable = validateColorTable(value)

    return isValidColorTable
end
