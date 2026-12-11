Color = {}

-- Maximum value of an 8-bit color channel
local COLOR_CHANNEL_MAX = 255
-- Base of the hexadecimal numbers used in color strings
local HEX_RADIX = 16
-- Character range of the red, green and blue channel pairs in a hex color
local CHANNEL_RANGES = {
    RED = { 1, 2 },
    GREEN = { 3, 4 },
    BLUE = { 5, 6 },
}

--- Read one channel of a hex color as a normalized value
---@param hex_color string Hex color without the leading hash
---@param channelRange [integer, integer] First and last character of the channel
---@return number
local function parseHexChannel(hex_color, channelRange)
    local channel = assert(tonumber(hex_color:sub(channelRange[1], channelRange[2]), HEX_RADIX))
    return channel / COLOR_CHANNEL_MAX
end

--- Create a table for the RGBA values from a hex color
---@param hex_color string The hex color to convert to RGBA
---@return RGBAColor
function Color.HEXToRGBA(hex_color)
    -- Remove the hash from the hex color if it is present
    hex_color = hex_color:gsub("#", "")

    -- Convert the hex color to decimal
    local r = parseHexChannel(hex_color, CHANNEL_RANGES.RED)
    local g = parseHexChannel(hex_color, CHANNEL_RANGES.GREEN)
    local b = parseHexChannel(hex_color, CHANNEL_RANGES.BLUE)
    local a = 1.0

    -- Return the RGBA values as a table
    return { r, g, b, a }
end

--- Create a table for the RGBA values
--- This is useful because of syntax highlighting that is not present when typing a table directly
---@param r number
---@param g number
---@param b number
---@param a number
---@return RGBAColor
function Color.RGBA(r, g, b, a)
    return { r, g, b, a }
end

--- Create a table for the RGBA values, normalized to 0-1
--- This is useful because of syntax highlighting that is not present when typing a table directly
---@param r number
---@param g number
---@param b number
---@param a number
---@return RGBAColor
function Color.NormalizedRGBA(r, g, b, a)
    if r > 1 or g > 1 or b > 1 then
        return { r / COLOR_CHANNEL_MAX, g / COLOR_CHANNEL_MAX, b / COLOR_CHANNEL_MAX, a }
    else
        return Color.RGBA(r, g, b, a)
    end
end

--- Create a table for the RGBA values, normalized to 0-1, given a hex color and an alpha value
---@param hex_color string The hex color to convert to RGBA
---@param a number The alpha value
---@return RGBAColor
function Color.NormalizedHexToRGBA(hex_color, a)
    -- Remove the hash from the hex color if it is present
    hex_color = hex_color:gsub("#", "")

    -- Convert the hex color to decimal
    local r = parseHexChannel(hex_color, CHANNEL_RANGES.RED)
    local g = parseHexChannel(hex_color, CHANNEL_RANGES.GREEN)
    local b = parseHexChannel(hex_color, CHANNEL_RANGES.BLUE)

    -- Return the RGBA values as a table
    return { r, g, b, a or 1.0 }
end
