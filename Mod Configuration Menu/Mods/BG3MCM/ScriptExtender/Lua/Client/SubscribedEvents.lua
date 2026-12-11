---@type boolean
local _hasReceivedServerConfigs = false
---@type boolean|nil
local _hasRequestedStoreBootstrap = nil

local ModVarAdapter = Ext.Require("Shared/DynamicSettings/Adapters/ModVarAdapter.lua")
local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")

local function resetServerConfigsState()
    _hasReceivedServerConfigs = false
end

local function invalidateStoreBootstrapState()
    _hasRequestedStoreBootstrap = nil
end

local function requestStoreBootstrapIfNeeded()
    if _hasRequestedStoreBootstrap then return end

    if MCMProxy.IsMainMenu() then return end

    _hasRequestedStoreBootstrap = true
    NetChannels.MCM_CLIENT_REQUEST_STORE_BOOTSTRAP:SendToServer({})
end

local function handleCloseMCMKey()
    IMGUIAPI:CloseMCMWindow(true)
end

---@param e EclLuaControllerButtonEventParams
local function handleControllerInput(e)
    -- NOTE: Hardcoded close MCM key
    if e.Event == KeybindingsRegistry.EVENT_KEY_DOWN and e.Pressed then
        -- Handle Start button for menu navigation
        if e.Button == "Start" then
            handleCloseMCMKey()
            return
        end

        -- If MCM window is open, let the GamepadInputHandler handle most inputs
        if IMGUIAPI:IsMCMWindowOpen() then
            -- Allow Back, LeftShoulder, and RightShoulder to be handled by GamepadInputHandler
            if e.Button == "Back" or e.Button == "LeftShoulder" or e.Button == "RightShoulder" then return end

            -- For other buttons, prevent default action to avoid interfering with MCM UI
            e:PreventAction()
        end

        return
    end
end

--- SECTION: Ext events
Ext.Events.GameStateChanged:Subscribe(function(e)
    if e.ToState == Ext.Enums.ClientGameState["Menu"] then
        -- Reload local settings when returning from a server session where MCMAPI.mods may have host values.
        if _hasReceivedServerConfigs then MCMAPI._configsLoaded = false end
        resetServerConfigsState()
        invalidateStoreBootstrapState()
        Noesis.ListenForMCMButtons()
        InitClientMCM()
    end

    if e.ToState == Ext.Enums.ClientGameState["Running"] then
        Noesis.ListenForMCMButtons()
        InitClientMCM()
        requestStoreBootstrapIfNeeded()
    end
end)

Ext.Events.ControllerButtonInput:Subscribe(handleControllerInput)

-- Ext.Events.MouseButtonInput:Subscribe(function(e)
--     _D(e)
--     if e.Pressed then
--         _D(e)
--         -- Handle mouse button input here
--         -- Example: Check which button was pressed and its position
--         if e.Button == 1 then -- Left mouse button
--             print("Left mouse button pressed at: (" .. e.X .. ", " .. e.Y .. ")")
--         elseif e.Button == 2 then -- Right mouse button
--             print("Right mouse button pressed at: (" .. e.X .. ", " .. e.Y .. ")")
--         end
--     end
-- end)

-- -- Handle controller axis input
-- Ext.Events.ControllerAxisInput:Subscribe(function(e)

--     -- _D(e)
--     -- Handle controller axis input here
--     -- print("Controller axis " .. e.Axis .. " moved with value: " .. e.Value)
-- end)

-- -- Handle controller button input
-- Ext.Events.ControllerButtonInput:Subscribe(function(e)
--     -- e:PreventAction()
--     -- e:StopPropagation()
--     -- _D(e)
--     -- if e.Pressed then
--         -- print("Controller button " .. e.Button .. " pressed.")
--     -- end
-- end)

-- Common handler for configs payloads
-- REFACTOR: consolidate with InitClientMCM
---@param mods table<string, ModSettings> Mod configs keyed by mod UUID
---@param _profiles table<string, any> Saved profiles keyed by profile name
local function onConfigsReceived(mods, _profiles)
    if _hasReceivedServerConfigs then
        MCMDebug(1, "Received duplicate MCM config payload; skipping redundant client initialization")
        return
    end

    _hasReceivedServerConfigs = true

    if not MCMAPI._configsLoaded then MCMAPI:LoadConfigs() end
    MCMClientState:LoadMods(mods)
end

---@param payload unknown
---@param errorMessage string|nil
---@return table|nil
local function parseTablePayload(payload, errorMessage)
    if type(payload) == "table" then return payload end

    if type(payload) == "string" then
        -- Expects Ext.Json.Parse to throw on malformed JSON; the caller then reports errorMessage.
        local ok, data = pcall(Ext.Json.Parse, payload)
        if ok and type(data) == "table" then return data end
    end

    if errorMessage then MCMWarn(0, errorMessage) end

    return nil
end

---@param payload unknown
local function onStoreSyncPayload(payload)
    local data = parseTablePayload(payload, "Failed to parse storage sync payload")
    if not data then return end

    StorageSyncService:HandleServerSyncPayload(data)
end

---@param payload unknown
local function onStoreBootstrapPayload(payload)
    local data = parseTablePayload(payload, "Failed to parse store bootstrap payload")
    if not data then return end

    StorageSyncService:HandleBootstrapPayload(data)
end

-- Register generic chunked listeners once and a handler
if ChunkedNet and ChunkedNet.Client and ChunkedNet.Client.RegisterNetListeners then
    ChunkedNet.Client.RegisterNetListeners()
    ChunkedNet.Client.RegisterHandler(NetChannels.MCM_SERVER_SEND_CONFIGS_TO_CLIENT, function(payload)
        local data = parseTablePayload(payload, "Failed to parse chunked configs payload")
        if not data then return end
        onConfigsReceived(data.mods, data.profiles)
    end)

    ChunkedNet.Client.RegisterHandler(NetChannels.MCM_SERVER_SEND_STORE_BOOTSTRAP, function(payload)
        onStoreBootstrapPayload(payload)
    end)

    ChunkedNet.Client.RegisterHandler(NetChannels.MCM_SERVER_SYNC_STORE_VALUE, function(payload)
        onStoreSyncPayload(payload)
    end)
end

Ext.Events.ResetCompleted:Subscribe(function()
    resetServerConfigsState()
    invalidateStoreBootstrapState()
    Noesis.ListenForMCMButtons()
    InitClientMCM()
    requestStoreBootstrapIfNeeded()
end)

-- Handle direct (non-chunked) config messages
NetChannels.MCM_SERVER_SEND_CONFIGS_TO_CLIENT:SetHandler(function(payload)
    local data = parseTablePayload(payload, "Failed to parse configs payload - invalid data")
    if not data then return end
    onConfigsReceived(data.mods, data.profiles)
end)

NetChannels.MCM_SERVER_SYNC_STORE_VALUE:SetHandler(function(payload)
    onStoreSyncPayload(payload)
end)

NetChannels.MCM_SERVER_SEND_STORE_BOOTSTRAP:SetHandler(function(payload)
    onStoreBootstrapPayload(payload)
end)

---@param data table|nil
local function forwardRelayToServer(data)
    if not data or not data.channel then
        MCMWarn(0, "Invalid relay data received")
        return
    end

    if data.payload == nil then data.payload = {} end

    Ext.Net.PostMessageToServer(data.channel, Ext.Json.Stringify(data.payload))
end

NetChannels.MCM_RELAY_TO_SERVERS:SetHandler(function(data)
    forwardRelayToServer(data)
end)

NetChannels.MCM_EMIT_ON_CLIENTS:SetHandler(function(data)
    ---@cast data { eventName: string, eventData: any }
    if not data or not data.eventName then
        MCMWarn(0, "Invalid emit data received - missing eventName")
        return
    end

    local eventName = data.eventName
    local eventData = data.eventData

    MCMDebug(1, "Emitting event %s on clients as well.", eventName)

    if Ext.ModEvents["BG3MCM"] and Ext.ModEvents["BG3MCM"][eventName] then
        Ext.ModEvents["BG3MCM"][eventName]:Throw(eventData)
    else
        MCMWarn(0, "Event '%s' not registered", eventName)
    end
end)

NetChannels.MCM_ENSURE_MODVAR_REGISTERED:SetHandler(function(data)
    if not data or not data.varName or not data.moduleUUID then return end

    ModVarAdapter:EnsureRegistered(data.varName, data.moduleUUID, data.storageConfig, true)
end)

ModEventManager:Subscribe(EventChannels.MCM_INTERNAL_SETTING_SAVED, function(payload)
    ---@cast payload { modUUID: string, settingId: string, value: any, oldValue?: any, error?: boolean }
    local modUUID = payload.modUUID
    local settingId = payload.settingId
    local value = payload.value

    if payload.error then
        if payload.oldValue == nil then
            MCMWarn(
                0,
                "Cannot roll back setting '%s' for mod '%s': no authoritative value was provided.",
                settingId,
                modUUID
            )
            return
        end
        value = payload.oldValue
        MCMDebug(1, "Rolling back rejected setting '%s' for mod '%s'.", settingId, modUUID)
    end

    MCMRendering.SetClientStateValue(settingId, value, modUUID)
    KeybindingsRegistry.ApplyBindingValue(modUUID, settingId, value)

    IMGUIAPI:UpdateMCMWindowValues(settingId, value, modUUID)
end)

--- SECTION: Mod events
ModEventManager:Subscribe(EventChannels.MCM_SETTING_RESET, function(data)
    ---@cast data { modUUID: string, settingId: string, defaultValue: any }
    local modUUID = data.modUUID
    local settingId = data.settingId
    local defaultValue = data.defaultValue

    -- Update the displayed value for the setting
    IMGUIAPI:UpdateSettingUIValue(settingId, defaultValue, modUUID)
    -- MCMRendering.SetClientStateValue(settingId, defaultValue, modUUID)
end)

ModEventManager:Subscribe(EventChannels.MCM_SETTING_SAVED, function(data)
    ---@cast data { modUUID: string, settingId: string, value: any }
    MCMDebug(1, "Firing MCM_SETTING_SAVED on client")
    local modUUID = data.modUUID
    local settingId = data.settingId
    local value = data.value

    IMGUIAPI:UpdateSettingUIValue(settingId, value, modUUID)

    -- REVIEW: Might not be needeed anymore
    MCMRendering.SetClientStateValue(settingId, value, modUUID)

    IMGUIAPI:UpdateMCMWindowValues(settingId, value, modUUID)
end)

ModEventManager:Subscribe(EventChannels.MCM_ENUM_CHOICES_UPDATED, function(data)
    ---@cast data { modUUID: string, settingId: string, value: any, choices?: any, choicesHandles?: any }
    local modUUID = data.modUUID
    local settingId = data.settingId
    local choices = data.choices or {}
    local value = data.value

    -- In multiplayer, the client blueprint hasn't been updated yet; apply choices here.
    -- In main menu, MCMAPI:SetEnumChoices already applied them on the same context.
    if not MCMProxy.IsMainMenu() then
        local success = MCMAPI:ApplyEnumChoices(settingId, choices, data.choicesHandles, modUUID)
        if not success then return end
    end

    IMGUIAPI:UpdateEnumSettingChoices(settingId, value, modUUID)
end)

ModEventManager:Subscribe(EventChannels.MCM_MOD_TAB_ADDED, function(data)
    ---@cast data { modUUID: string, tabName?: string, tabCallback: function, skipDisclaimer?: boolean }
    local modUUID = data.modUUID
    local tabName = data.tabName
    local tabCallback = data.tabCallback
    local skipDisclaimer = data.skipDisclaimer

    -- Update the MCMRendering to include the new tab
    IMGUIAPI:InsertModMenuTab(modUUID, tabName, tabCallback, skipDisclaimer)
end)

ModEventManager:Subscribe(EventChannels.MCM_PROFILE_ACTIVATED, function(data)
    ---@cast data { newSettings: table<string, ModSettings> }
    local newSettings = data.newSettings
    if type(newSettings) ~= "table" then return end

    for modUUID, modSettings in pairs(newSettings) do
        for settingId, settingValue in pairs(modSettings.settingsValues or {}) do
            MCMRendering.SetClientStateValue(settingId, settingValue, modUUID)
            KeybindingsRegistry.ApplyBindingValue(modUUID, settingId, settingValue)
            IMGUIAPI:UpdateSettingUIValue(settingId, settingValue, modUUID)
        end
    end

    if newSettings[ModuleUUID] then
        MCMRendering.ApplyFontSettings()
        MCMRendering.ApplyWindowOpacity()
    end
end)

MCMAPI.ConfigsLoaded:Subscribe(function(ConfigsLoaded)
    if not ConfigsLoaded then return end

    -- Use settings' values as soon as they are available, and before UI rendering
    InitHandles.UpdateDynamicMCMWindowHandles()

    MCMPrinter:UpdateLogLevels()
end)

-- if Ext.Debug.IsDeveloperMode() then
--     InitClientMCM()
-- end
