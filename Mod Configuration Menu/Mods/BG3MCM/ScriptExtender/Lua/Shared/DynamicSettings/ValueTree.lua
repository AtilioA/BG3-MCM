-- Pages contain only immediate children. Paths keep string keys distinct from array indices.
---@alias ValueKey string|number
---@alias ValueScalar string|number|boolean
---@class ValueRequest
---@field uuid? string
---@field index? integer
---@field file? string
---@field path ValueKey[]
---@field page integer
---@field key? ValueKey
---@field expected? ValueScalar
---@field value? ValueScalar

---@class ValueRow
---@field key ValueKey
---@field kind string
---@field value? ValueScalar
---@field empty? boolean
---@field children? ValueRow[]

---@class ValuePage
---@field rows ValueRow[]
---@field page integer
---@field pages integer
---@field skipped integer

local ValueTree = {}
local PAGE_SIZE = 20
local MAX_TEXT = 2048

--- Keep numeric keys, identifiers and acronyms distinct from ordinary words.
---@param key ValueKey
---@return string
function ValueTree.Label(key)
    if type(key) == "number" then return "[" .. key .. "]" end
    if key == "" or key:match("^%[") or key:find("/", 1, true) then return string.format("%q", key) end
    if key:match("^%x+%-%x+%-%x+%-%x+%-%x+$") then return key end
    local words = key:gsub("[_%s%.%-]+", " "):gsub("(%u)(%u%l)", "%1 %2"):gsub("([%l%d])(%u)", "%1 %2")
    words = words:match("^%s*(.-)%s*$") or key
    if words == "" then return key end
    return (words:gsub("%f[%a]%l", string.upper))
end

---@param value any
---@return boolean
local function supported(value)
    local kind = type(value)
    if kind == "number" then return value > -math.huge and value < math.huge end
    if kind == "string" then return #value <= MAX_TEXT and not value:find("%z") end
    return kind == "boolean" or (kind == "table" and getmetatable(value) == nil)
end

---@param old any
---@param value any
---@return boolean
function ValueTree.ValidEdit(old, value)
    if old == value or type(old) ~= type(value) or type(value) == "table" or not supported(value) then return false end
    if type(old) == "number" and math.type(old) == "integer" then return math.tointeger(value) ~= nil end
    return supported(old)
end

---@param node any
---@param path (string|number)[]
---@param start? integer
---@return any
function ValueTree.At(node, path, start)
    for i = start or 1, #path do
        if type(node) ~= "table" then return nil end
        node = rawget(node, path[i])
    end
    return node
end

---@param a ValueKey
---@param b ValueKey
---@return boolean
local function keyOrder(a, b)
    if type(a) ~= type(b) then return type(a) == "number" end
    return a < b
end

---@param node table<ValueKey, any>
---@return ValueKey[]
---@return integer
local function supportedKeys(node)
    ---@type ValueKey[], integer
    local keys, skipped = {}, 0
    for key, value in next, node do
        if (type(key) == "string" or type(key) == "number") and supported(key) and supported(value) then
            keys[#keys + 1] = key
        else
            skipped = skipped + 1
        end
    end
    table.sort(keys, keyOrder)
    return keys, skipped
end

---@param node table<ValueKey, any>
---@param keys ValueKey[]
---@return boolean
local function hasNestedTable(node, keys)
    for _, childKey in ipairs(keys) do
        if type(node[childKey]) == "table" then return true end
    end
    return false
end

--- Tables without nested tables render inline; empty tables stay disabled.
---@param key ValueKey
---@param value table<ValueKey, any>
---@return ValueRow row
---@return integer skipped
local function tableRow(key, value)
    local row = { key = key, kind = "table" }
    local childKeys, childSkipped = supportedKeys(value)
    if #childKeys == 0 then
        row.empty = true
        return row, childSkipped
    end
    if hasNestedTable(value, childKeys) then return row, 0 end
    ---@type ValueRow[]
    local children = {}
    for j, childKey in ipairs(childKeys) do
        local childValue = value[childKey]
        children[j] = { key = childKey, kind = type(childValue), value = childValue }
    end
    row.children = children
    return row, childSkipped
end

---@param node table<ValueKey, any>
---@param page integer
---@return ValuePage
function ValueTree.Page(node, page)
    local keys, skipped = supportedKeys(node)
    local pages = math.max(1, math.ceil(#keys / PAGE_SIZE))
    page = math.max(1, math.min(page, pages))
    ---@type ValueRow[]
    local rows = {}
    for i = (page - 1) * PAGE_SIZE + 1, math.min(page * PAGE_SIZE, #keys) do
        local key = keys[i]
        local value = node[key]
        if type(value) == "table" then
            ---@type ValueRow, integer
            local row, childSkipped = tableRow(key, value)
            skipped = skipped + childSkipped
            rows[#rows + 1] = row
        else
            rows[#rows + 1] = { key = key, kind = type(value), value = value }
        end
    end
    return { rows = rows, page = page, pages = pages, skipped = skipped }
end

--- Replace an existing leaf only. Copy its ancestors so a refused write leaves the live tree intact.
---@param roots table
---@param path (string|number)[]
---@param expected any
---@param value any
---@return StorageValue
function ValueTree.Replace(roots, path, expected, value)
    local old = ValueTree.At(roots, path)
    if #path == 0 or old ~= expected or not ValueTree.ValidEdit(old, value) then return nil end
    if type(old) == "number" then
        if math.type(old) == "integer" then
            value = math.tointeger(value)
        else
            ---@cast value number
            value = value + 0.0
        end
    end
    if #path == 1 then return value end
    ---@type table<ValueKey, any>
    local root = {}
    ---@type table<ValueKey, any>
    local copy = root
    ---@type table<ValueKey, any>
    local parent = roots[path[1]]
    for i = 2, #path do
        if getmetatable(parent) ~= nil then return nil end
        for k, v in next, parent do
            copy[k] = v
        end
        local key = path[i]
        if i == #path then
            copy[key] = value
        else
            copy[key] = {}
            ---@type table<ValueKey, any>
            local nextCopy = copy[key]
            ---@type table<ValueKey, any>
            local nextParent = parent[key]
            copy, parent = nextCopy, nextParent
        end
    end
    return root
end

return ValueTree
