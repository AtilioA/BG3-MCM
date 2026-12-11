SubscribedEvents = {}

local netEventsRegistry = CommandRegistry:new()
local modEventRegistry = CommandRegistry:new()
local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")

--- Net message handler for when the (IMGUI) client requests the MCM settings to be loaded
netEventsRegistry:register("MCM_Client_Request_Configs", NetCommand:new(EHandlers.OnClientRequestConfigs))

netEventsRegistry:register("MCM_Relay_To_Clients", NetCommand:new(EHandlers.OnRelayToClients))
netEventsRegistry:register("MCM_Emit_On_Server", NetCommand:new(EHandlers.OnEmitOnServer))
netEventsRegistry:register("MCM_Ensure_ModVar_Registered", NetCommand:new(EHandlers.OnEnsureModVarRegistered))
netEventsRegistry:register("MCM_Client_Set_Store_Value", NetCommand:new(EHandlers.OnClientSetStoreValue))
netEventsRegistry:register(
    "MCM_Client_Request_Store_Bootstrap",
    NetCommand:new(EHandlers.OnClientRequestStoreBootstrap)
)

--- Net message handlers for when the (IMGUI) client opens or closes the MCM window
modEventRegistry:register(EventChannels.MCM_WINDOW_OPENED, EHandlers.OnUserOpenedWindow)
modEventRegistry:register(EventChannels.MCM_WINDOW_CLOSED, EHandlers.OnUserClosedWindow)

--- Net message handler for when the user spams the MCM button (the window is probably not open)
netEventsRegistry:register(
    "MCM_Client_Show_Troubleshooting_Notification",
    NetCommand:new(EHandlers.OnUserSpamMCMButton)
)

--- Authorized NetCommand interface (inherits from NetCommand, check if user can edit settings etc)
--- Net message handler for when the (IMGUI) client requests a setting to be set
netEventsRegistry:register(
    "MCM_Client_Request_Set_Setting_Value",
    AuthorizedNetCommand:new(EHandlers.OnClientRequestSetSettingValue)
)
netEventsRegistry:register(
    "MCM_Client_Request_Reset_Setting_Value",
    AuthorizedNetCommand:new(EHandlers.OnClientRequestResetSettingValue)
)
netEventsRegistry:register(
    "MCM_Client_Request_Set_Enum_Choices",
    AuthorizedNetCommand:new(EHandlers.OnClientRequestSetEnumChoices)
)

--- Net message handler for when the (IMGUI) client requests profiles data
-- registry:register("MCM_Client_Request_Profiles", AuthorizedCommand:new(EHandlers.OnClientRequestProfiles))

--- Net message handler for when the (IMGUI) client requests a profile to be set
netEventsRegistry:register(
    "MCM_Client_Request_Set_Profile",
    AuthorizedNetCommand:new(EHandlers.OnClientRequestSetProfile)
)

--- Net message handler for when the (IMGUI) client requests a profile to be created
netEventsRegistry:register(
    "MCM_Client_Request_Create_Profile",
    AuthorizedNetCommand:new(EHandlers.OnClientRequestCreateProfile)
)

--- Net message handler for when the (IMGUI) client requests a profile to be deleted
netEventsRegistry:register(
    "MCM_Client_Request_Delete_Profile",
    AuthorizedNetCommand:new(EHandlers.OnClientRequestDeleteProfile)
)

-- Wire up NetChannel request handlers using the registry
-- This replaces the old Ext.RegisterNetListener pattern
local function wireRequestHandlers()
    -- Map request/reply channel objects to their registry keys
    -- These channels expect a response from the server
    local requestReplyChannels = {
        [NetChannels.MCM_CLIENT_REQUEST_CONFIGS] = "MCM_Client_Request_Configs",
        [NetChannels.MCM_CLIENT_REQUEST_SET_SETTING_VALUE] = "MCM_Client_Request_Set_Setting_Value",
        [NetChannels.MCM_CLIENT_REQUEST_RESET_SETTING_VALUE] = "MCM_Client_Request_Reset_Setting_Value",
        [NetChannels.MCM_CLIENT_REQUEST_SET_ENUM_CHOICES] = "MCM_Client_Request_Set_Enum_Choices",
        [NetChannels.MCM_CLIENT_REQUEST_SET_PROFILE] = "MCM_Client_Request_Set_Profile",
        [NetChannels.MCM_CLIENT_REQUEST_CREATE_PROFILE] = "MCM_Client_Request_Create_Profile",
        [NetChannels.MCM_CLIENT_REQUEST_DELETE_PROFILE] = "MCM_Client_Request_Delete_Profile",
    }

    -- Map fire-and-forget channel objects to their registry keys
    -- These channels do not expect a response (cross-context event emission)
    local fireAndForgetChannels = {
        [NetChannels.MCM_RELAY_TO_CLIENTS] = "MCM_Relay_To_Clients",
        [NetChannels.MCM_EMIT_ON_SERVER] = "MCM_Emit_On_Server",
        [NetChannels.MCM_CLIENT_SHOW_TROUBLESHOOTING_NOTIFICATION] = "MCM_Client_Show_Troubleshooting_Notification",
        [NetChannels.MCM_ENSURE_MODVAR_REGISTERED] = "MCM_Ensure_ModVar_Registered",
        [NetChannels.MCM_CLIENT_SET_STORE_VALUE] = "MCM_Client_Set_Store_Value",
        [NetChannels.MCM_CLIENT_REQUEST_STORE_BOOTSTRAP] = "MCM_Client_Request_Store_Bootstrap",
    }

    -- Wire up request/reply handlers
    for channel, registryKey in pairs(requestReplyChannels) do
        ---@cast channel NetChannel
        ---@type NetCommand|nil
        local command = netEventsRegistry.commands[registryKey] --[[@as NetCommand|nil]]
        if command then
            channel:SetRequestHandler(function(data, peerId)
                -- Expects a command to throw; the handler logs the error.
                local ok, result = xpcall(function()
                    ---@type integer
                    local userID = MCMUtils.PeerToUserID(peerId)
                    return command:execute(data, userID)
                end, function(err)
                    local message = tostring(err)
                    if type(err) == "table" and err.message then message = tostring(err.message) end
                    MCMError(0, "NetChannel handler error for %s: %s", registryKey, message)
                    return message
                end)

                if not ok then return { success = false, error = tostring(result) } end

                -- Ensure response has standard structure
                if type(result) == "table" and result.success ~= nil then
                    return result
                else
                    return { success = true, data = result }
                end
            end)
        end
    end

    -- Wire up fire-and-forget handlers
    for channel, registryKey in pairs(fireAndForgetChannels) do
        ---@cast channel NetChannel
        ---@type NetCommand|nil
        local command = netEventsRegistry.commands[registryKey] --[[@as NetCommand|nil]]
        if command then
            channel:SetHandler(function(data, peerId)
                ---@type integer
                local userID = MCMUtils.PeerToUserID(peerId)
                command:execute(data, userID)
            end)
        end
    end
end

---@param registry CommandRegistry Handlers keyed by mod event name
local function registerModEventListeners(registry)
    for eventName, handler in pairs(registry.commands) do
        ---@cast handler function
        ModEventManager:Subscribe(eventName, handler)
    end
end

-- Subscribe to events
function SubscribedEvents.SubscribeToEvents()
    -- When resetting Lua states
    -- Ext.Events.ResetCompleted:Subscribe(EHandlers.OnReset)

    ---@param userID integer
    ---@param userName string
    ---@param userProfileID string
    Ext.Osiris.RegisterListener("UserConnected", 3, "after", function(userID, userName, userProfileID)
        ---@cast userID integer
        MCMDebug(1, "UserConnected: %s %s %s", userID, userName, userProfileID)
        MCMServer:LoadAndSendSettingsToUser(userID)
        StorageSyncService:SendBootstrapToUser(userID)
        EHandlers.IssueSessionWarningsOnce()
    end)

    MCMAPI.ConfigsLoaded:Subscribe(function(ConfigsLoaded)
        if not ConfigsLoaded then return end
        MCMPrinter:UpdateLogLevels()
    end)

    wireRequestHandlers()
    registerModEventListeners(modEventRegistry)
end

return SubscribedEvents
