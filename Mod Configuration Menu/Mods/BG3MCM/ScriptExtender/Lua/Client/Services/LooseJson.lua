local tree = Ext.Require("Shared/DynamicSettings/ValueTree.lua")
local storage = Ext.Require("Shared/DynamicSettings/Services/StorageManager.lua")
local LooseJson = {}
local MAX_BYTES = 1024 * 1024
local EXTENSION = ".json"

--- A parsed Lua table loses nulls and the distinction between [] and {}.
--- Locate the edited scalar in the validated source so every other byte survives.
---@param source string
---@param start integer
---@return integer
local function tokenEnd(source, start)
    local first = source:sub(start, start)
    if first == '"' then
        local i = start + 1
        while true do
            i = assert(source:find('["\\]', i))
            if source:sub(i, i) == '"' then return i end
            i = i + 2
        end
    end
    if first:find("[%[%]{}]") then return start end
    return (source:find("[%s,%]}]", start) or (#source + 1)) - 1
end

---@param source string
---@param path ValueKey[]
---@param value ValueScalar
---@return string?
function LooseJson.Patch(source, path, value)
    local pos = 1
    ---@type integer
    local depth = 0
    ---@type integer
    local matched = 0
    ---@type table<integer, integer?>
    local indices = {}
    ---@type string?
    local replacement
    while true do
        local start = source:find("[^%s,:]", pos)
        if not start then break end
        local stop = tokenEnd(source, start)
        local token = source:sub(start, stop)
        pos = stop + 1
        if token == "}" or token == "]" then
            depth = depth - 1
            matched = math.min(matched, depth - 1)
        elseif source:match("^%s*:", pos) then
            if depth == matched + 1 then
                local key = Ext.Json.Parse(token) --[[@as string]]
                if key == path[depth] then matched = depth end
            end
        else
            if indices[depth] then
                indices[depth] = indices[depth] + 1
                if depth == matched + 1 and indices[depth] == path[depth] then matched = depth end
            end
            if token == "{" or token == "[" then
                depth = depth + 1
                indices[depth] = nil
                if token == "[" then indices[depth] = 0 end
            else
                if depth == matched and depth == #path then
                    assert(not replacement, "Duplicate JSON key")
                    replacement = source:sub(1, start - 1) .. Ext.Json.Stringify(value) .. source:sub(pos)
                end
                matched = math.min(matched, depth - 1)
            end
        end
    end
    return replacement
end

---@param path string
---@return table?
---@return string?
local function read(path)
    local text = Ext.IO.LoadFile(path)
    if not text or #text > MAX_BYTES then return nil end
    -- Individual files may be malformed or exceed the parser's nesting limit.
    local ok, data = pcall(Ext.Json.Parse, text)
    if ok and type(data) == "table" then return data, text end
    MCMWarn(0, "Skipping invalid JSON configuration: %s", path)
    return nil
end

---@param uuid string
---@param directory string
---@return string[]
function LooseJson.Files(uuid, directory)
    ---@type string[]
    local files = {}
    if uuid == ModuleUUID or directory == "" or storage.Excluded(uuid) then return files end
    local paths = Ext.IO.FindFiles("Script Extender/" .. directory, "*.json", nil, true, false)
    for _, name in ipairs(paths) do
        if name:lower():sub(-#EXTENSION) == EXTENSION and not name:find("..", 1, true) then
            local data = read(directory .. "/" .. name)
            if data then files[#files + 1] = name end
        end
    end
    table.sort(files)
    return files
end

---@param file string
---@param source string
---@param node table<ValueKey, any>
---@param request ValueRequest
---@return string?
local function write(file, source, node, request)
    ---@type ValueKey?, ValueScalar?
    local key, value = request.key, request.value
    if node[key] ~= request.expected then return "changed" end
    if value == nil or not tree.ValidEdit(node[key], value) then return "invalid" end
    local path = { table.unpack(request.path) }
    path[#path + 1] = key
    local updated = LooseJson.Patch(source, path, value)
    if not updated or #updated > MAX_BYTES or tree.At(Ext.Json.Parse(updated), path) ~= value then return "invalid" end
    if Ext.IO.LoadFile(file) ~= source then return "changed" end
    if not Ext.IO.SaveFile(file, updated) then return "writeFailed" end
    local actual = Ext.IO.LoadFile(file)
    if actual ~= updated then
        if actual and updated:sub(1, #actual) == actual then Ext.IO.SaveFile(file, source) end
        return "writeFailed"
    end
    ---@cast key ValueKey
    ---@cast value ValueScalar
    node[key] = value
end

---@param uuid string
---@param file string
---@param request ValueRequest
---@return ValuePage|{error:string}
function LooseJson.Request(uuid, file, request)
    if storage.Excluded(uuid) then return { error = "excluded" } end
    local data, source = read(file)
    if not data or not source then return { error = "unavailable" } end
    ---@type table|nil
    local node = tree.At(data, request.path)
    if type(node) ~= "table" then return { error = "changed" } end
    if request.key ~= nil then
        local issue = write(file, source, node, request)
        if issue then return { error = issue } end
    end
    return tree.Page(node, request.page)
end

return LooseJson
