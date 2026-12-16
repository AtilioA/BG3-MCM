ModEventManager = {}

local deprecatedEventNameMap = {
    MCM_Setting_Saved = "MCM_Saved_Setting",
    MCM_Setting_Reset = "MCM_Setting_Reset",
    MCM_All_Mod_Settings_Reset = "MCM_Reset_All_Mod_Settings",
    MCM_Profile_Created = "MCM_Created_Profile",
    MCM_Profile_Activated = "MCM_Set_Profile",
    MCM_Profile_Deleted = "MCM_Deleted_Profile",
    MCM_Mod_Tab_Added = "MCM_Mod_Tab_Added",
    MCM_Mod_Tab_Activated = "MCM_Mod_Tab_Activated",
    MCM_Mod_Subtab_Activated = "MCM_Mod_Subtab_Activated",
    MCM_Window_Ready = "MCM_Window_Ready",
    MCM_Window_Opened = "MCM_User_Opened_Window",
    MCM_Window_Closed = "MCM_User_Closed_Window",
}

--- Send a legacy net message to the appropriate context.
---@param channel string
---@param payload table|nil
---@return boolean sent Whether the message was sent
local function postLegacyNetMessageToServerAndClients(channel, payload)
    if type(channel) ~= "string" then
        MCMWarn(0, "Cannot send legacy net message with non-string channel")
        return false
    end

    if payload == nil then payload = {} end

    -- Expects Ext.Json.Stringify to throw on a payload it cannot serialize; the warning below reports it.
    local okPayload, payloadJson = pcall(Ext.Json.Stringify, payload)
    if not okPayload then
        MCMWarn(0, "Failed to serialize legacy payload for channel '%s'", channel)
        return false
    end

    if Ext.IsServer() then
        Ext.Net.BroadcastMessage(channel, payloadJson)
        return true
    elseif Ext.IsClient() and not MCMProxy.IsMainMenu() then
        Ext.Net.PostMessageToServer(channel, payloadJson)
        return true
    end

    return false
end

--- Emits a mod event with the given data in the given event name. If bothContexts is true, the event will be emitted in both contexts.
--- @param eventName string The name of the event
--- @param eventData table The data to pass with the event
--- @param bothContexts? boolean Whether to emit the event in both contexts. Default is true.
local function emitModEvent(eventName, eventData, bothContexts)
    --- Relay a mod event emission to the other context.
    ---@param relayEventName string
    ---@param relayEventData table
    local function relayModEventEmissionToOtherContext(relayEventName, relayEventData)
        -- Expects a net broadcast or post to throw; the handler logs it and the event is not relayed.
        xpcall(function()
            if Ext.IsServer() then
                NetChannels.MCM_EMIT_ON_CLIENTS:Broadcast({
                    eventName = relayEventName,
                    eventData = relayEventData,
                })
            elseif Ext.IsClient() and not MCMProxy.IsMainMenu() then
                NetChannels.MCM_EMIT_ON_SERVER:SendToServer({
                    eventName = relayEventName,
                    eventData = relayEventData,
                })
            end
        end, function(err)
            MCMWarn(0, "Error while emitting mod event: %s", err)
        end)
    end

    if not ModEventManager:IsEventRegistered(eventName) then
        MCMWarn(0, "Event '%s' is not registered.", eventName)
        MCMWarn(0, Ext.DumpExport(Ext.ModEvents["BG3MCM"]))
        return
    end

    if MCMPrinter.LogLevels.debug and MCMPrinter.DebugLevel >= 1 then
        -- Expects Ext.DumpExport to throw on unusual event data; the warning below reports it.
        local success, payloadDump = pcall(Ext.DumpExport, eventData)
        if success then
            MCMDebug(1, "Emitting mod event: %s with data: %s", eventName, payloadDump)
        else
            MCMWarn(0, "Failed to format mod event '%s' for debug output: %s", eventName, payloadDump)
        end
    end

    Ext.ModEvents["BG3MCM"][eventName]:Throw(eventData)

    if bothContexts == true then relayModEventEmissionToOtherContext(eventName, eventData) end
end

--- Kept for backwards compatibility with old mods using deprecated NetMessage API
--- Uses legacy NetMessage for public API compatibility only
local function broadcastDeprecatedNetMessage(eventName, eventData)
    --- Normalize legacy net event data, filling in modUUID/modGUID aliases.
    ---@param netData table<string, any>|nil
    ---@return table<string, any>
    local function prepareNetData(netData)
        if not netData or table.isEmpty(netData) then netData = {} end

        if not netData.modUUID then netData.modUUID = netData.modGUID end

        if not netData.modGUID then netData.modGUID = netData.modUUID end

        return netData
    end

    ---
    local preparedNetData = prepareNetData(eventData)
    local deprecatedEventName = deprecatedEventNameMap[eventName] or eventName

    if Ext.IsServer() then
        MCMDeprecation(2, "Broadcasting deprecated net message: %s", deprecatedEventName)
        postLegacyNetMessageToServerAndClients(deprecatedEventName, preparedNetData)
    elseif not MCMProxy.IsMainMenu() then
        MCMDeprecation(2, "Posting deprecated net message to server: %s", deprecatedEventName)
        postLegacyNetMessageToServerAndClients(deprecatedEventName, preparedNetData)
    end
end

--- Warn mods that still use deprecated net listeners as mod events.
function ModEventManager.IssueDeprecationWarning()
    -- Gets all the deprecated net listeners (e.g.: MCM_Saved_Setting) and their source files
    ---@return table<string, { source: string, line: integer }[]> listeners The mods using net listeners as mod events and the listeners' locations in the source files
    local function getDeprecatedNetListeners()
        ---@type table<string, { source: string, line: integer }[]>
        local listeners = {}
        local deprecatedChannels = {
            -- Hardcoded because old mods will still use these even if I change in Channels.lua
            "MCM_Saved_Setting",
            "MCM_Setting_Updated",
            "MCM_Setting_Reset",
            "MCM_Reset_All_Mod_Settings",
            "MCM_Server_Created_Profile",
            "MCM_Server_Set_Profile",
            "MCM_Server_Deleted_Profile",
            "MCM_Mod_Tab_Added",
            "MCM_Window_Ready",
            "MCM_User_Opened_Window",
            "MCM_User_Closed_Window",
            "MCM_Mod_Tab_Activated",
            "MCM_Mod_Subtab_Activated",
        }

        for _, channel in ipairs(deprecatedChannels) do
            -- Thanks Norbyte for the industry secret
            for _i, listenerFunction in ipairs(Ext._Internal.EventManager.NetListeners[channel] or {}) do
                local listenerInfo = assert(debug.getinfo(listenerFunction))

                local source = listenerInfo.source
                -- First directory is the mod directory
                local modDir = source:match("([^/]+)/")
                if not modDir then return listeners end
                ---@type { source: string, line: integer }[]|nil
                local modListeners = listeners[modDir]
                if not modListeners then
                    modListeners = {}
                    listeners[modDir] = modListeners
                end

                table.insert(modListeners, {
                    source = source,
                    line = listenerInfo.linedefined,
                })
            end
        end
        return listeners
    end

    --- Check whether mod data has the info fields needed for a warning.
    ---@param modData any
    ---@return any
    local function isValidModData(modData)
        return modData and modData.Info and modData.Info.Author and modData.Info.Name and modData.Info.Directory
    end

    --- Build the deprecation warning message for a mod.
    ---@param modInfo ModuleInfo
    ---@param usages { source: string, line: integer }[]
    ---@return string
    local function createWarningMessage(modInfo, usages)
        local usageMessages = {}
        for _, usage in ipairs(usages) do
            table.insert(usageMessages, string.format("source: %s | line: %d", usage.source, usage.line))
        end
        return string.format(
            "%s, please update the code for %s in the following files:\n%s\n",
            modInfo.Author,
            modInfo.Name,
            table.concat(usageMessages, ",\n")
        )
    end

    --- Warn each mod that uses deprecated net listeners.
    ---@param deprecatedNetListeners table<string, { source: string, line: integer }[]|nil>
    local function handleDeprecatedNetListeners(deprecatedNetListeners)
        if table.isEmpty(deprecatedNetListeners) then return end

        local loadOrder = Ext.Mod.GetLoadOrder()
        if not loadOrder then return end

        local header =
            "Deprecated net message usage detected to simulate mod events. SE v18 introduced Mod Events for this purpose.\n"
        local footer =
            "See https://wiki.bg3.community/Tutorials/Mod-Frameworks/mod-configuration-menu#listening-to-mcm-events for more information.\n"
        local warningMessages = {}

        for _, modUUID in ipairs(loadOrder) do
            local modData = Ext.Mod.GetMod(modUUID)
            if not modData or not isValidModData(modData) then return end

            local modInfo = modData.Info
            local modDir = modInfo.Directory
            local usages = deprecatedNetListeners[modDir]
            if usages then table.insert(warningMessages, createWarningMessage(modInfo, usages)) end
        end

        if #warningMessages > 0 and MCMPrinter:IsEnabled("deprecation", 0) then
            MCMDeprecation(0, "%s%s%s", header, table.concat(warningMessages, "\n"), footer)
        end
    end

    handleDeprecatedNetListeners(getDeprecatedNetListeners())
end

--- Send a legacy net message to the other context and clients (deprecated API compatibility)
---@param channel string
---@param payload table|any
---@return boolean sent
function ModEventManager:BroadcastLegacyNetMessage(channel, payload)
    return postLegacyNetMessageToServerAndClients(channel, payload)
end

--- Subscribe to a mod event
---@param eventName string The name of the event
---@param callback function The callback function to handle the event
---@return integer subIndex The subscription index
function ModEventManager:Subscribe(eventName, callback)
    if not eventName or not callback then
        MCMWarn(0, "eventName and callback cannot be nil")
        error("eventName and callback cannot be nil")
    end
    if not Ext.ModEvents["BG3MCM"] or not Ext.ModEvents["BG3MCM"][eventName] then
        MCMWarn(0, "Event '%s' is not registered.", eventName)
        error("Event '" .. eventName .. "' is not registered.")
    end

    MCMDebug(1, "Subscribing to mod event: %s", eventName)
    ---@type integer
    local subIndex = Ext.ModEvents["BG3MCM"][eventName]:Subscribe(callback)
    return subIndex
end

--- Unsubscribe from a mod event
---@param eventName string The name of the event
---@param subscriptionIndex integer The subscription index returned by Subscribe
function ModEventManager:Unsubscribe(eventName, subscriptionIndex)
    if not eventName or not subscriptionIndex then
        MCMWarn(0, "eventName and subscriptionIndex cannot be nil")
        error("eventName and subscriptionIndex cannot be nil")
    end
    if not Ext.ModEvents["BG3MCM"] or not Ext.ModEvents["BG3MCM"][eventName] then
        MCMWarn(0, "Event '%s' is not registered.", eventName)
        error("Event '" .. eventName .. "' is not registered.")
    end

    MCMDebug(1, "Unsubscribing from mod event: %s", eventName)
    Ext.ModEvents["BG3MCM"][eventName]:Unsubscribe(subscriptionIndex)
end

--- Check whether a mod event is registered.
---@param eventName string
---@return table|nil
function ModEventManager:IsEventRegistered(eventName)
    return Ext.ModEvents["BG3MCM"] and Ext.ModEvents["BG3MCM"][eventName]
end

--- Emit a mod event
---@param eventName string The name of the event
---@param eventData table The data to pass with the event
---@param bothContexts? boolean Whether to emit the event in both contexts. Default is true.
function ModEventManager:Emit(eventName, eventData, bothContexts)
    if not eventName then MCMError(0, "eventName cannot be nil when emitting a mod event") end

    emitModEvent(eventName, eventData, bothContexts)
    broadcastDeprecatedNetMessage(eventName, eventData)
end

return ModEventManager
