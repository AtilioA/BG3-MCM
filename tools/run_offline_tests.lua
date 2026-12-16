-- Headless Lua 5.3.6 runner for pure-Lua DribbleSpec suites that need no live BG3 engine.
-- Usage: lua tools/run_offline_tests.lua [suite_path ...]

local luaRoot = "Mod Configuration Menu/Mods/BG3MCM/ScriptExtender/Lua/"

ModuleUUID = "755a8a72-407f-4f0d-9a33-274ac0f0b53d"
Ext = {
    IsClient = function()
        return true
    end,
    IsServer = function()
        return false
    end,
    Require = function(path)
        return dofile(luaRoot .. path)
    end,
    Loca = {
        GetTranslatedString = function(handle)
            return handle
        end,
    },
}

Color = {
    NormalizedRGBA = function(r, g, b, a)
        if r > 1 then r, g, b = r / 255, g / 255, b / 255 end
        return { r, g, b, a }
    end,
}

IMGUIWidget = {
    GetIconSizes = function()
        return { 24, 24 }
    end,
    ApplyDisabledStyle = function(_, element)
        element:SetColor("Text", Color.NormalizedRGBA(140, 140, 140, 1))
    end,
}

function table.deepcopy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do
        out[table.deepcopy(k)] = table.deepcopy(v)
    end
    return out
end

dofile(luaRoot .. "Shared/MetaClass.lua")
dofile(luaRoot .. "Shared/Helpers/VC/VCString.lua")
dofile(luaRoot .. "Shared/Helpers/Color.lua")
dofile(luaRoot .. "Client/Helpers/IMGUI/UIStyle.lua")
dofile(luaRoot .. "Client/Helpers/IMGUI/Font.lua")
dofile(luaRoot .. "Client/Helpers/IMGUI/IMGUIHelpers.lua")
dofile(luaRoot .. "Client/Components/IMGUIWidgets/IMGUIWidget.lua")
dofile(luaRoot .. "Client/Components/IMGUIWidgets/CheckboxIMGUIWidget.lua")
Ext.Utils = { GetGlobalSwitches = function() return { Language = "English" } end }
dofile(luaRoot .. "Client/Components/DualPane/ModListModel.lua")
dofile(luaRoot .. "Client/Components/DualPane/ModListPreferences.lua")
dofile(luaRoot .. "Client/Components/DualPane/ModListState.lua")

local function deepEqual(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do
        if not deepEqual(v, b[k]) then return false end
    end
    for k, v in pairs(b) do
        if not deepEqual(v, a[k]) then return false end
    end
    return true
end

local function makeExpect(val, neg)
    local function check(cond, msg)
        if neg then cond = not cond end
        if not cond then error(msg, 2) end
    end
    local api = {
        toBe = function(exp)
            check(val == exp, "toBe: expected " .. tostring(exp) .. ", got " .. tostring(val))
        end,
        toEqual = function(exp)
            check(deepEqual(val, exp), "toEqual mismatch")
        end,
        toBeNil = function()
            check(val == nil, "toBeNil: got " .. tostring(val))
        end,
        toBeTruthy = function()
            check(not not val, "toBeTruthy")
        end,
        toBeFalsy = function()
            check(not val, "toBeFalsy")
        end,
        toBeTrue = function()
            check(val == true, "toBeTrue")
        end,
        toBeFalse = function()
            check(val == false, "toBeFalse")
        end,
        toHaveLength = function(n)
            check(type(val) == "table" and #val == n, "toHaveLength: expected " .. tostring(n))
        end,
        toContain = function(item)
            if type(val) == "string" then
                check(val:find(tostring(item), 1, true) ~= nil, "toContain string")
            elseif type(val) == "table" then
                local found = false
                for _, v in ipairs(val) do
                    if deepEqual(v, item) then
                        found = true
                        break
                    end
                end
                check(found, "toContain table")
            else
                check(false, "toContain non-collection")
            end
        end,
    }
    if not neg then api["not"] = makeExpect(val, true) end
    return api
end

local totalTests, passedTests, failedTests = 0, 0, 0
local beforeEachFns = {}

D = {
    describe = function(_name, optsOrFn, maybeFn)
        local fn = optsOrFn
        if type(optsOrFn) ~= "function" then fn = maybeFn end
        local prev = { table.unpack(beforeEachFns) }
        fn()
        beforeEachFns = prev
    end,
    beforeEach = function(fn)
        beforeEachFns[#beforeEachFns + 1] = fn
    end,
    afterEach = function() end,
    test = function(name, optsOrFn, maybeFn)
        local fn = optsOrFn
        if type(optsOrFn) ~= "function" then fn = maybeFn end
        totalTests = totalTests + 1
        local ctx = {
            requireClient = function() end,
            requireServer = function()
                error("requireServer in offline client runner")
            end,
            cleanup = function() end,
        }
        local ok, err = pcall(function()
            for _, hook in ipairs(beforeEachFns) do
                hook(ctx)
            end
            fn(ctx)
        end)
        if ok then
            passedTests = passedTests + 1
        else
            failedTests = failedTests + 1
            io.stderr:write("FAIL: " .. tostring(name) .. " -> " .. tostring(err) .. "\n")
        end
    end,
    expect = function(v)
        return makeExpect(v, false)
    end,
}
D.it = D.test

local suites = {}
for i = 1, #arg do
    suites[#suites + 1] = arg[i]
end
if #suites == 0 then
    suites = {
        luaRoot .. "Client/DribbleSpec/ModListState.test.lua",
        luaRoot .. "Shared/DribbleSpec/ValueTree.test.lua",
        luaRoot .. "Client/DribbleSpec/ValueTreeWidget.test.lua",
        luaRoot .. "Client/DribbleSpec/GlobalFont.test.lua",
        "tools/inline_text.test.lua",
    }
end

for _, suite in ipairs(suites) do
    dofile(suite)
end

print(string.format("Offline DribbleSpec: %d passed, %d failed (%d total)", passedTests, failedTests, totalTests))
if failedTests > 0 or totalTests == 0 then os.exit(1) end
