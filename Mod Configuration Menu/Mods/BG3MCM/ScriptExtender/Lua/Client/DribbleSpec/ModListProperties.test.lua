local ids = { "alpha", "beta", "gamma" }
local modId = D.gen.elements(ids)
local folderId = "test-folder"

---@class ModListPropertyState
---@field list ModListState
---@field mods ModListInput[]
---@field folderName? string
---@field hidden table<string, boolean>
---@field pinned table<string, boolean>
---@field members table<string, boolean>

---@return ModListPropertyState
local function setup()
    ---@type table<string, StorageValue>
    local values = { ModListPreferences = { SortMode = "manual" } }
    ---@type MCMStoreAPI
    local store = {
        RegisterVar = function()
            return true
        end,
        Get = function(key)
            return values[key]
        end,
        Set = function(key, value)
            ---@cast key string
            ---@cast value StorageValue
            values[key] = value
            return true
        end,
        GetAll = function()
            return {}
        end,
    }
    local mods = {}
    for _, id in ipairs(ids) do
        table.insert(mods, { id = id, name = id })
    end
    return { list = ModListState:New(store), mods = mods, hidden = {}, pinned = {}, members = {} }
end

---@param state ModListPropertyState
---@return boolean
local function hasFolder(state)
    return state.folderName ~= nil
end

---@param ctx DribbleSpecPropertyContext
---@param state ModListPropertyState
local function checkLayout(ctx, state)
    local view = state.list:Resolve(state.mods)
    ---@type table<string, string>, table<string, boolean>, table<string, boolean>
    local locations, pins, members = {}, {}, {}

    ---@param items ModListEntry[]
    ---@param group string
    local function inspect(items, group)
        for _, item in ipairs(items) do
            ctx.expect(locations[item.id]).toBe(nil)
            locations[item.id] = group
            if item:IsContainer() then
                ---@cast item ModListFolderEntry
                ctx.expect(item.name).toBe(state.folderName)
                for _, id in ipairs(item.members) do
                    members[id] = true
                end
                inspect(item.items, item.id)
            else
                pins[item.id] = item.pinned == true
            end
        end
    end

    inspect(view.main, "main")
    inspect(view.hidden, "hidden")
    ---@type table<string, string>
    local expected = {}
    if hasFolder(state) then expected[folderId] = "main" end
    for _, id in ipairs(ids) do
        expected[id] = "main"
        if state.members[id] then expected[id] = folderId end
        if state.hidden[id] then expected[id] = "hidden" end
        ctx.expect(pins[id]).toBe(state.pinned[id] == true)
    end
    ctx.expect(locations).toEqual(expected)
    ctx.expect(members).toEqual(state.members)
end

D.describe("ModListState layout", { tags = { "mod_list_visibility", "client", "property", "stateful" } }, function()
    D.property(
        "folder membership survives hiding and pinning until removal",
        D.stateful({
            setup = setup,
            invariant = checkLayout,
            commands = {
                {
                    name = "CreateFolder",
                    pre = function(state)
                        return not hasFolder(state)
                    end,
                    args = modId,
                    ---@param ctx DribbleSpecPropertyContext
                    ---@param state ModListPropertyState
                    ---@param id string
                    run = function(ctx, state, id)
                        ctx.expect(state.list:CreateFolder(folderId, "Mods", nil, id)).toBe(true)
                        state.folderName = "Mods"
                        state.members[id] = true
                        state.hidden[id] = false
                    end,
                },
                {
                    name = "RenameFolder",
                    pre = hasFolder,
                    args = D.gen.elements({ "Combat", "UI", "Other" }),
                    ---@param ctx DribbleSpecPropertyContext
                    ---@param state ModListPropertyState
                    ---@param name string
                    run = function(ctx, state, name)
                        ctx.expect(state.list:RenameFolder(folderId, name)).toBe(true)
                        state.folderName = name
                    end,
                },
                {
                    name = "DeleteFolder",
                    pre = hasFolder,
                    ---@param ctx DribbleSpecPropertyContext
                    ---@param state ModListPropertyState
                    run = function(ctx, state)
                        ctx.expect(state.list:DeleteFolder(folderId)).toBe(true)
                        state.folderName = nil
                        state.members = {}
                    end,
                },
                {
                    name = "MoveMod",
                    pre = hasFolder,
                    args = modId,
                    ---@param ctx DribbleSpecPropertyContext
                    ---@param state ModListPropertyState
                    ---@param id string
                    run = function(ctx, state, id)
                        ---@type string|false
                        local destination = false
                        if state.members[id] then
                            state.members[id] = nil
                        else
                            state.members[id] = true
                            destination = folderId
                        end
                        ctx.expect(state.list:SetFolder(id, destination)).toBe(true)
                        state.hidden[id] = false
                    end,
                },
                {
                    name = "TogglePin",
                    args = modId,
                    ---@param ctx DribbleSpecPropertyContext
                    ---@param state ModListPropertyState
                    ---@param id string
                    run = function(ctx, state, id)
                        state.pinned[id] = not state.pinned[id]
                        ctx.expect(state.list:SetPinned(id, state.pinned[id])).toBe(true)
                    end,
                },
                {
                    name = "ToggleHidden",
                    args = modId,
                    ---@param ctx DribbleSpecPropertyContext
                    ---@param state ModListPropertyState
                    ---@param id string
                    run = function(ctx, state, id)
                        state.hidden[id] = not state.hidden[id]
                        ctx.expect(state.list:SetHidden(id, state.hidden[id])).toBe(true)
                    end,
                },
            },
        })
    )
end)
