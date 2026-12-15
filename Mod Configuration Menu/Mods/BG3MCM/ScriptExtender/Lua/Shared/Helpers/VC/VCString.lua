--[[
  This file contains a set of helper functions for working with strings, such as checking if a string contains a substring, calculating the Levenshtein distance between two strings, and finding the closest match from a list of valid options to an input string, which can be used to validate user config files.
]]

---@class HelperString: nil
---@field _originalMessages table<string, string>
VCString = _Class:Create("HelperString", nil)

-- Longest name that never gets shortened to an acronym
local MAX_ACRONYM_SOURCE_LENGTH = 5
local DEBUG_LEVEL_DETAIL = 3

---Check if string contains a substring (Courtesy of Fararagi although fr I was just lazy)
---@param str string the string to check
---@param substr string the substring
---@param caseSensitive? boolean
---@return boolean
function VCString:StringContains(str, substr, caseSensitive)
    caseSensitive = caseSensitive or false
    if caseSensitive then
        return string.find(str, substr, 1, true) ~= nil
    else
        str = string.lower(str)
        substr = string.lower(substr)
        return string.find(str, substr, 1, true) ~= nil
    end
end

--- Calculate the Levenshtein distance between two strings.
--- Useful for fuzzy string matching to find the closest match, when for example a user has to input a string and you want to find the closest match from a list of valid options (e.g. config values).
---@param str1 string
---@param str2 string
---@param case_sensitive? boolean
---@return number
function VCString:LevenshteinDistance(str1, str2, case_sensitive)
    if not case_sensitive then
        str1 = string.lower(str1)
        str2 = string.lower(str2)
    end

    local len1 = string.len(str1)
    local len2 = string.len(str2)
    ---@type table<integer, table<integer, integer>>
    local matrix = {}
    local cost = 0

    -- Initialize the matrix
    for i = 0, len1, 1 do
        matrix[i] = { [0] = i }
    end
    for j = 0, len2, 1 do
        matrix[0][j] = j
    end

    -- Calculate distances
    for i = 1, len1, 1 do
        local previousRow = matrix[i - 1] or {}
        local currentRow = matrix[i] or {}
        matrix[i] = currentRow
        for j = 1, len2, 1 do
            if string.byte(str1, i) == string.byte(str2, j) then
                cost = 0
            else
                cost = 1
            end

            currentRow[j] =
                math.min((previousRow[j] or 0) + 1, (currentRow[j - 1] or 0) + 1, (previousRow[j - 1] or 0) + cost)
        end
    end

    local lastRow = matrix[len1] or {}
    return lastRow[len2] or 0
end

--- Find the closest match and distance given a list of valid options to an input string, using the Levenshtein distance.
---@param input string The user input string
---@param valid_options string[] A table of valid options to compare against
---@param case_sensitive? boolean Whether to consider case sensitivity when comparing strings
--- @return string|nil closest_match The closest matching string from the valid options.
--- @return number min_distance The Levenshtein distance between the user input and the closest match.
function VCString:FindClosestMatch(input, valid_options, case_sensitive)
    local min_distance = math.huge -- Represents infinity, just to initialize the variable
    local closest_match = nil
    for _, option in ipairs(valid_options) do
        local distance = self:LevenshteinDistance(input, option, case_sensitive)
        if distance < min_distance then
            min_distance = distance
            closest_match = option
        end
    end
    return closest_match, min_distance
end

--- Capitalize the first letter of a string
---@param str string The string to capitalize
---@return string
function VCString:Capitalize(str)
    local capitalized = str:gsub("^%l", string.upper)
    return capitalized
end

--- Lowercase the first letter of a string
---@param str string The string to lowercase
---@return string
function VCString:Lowercase(str)
    local lowercased = str:gsub("^%u", string.lower)
    return lowercased
end

---Check whether a value is a non-empty string.
---@param value unknown
---@return boolean
function VCString:IsNonEmptyString(value)
    return type(value) == "string" and value ~= ""
end

---Check whether a value is a dense 1-based array of strings.
---@param value unknown
---@return boolean
function VCString:IsStringArray(value)
    if type(value) ~= "table" then return false end
    ---@cast value table<any, any>

    local count = 0
    for k, item in pairs(value) do
        if type(k) ~= "number" or k < 1 or k % 1 ~= 0 or type(item) ~= "string" then return false end
        count = count + 1
    end

    return count == #value
end

---Resolve localized blueprint text or return the default text when ignore_localization is enabled.
---@param handle string|nil
---@param fallback string|nil
---@return string|nil
function VCString:ResolveBlueprintText(handle, fallback)
    if VCString:IsNonEmptyString(fallback) and MCMAPI:GetSettingValue("ignore_localization", ModuleUUID) == true then
        return fallback
    end

    if VCString:IsNonEmptyString(handle) then
        ---@cast handle string
        local translated = Ext.Loca.GetTranslatedString(handle)
        if VCString:IsNonEmptyString(translated) then return translated end
    end

    return fallback
end

--- Update a localized message with dynamic content
---@param handle string The handle of the localized message to update
---@param dynamicContent string The dynamic content to replace the placeholder with
---@return string
function VCString:UpdateLocalizedMessage(handle, dynamicContent)
    -- Store original message in a cache if not already stored
    if not self._originalMessages then self._originalMessages = {} end

    -- Get or cache the original message
    if not self._originalMessages[handle] then self._originalMessages[handle] = Ext.Loca.GetTranslatedString(handle) end

    -- Use the original message as base
    local originalMessage = self._originalMessages[handle]

    -- Escape '%' for safe gsub replacement
    local safeContent = VCString:EscapeReplacement(dynamicContent)
    -- Replace placeholder '[1]' with the dynamic content
    local updatedMessage = string.gsub(originalMessage, "%[1%]", safeContent)

    -- Update the translated string with the new content during runtime
    if Ext.Loca.GetTranslatedString(handle) ~= updatedMessage then
        Ext.Loca.UpdateTranslatedString(handle, updatedMessage)
    end

    return VCString:ReplaceBrWithNewlines(updatedMessage)
end

--- Escapes '%' in a string for safe use as a replacement in string.gsub
---@param str string
---@return string
function VCString:EscapeReplacement(str)
    if str == nil then return "" end
    local escaped = str:gsub("%%", "%%%%")
    return escaped
end

-- Adds full stop to the end of the string if it doesn't already have one
function VCString:AddFullStop(str)
    if str == nil then return "" end

    if str == "" then return str end

    if string.sub(str, -1) ~= "." then return str .. "." end
    return str
end

--- Wrap text to a maximum line width.
---@param text string The text to wrap
---@param width integer The maximum line width
---@return string
function VCString:Wrap(text, width)
    -- Ensure width is a positive integer
    if type(width) ~= "number" or width <= 0 then error("Width must be a positive integer") end

    -- Function to split a string into words
    ---@param str string
    ---@return string[]
    local function splitIntoWords(str)
        local words = {}
        for word in str:gmatch("%S+") do
            table.insert(words, word)
        end
        return words
    end

    -- Function to join words into lines of specified width
    ---@param words string[]
    ---@param maxWidth integer
    ---@return string[]
    local function joinWordsIntoLines(words, maxWidth)
        local lines, currentLine = {}, ""
        for _, word in ipairs(words) do
            if #currentLine + #word + 1 > maxWidth then
                table.insert(lines, currentLine)
                currentLine = word
            else
                if #currentLine > 0 then
                    currentLine = currentLine .. " " .. word
                else
                    currentLine = word
                end
            end
        end
        if #currentLine > 0 then table.insert(lines, currentLine) end
        return lines
    end

    -- Split the text into words
    local words = splitIntoWords(text)

    -- Join the words into lines of the specified width
    local lines = joinWordsIntoLines(words, width)

    -- Concatenate the lines into a single string with newline characters
    return table.concat(lines, "\n")
end

---Checks if the search text fuzzy matches the target string
---@param target string The string to search within
---@param pattern string The fuzzy pattern to match
---@return boolean True if the pattern matches the target fuzzily, false otherwise
function VCString:FuzzyMatch(target, pattern)
    local patternLen = #pattern
    local targetLen = #target

    if patternLen == 0 then return true end

    local patternIndex = 1
    for i = 1, targetLen do
        local targetChar = target:sub(i, i)
        local patternChar = pattern:sub(patternIndex, patternIndex)

        if targetChar == patternChar then
            patternIndex = patternIndex + 1

            if patternIndex > patternLen then return true end
        end
    end

    return false
end

--- Add newlines after each period in a string
function VCString:AddNewlinesAfterPeriods(description)
    if not description or description == "" then
        MCMWarn(DEBUG_LEVEL_DETAIL, "Description is nil or empty.")
        return nil
    end

    local punctuated = string.gsub(description, "%. ", ".\n")
    return punctuated
end

--- Replace <br> tags with newlines in a string
---@param description? string
---@return string
function VCString:ReplaceBrWithNewlines(description)
    if not description or description == "" then return "" end

    local sanitized = string.gsub(description, "<br>", "\n")
    return sanitized
end

--- Update a localized message with dynamic content.
---@param handle string The handle of the localized message to update
---@param ... unknown Dynamic content values to replace placeholders [1], [2], [3], etc., and optional settings table {updateHandle = false}
---@return string
function VCString:InterpolateLocalizedMessage(handle, ...)
    local currentMessage = Ext.Loca.GetTranslatedString(handle)
    ---@cast currentMessage string
    ---@type string
    local updatedMessage = currentMessage

    -- Gather all dynamic content values passed as varargs.
    local args = { ... }
    -- Extract optional settings from the last argument if it's a table.
    ---@type { updateHandle?: boolean }
    local settings = {}
    local lastArg = args[#args]
    if type(lastArg) == "table" then
        ---@cast lastArg any
        settings = lastArg
        table.remove(args)
    end

    for i, value in ipairs(args) do
        ---@type string
        local safeValue = VCString:EscapeReplacement(tostring(value))
        ---@type string
        local replaced = updatedMessage:gsub("%[" .. i .. "%]", safeValue)
        updatedMessage = replaced
    end

    ---@cast settings any
    if settings.updateHandle and Ext.Loca.GetTranslatedString(handle) ~= updatedMessage then
        Ext.Loca.UpdateTranslatedString(handle, updatedMessage)
    end

    ---@cast updatedMessage string
    return self:ReplaceBrWithNewlines(updatedMessage)
end

local string_find = string.find
---@type fun<T>(list: T[], value: T)
local table_insert = table.insert
---@type fun(s: string): number?
local tonumber_func = tonumber
local tostring_func = tostring
local math_max = math.max

--- Splits a string into a sequence of text and number parts.
---@param inputString string
---@return (string|number)[]
local function splitNaturalOrderParts(inputString)
    local parts = {}
    local index = 1
    while index <= #inputString do
        local startNum, endNum, numberPart = string_find(inputString, "^(%d+)", index)
        if startNum then
            table_insert(parts, tonumber_func(numberPart))
            index = endNum + 1
        else
            local startTxt, endTxt, textPart = string_find(inputString, "^([^%d]+)", index)
            if startTxt then
                table_insert(parts, textPart)
                index = endTxt + 1
            else
                break
            end
        end
    end
    return parts
end

---@param valueA string|number|nil
---@param valueB string|number|nil
---@return boolean|nil
local function compareNaturalParts(valueA, valueB)
    if valueA == nil then return true end
    if valueB == nil then return false end
    if type(valueA) == "number" and type(valueB) == "number" then
        if valueA ~= valueB then return valueA < valueB end
    else
        local stringA, stringB = tostring_func(valueA), tostring_func(valueB)
        if stringA ~= stringB then return stringA < stringB end
    end
    return nil
end

--- Compares two strings using natural order (e.g., "2" < "11").
---@param strA string
---@param strB string
---@return boolean
function VCString.NaturalOrderCompare(strA, strB)
    if strA == strB or strB == nil then return false end
    if strA == nil then return true end

    local partsA, partsB = splitNaturalOrderParts(strA), splitNaturalOrderParts(strB)
    for partIndex = 1, math_max(#partsA, #partsB) do
        local result = compareNaturalParts(partsA[partIndex], partsB[partIndex])
        if result ~= nil then return result end
    end
    return false
end

--- Capitalize the first character of a string.
---@param str string|nil
---@return string|nil
function VCString.ToTitleCase(str)
    if str == nil or str == "" then return str end
    return string.upper(string.sub(str, 1, 1)) .. string.sub(str, 2)
end

--- Generates an acronym/abbreviation from a mod name.
---@param name string The mod name to shorten
---@return string The generated acronym
function VCString:GenerateAcronym(name)
    if not name or name == "" then return "" end

    ---@type string
    local clean_name = name:gsub("[>']", ""):match("^%s*(.-)%s*$") or ""

    -- If the name is already short or fully uppercase (e.g. "CCEE", "REL_SE"), return as-is
    if #clean_name <= MAX_ACRONYM_SOURCE_LENGTH or clean_name == clean_name:upper() then return clean_name end

    -- Normalize separators
    clean_name = clean_name:gsub("[-_]", " ")
    -- Split camelCase words
    clean_name = clean_name:gsub("(%a)(%A)", "%1 %2"):gsub("(%a)(%A)", "%1 %2")

    -- Split the name into individual words
    ---@type string[]
    local words = {}
    for word in clean_name:gmatch("%S+") do
        table_insert(words, word)
    end

    -- If only one word remains after splitting, return it as-is (e.g. "Scribe")
    if #words == 1 then return words[1] end

    -- Build the acronym by taking the first letter of each word
    local acronym = ""
    for _, word in ipairs(words) do
        if word == word:upper() and #word > 1 then
            acronym = acronym .. word
        else
            local firstChar = word:sub(1, 1)
            acronym = acronym .. firstChar:upper()
        end
    end

    return acronym
end
