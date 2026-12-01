Animation = {}

-- Linear interpolation
---@param a number
---@param b number
---@param t number
---@return number
function Animation.Lerp(a, b, t)
    return a + (b - a) * t
end

-- Ease Out Quad (starts fast, slows down at the end)
---@param t number
---@return number
function Animation.EaseOutQuad(t)
    return 1 - (1 - t) * (1 - t)
end

return Animation
