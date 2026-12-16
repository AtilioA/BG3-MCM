---@class MetaClass
---@field private _ClassName string
---@field New fun<T>(self: T, o?: table): T
---@field FromList fun<T>(class: T, items?: unknown): T[]
---@field Init fun()
---@field _Debug fun<T>(object: T): T
_MetaClass = {
    _ClassName = "VolitionCabinetMetaClass",
}
---@private
_MetaClass.__index = _MetaClass

local _Index = {}
local _DebugMetaTable = {
    __index = function(t, k)
        ---@cast t table<any, any>
        local cls = _Class:GetClass(t[_Index])
        local className = "N/A"
        if cls ~= nil and cls._ClassName then className = cls._ClassName end
        Ext.Utils.Print(string.format("Accessing key '%s' from table-class: '%s' '%s'", k, t[_Index], className))
        return t[_Index][k]
    end,
    __newindex = function(t, k, v)
        ---@cast t table<any, any>
        local cls = _Class:GetClass(t[_Index])
        local className = "N/A"
        if cls ~= nil and cls._ClassName then className = cls._ClassName end
        Ext.Utils.Print(
            string.format("Writing key-value '%s' '%s' to table-class: '%s' '%s'", k, v, t[_Index], className)
        )
        ---@type table<any, any>
        local target = t[_Index]
        target[k] = v
    end,
}

--- Creates a new instance of a class, initializing it with the provided parameters.
--- @generic T
--- @param class T -- The class table.
--- @param o any -- The initial set of parameters for the new instance.
--- @return T -- The new instance.
function _MetaClass.New(class, o)
    ---@cast class table
    o = o or {}
    setmetatable(o, class)
    class.__index = class

    -- if class.Init then
    --     o:Init()
    -- end

    return o
end

--- Builds instances of `class` from raw option tables, keeping items that already are instances.
--- @generic T
--- @param class T
--- @param items? table[]
--- @return T[]
function _MetaClass.FromList(class, items)
    ---@cast class any
    ---@type any[]
    local list = {}
    for i, item in ipairs(items or {}) do
        if getmetatable(item) == class then
            ---@cast item any
            list[i] = item
        else
            list[i] = class:New(item)
        end
    end
    return list
end

function _MetaClass.Init() end

--- Set the return to the original object, e.g. someObj = someObj:_Debug()
---@nodiscard
---@generic T
---@param object T
---@return T
function _MetaClass._Debug(object)
    ---@type table<any, any>
    local proxy = {}
    proxy[_Index] = object
    setmetatable(proxy, _DebugMetaTable)
    return proxy
end

---@class _Class
---@field Classes table<string, table>
_Class = {
    Classes = {},
}

---Gets the class object of an object or class descended from _MetaClass
---@param object string|table
---@return table<string, any>|nil
function _Class:GetClass(object)
    ---@type string|nil
    local className
    if type(object) == "table" then
        ---@cast object table<string, any>
        className = object._ClassName
    elseif type(object) == "string" then
        className = object
    end

    return self.Classes[className]
end

---@param object table
---@return string|nil
function _Class.GetClassName(object)
    return object._ClassName
end

---Creates a new class with a given name
---@generic T
---@param class `T` Name of new class
---@param parentClass? string|table Can be the name of a parent class or the class itself
---@param initial? table Initializing table for the class
---@return T
function _Class:Create(class, parentClass, initial)
    local newClass = _Class.Classes[class]
    if newClass == nil then
        newClass = initial or {}
        newClass._ClassName = class
        ---@type table<string, any>
        local mt = _MetaClass
        if parentClass ~= nil then mt = self:GetClass(parentClass) or _MetaClass end
        setmetatable(newClass, mt)
        newClass.__index = newClass
        _Class.Classes[class] = newClass
    end

    return newClass
end
