-- Contains the API methods that will be injected into the MCM table

---@class MCMAPIImplementationsModule
---@field CLIENT_ONLY_METHODS table<string, boolean>
---@field createCoreMethods fun(originalModUUID: string): table<string, any>
---@field createEnumAPI fun(originalModUUID: string): table<string, any>
---@field createKeybindingAPI fun(originalModUUID: string): table<string, any>
---@field createListAPI fun(originalModUUID: string): table<string, any>
---@field createEventButtonAPI fun(originalModUUID: string): table<string, any>
---@field createStoreAPI fun(originalModUUID: string): table<string, any>
---@field addDeprecatedMethods fun(MCMInstance: table<string, any>, modUUID: string)
---@field addClientOnlyMethods fun(MCMInstance: table<string, any>, originalModUUID: string)
---@type MCMAPIImplementationsModule
local MCMAPIImplementations = Ext.Require("Shared/Helpers/MCM/GlobalTable/MCMAPIImplementations.lua")

local MCMAPIMethods = {}

--- Helper function to create a client-only method stub
---@param methodPath string The full path of the method (e.g., 'EventButton.SetDisabled')
---@return function A function that throws an error if called on the server
local function createClientOnlyStub(methodPath)
    return function()
        if Ext.IsServer() then
            error(
                string.format(
                    "MCM API Error: Method '%s' is client-side only and cannot be called from the server context. "
                        .. "Please ensure this method is only called from client-side code.",
                    methodPath
                ),
                2
            )
        end
        return nil
    end
end

--- Inject client-only method stubs into the mod table for server context
---@param modTable table<string, any> The mod table to inject stubs into
---@param _originalModUUID string The UUID of the mod
-- bg3-lint: allow BG3-MOVABLE -- shared injection calls it; only the server needs client-only stubs. FIXME: if its caller runs only on the server, move both to Server/
local function injectClientOnlyStubs(modTable, _originalModUUID)
    if not Ext.IsServer() then return end

    for methodPath, _ in pairs(MCMAPIImplementations.CLIENT_ONLY_METHODS) do
        local parts = {}
        for part in string.gmatch(methodPath, "([^.]+)") do
            table.insert(parts, part)
        end

        ---@type table<string, any>
        local target = modTable.MCM or {}
        for i = 1, #parts - 1 do
            ---@type table<string, any>
            local nextTarget = target[parts[i]] or {}
            target[parts[i]] = nextTarget
            target = nextTarget
        end

        target[parts[#parts]] = createClientOnlyStub(methodPath)
    end
end

--- Create and inject all MCM API methods into a mod's table
---@param originalModUUID string The UUID of the mod that will receive the API methods
---@param modTable? table<string, any> Optional mod table to inject methods into directly
---@return table<string, any> MCMInstance The table containing all API methods
function MCMAPIMethods.createMCMAPIMethods(originalModUUID, modTable)
    ---@type table<string, any>
    local MCMInstance = {}
    if modTable and modTable.MCM then MCMInstance = modTable.MCM end

    -- Initialize sub-tables
    MCMInstance.Enum = MCMInstance.Enum or {}
    MCMInstance.Keybinding = MCMInstance.Keybinding or {}
    MCMInstance.EventButton = MCMInstance.EventButton or {}
    MCMInstance.List = MCMInstance.List or {}

    -- Create and inject core methods
    ---@type table<string, any>
    local coreMethods = MCMAPIImplementations.createCoreMethods(originalModUUID)
    for k, v in pairs(coreMethods) do
        MCMInstance[k] = v
    end

    -- Create and inject API modules
    MCMInstance.Enum = MCMAPIImplementations.createEnumAPI(originalModUUID)
    MCMInstance.Keybinding = MCMAPIImplementations.createKeybindingAPI(originalModUUID)
    MCMInstance.List = MCMAPIImplementations.createListAPI(originalModUUID)
    MCMInstance.EventButton = MCMAPIImplementations.createEventButtonAPI(originalModUUID)
    MCMInstance.Store = MCMAPIImplementations.createStoreAPI(originalModUUID)

    -- Add deprecated methods for backward compatibility
    MCMAPIImplementations.addDeprecatedMethods(MCMInstance, originalModUUID)

    -- Add client-only methods
    MCMAPIImplementations.addClientOnlyMethods(MCMInstance, originalModUUID)

    -- Inject client-only stubs if on server
    injectClientOnlyStubs({ MCM = MCMInstance }, originalModUUID)

    return MCMInstance
end

return MCMAPIMethods
