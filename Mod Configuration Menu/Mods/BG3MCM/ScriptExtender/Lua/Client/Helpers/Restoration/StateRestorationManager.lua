--------------------------------------------
-- Central coordinator for UI state restoration services
-- Manages initialization and provides shared helpers for restoration services
--------------------------------------------

---@class StateRestorationManager
---@field isInitialized boolean Whether the manager has been initialized
---@field services table<string, any> Table of registered restoration services
---@field CheckModExists fun(pageId: string|nil): boolean
---@field RegisterService fun(self: StateRestorationManager, name: string, service: table)
---@field InitializeServices fun(self: StateRestorationManager)
StateRestorationManager = {
    isInitialized = false,
    services = {},
}

-- Check if a page exists (mod or special page)
function StateRestorationManager.CheckModExists(pageId)
    if not pageId or pageId == "" then return false end

    -- Check special pages first
    if pageId == ClientGlobals.MCM_HOTKEYS then return true end
    if pageId == ClientGlobals.MCM_PROFILES then
        local dualPane = DualPane --[[@as DualPaneController|nil]]
        return dualPane ~= nil and dualPane.rightPane ~= nil and dualPane.rightPane:GetModGroup(pageId) ~= nil
    end

    -- Then check for actual mods
    ---@type table<string, ModSettings>|nil
    local mods = nil
    if MCMClientState then mods = MCMClientState.mods end
    if mods and mods[pageId] then return true end

    return false
end

-- Register a restoration service with the manager
---@param name string Service identifier
---@param service table The service object
function StateRestorationManager:RegisterService(name, service)
    if self.services[name] then
        MCMDebug(1, "StateRestorationManager: Service already registered: %s", name)
        return
    end

    self.services[name] = service
    MCMDebug(2, "StateRestorationManager: Registered service: %s", name)
end

-- Initialize or re-apply all registered restoration services
function StateRestorationManager:InitializeServices()
    for name, service in pairs(self.services) do
        if service.Initialize then
            MCMDebug(2, "StateRestorationManager: Initializing service: %s", name)
            service:Initialize(self)
        end
    end

    self.isInitialized = true
end

return StateRestorationManager
