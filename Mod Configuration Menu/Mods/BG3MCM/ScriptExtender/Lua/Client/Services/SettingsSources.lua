local storage = Ext.Require("Shared/DynamicSettings/Services/StorageManager.lua")
local json = Ext.Require("Client/Services/LooseJson.lua")

---@alias ValueReply ValuePage|{error:string}
---@class SettingsDocument
---@field uuid string
---@field name string
---@field files? string[]
---@field saved string
---@field request fun(data:ValueRequest, receive:fun(reply:ValueReply))

---@alias DiscoveryCallback fun(mods:table<string,boolean|string[]>, issue?:string)
---@class SettingsSource
---@field label string
---@field filter string
---@field refresh? string
---@field saved string
---@field discover fun(receive:DiscoveryCallback)
---@field request fun(data:ModVarRequest, receive:fun(reply:ValueReply))

local Sources = {}
local FILTER_MODS = "hf2b13977g8bc9g4438g830cg594afb794fa2"
local FILTER_LIST = "h7c3a9d51g2f4bg4e8ag9d16g3b5f2a8c6d70"
local REFRESH_LIST = "h6f2c8d14gb7a3g4e9cg8d52g1c4f7a0e3b86"

---@param data table
---@param receive fun(reply:table)
local function serverRequest(data, receive)
    local channel = NetChannels.MCM_MODVAR_BROWSER
    -- Serialization can fail before a request reaches the server.
    local ok = pcall(channel.RequestToServer, channel, data, receive)
    if not ok then receive({ error = "unavailable" }) end
end

---@type SettingsSource
Sources.Server = {
    label = "h9a453c7bgfc3cg402fg88b5g9cde5c747f83",
    filter = FILTER_MODS,
    saved = "hf914b876gf227g4954g8d9bgd6a195cf238a",
    ---@param receive DiscoveryCallback
    discover = function(receive)
        ---@param reply {mods?:table<string,boolean>, error?:string}
        local function discovered(reply)
            receive(reply.mods or {}, reply.error)
        end
        serverRequest({ discover = true }, discovered)
    end,
    request = serverRequest,
}

---@type SettingsSource
Sources.Client = {
    label = "h966d81f4g4068g4b92g84c6g1b27dcd42b35",
    filter = FILTER_MODS,
    saved = "h76accec1gb697g46f7g881fg5639b1e1db28",
    ---@param receive DiscoveryCallback
    discover = function(receive)
        receive(storage.Discover())
    end,
    ---@param data ModVarRequest
    ---@param receive fun(reply:ValueReply)
    request = function(data, receive)
        receive(storage.Request(data))
    end,
}

---@type SettingsSource
Sources.Json = {
    label = "hfd7e44aeg29aag477agb8e9g2d3ba6b7baa9",
    filter = FILTER_LIST,
    refresh = REFRESH_LIST,
    saved = "ha35bec7fg2501g48c9g9eacg2f7c62010ec3",
    ---@param receive DiscoveryCallback
    discover = function(receive)
        ---@type table<string, boolean|string[]>
        local mods = {}
        for _, uuid in ipairs(Ext.Mod.GetLoadOrder()) do
            local mod = Ext.Mod.GetMod(uuid)
            if mod and mod.Info and mod.Info.Directory then
                ---@type string[]
                local files = json.Files(uuid, mod.Info.Directory)
                if #files > 0 then mods[uuid] = files end
            end
        end
        receive(mods)
    end,
    ---@param data ModVarRequest
    ---@param receive fun(reply:ValueReply)
    request = function(data, receive)
        -- A file can change between discovery and editing.
        local ok, reply = pcall(json.Request, data.uuid, assert(data.file), data)
        if ok then
            receive(reply)
        else
            receive({ error = "unavailable" })
        end
    end,
}

---@param source SettingsSource
---@param mods table<string,boolean|string[]>
---@return SettingsDocument[]
function Sources.Documents(source, mods)
    ---@type SettingsDocument[]
    local documents = {}
    for uuid, found in pairs(mods) do
        local mod = Ext.Mod.GetMod(uuid)
        if mod and mod.Info then
            ---@type string[]?
            local files
            if type(found) == "table" then files = found end
            local directory = mod.Info.Directory
            documents[#documents + 1] = {
                files = files,
                uuid = uuid,
                name = mod.Info.Name or mod.Info.Directory or uuid,
                saved = source.saved,
                request = function(data, receive)
                    data.uuid = uuid
                    if files then data.file = directory .. "/" .. files[data.index] end
                    ---@cast data ModVarRequest
                    source.request(data, receive)
                end,
            }
        end
    end
    table.sort(documents, function(a, b)
        return a.name:lower() < b.name:lower()
    end)
    return documents
end

return Sources
