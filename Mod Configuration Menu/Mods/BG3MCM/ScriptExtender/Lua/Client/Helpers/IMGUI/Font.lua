local BUILTINS = { Tiny = 24, Small = 28, Medium = 32, Default = 36, Large = 40, Big = 44 }
Font = { WindowName = "", Size = BUILTINS.Medium }
local CJK = { Japanese = true, Korean = true, Chinese = true, ChineseTraditional = true }
local PAGE_STEP, SECTION_STEP = 8, 4
local QUADRAAT = "Public/Game/GUI/Assets/Fonts/QuadraatOffcPro/QuadraatOffcPro-"
local INTER = "Mods/BG3MCM/Assets/Fonts/Inter/Inter-"
local DYSLEXIC = "Mods/BG3MCM/Assets/Fonts/OpenDyslexic/OpenDyslexic-"

---@alias MCMFontStyle "bold"|"semibold"|"italic"|"page"|"section"
---@type table<string, table<string, string>>
local FACES = {
    [""] = {
        regular = "", -- BG3SE resolves the native face for the active language.
        bold = QUADRAAT .. "Bold.ttf",
        semibold = QUADRAAT .. "Demibold.ttf",
        italic = QUADRAAT .. "Italic.ttf",
    },
    ["Inter-Regular"] = {
        regular = INTER .. "Regular.ttf",
        bold = INTER .. "Bold.ttf",
        semibold = INTER .. "SemiBold.ttf",
        italic = INTER .. "Italic.ttf",
    },
    OpenDyslexic = {
        regular = DYSLEXIC .. "Regular.otf",
        bold = DYSLEXIC .. "Bold.otf",
        italic = DYSLEXIC .. "Italic.otf",
    },
}

---@return boolean
function Font.IsCJK()
    local switches = Ext.Utils.GetGlobalSwitches()
    if not switches then return false end
    return CJK[switches.Language] == true
end

-- BG3SE v34 shares a font file across sizes. Keep a stable name for each size and face.
---@type table<string, string?>
local loaded = {}
-- Report each missing face once per apply. Retry on the next settings refresh.
---@type table<string, boolean>
local missing = {}

---@param family string
---@param style string
---@param size number
---@return string
local function loadFace(family, style, size)
    local path = FACES[family][style]
    if not path then return "" end
    local name = string.format("MCM_%s_%s_%d", family, style, size)
    local cached = loaded[name]
    if cached then return cached end
    if missing[name] then return "" end
    if not Ext.IMGUI.LoadFont(name, path, size) then
        missing[name] = true
        MCMWarn(0, "Could not load IMGUI font '%s'", name)
        return ""
    end
    loaded[name] = name
    return name
end

local activeFamily = ""
---@type boolean
local nativeCJK = false

---@param style MCMFontStyle
---@return string
local function resolveStyle(style)
    local size = Font.Size
    local baseSize = size
    if style == "page" then
        size = size + PAGE_STEP
        style = "bold"
    elseif style == "section" then
        if nativeCJK then size = size + SECTION_STEP end
        style = "bold"
    end
    if nativeCJK then
        if size == baseSize then return "" end
        return loadFace("", "regular", size)
    end
    return loadFace(activeFamily, style, size)
end

-- BG3SE releases the widget's UserData table on destruction. Preserve it when adding metadata.
---@type table<table, {widget: ExtuiStyledRenderable, style: MCMFontStyle}>
local bindings = setmetatable({}, { __mode = "k" })

---@param widget ExtuiStyledRenderable
---@param style MCMFontStyle
function Font.StyleText(widget, style)
    local data = widget.UserData or {}
    widget.UserData = data
    bindings[data] = { widget = widget, style = style }
    widget.Font = resolveStyle(style)
end

---@param widget ExtuiStyledRenderable
---@param data table
---@param style MCMFontStyle
---@return boolean
local function refreshWidget(widget, data, style)
    if widget.UserData ~= data then return false end
    widget.Font = resolveStyle(style)
    return true
end

---@param family string
---@param size number|nil nil restores each built-in size
---@return string? failedName
local function loadBuiltins(family, size)
    for name, pixels in pairs(BUILTINS) do
        if not Ext.IMGUI.LoadFont(name, FACES[family].regular, size or pixels) then return name end
    end
end

-- BG3SE keeps built-ins across Lua resets. Until the first successful apply their state is unknown.
---@type string?
local globalFamily
---@type number?
local globalSize

---@param family string
---@param size number?
---@return string? errorMessage
local function applyBuiltins(family, size)
    if globalFamily == family and globalSize == size then return end
    local failed = loadBuiltins(family, size)
    if failed then
        local restoreFailed = loadBuiltins(globalFamily or "", globalSize)
        local message = "Failed to load built-in font " .. failed
        if restoreFailed then
            globalFamily, globalSize = nil, nil
            message = message .. ", restore failed at " .. restoreFailed
        end
        return message
    end
    globalFamily, globalSize = family, size
end

local MIN_SIZE, MAX_SIZE = 16, 64

---@param size number
---@return boolean
local function validSize(size)
    return type(size) == "number" and size % 1 == 0 and size >= MIN_SIZE and size <= MAX_SIZE
end

--- Apply the effective typeface without changing the saved preference on CJK clients.
---@param family string
---@param size number
---@param allMods boolean
---@return boolean success
---@return string? errorMessage
function Font.ApplySettings(family, size, allMods)
    if not FACES[family] then return false, string.format("Unknown font typeface '%s'", tostring(family)) end
    if not validSize(size) then return false, string.format("Invalid font size '%s'", tostring(size)) end

    local cjk = Font.IsCJK()
    if cjk then family = "" end
    local retry = next(missing) ~= nil
    if retry then missing = {} end
    local windowName = loadFace(family, "regular", size)
    if windowName == "" then return false, "Failed to load the MCM window font" end

    ---@type string?
    local message
    if allMods then
        message = applyBuiltins(family, size)
    else
        message = applyBuiltins("", nil)
    end
    if message then return false, message end

    if not retry and Font.WindowName == windowName and nativeCJK == cjk then return true end
    Font.WindowName, Font.Size = windowName, size
    activeFamily, nativeCJK = family, cjk
    for data, binding in pairs(bindings) do
        -- A destroyed widget can remain here until the next Lua garbage collection.
        local ok, current = pcall(refreshWidget, binding.widget, data, binding.style)
        if not ok or not current then bindings[data] = nil end
    end
    return true
end
