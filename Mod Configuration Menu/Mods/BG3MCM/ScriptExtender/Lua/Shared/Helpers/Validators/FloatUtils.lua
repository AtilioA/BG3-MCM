---@class FloatUtils
---@field EPSILON number
---@field isWithinEpsilon fun(value: number, min?: number, max?: number, epsilon?: number): boolean
FloatUtils = _Class:Create("FloatUtils", nil)

-- TODO: make this configurable in a setting-by-setting basis, since some settings may be more sensitive than others
-- This should be a good start for now
FloatUtils.EPSILON = 1e-6

--- Checks if a value is within [min, max] with epsilon tolerance.
--- If min or max is nil, that bound is ignored.
---@param value number
---@param min? number
---@param max? number
---@param epsilon? number
---@return boolean
function FloatUtils.isWithinEpsilon(value, min, max, epsilon)
    epsilon = epsilon or FloatUtils.EPSILON
    if min ~= nil and value < min - epsilon then return false end
    if max ~= nil and value > max + epsilon then return false end
    return true
end
