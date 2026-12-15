-- Pages contain only immediate children. Paths keep string keys distinct from array indices.
---@alias ValueKey string|number
---@alias ValueScalar string|number|boolean
---@class ValueEditItem
---@field path ValueKey[]
---@field key ValueKey
---@field expected ValueScalar
---@field value ValueScalar

---@class ValueRequest
---@field uuid? string
---@field index? integer
---@field file? string
---@field path ValueKey[]
---@field page integer
---@field key? ValueKey
---@field expected? ValueScalar
---@field value? ValueScalar
---@field edits? ValueEditItem[]
---@field refresh? boolean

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
local INLINE_LIMIT = PAGE_SIZE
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

ValueTree.Supported = supported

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

---@param node table<ValueKey, any>
---@return number[]
---@return string[]
---@return integer
local function partitionSupportedKeys(node)
    ---@type number[], string[], integer
    local numKeys, strKeys, skipped = {}, {}, 0
    for key, value in next, node do
        local keyType = type(key)
        if (keyType == "number" or keyType == "string") and supported(key) and supported(value) then
            if keyType == "number" then
                numKeys[#numKeys + 1] = key
            else
                strKeys[#strKeys + 1] = key
            end
        else
            skipped = skipped + 1
        end
    end
    table.sort(numKeys)
    table.sort(strKeys)
    return numKeys, strKeys, skipped
end

--- Small flat tables render inline; nested or large tables stay lazy drill-down rows.
---@param key ValueKey
---@param value table<ValueKey, any>
---@return ValueRow row
---@return integer skipped
local function tableRow(key, value)
    local row = { key = key, kind = "table" }
    ---@type number[], string[], integer
    local numKeys, strKeys, childSkipped = {}, {}, 0
    local count = 0
    for childKey, childValue in next, value do
        local keyType = type(childKey)
        if (keyType == "number" or keyType == "string") and supported(childKey) and supported(childValue) then
            if type(childValue) == "table" then return row, 0 end
            count = count + 1
            if count > INLINE_LIMIT then return row, 0 end
            if keyType == "number" then
                numKeys[#numKeys + 1] = childKey
            else
                strKeys[#strKeys + 1] = childKey
            end
        else
            childSkipped = childSkipped + 1
        end
    end
    if count == 0 then
        row.empty = true
        return row, childSkipped
    end
    table.sort(numKeys)
    table.sort(strKeys)
    ---@type ValueRow[]
    local children = {}
    for _, childKey in ipairs(numKeys) do
        local childValue = value[childKey]
        children[#children + 1] = { key = childKey, kind = type(childValue), value = childValue }
    end
    for _, childKey in ipairs(strKeys) do
        local childValue = value[childKey]
        children[#children + 1] = { key = childKey, kind = type(childValue), value = childValue }
    end
    row.children = children
    return row, childSkipped
end

---@param node table<ValueKey, any>
---@param page integer
---@return ValuePage
function ValueTree.Page(node, page)
    local numKeys, strKeys, skipped = partitionSupportedKeys(node)
    local numCount = #numKeys
    local total = numCount + #strKeys
    local pages = math.max(1, math.ceil(total / PAGE_SIZE))
    page = math.max(1, math.min(page, pages))
    ---@type ValueRow[]
    local rows = {}
    for i = (page - 1) * PAGE_SIZE + 1, math.min(page * PAGE_SIZE, total) do
        ---@type ValueKey
        local key
        if i <= numCount then
            key = numKeys[i]
        else
            key = strKeys[i - numCount]
        end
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
