local tree = Ext.Require("Shared/DynamicSettings/ValueTree.lua")
local storage = Ext.Require("Shared/DynamicSettings/Services/StorageManager.lua")
local LooseJson = {}
local MAX_BYTES = 1024 * 1024
local EXTENSION = ".json"
local BYTE_LBRACE, BYTE_RBRACE = string.byte("{"), string.byte("}")
local BYTE_LBRACKET, BYTE_RBRACKET = string.byte("["), string.byte("]")
local UNQUOTE_START = 2
local UNQUOTE_END = -2
local MIN_NORMALIZED_LENGTH = 3
local MCM_PROFILES_PREFIX = "bg3mcm/profiles/"
local UUID_PATTERN = "%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x"
local CATEGORY_ORDER = {
    configs = 1,
    presets = 2,
    other = 3,
    dumps = 4,
}
local NOISE_SEGMENTS = {
    backups = true,
    caches = true,
    dumps = true,
    _dumps = true,
    probes = true,
    logs = true,
    temp = true,
    tmp = true,
    [".vscode"] = true,
}
local DUMP_PREFIXES = {
    "^template%-name%-to%-uuid%-",
    "^old_dialogue_",
    "^dialogue_",
    "^object%-entity",
    "^character%-entity",
    "^item%-entity",
    "^food%-entity",
    "^container%-entity",
    "^racelookup",
    "^recovery_",
}
local DUMP_TOKENS = {
    "backup",
    "dump",
    "cache",
    "debug",
    "trace",
    "probe",
    "parity",
    "snapshot",
    "diagnostic",
    "abridged",
    "report",
    "coverage",
    "mutation",
}
local CONFIG_TOKENS = {
    "config",
    "settings",
    "options",
    "params",
    "prefs",
    "preferences",
}
local PRESET_TOKENS = {
    "preset",
    "profile",
    "loadout",
    "blueprint",
}
---@type { file: string, source: string, data: table }?
local activeCache

---@alias LooseJsonCategory "configs"|"presets"|"other"|"dumps"

---@param name string
---@return string
local function normalizeName(name)
    return (name:lower():gsub("[%s_%-]+", ""))
end

---@param text string
---@param tokens string[]
---@return boolean
local function hasAnyToken(text, tokens)
    for _, token in ipairs(tokens) do
        if text:find(token, 1, true) then return true end
    end
    return false
end

---@param path string
---@return boolean
local function isNoisePath(path)
    for segment in path:lower():gmatch("[^/]+") do
        if NOISE_SEGMENTS[segment] then return true end
    end
    return false
end

---@param relPath string
---@return LooseJsonCategory
function LooseJson.ClassifyPath(relPath)
    local normalized = relPath:gsub("\\", "/")
    if isNoisePath(normalized) then return "dumps" end
    local tail = normalized:match("([^/]+)$") or normalized
    ---@cast tail string
    local basename = tail:lower()
    for _, pattern in ipairs(DUMP_PREFIXES) do
        if basename:find(pattern) then return "dumps" end
    end
    if hasAnyToken(basename, DUMP_TOKENS) then return "dumps" end
    if hasAnyToken(basename, CONFIG_TOKENS) then return "configs" end
    if hasAnyToken(basename, PRESET_TOKENS) then return "presets" end
    return "other"
end

---@param files string[]
local function sortFilesByPriority(files)
    table.sort(files, function(a, b)
        local rankA = CATEGORY_ORDER[LooseJson.ClassifyPath(a)]
        local rankB = CATEGORY_ORDER[LooseJson.ClassifyPath(b)]
        if rankA ~= rankB then return rankA < rankB end
        return a:lower() < b:lower()
    end)
end

---@param map table<string, string|false>
---@param key string
---@param uuid string
local function registerUnique(map, key, uuid)
    if #key < MIN_NORMALIZED_LENGTH then return end
    if map[key] == nil then
        map[key] = uuid
    elseif map[key] ~= uuid then
        map[key] = false
    end
end

---@class LooseJsonModIndex
---@field byExactDir table<string, string>
---@field byNormDir table<string, string|false>
---@field byNormName table<string, string|false>
---@field byUUID table<string, string>

---@return LooseJsonModIndex
local function buildModIndex()
    ---@type LooseJsonModIndex
    local index = { byExactDir = {}, byNormDir = {}, byNormName = {}, byUUID = {} }
    for _, uuid in ipairs(Ext.Mod.GetLoadOrder()) do
        local mod = Ext.Mod.GetMod(uuid)
        if mod and mod.Info then
            index.byUUID[uuid:lower()] = uuid
            local dir = mod.Info.Directory
            if dir and dir ~= "" then
                index.byExactDir[dir:lower()] = uuid
                registerUnique(index.byNormDir, normalizeName(dir), uuid)
            end
            local name = mod.Info.Name
            if name and name ~= "" then registerUnique(index.byNormName, normalizeName(name), uuid) end
        end
    end
    return index
end

---@param index LooseJsonModIndex
---@param key string
---@return string?
local function matchModKey(index, key)
    local lower = key:lower()
    if index.byExactDir[lower] then return index.byExactDir[lower] end
    local norm = normalizeName(key)
    local byDir = index.byNormDir[norm]
    if type(byDir) == "string" then return byDir end
    local byName = index.byNormName[norm]
    if type(byName) == "string" then return byName end
    local embeddedUUID = lower:match(UUID_PATTERN)
    if embeddedUUID and index.byUUID[embeddedUUID] then return index.byUUID[embeddedUUID] end
    return nil
end

---@param relPath string
---@return boolean
local function isMCMSettingsPath(relPath)
    local lower = relPath:lower()
    return lower:sub(1, #MCM_PROFILES_PREFIX) == MCM_PROFILES_PREFIX or lower:find("^bg3mcm_[^/]+/profiles/") ~= nil
end

---@param source string
---@param start integer
---@param stop integer
---@return string
local function decodeKey(source, start, stop)
    local token = source:sub(start, stop)
    if token:find("\\", 1, true) then
        return Ext.Json.Parse(token) --[[@as string]]
    end
    return token:sub(UNQUOTE_START, UNQUOTE_END)
end

function LooseJson.ClearCache()
    activeCache = nil
end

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

---@param indices table<integer, integer?>
---@param depth integer
---@param matched integer
---@param path ValueKey[]
---@return integer
local function advanceArrayIndex(indices, depth, matched, path)
    if not indices[depth] then return matched end
    indices[depth] = indices[depth] + 1
    if depth == matched + 1 and indices[depth] == path[depth] then return depth end
    return matched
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
        local b = source:byte(start)
        if b == BYTE_RBRACE or b == BYTE_RBRACKET then
            pos = start + 1
            depth = depth - 1
            matched = math.min(matched, depth - 1)
        elseif b == BYTE_LBRACE or b == BYTE_LBRACKET then
            pos = start + 1
            matched = advanceArrayIndex(indices, depth, matched, path)
            depth = depth + 1
            indices[depth] = nil
            if b == BYTE_LBRACKET then indices[depth] = 0 end
        else
            local stop = tokenEnd(source, start)
            pos = stop + 1
            if source:match("^%s*:", pos) then
                if depth == matched + 1 and decodeKey(source, start, stop) == path[depth] then matched = depth end
            else
                matched = advanceArrayIndex(indices, depth, matched, path)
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
    if not text then return nil end
    if #text > MAX_BYTES then
        MCMWarn(0, "Skipping oversized JSON configuration (%d bytes): %s", #text, path)
        return nil
    end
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
    if directory == "" or storage.Excluded(uuid) then return files end
    -- A missing or unreadable mod folder can cause FindFiles to throw.
    local ok, paths = pcall(Ext.IO.FindFiles, directory, "*.json", nil, true, false)
    if not ok or type(paths) ~= "table" then return files end
    for _, name in ipairs(paths) do
        local normalized = name:gsub("\\", "/")
        if
            normalized:lower():sub(-#EXTENSION) == EXTENSION
            and not normalized:find("..", 1, true)
            and not isMCMSettingsPath(directory .. "/" .. normalized)
        then
            files[#files + 1] = normalized
        end
    end
    sortFilesByPriority(files)
    return files
end

---@class LooseJsonDiscovery
---@field matched table<string, string[]>
---@field unmatched table<LooseJsonCategory, string[]>

---@param result LooseJsonDiscovery
---@param index LooseJsonModIndex
---@param raw string
local function collectDiscoveredFile(result, index, raw)
    local relPath = raw:gsub("\\", "/"):gsub("^/+", "")
    if relPath:lower():sub(-#EXTENSION) ~= EXTENSION or relPath:find("..", 1, true) then return end
    if isMCMSettingsPath(relPath) then return end
    local topDir = relPath:match("^([^/]+)/")
    local lookupKey = topDir or relPath:sub(1, -#EXTENSION - 1)
    local uuid = matchModKey(index, lookupKey)
    if uuid then
        if storage.Excluded(uuid) then return end
        local list = result.matched[uuid]
        if not list then
            list = {}
            result.matched[uuid] = list
        end
        list[#list + 1] = relPath
        return
    end
    local bucket = result.unmatched[LooseJson.ClassifyPath(relPath)]
    bucket[#bucket + 1] = relPath
end

---@return LooseJsonDiscovery
function LooseJson.Discover()
    ---@type LooseJsonDiscovery
    local result = {
        matched = {},
        unmatched = { configs = {}, presets = {}, other = {}, dumps = {} },
    }
    local index = buildModIndex()
    -- Script Extender root scan can fail if the directory is inaccessible.
    local ok, paths = pcall(Ext.IO.FindFiles, "", "*.json", nil, true, false)
    if not ok or type(paths) ~= "table" then return result end
    for _, raw in ipairs(paths) do
        collectDiscoveredFile(result, index, raw)
    end
    for _, list in pairs(result.matched) do
        sortFilesByPriority(list)
    end
    for _, bucket in pairs(result.unmatched) do
        sortFilesByPriority(bucket)
    end
    return result
end

---@param file string
---@param source string
---@param updated string
---@return string?
local function saveAndVerify(file, source, updated)
    if Ext.IO.LoadFile(file) ~= source then return "changed" end
    if not Ext.IO.SaveFile(file, updated) then return "writeFailed" end
    local actual = Ext.IO.LoadFile(file)
    if actual ~= updated then
        if actual and updated:sub(1, #actual) == actual then Ext.IO.SaveFile(file, source) end
        return "writeFailed"
    end
end

---@param file string
---@param source string
---@param node table<ValueKey, any>
---@param request ValueRequest
---@return string?
---@return string?
local function write(file, source, node, request)
    ---@type ValueKey?, ValueScalar?
    local key, value = request.key, request.value
    if node[key] ~= request.expected then return "changed" end
    if value == nil or not tree.ValidEdit(node[key], value) then return "invalid" end
    local path = { table.unpack(request.path) }
    path[#path + 1] = key
    local updated = LooseJson.Patch(source, path, value)
    if not updated or #updated > MAX_BYTES then return "invalid" end
    -- Guard against malformed JSON produced by an unexpected token layout.
    local ok, parsed = pcall(Ext.Json.Parse, updated)
    if not ok or tree.At(parsed, path) ~= value then return "invalid" end
    local saveError = saveAndVerify(file, source, updated)
    if saveError then return saveError end
    ---@cast key ValueKey
    ---@cast value ValueScalar
    node[key] = value
    return nil, updated
end

---@param uuid string?
---@param file string
---@param request ValueRequest
---@return ValuePage|{saved:boolean}|{error:string}
function LooseJson.Request(uuid, file, request)
    if uuid and storage.Excluded(uuid) then return { error = "excluded" } end
    local isWrite = request.key ~= nil
    ---@type table?, string?
    local data, source
    if not isWrite and not request.refresh and activeCache and activeCache.file == file then
        data, source = activeCache.data, activeCache.source
    else
        data, source = read(file)
        if data and source then
            activeCache = { file = file, source = source, data = data }
        elseif activeCache and activeCache.file == file then
            activeCache = nil
        end
    end
    if not data or not source then return { error = "unavailable" } end
    ---@type table|nil
    local node = tree.At(data, request.path)
    if type(node) ~= "table" then return { error = "changed" } end
    if isWrite then
        local issue, updated = write(file, source, node, request)
        if issue then
            activeCache = nil
            return { error = issue }
        end
        if updated then activeCache = { file = file, source = updated, data = data } end
        return { saved = true }
    end
    return tree.Page(node, request.page)
end

return LooseJson
