Font = {}

-- Key-value map of logical size -> numeric value (px)
-- These are also BG3SE's built-in font names; the engine's implicit default is Medium, not Default.
---@type table<string, number>
Font.FONT_SIZE_OPTIONS = {
    Tiny = 24.0,
    Small = 28.0,
    Medium = 32.0,
    Default = 36.0,
    Large = 40.0,
    Big = 44.0,
}

-- Stable order for stepping operations (smallest to largest)
local FONT_SIZE_ORDER = { "Tiny", "Small", "Medium", "Default", "Large", "Big" }

-- BG3SE < v34 loads only these built-in entries for languages with large glyph sets (IMGUIManager::InitializeUI)
local REDUCED_ATLAS_SIZE_ORDER = { "Medium", "Default", "Large" }
local REDUCED_ATLAS_LANGUAGES = { Japanese = true, Chinese = true, ChineseTraditional = true }

-- BG3SE v34 (ImGui 1.93) rasterizes glyphs lazily and shares one ImFont per file. Older versions append full CJK glyph sets to a static atlas on every LoadFont("") call and overflow DX11's 16384px limit.
local DYNAMIC_FONT_ATLAS_SE_VERSION = 34
local LARGE_GLYPH_LANGUAGES = { Japanese = true, Chinese = true, ChineseTraditional = true, Korean = true }

Font.CUSTOM_FONT_NAME = "BG3MCM_Font"

-- Font definitions: typeface -> file path
-- The empty typeface makes BG3SE load its native, language-specific font and glyph ranges.
local FONT_DEFINITIONS = {
    [""] = "",
    ["Inter-Regular"] = "Mods/BG3MCM/Assets/Fonts/Inter/Inter-Regular.ttf",
    ["OpenDyslexic"] = "Mods/BG3MCM/Assets/Fonts/OpenDyslexic/OpenDyslexic.ttf",
}

---@class AppliedGlobalFont
---@field typeface string FONT_DEFINITIONS key
---@field sizeKey string|nil FONT_SIZE_OPTIONS key for every entry; nil keeps each entry at its own size

-- Restore target for a failed load when this Lua context has not applied a font yet: the engine's native fonts at their own sizes
---@type AppliedGlobalFont
local NATIVE_BASELINE = { typeface = "", sizeKey = nil }

-- Last font fully applied to the built-in entries in this Lua context
---@type AppliedGlobalFont|nil
local appliedFont = nil

--- Returns true when BG3SE uses a static pre-baked atlas for a CJK language, where LoadFont("") overflows DX11.
---@param language? string Defaults to the active game language
---@param seVersion? integer Defaults to the active BG3SE version
---@return boolean
function Font.CouldCrashStaticLargeAtlas(language, seVersion)
    local resolvedVersion = seVersion or Ext.Utils.Version()
    local globalSwitches = Ext.Utils.GetGlobalSwitches()
    local resolvedLanguage = language or (globalSwitches and globalSwitches.Language) or ""
    return resolvedVersion < DYNAMIC_FONT_ATLAS_SE_VERSION and LARGE_GLYPH_LANGUAGES[resolvedLanguage] == true
end

--- Resolve the IMGUI font name MCM windows should use for the active settings.
---@param typeface string|nil
---@param fontSize string|number|nil
---@param applyToAllMods boolean
---@return string|nil fontName Built-in size name, "BG3MCM_Font", or nil if fontSize is unknown
function Font.ResolveMCMFontName(typeface, fontSize, applyToAllMods)
    local sizeKey = Font.GetSizeKey(fontSize)
    if not sizeKey then return nil end
    local resolvedTypeface = typeface or ""
    if not applyToAllMods and resolvedTypeface ~= "" then return Font.CUSTOM_FONT_NAME end
    return sizeKey
end

--- Load the MCM custom font for the chosen typeface and size.
---@param typeface string|nil A FONT_DEFINITIONS key; nil selects the native font.
---@param fontSize string|number|nil A FONT_SIZE_OPTIONS key or its pixel value.
---@return boolean
function Font.ApplyMCMFont(typeface, fontSize)
    local resolvedTypeface = typeface or ""
    local path = FONT_DEFINITIONS[resolvedTypeface]
    local size = Font.GetSizeValue(fontSize)
    if not path or not size or not Font.GetSizeKey(fontSize) then return false end
    -- Native CJK fonts are already loaded into BG3SE's built-in slots; loading a duplicate entry overflows DX11's static atlas.
    if resolvedTypeface == "" and Font.CouldCrashStaticLargeAtlas() then return true end
    -- BG3SE IMGUIManager::LoadFont returns true early when the name already has the same path and pixel size, so repeat calls need no Lua guard.
    -- A new path or size appends an ImFont without removing the old one, so the atlas grows until UpdateStyle() clears it after a scale change.
    -- Font reloads are flagged and run once on the next frame.
    return Ext.IMGUI.LoadFont(Font.CUSTOM_FONT_NAME, path, size)
end

-- Helpers
local function _normalizeSizeKey(fontSize)
    if fontSize == nil then return nil end
    local t = type(fontSize)
    if t == "number" then
        -- If a raw number is provided, try to map it back to a key
        for k, v in pairs(Font.FONT_SIZE_OPTIONS) do
            if v == fontSize then return k end
        end
        return nil
    end

    local s = tostring(fontSize)
    -- Accept both TitleCase ("Tiny") and lowercase ("tiny")
    s = string.lower(s)
    return VCString.ToTitleCase(s)
end

--- Returns the built-in font size names, smallest to largest.
---@return string[]
function Font.GetFontSizeOptions()
    ---@type string[]
    local out = {}
    for _, key in ipairs(FONT_SIZE_ORDER) do
        out[#out + 1] = VCString.ToTitleCase(key)
    end
    return out
end

--- Return the built-in font name for a size, or nil if the size is unknown
---@param fontSize string|number|nil The font size key (e.g., "Default", "large") or its pixel value
---@return string|nil
function Font.GetSizeKey(fontSize)
    ---@type string|nil
    local key = _normalizeSizeKey(fontSize)
    ---@type number|nil
    local sizeValue
    if key then sizeValue = Font.FONT_SIZE_OPTIONS[key] end
    if sizeValue then return key end
    return nil
end

--- Returns the pixel value for a font size, or nil if the size is unknown.
---@param fontSize string|number|nil The font size key or its pixel value.
---@return number|nil
function Font.GetSizeValue(fontSize)
    local key = Font.GetSizeKey(fontSize)
    if key then return Font.FONT_SIZE_OPTIONS[key] end

    if type(fontSize) == "number" then return fontSize end
    return nil
end

---@return string[]
local function getBuiltinSizeOrder()
    local globalSwitches = Ext.Utils.GetGlobalSwitches()
    local language = globalSwitches and globalSwitches.Language
    if Ext.Utils.Version() < DYNAMIC_FONT_ATLAS_SE_VERSION and language and REDUCED_ATLAS_LANGUAGES[language] then
        return REDUCED_ATLAS_SIZE_ORDER
    end
    return FONT_SIZE_ORDER
end

---@param font AppliedGlobalFont
---@return string
local function describeFont(font)
    local family = font.typeface
    if family == "" then family = "native" end
    return string.format("%s/%s", family, font.sizeKey or "own sizes")
end

--- Load a font into every built-in entry, stopping at the first failure
---@param font AppliedGlobalFont
---@return string|nil failedKey
local function loadBuiltinEntries(font)
    local fontPath = FONT_DEFINITIONS[font.typeface] or ""
    for _, builtinName in ipairs(getBuiltinSizeOrder()) do
        local sizeValue = Font.FONT_SIZE_OPTIONS[font.sizeKey or builtinName]
        if not Ext.IMGUI.LoadFont(builtinName, fontPath, sizeValue) then return builtinName end
    end
    return nil
end

---@param message string
---@return string
local function restorePreviousFont(message)
    local previousFont = appliedFont or NATIVE_BASELINE
    if previousFont.typeface == "" and Font.CouldCrashStaticLargeAtlas() then return message end

    local restoreFailedKey = loadBuiltinEntries(previousFont)
    if restoreFailedKey then
        appliedFont = nil
        return string.format(
            "%s; restoring font '%s' also failed at '%s'",
            message,
            describeFont(previousFont),
            restoreFailedKey
        )
    end

    appliedFont = previousFont
    return string.format("%s; restored font '%s'", message, describeFont(previousFont))
end

--- Replace BG3SE's shared built-in fonts with one typeface, at one size or at each entry's own size.
--- This reaches every IMGUI window that uses the built-in fonts, including other mods' windows.
--- Fonts that other mods load under their own names are not changed.
--- On partial failure, restores the last fully applied font (NATIVE_BASELINE if none).
---@param typeface string|nil A FONT_DEFINITIONS key; nil or "" selects the native font
---@param fontSize string|number|nil A FONT_SIZE_OPTIONS key or its pixel value; nil keeps each entry at its own size
---@return boolean success
---@return string|nil errorMessage
function Font.ApplyGlobalFont(typeface, fontSize)
    typeface = typeface or ""
    if not FONT_DEFINITIONS[typeface] then
        return false, string.format("Unknown font typeface '%s'", tostring(typeface))
    end
    local sizeKey = Font.GetSizeKey(fontSize)
    if fontSize ~= nil and not sizeKey then
        return false, string.format("Unknown font size '%s'", tostring(fontSize))
    end

    if typeface == "" and Font.CouldCrashStaticLargeAtlas() then
        if appliedFont and appliedFont.typeface ~= "" then
            return false, "Restoring the native CJK font requires restarting the game on BG3SE < v34"
        end
        return true, nil
    end

    local font = { typeface = typeface, sizeKey = sizeKey }
    local failedKey = loadBuiltinEntries(font)
    if not failedKey then
        appliedFont = font
        return true, nil
    end

    local message = string.format("Failed to load font '%s' for built-in font '%s'", describeFont(font), failedKey)
    return false, restorePreviousFont(message)
end
