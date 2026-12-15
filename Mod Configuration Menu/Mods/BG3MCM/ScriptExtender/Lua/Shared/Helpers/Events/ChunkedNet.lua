-- Reusable chunked net messaging utilities for large payloads.
-- Provides one-way server sends, using direct delivery or chunking with client-side reassembly and handler dispatch.

---@class MCMChunkInitPayload
---@field id string
---@field targetChannel string
---@field totalSize integer
---@field chunkSize integer
---@field totalChunks integer

---@class MCMChunkPartPayload
---@field id string
---@field index integer
---@field data string

---@class MCMChunkEndPayload
---@field id string

---@class MCMChunkTransferState
---@field parts table<integer, string>
---@field received integer
---@field targetChannel? string
---@field totalSize? integer
---@field chunkSize? integer
---@field totalChunks? integer

---@alias MCMChunkedHandler fun(payload:string)

---@class MCMChunkedNetClient
---@field _transfers table<string, MCMChunkTransferState>
---@field _handlers table<string, MCMChunkedHandler>
---@field _registered? boolean
---@field RegisterHandler fun(targetChannel: NetChannel, fn: MCMChunkedHandler): boolean
---@field _onInit fun(payload: table)
---@field _onPart fun(payload: table)
---@field _onEnd fun(payload: table)
---@field RegisterNetListeners fun()

---@class ChunkedNet
---@field DIRECT_THRESHOLD_BYTES integer
---@field CHUNK_PAYLOAD_SIZE_BYTES integer
---@field _counter? integer
---@field SendJSONToUser fun(userID: integer, targetChannel: NetChannel, payload: table|string): boolean
---@field SendJSONToAll fun(targetChannel: NetChannel, payload: table|string): boolean
---@field Client MCMChunkedNetClient

---@type ChunkedNet
ChunkedNet = ChunkedNet or {}

-- Conservative thresholds to avoid Script Extender ~1MB cap
ChunkedNet.DIRECT_THRESHOLD_BYTES = 700 * 1024
ChunkedNet.CHUNK_PAYLOAD_SIZE_BYTES = 700 * 1024

local BYTES_PER_KB = 1024
local TRANSFER_ID_RANDOM_MAX = 1000000000000

---Generate a transfer identifier.
---@return string
local function _makeTransferId()
    ChunkedNet._counter = (ChunkedNet._counter or 0) + 1
    -- TODO: use a better random prefix (UUID?)
    return tostring(math.random(TRANSFER_ID_RANDOM_MAX)) .. "-" .. tostring(ChunkedNet._counter)
end

---Convert a payload into a JSON string when needed.
---@param payload table|string
---@param callerName string
---@return string|nil
local function _coerceJSONString(payload, callerName)
    if type(payload) == "string" then return payload end

    -- Expects Ext.Json.Stringify to throw on a payload it cannot serialize; the warning below reports it.
    local success, jsonStr = pcall(Ext.Json.Stringify, payload)
    if not success then
        MCMWarn(0, "%s: failed to serialize payload to JSON: %s", callerName, jsonStr)
        return nil
    end

    return jsonStr
end

---Resolve a NetChannel object to its canonical channel identifier.
---@param channel NetChannel|string|table
---@param callerName string
---@return string|nil
local function _getChannelId(channel, callerName)
    if type(channel) == "string" then
        MCMWarn(
            0,
            "%s: expected NetChannel object from Ext.Net.CreateChannel(), got legacy string '%s'",
            callerName,
            channel
        )
        return nil
    end

    if type(channel) ~= "table" and type(channel) ~= "userdata" then
        MCMWarn(0, "%s: expected NetChannel object, got %s", callerName, type(channel))
        return nil
    end

    ---@type string|nil
    local channelName = channel.Channel
    if not VCString:IsNonEmptyString(channelName) then
        MCMWarn(0, "%s: NetChannel is missing a valid Channel field", callerName)
        return nil
    end

    ---@type string|nil
    local channelModule = channel.Module
    if not VCString:IsNonEmptyString(channelModule) then
        MCMWarn(0, "%s: NetChannel '%s' is missing a valid Module field", callerName, channelName)
    end

    return channelName
end

---Compute total chunk count and log a level-1 debug message in KB.
---@param targetChannelId string
---@param totalSize integer
---@param chunkSize integer
---@param isBroadcast boolean
---@return integer
local function _computeAndLogChunking(targetChannelId, totalSize, chunkSize, isBroadcast)
    local totalChunks = math.ceil(totalSize / chunkSize)
    local totalSizeKB = totalSize / BYTES_PER_KB
    local chunkSizeKB = chunkSize / BYTES_PER_KB

    if isBroadcast then
        MCMDebug(
            1,
            "ChunkedNet: Broadcast payload for '%s' is %.1f KB; chunking into %d parts (chunkSize=%.1f KB).",
            targetChannelId,
            totalSizeKB,
            totalChunks,
            chunkSizeKB
        )
    else
        MCMDebug(
            1,
            "ChunkedNet: Payload for '%s' is %.1f KB; chunking into %d parts (chunkSize=%.1f KB).",
            targetChannelId,
            totalSizeKB,
            totalChunks,
            chunkSizeKB
        )
    end

    return totalChunks
end

---Send a chunked payload to a specific user.
---@param userID integer
---@param targetChannelId string
---@param jsonStr string
---@return boolean
local function _sendChunkedToUser(userID, targetChannelId, jsonStr)
    local id = _makeTransferId()
    local totalSize = #jsonStr
    ---@type integer
    local chunkSize = ChunkedNet.CHUNK_PAYLOAD_SIZE_BYTES
    local totalChunks = _computeAndLogChunking(targetChannelId, totalSize, chunkSize, false)

    -- INIT
    NetChannels.MCM_CHUNK_INIT:SendToClient({
        id = id,
        targetChannel = targetChannelId,
        totalSize = totalSize,
        chunkSize = chunkSize,
        totalChunks = totalChunks,
    }, userID)

    -- PARTS
    local index = 1
    ---@type integer
    local pos = 1
    while pos <= totalSize do
        ---@type integer
        local nextPos = math.min(pos + chunkSize - 1, totalSize)
        local data = string.sub(jsonStr, pos, nextPos)

        NetChannels.MCM_CHUNK_PART:SendToClient({
            id = id,
            index = index,
            data = data,
        }, userID)

        index = index + 1
        pos = nextPos + 1
    end

    NetChannels.MCM_CHUNK_END:SendToClient({ id = id }, userID)
    return true
end

---Broadcast a chunked payload to all clients.
---@param targetChannelId string
---@param jsonStr string
---@return boolean
local function _broadcastChunked(targetChannelId, jsonStr)
    local id = _makeTransferId()
    local totalSize = #jsonStr
    ---@type integer
    local chunkSize = ChunkedNet.CHUNK_PAYLOAD_SIZE_BYTES
    local totalChunks = _computeAndLogChunking(targetChannelId, totalSize, chunkSize, true)

    NetChannels.MCM_CHUNK_INIT:Broadcast({
        id = id,
        targetChannel = targetChannelId,
        totalSize = totalSize,
        chunkSize = chunkSize,
        totalChunks = totalChunks,
    })

    local index = 1
    ---@type integer
    local pos = 1
    while pos <= totalSize do
        ---@type integer
        local nextPos = math.min(pos + chunkSize - 1, totalSize)
        local data = string.sub(jsonStr, pos, nextPos)

        NetChannels.MCM_CHUNK_PART:Broadcast({
            id = id,
            index = index,
            data = data,
        })

        index = index + 1
        pos = nextPos + 1
    end

    NetChannels.MCM_CHUNK_END:Broadcast({ id = id })
    return true
end

---Send a JSON string or table payload to a specific user, chunking if too large.
---@param userID integer
---@param targetChannel NetChannel
---@param payload table|string
---@return boolean
function ChunkedNet.SendJSONToUser(userID, targetChannel, payload)
    if type(userID) ~= "number" then
        MCMWarn(0, "ChunkedNet.SendJSONToUser: expected numeric userID")
        return false
    end

    local channelId = _getChannelId(targetChannel, "ChunkedNet.SendJSONToUser")
    if not channelId then return false end

    local jsonStr = _coerceJSONString(payload, "ChunkedNet.SendJSONToUser")
    if not jsonStr then return false end

    if #jsonStr <= ChunkedNet.DIRECT_THRESHOLD_BYTES then
        targetChannel:SendToClient(jsonStr, userID)
        return true
    end

    return _sendChunkedToUser(userID, channelId, jsonStr)
end

---Broadcast a JSON string or table payload to all clients, chunking if too large.
---@param targetChannel NetChannel
---@param payload table|string
---@return boolean
function ChunkedNet.SendJSONToAll(targetChannel, payload)
    local channelId = _getChannelId(targetChannel, "ChunkedNet.SendJSONToAll")
    if not channelId then return false end

    local jsonStr = _coerceJSONString(payload, "ChunkedNet.SendJSONToAll")
    if not jsonStr then return false end

    if #jsonStr <= ChunkedNet.DIRECT_THRESHOLD_BYTES then
        targetChannel:Broadcast(jsonStr)
        return true
    end

    return _broadcastChunked(channelId, jsonStr)
end

-- Client-side reassembly API
ChunkedNet.Client = ChunkedNet.Client or {}
local Client = ChunkedNet.Client

---@type table<string, MCMChunkTransferState>
Client._transfers = Client._transfers or {}
---@type table<string, MCMChunkedHandler>
Client._handlers = Client._handlers or {}

---Register a handler by its resolved handler id.
---@param handlerId string
---@param fn MCMChunkedHandler
---@param callerName string
---@return boolean
local function _registerHandlerById(handlerId, fn, callerName)
    if not VCString:IsNonEmptyString(handlerId) then
        MCMWarn(0, "%s: handler id must be a non-empty string", callerName)
        return false
    end

    if type(fn) ~= "function" then
        MCMWarn(0, "%s: handler must be a function", callerName)
        return false
    end

    if Client._handlers[handlerId] ~= nil then
        MCMWarn(0, "%s: overwriting existing ChunkedNet handler for '%s'", callerName, handlerId)
    end

    Client._handlers[handlerId] = fn
    return true
end

---Register a handler for a real NetChannel target.
---@param targetChannel NetChannel
---@param fn MCMChunkedHandler
---@return boolean
function Client.RegisterHandler(targetChannel, fn)
    local channelId = _getChannelId(targetChannel, "ChunkedNet.Client.RegisterHandler")
    if not channelId then return false end

    return _registerHandlerById(channelId, fn, "ChunkedNet.Client.RegisterHandler")
end

---Ensure a transfer record exists.
---@param id string
---@return MCMChunkTransferState
local function _ensureTransfer(id)
    Client._transfers[id] = Client._transfers[id] or { parts = {}, received = 0 }
    return Client._transfers[id]
end

---Initialize transfer metadata.
---@param payload table
function Client._onInit(payload)
    if type(payload) ~= "table" then
        MCMWarn(0, "ChunkedNet.Client._onInit: expected table payload")
        return
    end

    if not VCString:IsNonEmptyString(payload.id) then
        MCMWarn(0, "ChunkedNet.Client._onInit: missing transfer id")
        return
    end

    if not VCString:IsNonEmptyString(payload.targetChannel) then
        MCMWarn(0, "ChunkedNet.Client._onInit: missing targetChannel")
        return
    end

    if type(payload.totalChunks) ~= "number" or payload.totalChunks < 1 then
        MCMWarn(0, "ChunkedNet.Client._onInit: invalid totalChunks for transfer '%s'", payload.id)
        return
    end

    local transfer = _ensureTransfer(payload.id)
    transfer.targetChannel = payload.targetChannel
    transfer.totalSize = payload.totalSize
    transfer.chunkSize = payload.chunkSize
    transfer.totalChunks = payload.totalChunks
end

---Store a chunk part.
---@param payload table
function Client._onPart(payload)
    if type(payload) ~= "table" then
        MCMWarn(0, "ChunkedNet.Client._onPart: expected table payload")
        return
    end

    if not VCString:IsNonEmptyString(payload.id) then
        MCMWarn(0, "ChunkedNet.Client._onPart: missing transfer id")
        return
    end

    if type(payload.index) ~= "number" or payload.index < 1 then
        MCMWarn(0, "ChunkedNet.Client._onPart: invalid chunk index for transfer '%s'", payload.id)
        return
    end

    if type(payload.data) ~= "string" then
        MCMWarn(0, "ChunkedNet.Client._onPart: invalid chunk data for transfer '%s'", payload.id)
        return
    end

    local transfer = Client._transfers[payload.id]
    if not transfer then
        MCMWarn(0, "ChunkedNet.Client._onPart: received chunk before init for transfer '%s'", payload.id)
        transfer = _ensureTransfer(payload.id)
    end

    if transfer.parts[payload.index] == nil then
        transfer.parts[payload.index] = payload.data
        transfer.received = transfer.received + 1
    end
end

---Finalize a transfer and dispatch its payload.
---@param id string
---@return boolean
local function _finalize(id)
    local transfer = Client._transfers[id]
    if not transfer then
        MCMWarn(0, "ChunkedNet: received transfer end for unknown id '%s'", id)
        return false
    end

    local invalidTransfer = false
    if not VCString:IsNonEmptyString(transfer.targetChannel) then
        MCMWarn(0, "ChunkedNet: transfer '%s' is missing targetChannel metadata", id)
        invalidTransfer = true
    elseif type(transfer.totalChunks) ~= "number" then
        MCMWarn(0, "ChunkedNet: transfer '%s' ended without totalChunks metadata", id)
        invalidTransfer = true
    elseif transfer.received < transfer.totalChunks then
        MCMWarn(
            0,
            "ChunkedNet: transfer '%s' ended early for '%s' (%d/%d chunks received)",
            id,
            transfer.targetChannel,
            transfer.received,
            transfer.totalChunks
        )
        invalidTransfer = true
    end
    if invalidTransfer then
        Client._transfers[id] = nil
        return false
    end

    local assembled = table.concat(transfer.parts, "")
    if type(transfer.totalSize) == "number" and #assembled ~= transfer.totalSize then
        MCMWarn(
            0,
            "ChunkedNet: transfer '%s' for '%s' assembled to %d bytes; expected %d",
            id,
            transfer.targetChannel,
            #assembled,
            transfer.totalSize
        )
    end

    local targetChannel = transfer.targetChannel
    ---@cast targetChannel string
    ---@type MCMChunkedHandler|nil
    local handler = Client._handlers[targetChannel]
    if not handler then
        MCMWarn(0, "No ChunkedNet handler registered for channel '%s'", transfer.targetChannel)
        Client._transfers[id] = nil
        return false
    end

    -- Expects the channel handler to throw; the error is logged and the transfer is dropped.
    local ok, err = pcall(handler, assembled)
    if not ok then MCMError(0, "ChunkedNet handler error for channel '%s': %s", transfer.targetChannel, err) end

    Client._transfers[id] = nil
    return ok
end

---Finalize a transfer when the END packet arrives.
---@param payload table
function Client._onEnd(payload)
    if type(payload) ~= "table" then
        MCMWarn(0, "ChunkedNet.Client._onEnd: expected table payload")
        return
    end

    if not VCString:IsNonEmptyString(payload.id) then
        MCMWarn(0, "ChunkedNet.Client._onEnd: missing transfer id")
        return
    end

    _finalize(payload.id)
end

---Register the generic chunk listeners once.
function Client.RegisterNetListeners()
    if Client._registered then return end

    Client._registered = true

    NetChannels.MCM_CHUNK_INIT:SetHandler(function(payload)
        Client._onInit(payload)
    end)

    NetChannels.MCM_CHUNK_PART:SetHandler(function(payload)
        Client._onPart(payload)
    end)

    NetChannels.MCM_CHUNK_END:SetHandler(function(payload)
        Client._onEnd(payload)
    end)
end
