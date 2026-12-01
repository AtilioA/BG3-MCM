Fallback = {}

--- Return `default` if `val` is nil, otherwise return `val`.
---@generic T
---@param val T?
---@param default T
---@return T
function Fallback.Value(val, default)
    if val == nil then return default end
    return val
end

return Fallback
