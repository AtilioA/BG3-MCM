---@class SetSettingValueRequest
---@field settingId? string
---@field value? unknown
---@field modUUID? string

---@class ResetSettingValueRequest
---@field settingId? string
---@field modUUID? string

---@class SetEnumChoicesRequest
---@field settingId? string
---@field choices string[]
---@field choicesHandles? string[]
---@field modUUID? string

---@class ProfileNameRequest
---@field profileName? string

---@class WindowSoundEventPayload
---@field playSound? boolean
---@field userId? integer

---@class RelayToClientsRequest
---@field channel? string
---@field payload? unknown

---@class EmitOnServerRequest
---@field eventName? string
---@field eventData? unknown

---@class EnsureModVarRegisteredRequest
---@field varName? string
---@field moduleUUID? string
---@field storageConfig? table

EHandlers = {}

EHandlers.SFX_OPEN_MCM_WINDOW = "7151f51c-cc6c-723c-8dbd-ec3daa634b45"
EHandlers.SFX_CLOSE_MCM_WINDOW = "1b54367f-364a-5cb2-d151-052822622d0c"

local ModVarAdapter = Ext.Require("Shared/DynamicSettings/Adapters/ModVarAdapter.lua")
local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")

---@type boolean
local hasIssuedSessionWarnings = false
local NPAKM_WARNING_DELAY_TICKS = 4

local function warnAboutNPAKM()
    if LoadOrderHealthCheck.ShouldWarnAboutNPAKM() then
        local host = Osi.GetHostCharacter()
        if host then
            local message = Ext.Loca.GetTranslatedString("h41e2dbf1773848eca2001fde456cca4d0156")
            MCMWarn(0, message)
            Osi.OpenMessageBox(host, message)
        end
    end
end

function EHandlers.IssueSessionWarningsOnce()
    if hasIssuedSessionWarnings then return end
    hasIssuedSessionWarnings = true
    ModEventManager.IssueDeprecationWarning()
    VCTimer:OnTicks(NPAKM_WARNING_DELAY_TICKS, warnAboutNPAKM)
end

--- Handle client request for configs
--- Uses ChunkedNet to send large response back to client
---@param _data table Request data (contains userID)
---@param userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnClientRequestConfigs(_data, userID)
    MCMDebug(2, "Received MCM settings request from user: %s", userID)

    if not MCMAPI.mods or next(MCMAPI.mods) == nil or not MCMAPI.profiles or next(MCMAPI.profiles) == nil then
        MCMServer.LoadAndSendSettings()
        return { success = true, message = "Loading configurations..." }
    else
        MCMServer:LoadAndSendSettingsToUser(userID)
        return { success = true, message = "Configurations sent to requesting user" }
    end
end

--- Handle client request to set a setting value
---@param data SetSettingValueRequest Request data with settingId, value, modUUID
---@param _userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnClientRequestSetSettingValue(data, _userID)
    local settingId = data.settingId
    local value = data.value
    local modUUID = data.modUUID

    if not settingId or not modUUID then
        return { success = false, error = "Missing required fields: settingId and modUUID" }
    end

    if type(value) == "table" then
        MCMDebug(2, "Will set %s to %s for mod %s", settingId, value, modUUID)
    else
        MCMDebug(1, "Will set %s to %s for mod %s", settingId, value, modUUID)
    end

    local result = MCMServer:SetSettingValue(settingId, value, modUUID)

    if not result then return { success = false, error = "Setting value was rejected" } end

    return { success = true, data = { settingId = settingId, value = value, modUUID = modUUID } }
end

--- Handle client request to reset a setting value
---@param data ResetSettingValueRequest Request data with settingId, modUUID
---@param _userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnClientRequestResetSettingValue(data, _userID)
    local settingId = data.settingId
    local modUUID = data.modUUID

    if not settingId then return { success = false, error = "Missing required field: settingId" } end

    MCMDebug(1, "Will reset %s for mod %s", settingId, modUUID)

    MCMServer:ResetSettingValue(settingId, modUUID)

    return { success = true, data = { settingId = settingId, modUUID = modUUID } }
end

--- Handle client request to update enum choices.
---@param data SetEnumChoicesRequest Request data with settingId, choices, modUUID, choicesHandles
---@param userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnClientRequestSetEnumChoices(data, userID)
    local settingId = data.settingId
    local choices = data.choices
    local choicesHandles = data.choicesHandles
    local modUUID = data.modUUID

    if not settingId or not modUUID then
        return { success = false, error = "Missing required fields: settingId and modUUID" }
    end

    local success = MCMAPI:SetEnumChoices(settingId, choices, choicesHandles, modUUID, true)
    if not success then return { success = false, error = "MCMAPI rejected runtime enum choices update" } end

    return {
        success = true,
        data = {
            settingId = settingId,
            choices = choices,
            modUUID = modUUID,
            userID = userID,
        },
    }
end

-- function EHandlers.OnClientRequestProfiles(_)
--     MCMDebug(1, "Received profiles request")
--     MCMServer:SendProfiles()
-- end

--- Handle client request to set active profile
---@param data ProfileNameRequest Request data with profileName
---@param _userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnClientRequestSetProfile(data, _userID)
    local profileName = data.profileName

    if not profileName then return { success = false, error = "Missing required field: profileName" } end

    MCMDebug(1, "Will set profile to %s", profileName)

    local result = MCMServer:SetProfile(profileName)

    return { success = result, data = { profileName = profileName } }
end

--- Handle client request to create a new profile
---@param data ProfileNameRequest Request data with profileName
---@param _userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnClientRequestCreateProfile(data, _userID)
    local profileName = data.profileName

    if not profileName then return { success = false, error = "Missing required field: profileName" } end

    MCMDebug(1, "Will create profile %s", profileName)

    local result = MCMServer:CreateProfile(profileName)

    return { success = result, data = { profileName = profileName } }
end

--- Handle client request to delete a profile
---@param data ProfileNameRequest Request data with profileName
---@param _userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnClientRequestDeleteProfile(data, _userID)
    local profileName = data.profileName

    if not profileName then return { success = false, error = "Missing required field: profileName" } end

    MCMDebug(1, "Will delete profile %s", profileName)

    local result = MCMServer:DeleteProfile(profileName)

    return { success = result, data = { profileName = profileName } }
end

--- Handle user opened window event (via mod event, not net channel)
---@param data WindowSoundEventPayload Event data with playSound flag
function EHandlers.OnUserOpenedWindow(data)
    if not data then
        MCMWarn(0, "Failed to parse payload data")
        return
    end

    if data.playSound and data.userId then MCMUtils:PlaySound(data.userId, EHandlers.SFX_OPEN_MCM_WINDOW) end
end

--- Handle user closed window event (via mod event, not net channel)
---@param data WindowSoundEventPayload Event data with playSound flag
function EHandlers.OnUserClosedWindow(data)
    if not data then
        MCMWarn(0, "Failed to parse payload data")
        return
    end

    if data.playSound and data.userId then MCMUtils:PlaySound(data.userId, EHandlers.SFX_CLOSE_MCM_WINDOW) end
end

---@param userCharacter string
local function showTroubleshootingNotification(userCharacter)
    Osi.OpenMessageBox(userCharacter, Ext.Loca.GetTranslatedString("h62488e121c3345bf81777731789205cd2154"))
end

---@param userId integer The user ID that spammed the MCM button
---@param MCMModVars { Notifications: table<string, table<string, boolean>> } The current mod variables table
---@return boolean shown Whether the troubleshooting notification was shown
local function updateNotificationStatus(userId, MCMModVars)
    -- TODO: Also check mcm_params file (implement this later on)
    MCMModVars.Notifications = MCMModVars.Notifications or {}
    MCMModVars.Notifications["MCM_CLIENT_SHOW_TROUBLESHOOTING_NOTIFICATION"] = MCMModVars.Notifications["MCM_CLIENT_SHOW_TROUBLESHOOTING_NOTIFICATION"]
        or {}
    if not MCMModVars.Notifications["MCM_CLIENT_SHOW_TROUBLESHOOTING_NOTIFICATION"][tostring(userId)] then
        MCMModVars.Notifications["MCM_CLIENT_SHOW_TROUBLESHOOTING_NOTIFICATION"][tostring(userId)] = true
        MCMUtils.SyncModVars(ModuleUUID)
        return true
    end
    return false
end

--- Handle user spamming MCM button
---@param _data table Request data
---@param userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnUserSpamMCMButton(_data, userID)
    MCMDebug(1, "User is spamming MCM button; showing troubleshooting notification")

    ---@type string|nil
    local userCharacter = MCMUtils.GetUserCharacter(userID)
    if userCharacter then
        local MCMModVars = Ext.Vars.GetModVariables(ModuleUUID)
        if updateNotificationStatus(userID, MCMModVars) then showTroubleshootingNotification(userCharacter) end
        return { success = true }
    else
        MCMDebug(1, "Failed to show notification - userCharacter is nil")
        return { success = false, error = "User character not found" }
    end
end

--- Handle relay to clients (cross-context messaging)
---@param data RelayToClientsRequest Request data with channel and payload
---@param _userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnRelayToClients(data, _userID)
    if not data or not data.channel then return { success = false, error = "Invalid relay data: missing channel" } end

    if data.payload == nil then data.payload = {} end

    -- Keep deprecated relay compatibility by forwarding raw NetMessages.
    Ext.Net.BroadcastMessage(data.channel, Ext.Json.Stringify(data.payload))
    return { success = true }
end

--- Handle emit on server (cross-context event emission)
---@param data EmitOnServerRequest Request data with eventName and eventData
---@param userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnEmitOnServer(data, userID)
    if not data or not data.eventName then
        return { success = false, error = "Invalid emit data: missing eventName" }
    end

    ---@type string
    local eventName = data.eventName
    local eventData = data.eventData

    MCMDebug(2, "Emitting event %s on server as well.", eventName)

    if not Ext.ModEvents["BG3MCM"][eventName] then
        local errorMessage = "Event '" .. eventName .. "' not registered"
        MCMWarn(0, "Failed to emit event: %s", errorMessage)
        return { success = false, error = errorMessage }
    end

    -- Server listeners need the sender, for example to play window sounds for that user.
    if type(eventData) == "table" then eventData.userId = userID end
    Ext.ModEvents["BG3MCM"][eventName]:Throw(eventData)

    return { success = true }
end

--- Handle synchronization of ModVar registration
---@param data EnsureModVarRegisteredRequest Request data with varName, moduleUUID, storageConfig
---@param _userID integer The user ID of the requesting client
---@return table Response with success status
function EHandlers.OnEnsureModVarRegistered(data, _userID)
    local varName = data.varName
    local moduleUUID = data.moduleUUID
    local storageConfig = data.storageConfig

    if not varName or not moduleUUID then return { success = false, error = "Missing varName or moduleUUID" } end

    ModVarAdapter:EnsureRegistered(varName, moduleUUID, storageConfig, true)

    return { success = true }
end

--- Handle storage value sync request from a client.
---@param data table
---@param userID integer
---@return table
function EHandlers.OnClientSetStoreValue(data, userID)
    return StorageSyncService:HandleClientSet(data, userID)
end

--- Handle storage bootstrap request from a client.
---@param data table
---@param userID integer
---@return table
function EHandlers.OnClientRequestStoreBootstrap(data, userID)
    return StorageSyncService:HandleBootstrapRequest(data, userID)
end

return EHandlers
