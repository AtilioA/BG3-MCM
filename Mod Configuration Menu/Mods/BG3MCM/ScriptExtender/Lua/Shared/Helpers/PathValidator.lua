---@class PathValidator
---@field private WINDOWS_INVALID_CHARS string[]
---@field private WINDOWS_INVALID_NAMES string[]
PathValidator = _Class:Create("PathValidator", nil, {
    -- Windows invalid characters: < > : " / \ | ? *
    WINDOWS_INVALID_CHARS = { "<", ">", ":", '"', "/", "\\", "|", "?", "*" },
    -- Windows reserved names
    WINDOWS_INVALID_NAMES = {
        "CON",
        "PRN",
        "AUX",
        "NUL",
        "COM1",
        "COM2",
        "COM3",
        "COM4",
        "COM5",
        "COM6",
        "COM7",
        "COM8",
        "COM9",
        "LPT1",
        "LPT2",
        "LPT3",
        "LPT4",
        "LPT5",
        "LPT6",
        "LPT7",
        "LPT8",
        "LPT9",
    },
})

-- Longest filename a Windows path component may hold
local MAX_PATH_COMPONENT_LENGTH = 255

---@param invalidChars string[]
---@param str string
---@return string|nil
local function findInvalidChar(invalidChars, str)
    for _, char in ipairs(invalidChars) do
        -- Each entry is a single literal character, also in Lua pattern syntax.
        if str:find(char) then return char end
    end
    return nil
end

---@param invalidNames string[]
---@param str string
---@return string|nil
local function findReservedName(invalidNames, str)
    local upperStr = str:upper()
    for _, name in ipairs(invalidNames) do
        if upperStr == name or upperStr:match("^" .. name .. "%..+$") then return name end
    end
    return nil
end

---@param str string|nil
---@return string|nil
local function validateBasicComponent(str)
    if not str or str == "" then return "Path component cannot be empty" end
    if str:match("^%s") or str:match("%s$") then return "Path component cannot start or end with whitespace" end
    if str == "." or str == ".." then return "Path component cannot be '.' or '..'" end
    return nil
end

---@param self PathValidator
---@param str string
---@return string|nil
local function validatePathFormat(self, str)
    local invalidChar = findInvalidChar(self.WINDOWS_INVALID_CHARS, str)
    if invalidChar then return string.format("Path contains invalid character: %s", invalidChar) end

    -- SE Ext.IO rejects control bytes, and its signed-char check also rejects non-ASCII bytes
    if str:find("[^\32-\126]") then return "Path can only contain ASCII letters, digits, and symbols" end

    local reservedName = findReservedName(self.WINDOWS_INVALID_NAMES, str)
    if reservedName then return string.format("Path cannot be a reserved name: %s", reservedName) end

    -- Check for trailing period (Windows doesn't allow this)
    if str:match("%.$") then return "Path cannot end with a period" end

    -- Check maximum length (255 bytes is a common limit for filenames)
    if #str > MAX_PATH_COMPONENT_LENGTH then
        return "Path component is too long (max " .. MAX_PATH_COMPONENT_LENGTH .. " characters)"
    end

    return nil
end

--- Check if a string is a valid path component under Windows rules
---@param str string The string to validate
---@return boolean isValid True if the string is a valid path component
---@return string? errorMessage Error message if invalid, nil if valid
function PathValidator:IsValidPathComponent(str)
    local err = validateBasicComponent(str) or validatePathFormat(self, str)
    if err then return false, err end
    return true
end

return PathValidator
