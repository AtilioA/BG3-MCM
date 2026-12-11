--- Handles collection and processing of native game keybindings

-- Device type constants
local DEVICE_TYPE = {
    UNASSIGNED = -1,
    MOUSE = 1,
    KEYBOARD_MIN = 0,
    KEYBOARD_MAX = 256,
    CONTROLLER_MIN = 257, -- First controller ID
}

---@alias NativeKeybindingsResult {Public: NativeKeybinding[], Internal: NativeKeybinding[]}

---@class InputManager
---@field InputScheme InputScheme
---@field InputDefinitions InputDefinition[]

---@class InputScheme
---@field InputBindings table<string, InputBinding>

---@class InputBinding
---@field EventID string
---@field Modifiers string[]

---@class InputDefinition
---@field EventID string
---@field EventName string
---@field CategoryName string
---@field EventDesc {Get: fun(): string}
---@field Type table

---@class NativeKeybindings
local NativeKeybindings = {}
local VERIFIED_MOUSE_INPUTS = {
    middle = 2,
}
---@type boolean
local _initialized = false
---@type InputInputManager|nil
local _inputManager = nil

---Returns the SDL button for a verified native mouse input name.
---@param inputId unknown
---@return integer|nil
function NativeKeybindings.GetVerifiedMouseButton(inputId)
    return VERIFIED_MOUSE_INPUTS[tostring(inputId):lower()]
end

---@class NativeKeybinding
---@field CategoryName string
---@field EventName string
---@field Description string
---@field Bindings NativeKeybindingBinding[]
---@field Type table

---@class NativeKeybindingBinding
---@field DeviceId? integer
---@field InputType string
---@field InputId string
---@field Modifiers string[]

--- Initialize the NativeKeybindings module
---@return boolean success True if initialization was successful
function NativeKeybindings.Initialize()
    if _initialized then return true end

    local inputManager = Ext.Input.GetInputManager()

    if not inputManager then
        MCMDebug(1, "Failed to get InputManager in NativeKeybindings.Initialize")
        return false
    end

    _inputManager = inputManager
    _initialized = true
    return true
end

--- Get all native keybindings in a structured format, separated into public and internal keybindings
---@return NativeKeybindingsResult
function NativeKeybindings.GetAll()
    if not _initialized and not NativeKeybindings.Initialize() then return { Public = {}, Internal = {} } end

    local result = {
        Public = {},
        Internal = {},
    }

    local inputScheme = Ext.Input.GetInputManager().InputScheme

    -- TODO: use RawToBinding to complement since InputBindings seems incomplete
    if not inputScheme or not inputScheme.InputBindings then
        MCMDebug(1, "InputScheme or InputBindings not available in NativeKeybindings.GetAll")
        return result
    end

    if not Ext.Input.GetInputManager().InputDefinitions then
        MCMDebug(1, "InputDefinitions not available in NativeKeybindings.GetAll")
        return result
    end

    --- Processes a single binding and validates it
    ---@param binding NativeKeybindingBinding The binding to process
    ---@return table|nil The processed binding or nil if invalid
    local function processBinding(binding)
        if not binding or not binding.InputId or binding.InputId == "" then return nil end

        return {
            DeviceId = binding.DeviceId,
            InputId = binding.InputId,
            Modifiers = binding.Modifiers or {},
        }
    end

    --- Gets the description from an input definition
    ---@param def InputInputEventDesc
    ---@return string
    local function getDefinitionDescription(def)
        if not def.EventDesc or type(def.EventDesc.Get) ~= "function" then return "" end

        local desc = def.EventDesc.Get(def.EventDesc)
        if type(desc) == "string" then return desc end
        return ""
    end

    -- Get the input bindings
    local inputBindings = inputScheme.InputBindings[1]
    if not inputBindings then
        MCMDebug(1, "No input bindings found in NativeKeybindings.GetAll")
        return result
    end

    --- Extract bindings for a given input definition
    ---@param def InputInputEventDesc
    ---@return NativeKeybindingBinding[]
    local function extractBindings(def)
        local eventId = tostring(def.EventID)
        ---@type table<string, NativeKeybindingBinding[]>
        local bindingsByEventId = inputBindings --[[@as table<string, NativeKeybindingBinding[]>]]
        ---@type NativeKeybindingBinding[]
        local eventBindings = bindingsByEventId[eventId] or {}
        local bindings = {}
        for _, binding in ipairs(eventBindings) do
            local processed = processBinding(binding)
            if processed then table.insert(bindings, processed) end
        end
        return bindings
    end

    -- Process all input definitions
    for _, def in ipairs(Ext.Input.GetInputManager().InputDefinitions or {}) do
        local bindings = extractBindings(def)

        local description = getDefinitionDescription(def)

        local keybinding = {
            CategoryName = def.CategoryName or "",
            EventName = def.EventName or "",
            Description = description,
            Bindings = {},
            Type = def.Type or {},
        }

        -- Add all bindings for this event, tagging them by device type
        for _, binding in ipairs(bindings) do
            local inputType = NativeKeybindings.GetInputTypeForDevice(binding.DeviceId)
            table.insert(keybinding.Bindings, {
                InputId = binding.InputId,
                Modifiers = binding.Modifiers,
                InputType = inputType,
            })
        end

        -- Determine if this is an internal keybinding
        local isInternal = description:lower():match("%-%s*internal%s*$")

        -- Add to the appropriate result table
        if isInternal then
            table.insert(result.Internal, keybinding)
        else
            table.insert(result.Public, keybinding)
        end
    end

    NativeKeybindings.SortKeybindings(result.Public)
    NativeKeybindings.SortKeybindings(result.Internal)

    return result
end

--- Compares two keybindings by category, then event name.
---@param a NativeKeybinding
---@param b NativeKeybinding
---@return boolean
local function compareKeybindings(a, b)
    local catA = a.CategoryName or ""
    local catB = b.CategoryName or ""
    if catA == catB then
        local eventA = a.EventName or ""
        local eventB = b.EventName or ""
        return VCString.NaturalOrderCompare(eventA, eventB)
    else
        return VCString.NaturalOrderCompare(catA, catB)
    end
end

--- Sort helper
---@param list NativeKeybinding[]
function NativeKeybindings.SortKeybindings(list)
    table.sort(list, compareKeybindings)
end

--- Gets the input type string for a given device ID
---@param deviceId integer The device ID to check
---@return string The input type as a string ("Keyboard", "Mouse", "Controller", "Unassigned", or "Unknown")
function NativeKeybindings.GetInputTypeForDevice(deviceId)
    if deviceId == nil then return "Unknown" end

    if deviceId == DEVICE_TYPE.UNASSIGNED then
        return "Unassigned"
    elseif deviceId == DEVICE_TYPE.MOUSE then
        return "Mouse"
    elseif deviceId >= DEVICE_TYPE.KEYBOARD_MIN and deviceId <= DEVICE_TYPE.KEYBOARD_MAX then
        return "Keyboard"
    elseif deviceId >= DEVICE_TYPE.CONTROLLER_MIN then
        return "Controller"
    end

    return "Unknown"
end

--- Get only keybindings that have at least one binding
---@param keybindings NativeKeybindingsResult
---@return NativeKeybindingsResult
function NativeKeybindings.GetBoundKeybindings(keybindings)
    local result = {
        Public = {},
        Internal = {},
    }

    ---@param kb NativeKeybinding|nil
    ---@return boolean
    local function hasBindings(kb)
        if not kb or not kb.Bindings then return false end
        return #kb.Bindings > 0
    end

    -- Filter public keybindings
    for _, kb in ipairs(keybindings.Public or {}) do
        if hasBindings(kb) then table.insert(result.Public, kb) end
    end

    -- Filter internal keybindings
    for _, kb in ipairs(keybindings.Internal or {}) do
        if hasBindings(kb) then table.insert(result.Internal, kb) end
    end

    return result
end

--- Get native keybindings grouped by category, with public and internal keybindings separated
---@return NativeKeybindingsResult
function NativeKeybindings.GetByCategory()
    local keybindings = NativeKeybindings.GetAll()

    ---@param kbList NativeKeybinding[]
    ---@return table<string, NativeKeybinding[]>
    local function groupByCategory(kbList)
        ---@type table<string, NativeKeybinding[]>
        local byCategory = {}
        for _, kb in ipairs(kbList) do
            local category = kb.CategoryName
                or Ext.Loca.GetTranslatedString("hf3ff49ff1f6745f3baab4ed65795b61a300b")
                or "Uncategorized"
            if not byCategory[category] then byCategory[category] = {} end
            table.insert(byCategory[category], kb)
        end
        return byCategory
    end

    local result = {
        Public = groupByCategory(keybindings.Public or {}),
        Internal = groupByCategory(keybindings.Internal or {}),
    }

    --- Filter out empty categories
    ---@param categories table<string, NativeKeybinding[]>
    ---@return table<string, NativeKeybinding[]>
    local function filterEmptyCategories(categories)
        ---@type table<string, NativeKeybinding[]>
        local filtered = {}
        for category, bindings in pairs(categories) do
            if #bindings > 0 then filtered[category] = bindings end
        end
        return filtered
    end

    return {
        Public = filterEmptyCategories(result.Public),
        Internal = filterEmptyCategories(result.Internal),
    }
end

--- Get keybindings filtered by device type, with public and internal keybindings separated
---@param deviceType string|nil The device type to filter by ("Keyboard", "Mouse", "Controller", "Unassigned", or "Unknown").
---@return {Public: NativeKeybinding[], Internal: NativeKeybinding[]}
function NativeKeybindings.GetByDeviceType(deviceType)
    local allKeybindings = NativeKeybindings.GetAll()
    local result = {
        Public = {},
        Internal = {},
    }

    ---@param binding NativeKeybindingBinding
    ---@param targetType string
    ---@return boolean
    local function matchesDeviceType(binding, targetType)
        local bindingType = binding.InputType
        return bindingType == targetType or (targetType == "Unassigned" and bindingType == "Unknown")
    end

    -- Process all keybindings
    for _, kb in ipairs(allKeybindings.Public) do
        local filtered = {
            CategoryName = kb.CategoryName,
            EventName = kb.EventName,
            Description = kb.Description,
            Type = kb.Type,
            Bindings = {},
        }

        for _, binding in ipairs(kb.Bindings) do
            if not deviceType or matchesDeviceType(binding, deviceType) then
                table.insert(filtered.Bindings, binding)
            end
        end

        if #filtered.Bindings > 0 then table.insert(result.Public, filtered) end
    end

    for _, kb in ipairs(allKeybindings.Internal) do
        local filtered = {
            CategoryName = kb.CategoryName,
            EventName = kb.EventName,
            Description = kb.Description,
            Type = kb.Type,
            Bindings = {},
        }

        for _, binding in ipairs(kb.Bindings) do
            if not deviceType or matchesDeviceType(binding, deviceType) then
                table.insert(filtered.Bindings, binding)
            end
        end

        if #filtered.Bindings > 0 then table.insert(result.Internal, filtered) end
    end

    return result
end

return NativeKeybindings
