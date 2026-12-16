------------------------------------------------------------
-- ModListState
-- Splits present mod entries into the main list and Hidden mods: player choice, then author default, then visible.
-- Only player choices are saved in the MCM state document, so updated author defaults still apply.
-- An invalid document resolves as empty and refuses changes; Store refuses writes to an unreadable file.
------------------------------------------------------------

---@class SavedModListChoice
---@field HiddenFromList? boolean
---@field Pinned? boolean
---@field Folder? string|false

---@class SavedModListFolder
---@field Name string
---@field Suggested? string
---@field Pinned? boolean
---@field HiddenFromList? boolean

---@class SavedModListUI
---@field Mods? table<string, SavedModListChoice>
---@field Folders? table<string, SavedModListFolder>
---@field Order? table<string, string[]>
---@field NextFolder? integer Number for the next created folder ID; it never decreases, so a deleted folder's ID never returns

---@class ModListInput
---@field id string
---@field name string

---@class ModListAuthorDefaults
---@field HiddenFromList? boolean|string
---@field ListFolder? string

---@alias ResolvedModListEntry ModListEntry

---@class ResolvedModList
---@field main ResolvedModListEntry[]
---@field hidden ResolvedModListEntry[]
---@field groups? table<string, ModListGroup>

---@alias ModListMoveFailure "nested"|"unchanged"|"unavailable"|"save"|"partial"

--- Validate a saved mod choice without coercing invalid fields.
---@param mod unknown
---@return boolean
local function validModChoice(mod)
    if type(mod) ~= "table" then return false end
    return (mod.HiddenFromList == nil or type(mod.HiddenFromList) == "boolean")
        and (mod.Pinned == nil or type(mod.Pinned) == "boolean")
        and (mod.Folder == nil or type(mod.Folder) == "string" or mod.Folder == false)
end

--- Validate a saved folder definition.
---@param folder unknown
---@return boolean
local function validFolder(folder)
    if type(folder) ~= "table" or type(folder.Name) ~= "string" then return false end
    return (folder.Suggested == nil or type(folder.Suggested) == "string")
        and (folder.Pinned == nil or type(folder.Pinned) == "boolean")
        and (folder.HiddenFromList == nil or type(folder.HiddenFromList) == "boolean")
end

--- Saved orders must be dense arrays of entry IDs.
---@param order unknown
---@return boolean
local function validOrder(order)
    if type(order) ~= "table" then return false end
    ---@cast order table<string|number, string|number|boolean|table>
    local count = 0
    for index, entry in pairs(order) do
        if type(index) ~= "number" or index < 1 or index % 1 ~= 0 or type(entry) ~= "string" then return false end
        count = count + 1
    end
    return count == #order
end

--- Every key of an optional saved map must be a string and every entry must pass validEntry.
---@param map table<string|number, string|number|boolean|table>|nil
---@param validEntry fun(entry: unknown): boolean
---@return boolean
local function validEntries(map, validEntry)
    for id, entry in pairs(map or {}) do
        if type(id) ~= "string" or not validEntry(entry) then return false end
    end
    return true
end

--- Validate the persisted mod-list fields without changing the document.
---@param ui unknown
---@return boolean
local function validSavedUI(ui)
    if ui == nil then return true end
    if type(ui) ~= "table" then return false end
    for _, key in ipairs({ "Mods", "Folders", "Order" }) do
        if ui[key] ~= nil and type(ui[key]) ~= "table" then return false end
    end
    ---@cast ui { NextFolder?: string|number|boolean|table, Mods?: table<string|number, string|number|boolean|table>, Folders?: table<string|number, string|number|boolean|table>, Order?: table<string|number, string|number|boolean|table> }
    local counter = ui.NextFolder
    if counter ~= nil and (type(counter) ~= "number" or counter < 1 or counter % 1 ~= 0) then return false end
    return validEntries(ui.Mods, validModChoice)
        and validEntries(ui.Folders, validFolder)
        and validEntries(ui.Order, validOrder)
end

-- Created folder IDs; distinct from IDs written by unreleased builds, so the counter never meets them
local FOLDER_ID_PREFIX = "fld-"

-- Client-only: local menu preferences never sync to the server or to other players
---@type MCMStoreRegisterOptions
local STATE_VAR_OPTIONS = {
    storage = "json",
    storageConfig = { fileName = "MCM_state.json", SyncToClient = false, SyncToServer = false },
}

---@class ModListState
---@field private store MCMStoreAPI MCM.Store, or an in-memory stand-in in tests
---@field preferences ModListPreferences Personal view of this layout
---@field New fun(self: ModListState, store: MCMStoreAPI): ModListState
---@field getChoice fun(self: ModListState, modUUID: string): boolean|nil
---@field Resolve fun(self: ModListState, mods: ModListInput[], authorDefaults?: table<string, ModListAuthorDefaults>): ResolvedModList
---@field SetHidden fun(self: ModListState, id: string, hidden: boolean, kind?: "mod"|"folder", folder?: ResolvedModListEntry): boolean
---@field HasChoice fun(self: ModListState, modUUID: string): boolean
---@field UseDefault fun(self: ModListState, modUUID: string): boolean
---@field change fun(self: ModListState, change: fun(ui: SavedModListUI)): boolean
---@field NextFolderId fun(self: ModListState, resolved: ResolvedModList|nil): string|nil
---@field SetPinned fun(self: ModListState, id: string, pinned: boolean, kind?: "mod"|"folder", folder?: ResolvedModListEntry): boolean
---@field SetFolder fun(self: ModListState, id: string, folder: string|false, folderItem?: ResolvedModListEntry): boolean
---@field CreateFolder fun(self: ModListState, id: string, name: string, suggested?: string, modUUID?: string): boolean
---@field RenameFolder fun(self: ModListState, id: string, name: string, folder?: ResolvedModListEntry): boolean
---@field DeleteFolder fun(self: ModListState, id: string, mods?: string[]): boolean
---@field commitReorderView fun(self: ModListState, previous: SavedModListUI|nil, switchToManual: boolean, clearFoldersFirst: boolean): boolean, ModListMoveFailure|nil
---@field Move fun(self: ModListState, item: ResolvedModListEntry, source: string, destination: string, target?: ResolvedModListEntry, resolved: ResolvedModList): boolean, ModListMoveFailure|nil
---@field MAIN_GROUP string
---@field HIDDEN_GROUP string
ModListState = _Class:Create("ModListState", nil, {
    store = nil,
    preferences = nil,
})

---@alias ModListBuiltInGroup "Main"|"Hidden"

--- Group ID of the main mod list
---@type ModListBuiltInGroup
ModListState.MAIN_GROUP = "Main"
--- Group ID of the Hidden mods list
---@type ModListBuiltInGroup
ModListState.HIDDEN_GROUP = "Hidden"

--- Register the MCM state document variable; no default, because Store writes defaults to the file immediately
---@param _self ModListState
---@param store MCMStoreAPI
---@return ModListState
function ModListState.New(_self, store)
    local obj = _MetaClass.New(ModListState, {})
    obj.store = store
    obj.preferences = ModListPreferences.New(store)
    store.RegisterVar("UI", STATE_VAR_OPTIONS)
    return obj
end

--- Read the player's saved choice for one mod
---@private
---@param modUUID string
---@return boolean|nil hidden The player's explicit choice, or nil when there is none
function ModListState:getChoice(modUUID)
    local ui = self.store.Get("UI")
    if not validSavedUI(ui) or not ui or not ui.Mods then return nil end
    ---@cast ui SavedModListUI
    local choice = ui.Mods[modUUID]
    return choice and choice.HiddenFromList
end

---@class ModListResolution
---@field result ResolvedModList
---@field groups table<string, ModListGroup>
---@field folders table<string, ModListFolderEntry>

--- Build the folder catalog without changing saved definitions.
---@param folders table<string, SavedModListFolder>
---@return ModListResolution
local function beginResolution(folders)
    local mainGroup = ModListGroup:New({
        id = ModListState.MAIN_GROUP,
        canContainFolders = true,
        defaultExpanded = true,
        persistExpanded = false,
        isHidden = false,
    })
    local hiddenGroup = ModListGroup:New({
        id = ModListState.HIDDEN_GROUP,
        canContainFolders = true,
        defaultExpanded = false,
        persistExpanded = false,
        isHidden = true,
    })
    local groups = {
        [ModListState.MAIN_GROUP] = mainGroup,
        [ModListState.HIDDEN_GROUP] = hiddenGroup,
    }
    local result = { main = mainGroup.items, hidden = hiddenGroup.items, groups = groups }
    ---@type ModListResolution
    local context = { result = result, groups = groups, folders = {} }
    for id, folder in pairs(folders) do
        local item = ModListFolderEntry:New({
            id = id,
            name = folder.Name,
            pinned = folder.Pinned == true,
            hidden = folder.HiddenFromList == true,
            suggested = folder.Suggested,
        })
        context.folders[id] = item
        context.groups[id] = item:ToGroup()
        if item.hidden then
            table.insert(result.hidden, item)
        else
            table.insert(result.main, item)
        end
    end
    return context
end

--- Reuse persisted associations before matching names or creating a virtual folder.
---@param context ModListResolution
---@param suggested string
---@return string folderId
local function resolveSuggestedFolder(context, suggested)
    for id, folder in pairs(context.folders) do
        if folder.suggested == suggested then return id end
    end
    for id, folder in pairs(context.folders) do
        if folder.name:lower() == suggested:lower() then
            folder.suggested = suggested
            return id
        end
    end
    for id, folder in pairs(context.folders) do
        if folder.suggested and folder.suggested:lower() == suggested:lower() then return id end
    end
    local id = "suggested:" .. suggested:lower()
    local folder = ModListFolderEntry:New({
        id = id,
        name = suggested,
        suggested = suggested,
        virtual = true,
    })
    context.folders[id] = folder
    context.groups[id] = folder:ToGroup()
    table.insert(context.result.main, folder)
    return id
end

--- Place one mod using player choices before author defaults.
---@param context ModListResolution
---@param mod ModListInput
---@param choice SavedModListChoice
---@param defaults ModListAuthorDefaults
local function assignMod(context, mod, choice, defaults)
    if mod.id == ModuleUUID then
        table.insert(context.result.main, ModListModEntry:New({ id = mod.id, name = mod.name, pinned = true }))
        return
    end
    local folderId = choice.Folder
    if folderId == nil and defaults.ListFolder then folderId = resolveSuggestedFolder(context, defaults.ListFolder) end
    ---@type ModListFolderEntry|nil
    local folder = context.folders[folderId]
    if folder then table.insert(folder.members, mod.id) end
    ---@type boolean|string|nil
    local hidden = choice.HiddenFromList
    if hidden == nil then hidden = defaults.HiddenFromList end
    local targetGroup = context.groups[folderId] or context.groups[ModListState.MAIN_GROUP]
    if hidden then targetGroup = context.groups[ModListState.HIDDEN_GROUP] end
    table.insert(
        targetGroup.items,
        ModListModEntry:New({
            id = mod.id,
            name = mod.name,
            pinned = choice.Pinned == true,
        })
    )
end

---@class ModListGroupRanks
---@field positions table<string, integer|nil>
---@field last table<string, integer>
---@field count table<string, integer>
---@field mode ModListSortMode
---@field foldersFirst boolean

--- Compare two entries of one pin section using the selected mode, then name and ID.
---@param a ModListEntry
---@param b ModListEntry
---@param mode ModListSortMode
---@param ranks ModListGroupRanks
---@return boolean
local function comparesFirst(a, b, mode, ranks)
    if mode == ModListPreferences.SORT_MANUAL then
        local aPosition, bPosition = ranks.positions[a.id], ranks.positions[b.id]
        if aPosition and bPosition then return aPosition < bPosition end
        if aPosition or bPosition then return aPosition ~= nil end
    elseif mode == ModListPreferences.SORT_FREQUENT and ranks.count[a.id] ~= ranks.count[b.id] then
        return ranks.count[a.id] > ranks.count[b.id]
    end
    if
        (mode == ModListPreferences.SORT_RECENT or mode == ModListPreferences.SORT_FREQUENT)
        and ranks.last[a.id] ~= ranks.last[b.id]
    then
        return ranks.last[a.id] > ranks.last[b.id]
    end
    local aName, bName = (a.name or a.id):lower(), (b.name or b.id):lower()
    if aName == bName then return a.id < b.id end
    return aName < bName
end

-- Sort context for the group currently being sorted; table.sort calls the comparator synchronously.
---@type ModListGroupRanks|nil
local activeRanks

--- Whether entry a sorts before entry b in the group being sorted.
---@param a ModListEntry
---@param b ModListEntry
---@return boolean
local function compareEntries(a, b)
    local ranks = assert(activeRanks)
    local aFixed, bFixed = a:IsFixed(), b:IsFixed()
    if aFixed ~= bFixed then return aFixed end
    if (a.pinned == true) ~= (b.pinned == true) then return a.pinned == true end
    if ranks.foldersFirst and a:IsContainer() ~= b:IsContainer() then return a:IsContainer() end
    return comparesFirst(a, b, ranks.mode, ranks)
end

--- Order one group for display: MCM, pins, optional folder grouping, then the selected mode.
---@param items ModListEntry[]
---@param order string[]
---@param view ModListView
---@param foldersFirst boolean
local function sortResolvedGroup(items, order, view, foldersFirst)
    ---@type ModListGroupRanks
    local ranks = { positions = {}, last = {}, count = {}, mode = view.mode, foldersFirst = foldersFirst }
    for index, id in ipairs(order) do
        ranks.positions[id] = index
    end
    local records = view.usage.Mods or {}
    for _, item in ipairs(items) do
        ranks.last[item.id], ranks.count[item.id] = item:UsageScore(records)
    end
    local previousRanks = activeRanks
    activeRanks = ranks
    table.sort(items, compareEntries)
    activeRanks = previousRanks
end

--- Drop virtual folders that received no mods.
---@param context ModListResolution
local function removeEmptyVirtualFolders(context)
    local main = context.result.main
    for index = #main, 1, -1 do
        local entry = main[index]
        if entry:IsContainer() and entry.virtual and entry.items and #entry.items == 0 then
            table.remove(main, index)
            context.groups[entry.id] = nil
            context.folders[entry.id] = nil
        end
    end
end

--- Resolve present mods into ordered main and hidden groups.
---@param mods ModListInput[]
---@param authorDefaults? table<string, ModListAuthorDefaults>
---@return ResolvedModList result
function ModListState:Resolve(mods, authorDefaults)
    local ui = self.store.Get("UI")
    if not validSavedUI(ui) then ui = nil end
    ui = ui or {}
    local choices = ui.Mods or {}
    local orders = ui.Order or {}
    local context = beginResolution(ui.Folders or {})
    for _, mod in ipairs(mods) do
        local defaults = {}
        if authorDefaults and authorDefaults[mod.id] then defaults = authorDefaults[mod.id] end
        assignMod(context, mod, choices[mod.id] or {}, defaults)
    end
    removeEmptyVirtualFolders(context)
    local view = self.preferences:GetView()
    for id, group in pairs(context.groups) do
        sortResolvedGroup(group.items, orders[id] or {}, view, view.foldersFirst and group.canContainFolders)
    end
    return context.result
end

--- Construct the domain entry for a direct state mutation (SetPinned / SetHidden).
---@param id string
---@param kind? "mod"|"folder"
---@param folder? ResolvedModListEntry
---@return ModListEntry
local function entryForMutation(id, kind, folder)
    local name = id
    ---@type string|nil
    local suggested = nil
    if folder then
        if folder.name then name = folder.name end
        suggested = folder.suggested
    end
    ---@cast name string
    return assert(ModListEntry.FromKind(kind, {
        id = id,
        name = name,
        suggested = suggested,
    }))
end

--- Save an explicit Hide (true) or Show (false) choice for one mod or folder; choices for other entries stay in the document
---@param id string
---@param hidden boolean
---@param kind? "mod"|"folder"
---@param folder? ResolvedModListEntry Resolved folder metadata
---@return boolean saved False when the save was refused
function ModListState:SetHidden(id, hidden, kind, folder)
    local entry = entryForMutation(id, kind, folder)
    if entry:IsFixed() then return false end
    return self:change(function(ui)
        entry:ApplyHidden(ui, hidden)
    end)
end

--- Check whether the player saved Hide or Show for one mod
---@param modUUID string
---@return boolean hasChoice Whether the player saved Hide or Show for the mod
function ModListState:HasChoice(modUUID)
    return self:getChoice(modUUID) ~= nil
end

--- Remove the player's choice so the mod follows its author default again; other fields and mods stay in the document
---@param modUUID string
---@return boolean saved False when the save was refused
function ModListState:UseDefault(modUUID)
    if modUUID == ModuleUUID then return false end
    if not self:HasChoice(modUUID) then return true end
    return self:change(function(ui)
        local mods = assert(ui.Mods)
        local choice = mods[modUUID]
        choice.HiddenFromList = nil
        if next(choice) == nil then mods[modUUID] = nil end
    end)
end

--- Apply a change to a copy of the state document.
---@private
---@param change fun(ui: SavedModListUI)
---@return boolean saved False when the document is invalid or Store refuses the write
function ModListState:change(change)
    local saved = self.store.Get("UI")
    if not validSavedUI(saved) then return false end
    local ui = table.deepcopy(saved or {})
    ---@cast ui SavedModListUI
    change(ui)
    return self.store.Set("UI", ui)
end

--- Mark the folder IDs that saved mod choices and group orders reference.
---@param used table<string, boolean>
---@param ui SavedModListUI
local function markSavedReferences(used, ui)
    for _, choice in pairs(ui.Mods or {}) do
        if choice.Folder then
            used[
                choice.Folder --[[@as string]]
            ] = true
        end
    end
    for group, order in pairs(ui.Order or {}) do
        used[group] = true
        for _, id in ipairs(order) do
            used[id] = true
        end
    end
end

--- Collect every ID the saved layout and resolved groups already reference.
---@param ui SavedModListUI
---@param resolved ResolvedModList|nil
---@return table<string, boolean> used
local function collectUsedIds(ui, resolved)
    ---@type table<string, boolean>
    local used = {}
    ---@type ResolvedModListEntry[]
    local mainEntries = {}
    ---@type ResolvedModListEntry[]
    local hiddenEntries = {}
    if resolved then
        mainEntries = resolved.main or {}
        hiddenEntries = resolved.hidden or {}
    end
    for _, folder in ipairs(mainEntries) do
        used[folder.id] = true
    end
    for _, folder in ipairs(hiddenEntries) do
        used[folder.id] = true
    end
    for id in pairs(ui.Folders or {}) do
        used[id] = true
    end
    markSavedReferences(used, ui)
    return used
end

--- Reserve the next folder ID from the layout's counter, skipping any ID the document already references.
--- CreateFolder raises the counter in the same write, so an ID is never handed out twice, even after its folder is deleted.
---@param resolved ResolvedModList|nil
---@return string|nil id Nil when the layout is invalid
function ModListState:NextFolderId(resolved)
    local ui = self.store.Get("UI")
    if not validSavedUI(ui) then return nil end
    ---@cast ui SavedModListUI|nil
    ui = ui or {}
    local used = collectUsedIds(ui, resolved)
    local number = ui.NextFolder or 1
    while used[FOLDER_ID_PREFIX .. number] do
        number = number + 1
    end
    return FOLDER_ID_PREFIX .. number
end

---@param id string
---@param pinned boolean
---@param kind? "mod"|"folder"
---@param folder? ResolvedModListEntry Resolved folder metadata
---@return boolean
function ModListState:SetPinned(id, pinned, kind, folder)
    local entry = entryForMutation(id, kind, folder)
    if entry:IsFixed() then return false end
    return self:change(function(ui)
        entry:ApplyPin(ui, pinned)
    end)
end

---@param id string
---@param folder string|false
---@param folderItem? ResolvedModListEntry Resolved folder metadata
---@return boolean
function ModListState:SetFolder(id, folder, folderItem)
    if id == ModuleUUID then return false end
    return self:change(function(ui)
        ui.Mods = ui.Mods or {}
        ui.Mods[id] = ui.Mods[id] or {}
        ui.Mods[id].Folder = folder
        ui.Mods[id].HiddenFromList = false
        if folder and folderItem and folderItem.suggested then
            local folders = ui.Folders or {}
            ui.Folders = folders
            folders[folder] = folders[folder] or { Name = folderItem.name, Suggested = folderItem.suggested }
        end
    end)
end

---@param id string
---@param name string
---@param suggested? string
---@param modUUID? string
---@return boolean
function ModListState:CreateFolder(id, name, suggested, modUUID)
    if modUUID == ModuleUUID then return false end
    return self:change(function(ui)
        local digits = id:sub(1, #FOLDER_ID_PREFIX) == FOLDER_ID_PREFIX and id:sub(#FOLDER_ID_PREFIX + 1):match("^%d+$")
        local folderNumber = digits and tonumber(digits)
        if folderNumber then ui.NextFolder = math.max(ui.NextFolder or 1, folderNumber + 1) end
        ui.Folders = (ui.Folders or {})
        ui.Folders[id] = { Name = name, Suggested = suggested }
        if modUUID then
            ui.Mods = (ui.Mods or {})
            ui.Mods[modUUID] = (ui.Mods[modUUID] or {})
            ui.Mods[modUUID].Folder = id
            ui.Mods[modUUID].HiddenFromList = false
        end
        ui.Order = (ui.Order or {})
        ui.Order.Main = (ui.Order.Main or {})
        table.insert(ui.Order.Main, 1, id)
    end)
end

---@param id string
---@param name string
---@param folder? ResolvedModListEntry Resolved folder metadata
---@return boolean
function ModListState:RenameFolder(id, name, folder)
    return self:change(function(ui)
        ui.Folders = ui.Folders or {}
        local suggested = folder and folder.suggested
        ui.Folders[id] = ui.Folders[id] or { Suggested = suggested }
        ui.Folders[id].Name = name
        if suggested then ui.Folders[id].Suggested = suggested end
    end)
end

--- Remove every occurrence of id from a saved order array if present.
---@param order string[]|nil
---@param id string
local function removeFromOrder(order, id)
    if type(order) ~= "table" then return end
    for i = #order, 1, -1 do
        if order[i] == id then table.remove(order, i) end
    end
end

---@param id string
---@param mods? string[] Mods resolved into this folder, including author defaults
---@return boolean
function ModListState:DeleteFolder(id, mods)
    return self:change(function(ui)
        ui.Mods = (ui.Mods or {})
        for modUUID, choice in pairs(ui.Mods) do
            if modUUID ~= ModuleUUID and type(choice) == "table" and choice.Folder == id then choice.Folder = false end
        end
        for _, mod in ipairs(mods or {}) do
            if mod ~= ModuleUUID then
                ui.Mods[mod] = (ui.Mods[mod] or {})
                ui.Mods[mod].Folder = false
            end
        end
        local folders = ui.Folders
        if folders then folders[id] = nil end
        local orders = ui.Order
        if orders then
            orders[id] = nil
            removeFromOrder(orders[ModListState.MAIN_GROUP], id)
            removeFromOrder(orders[ModListState.HIDDEN_GROUP], id)
        end
    end)
end

---@class ModListMovePlan
---@field item ModListEntry
---@field source string
---@field destination string
---@field destinationGroup ModListGroup
---@field target? ModListEntry
---@field insertAfter boolean
---@field pinned? boolean New pin value for a same-group drop across pin sections

--- Decide the pin change and the effective target for a drop.
--- Moving between groups keeps the source pin instead of adopting the target's section.
---@param item ModListEntry
---@param target ModListEntry|nil
---@param sameGroup boolean
---@return boolean|nil changedPin
---@return ModListEntry|nil target
local function pinTargetForDrop(item, target, sameGroup)
    if not target or (item.pinned == true) == (target.pinned == true) then return nil, target end
    if sameGroup then return target.pinned == true, target end
    return nil, nil
end

--- True when a same-group drop lands after its target, meaning the item sits before the target now.
---@param group ModListGroup
---@param item ModListEntry
---@param target ModListEntry|nil
---@param sameGroup boolean
---@return boolean
local function dropsAfterTarget(group, item, target, sameGroup)
    if not sameGroup or not target then return false end
    local _, sourcePosition = group:FindEntry(item.id, item.kind)
    local _, targetPosition = group:FindEntry(target.id, target.kind)
    return (sourcePosition and targetPosition and sourcePosition < targetPosition) or false
end

--- Resolve an entry from its group so callers passing plain tables still get the domain object.
---@param resolved ResolvedModList
---@param groupId string
---@param item ResolvedModListEntry
---@return ModListEntry
local function resolveEntry(resolved, groupId, item)
    local group = resolved.groups and resolved.groups[groupId]
    local found = group and group:FindEntry(item.id, item.kind)
    if found then return found end
    return entryForMutation(item.id, item.kind, item)
end

--- Validate the drop before creating a copy of saved state.
---@param item ResolvedModListEntry
---@param source string
---@param destination string
---@param target ResolvedModListEntry|nil
---@param resolved ResolvedModList
---@return ModListMovePlan|nil plan
---@return ModListMoveFailure|nil reason
local function planMove(item, source, destination, target, resolved)
    local destGroup = resolved.groups and resolved.groups[destination]
    local resolvedItem = resolveEntry(resolved, source, item)
    if destGroup then
        local allowed, reason = destGroup:CanAccept(resolvedItem)
        if not allowed then return nil, reason end
    end
    if source == destination and not target then return nil, "unchanged" end
    if not destGroup then return nil, "unavailable" end
    ---@type ModListEntry|nil
    local resolvedTarget
    if target then
        resolvedTarget = destGroup:FindEntry(target.id, target.kind)
        if not resolvedTarget then return nil, "unavailable" end
    end
    local sameGroup = source == destination
    local changedPin
    changedPin, resolvedTarget = pinTargetForDrop(resolvedItem, resolvedTarget, sameGroup)
    if resolvedTarget and resolvedItem.id == resolvedTarget.id then return nil, "unchanged" end
    return {
        item = resolvedItem,
        source = source,
        destination = destination,
        destinationGroup = destGroup,
        target = resolvedTarget,
        pinned = changedPin,
        insertAfter = dropsAfterTarget(destGroup, resolvedItem, resolvedTarget, sameGroup),
    }
end

--- Keep unloaded entries while moving relative to the visible target.
---@param ui SavedModListUI
---@param plan ModListMovePlan
local function applyMoveOrder(ui, plan)
    ui.Order = ui.Order or {}
    local order = ui.Order[plan.destination] or {}
    ---@type table<string, boolean>
    local present = {}
    for _, id in ipairs(order) do
        present[id] = true
    end
    for _, entry in ipairs(plan.destinationGroup.items) do
        if not present[entry.id] then table.insert(order, entry.id) end
    end
    for index = #order, 1, -1 do
        if order[index] == plan.item.id then table.remove(order, index) end
    end
    local insertionIndex = #order + 1
    if plan.target and plan.target:IsFixed() then
        -- MCM resolves first regardless of its saved position, so the entry after it is the first saved entry.
        insertionIndex = 1
    elseif plan.target then
        for index, id in ipairs(order) do
            if id == plan.target.id then
                insertionIndex = index
                break
            end
        end
        if plan.insertAfter then insertionIndex = insertionIndex + 1 end
    end
    table.insert(order, insertionIndex, plan.item.id)
    ui.Order[plan.destination] = order
end

--- Persist destination folder materialization and entry membership changes.
---@param ui SavedModListUI
---@param plan ModListMovePlan
local function applyMoveMembership(ui, plan)
    local folder = plan.destinationGroup.folder
    if folder and folder.suggested then folder:EnsureSaved(ui) end
    if plan.source == plan.destination then return end
    plan.item:ApplyMove(ui, plan.destinationGroup)
end

--- Save one group's displayed order, keeping references to unloaded entries after it.
---@param orders table<string, string[]>
---@param groupId string
---@param entries ModListEntry[]
local function snapshotGroupOrder(orders, groupId, entries)
    ---@type string[], table<string, boolean>
    local order, present = {}, {}
    for _, entry in ipairs(entries) do
        table.insert(order, entry.id)
        present[entry.id] = true
    end
    for _, id in ipairs(orders[groupId] or {}) do
        if not present[id] then table.insert(order, id) end
    end
    if #order > 0 then orders[groupId] = order end
end

--- Make Manual show what is on screen, so the mode switch moves only the dragged entry.
---@param ui SavedModListUI
---@param resolved ResolvedModList
local function snapshotDisplayedOrders(ui, resolved)
    ui.Order = ui.Order or {}
    for id, group in pairs(resolved.groups or {}) do
        snapshotGroupOrder(ui.Order, id, group.items)
    end
end

--- Whether Folders first would separate a saved reorder from its target.
---@param plan ModListMovePlan
---@param order string[] Saved group order after the move
---@return boolean
local function groupingHidesPlacement(plan, order)
    ---@type ModListEntry[]
    local entries = {}
    for _, entry in ipairs(plan.destinationGroup.items) do
        local pinned = entry.pinned == true
        if entry.id == plan.item.id and plan.pinned ~= nil then pinned = plan.pinned == true end
        table.insert(entries, entry:CloneWithPinned(pinned))
    end
    sortResolvedGroup(entries, order, { mode = ModListPreferences.SORT_MANUAL, foldersFirst = true, usage = {} }, true)
    ---@type integer|nil, integer|nil
    local itemIndex, targetIndex
    local target = assert(plan.target)
    for index, entry in ipairs(entries) do
        if entry.id == plan.item.id then itemIndex = index end
        if entry.id == target.id then targetIndex = index end
    end
    -- MCM resolves first, so a drop that references it asks for the place after it.
    local after = plan.insertAfter or target:IsFixed()
    local offset = -1
    if after then offset = 1 end
    return assert(itemIndex) ~= assert(targetIndex) + offset
end

--- Save the view changes that belong to a saved reorder, or restore the layout when they fail.
---@param previous SavedModListUI|nil
---@param switchToManual boolean
---@param clearFoldersFirst boolean
---@return boolean saved
---@return ModListMoveFailure|nil reason
function ModListState:commitReorderView(previous, switchToManual, clearFoldersFirst)
    if self.preferences:ApplyReorder(switchToManual, clearFoldersFirst) then return true end
    if self.store.Set("UI", previous or {}) then return false, "save" end
    MCMWarn(
        0,
        "ModListState: Saved the new mod list layout, but could not save its order settings or restore the earlier layout."
    )
    return false, "partial"
end

--- Move an item using resolved group entries; target is nil to append.
--- A same-group reorder takes precedence over the view: it can switch to Manual and turn off Folders first.
--- Those view changes apply only after both documents save.
---@param item ResolvedModListEntry
---@param source string
---@param destination string
---@param target? ResolvedModListEntry
---@param resolved ResolvedModList
---@return boolean saved
---@return ModListMoveFailure|nil reason
function ModListState:Move(item, source, destination, target, resolved)
    if resolveEntry(resolved, source, item):IsFixed() then return false, "unavailable" end
    ---@type ModListMovePlan|nil, ModListMoveFailure|nil
    local plan, reason = planMove(item, source, destination, target, resolved)
    if not plan then return false, reason end
    ---@type ModListMovePlan
    local movePlan = plan
    local sameGroup = source == destination
    local switchesToManual = sameGroup and self.preferences:GetSortMode() ~= ModListPreferences.SORT_MANUAL
    -- Groups that hold both folders and mods can hide a cross-kind drop under Folders first.
    local mayConflict = sameGroup
        and plan.destinationGroup.canContainFolders
        and plan.target ~= nil
        and (plan.target:IsContainer() ~= plan.item:IsContainer() or plan.target:IsFixed())
        and self.preferences:GetFoldersFirst()
    local clearsFoldersFirst = false
    local previous = self.store.Get("UI")
    local saved = self:change(function(ui)
        if switchesToManual then
            snapshotDisplayedOrders(ui, resolved)
        elseif mayConflict then
            ui.Order = ui.Order or {}
            snapshotGroupOrder(ui.Order, destination, movePlan.destinationGroup.items)
        end
        applyMoveOrder(ui, movePlan)
        local order = ui.Order[destination]
        clearsFoldersFirst = mayConflict and groupingHidesPlacement(movePlan, order)
        applyMoveMembership(ui, movePlan)
        if movePlan.pinned ~= nil then movePlan.item:ApplyPin(ui, movePlan.pinned) end
    end)
    if not saved then return false, "save" end
    ---@cast previous SavedModListUI|nil
    return self:commitReorderView(previous, switchesToManual, clearsFoldersFirst)
end
