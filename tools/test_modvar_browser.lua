-- Run with lua tools/test_modvar_browser.lua. Simulates separate SE registration and value storage.
local root = "Mod Configuration Menu/Mods/BG3MCM/ScriptExtender/Lua/"
local loaded, sessionLoaded, excluded, refused, failDirty = {}, nil, false, false, false
local values = { settings = { [1] = { enabled = true }, sibling = 1 }, visible = false }
local unsupportedOnly = { fn = function() end }
local reads, markerReads, dirty = 0, 0, {}
local holder = setmetatable({}, {
    __pairs = function() return next, values, nil end,
    __len = function() return 2 end,
    __index = values,
    __newindex = function(_, key, value)
        if not refused then values[key] = value end
    end,
})
local unsupportedHolder = setmetatable({}, {
    __pairs = function() return next, unsupportedOnly, nil end,
    __len = function() return 1 end,
    __index = unsupportedOnly,
})
local emitted = {}
local env = setmetatable({
    SettingsService = { schema = {} },
    EventChannels = { MCM_DYNAMIC_SETTING_SAVED = "MCM_DYNAMIC_SETTING_SAVED" },
    ModEventManager = {
        Emit = function(_, channel, payload)
            emitted[#emitted + 1] = { channel = channel, payload = payload }
        end,
    },
    MCMDebug = function() end,
    MCMWarn = function() end,
}, { __index = _G })
env.Ext = {
    Require = function(path)
        if not loaded[path] then loaded[path] = assert(loadfile(root .. path, "t", env))() end
        return loaded[path]
    end,
    Events = { SessionLoaded = { Subscribe = function(_, fn) sessionLoaded = fn end } },
    Mod = {
        GetMod = function() return { Info = { Directory = "Example" } } end,
        GetLoadOrder = function() return { "example", "empty", "unsupported" } end,
    },
    IO = { LoadFile = function(path, context)
        assert(path == "Mods/Example/MCM_DisableDiscovery.txt" and context == "data")
        markerReads = markerReads + 1
        if excluded then return "off" end
    end },
    Vars = {
        GetModVariables = function(uuid)
            reads = reads + 1
            if uuid == "empty" then return {} end
            if uuid == "unsupported" then return unsupportedHolder end
            return holder
        end,
        DirtyModVariables = function(uuid, key)
            if failDirty then
                failDirty = false
                error("flush failed")
            end
            dirty[#dirty + 1] = uuid .. "/" .. key
        end,
    },
}
local browser = env.Ext.Require("Shared/DynamicSettings/Services/StorageManager.lua")
local request = { uuid = "example", path = {}, page = 1 }
assert(browser.Request(request).error == "denied")
sessionLoaded()
assert(reads == 0)
excluded = true
assert(next(browser.Discover()) == nil and reads == 0)
local markersAfterDiscover = markerReads
assert(browser.Request(request).error == "excluded" and reads == 0 and markerReads == markersAfterDiscover)
excluded = false
local discovered = browser.Discover()
assert(discovered.example and not discovered.empty and not discovered.unsupported)
local page = browser.Request(request)
assert(page.rows[2].value == false)
request.path, request.key, request.expected, request.value = { "settings", 1 }, "enabled", true, false
local original = values.settings
refused = true
assert(browser.Request(request).error == "refused")
assert(values.settings == original and original[1].enabled and #dirty == 0)
refused, failDirty = false, true
assert(browser.Request(request).error == "refused")
assert(values.settings == original and original[1].enabled)
values.settings.sibling = 9
local writeReply = browser.Request(request)
assert(writeReply.saved == true and not writeReply.error and not writeReply.rows)
assert(values.settings[1].enabled == false and original[1].enabled and values.settings.sibling == 9)
assert(dirty[#dirty] == "example/settings")
assert(browser.Request(request).error == "changed")
request.path, request.key, request.expected, request.value = {}, "visible", false, true
env.SettingsService.schema.example = { modvar = { visible = { validate = function() return false end } } }
assert(browser.Request(request).error == "invalid" and values.visible == false)
env.SettingsService.schema.example.modvar.visible.validate = function() error("validator failed") end
assert(browser.Request(request).error == "invalid" and values.visible == false)
env.SettingsService.schema.example.modvar.visible.validate = function() return "truthy" end
assert(browser.Request(request).saved == true and values.visible == true)
assert(dirty[#dirty] == "example/visible" and #emitted == 1 and emitted[1].payload.key == "visible")
env.SettingsService.schema.example = nil
request.expected, request.value = true, true
local writes = #dirty
assert(browser.Request(request).error == "invalid" and #dirty == writes)
request.value = false
assert(browser.Request(request).saved == true and values.visible == false)
assert(dirty[#dirty] == "example/visible")
print("ModVar browser: lazy read, opt-out, refusal, rollback, stale edit, validation and write checks passed")
