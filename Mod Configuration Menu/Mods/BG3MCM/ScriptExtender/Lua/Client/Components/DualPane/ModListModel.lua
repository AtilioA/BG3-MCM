------------------------------------------------------------
-- ModListModel
-- Domain objects for resolved mod-list groups and entries (mods and folders).
------------------------------------------------------------

---@class ModListModEntryProps
---@field id string
---@field name string
---@field pinned? boolean

---@class ModListFolderEntryProps
---@field id string
---@field name string
---@field pinned? boolean
---@field hidden? boolean
---@field suggested? string
---@field virtual? boolean
---@field items? ModListEntry[]
---@field members? string[]

---@class ModListGroupProps
---@field id string
---@field items? ModListEntry[]
---@field canContainFolders? boolean
---@field defaultExpanded? boolean
---@field persistExpanded? boolean
---@field isHidden? boolean
---@field folder? ModListFolderEntry

---@class ModListEntry
---@field kind "mod"|"folder"
---@field id string
---@field name? string
---@field pinned? boolean
---@field hidden? boolean
---@field suggested? string
---@field virtual? boolean
---@field items? ModListEntry[]
---@field members? string[]
---@field KIND_MOD "mod"
---@field KIND_FOLDER "folder"
---@field IsFixed fun(self: ModListEntry): boolean
---@field CanDrag fun(self: ModListEntry): boolean
---@field IsContainer fun(self: ModListEntry): boolean
---@field CanEnterFolder fun(self: ModListEntry): boolean
---@field HasEscapeTarget fun(self: ModListEntry, _group: ModListGroup|nil): boolean
---@field CloneWithPinned fun(self: ModListEntry, _pinned: boolean): ModListEntry
---@field CountMods fun(self: ModListEntry): integer
---@field UsageScore fun(self: ModListEntry, _records: table<string, ModListUsageRecord|nil>): integer, integer
---@field ApplyPin fun(self: ModListEntry, _ui: SavedModListUI, _pinned: boolean)
---@field ApplyHidden fun(self: ModListEntry, _ui: SavedModListUI, _hidden: boolean)
---@field ApplyMove fun(self: ModListEntry, _ui: SavedModListUI, _destination: ModListGroup)
---@field FromKind fun(kind: string|nil, props: ModListFolderEntryProps): ModListEntry|nil
ModListEntry = _Class:Create("ModListEntry", nil, {
    kind = "mod",
    id = "",
    name = "",
    pinned = false,
})

---@type "mod"
ModListEntry.KIND_MOD = "mod"
---@type "folder"
ModListEntry.KIND_FOLDER = "folder"

--- Whether this entry is fixed at the top of Main and cannot be moved or hidden.
---@param _self ModListEntry
---@return boolean
function ModListEntry.IsFixed(_self)
    return false
end

--- Whether the player can drag this entry in the sidebar.
---@param _self ModListEntry
---@return boolean
function ModListEntry.CanDrag(_self)
    return true
end

--- Whether this entry acts as a folder container for other entries.
---@param _self ModListEntry
---@return boolean
function ModListEntry.IsContainer(_self)
    return false
end

--- Whether dropping this entry onto a folder header moves it inside that folder.
---@param _self ModListEntry
---@return boolean
function ModListEntry.CanEnterFolder(_self)
    return false
end

--- Whether dragging this entry out of the given group should reveal the Main-list escape target.
---@param _self ModListEntry
---@param _group ModListGroup|nil
---@return boolean
function ModListEntry.HasEscapeTarget(_self, _group)
    return false
end

--- Create a shallow copy with an overridden pin state for simulated sorting.
---@param _pinned boolean
---@return ModListEntry
function ModListEntry:CloneWithPinned(_pinned)
    return self
end

--- Number of mods this entry contributes to a group's mod count.
---@param _self ModListEntry
---@return integer
function ModListEntry.CountMods(_self)
    return 0
end

--- Compute last-used sequence and total open count for sorting.
---@param _self ModListEntry
---@param _records table<string, ModListUsageRecord|nil>
---@return integer last
---@return integer count
function ModListEntry.UsageScore(_self, _records)
    return 0, 0
end

--- Apply a pin toggle to a mutable copy of the saved UI state.
---@param _self ModListEntry
---@param _ui SavedModListUI
---@param _pinned boolean
function ModListEntry.ApplyPin(_self, _ui, _pinned) end

--- Apply a visibility toggle to a mutable copy of the saved UI state.
---@param _self ModListEntry
---@param _ui SavedModListUI
---@param _hidden boolean
function ModListEntry.ApplyHidden(_self, _ui, _hidden) end

--- Apply membership changes when moved into a different group.
---@param _self ModListEntry
---@param _ui SavedModListUI
---@param _destination ModListGroup
function ModListEntry.ApplyMove(_self, _ui, _destination) end

---@class ModListModEntry : ModListEntry
---@field New fun(self: ModListModEntry, props: ModListModEntryProps): ModListModEntry
---@field IsFixed fun(self: ModListModEntry): boolean
---@field CanDrag fun(self: ModListModEntry): boolean
---@field CanEnterFolder fun(self: ModListModEntry): boolean
---@field HasEscapeTarget fun(self: ModListModEntry, _group: ModListGroup|nil): boolean
---@field CloneWithPinned fun(self: ModListModEntry, pinned: boolean): ModListModEntry
---@field CountMods fun(self: ModListModEntry): integer
---@field UsageScore fun(self: ModListModEntry, records: table<string, ModListUsageRecord|nil>): integer, integer
---@field ApplyPin fun(self: ModListModEntry, ui: SavedModListUI, pinned: boolean)
---@field ApplyHidden fun(self: ModListModEntry, ui: SavedModListUI, hidden: boolean)
---@field ApplyMove fun(self: ModListModEntry, ui: SavedModListUI, destination: ModListGroup)
ModListModEntry = _Class:Create("ModListModEntry", ModListEntry, {
    kind = "mod",
})

---@param _self ModListModEntry
---@param props ModListModEntryProps
---@return ModListModEntry
function ModListModEntry.New(_self, props)
    return _MetaClass.New(ModListModEntry, {
        kind = "mod",
        id = props.id,
        name = props.name,
        pinned = props.pinned == true,
    })
end

---@return boolean
function ModListModEntry:IsFixed()
    return self.id == ModuleUUID
end

---@return boolean
function ModListModEntry:CanDrag()
    return not self:IsFixed()
end

---@param _self ModListModEntry
---@return boolean
function ModListModEntry.CanEnterFolder(_self)
    return true
end

---@param _self ModListModEntry
---@param _group ModListGroup|nil
---@return boolean
function ModListModEntry.HasEscapeTarget(_self, _group)
    return true
end

---@param pinned boolean
---@return ModListModEntry
function ModListModEntry:CloneWithPinned(pinned)
    return ModListModEntry:New({ id = self.id, name = self.name or self.id, pinned = pinned })
end

---@param _self ModListModEntry
---@return integer
function ModListModEntry.CountMods(_self)
    return 1
end

---@param records table<string, ModListUsageRecord|nil>
---@return integer last
---@return integer count
function ModListModEntry:UsageScore(records)
    local record = records[self.id]
    local last = 0
    local count = 0
    if record then
        last = record.Last or 0
        count = record.Count or 0
    end
    return last, count
end

---@param ui SavedModListUI
---@param pinned boolean
function ModListModEntry:ApplyPin(ui, pinned)
    ui.Mods = ui.Mods or {}
    ui.Mods[self.id] = ui.Mods[self.id] or {}
    if pinned then
        ui.Mods[self.id].Pinned = true
    else
        ui.Mods[self.id].Pinned = nil
    end
end

---@param ui SavedModListUI
---@param hidden boolean
function ModListModEntry:ApplyHidden(ui, hidden)
    ui.Mods = ui.Mods or {}
    ui.Mods[self.id] = ui.Mods[self.id] or {}
    ui.Mods[self.id].HiddenFromList = hidden
end

--- Moving to Hidden retains folder membership; other destinations reveal the mod and update its folder.
---@param ui SavedModListUI
---@param destination ModListGroup
function ModListModEntry:ApplyMove(ui, destination)
    ui.Mods = ui.Mods or {}
    local choice = ui.Mods[self.id] or {}
    ui.Mods[self.id] = choice
    choice.HiddenFromList = destination.isHidden
    if not destination.isHidden then
        if destination.folder then
            choice.Folder = destination.id
        else
            choice.Folder = false
        end
    end
end

---@class ModListFolderEntry : ModListEntry
---@field name string
---@field hidden boolean
---@field suggested? string
---@field virtual? boolean
---@field items ModListEntry[]
---@field members string[]
---@field New fun(self: ModListFolderEntry, props: ModListFolderEntryProps): ModListFolderEntry
---@field EnsureSaved fun(self: ModListFolderEntry, ui: SavedModListUI): SavedModListFolder
---@field CountMods fun(self: ModListFolderEntry): integer
---@field IsContainer fun(self: ModListFolderEntry): boolean
---@field HasEscapeTarget fun(self: ModListFolderEntry, group: ModListGroup|nil): boolean
---@field CloneWithPinned fun(self: ModListFolderEntry, pinned: boolean): ModListFolderEntry
---@field UsageScore fun(self: ModListFolderEntry, records: table<string, ModListUsageRecord|nil>): integer, integer
---@field ApplyPin fun(self: ModListFolderEntry, ui: SavedModListUI, pinned: boolean)
---@field ApplyHidden fun(self: ModListFolderEntry, ui: SavedModListUI, hidden: boolean)
---@field ApplyMove fun(self: ModListFolderEntry, ui: SavedModListUI, destination: ModListGroup)
---@field ToGroup fun(self: ModListFolderEntry): ModListGroup
ModListFolderEntry = _Class:Create("ModListFolderEntry", ModListEntry, {
    kind = "folder",
    hidden = false,
    suggested = nil,
    virtual = nil,
    items = nil,
    members = nil,
})

---@param _self ModListFolderEntry
---@param props ModListFolderEntryProps
---@return ModListFolderEntry
function ModListFolderEntry.New(_self, props)
    return _MetaClass.New(ModListFolderEntry, {
        kind = "folder",
        id = props.id,
        name = props.name,
        pinned = props.pinned == true,
        hidden = props.hidden == true,
        suggested = props.suggested,
        virtual = props.virtual,
        items = props.items or {},
        members = props.members or {},
    })
end

--- Materialize this folder in saved state if it is currently virtual.
---@param ui SavedModListUI
---@return SavedModListFolder
function ModListFolderEntry:EnsureSaved(ui)
    ui.Folders = ui.Folders or {}
    ui.Folders[self.id] = ui.Folders[self.id] or { Name = self.name, Suggested = self.suggested }
    return ui.Folders[self.id]
end

---@return integer
function ModListFolderEntry:CountMods()
    return #self.items
end

---@param _self ModListFolderEntry
---@return boolean
function ModListFolderEntry.IsContainer(_self)
    return true
end

---@param _self ModListFolderEntry
---@param group ModListGroup|nil
---@return boolean
function ModListFolderEntry.HasEscapeTarget(_self, group)
    return group ~= nil and group.isHidden
end

---@param pinned boolean
---@return ModListFolderEntry
function ModListFolderEntry:CloneWithPinned(pinned)
    return ModListFolderEntry:New({
        id = self.id,
        name = self.name or self.id,
        pinned = pinned,
        items = self.items,
    })
end

--- Derive usage from visible members, so opening a folder never counts as use.
---@param records table<string, ModListUsageRecord|nil>
---@return integer last
---@return integer count
function ModListFolderEntry:UsageScore(records)
    local last, count = 0, 0
    for _, item in ipairs(self.items) do
        local itemLast, itemCount = item:UsageScore(records)
        if itemLast > last then last = itemLast end
        count = count + itemCount
    end
    return last, count
end

---@param ui SavedModListUI
---@param pinned boolean
function ModListFolderEntry:ApplyPin(ui, pinned)
    local saved = self:EnsureSaved(ui)
    if pinned then
        saved.Pinned = true
    else
        saved.Pinned = nil
    end
end

---@param ui SavedModListUI
---@param hidden boolean
function ModListFolderEntry:ApplyHidden(ui, hidden)
    local saved = self:EnsureSaved(ui)
    if hidden then
        saved.HiddenFromList = true
    else
        saved.HiddenFromList = nil
    end
end

---@param ui SavedModListUI
---@param destination ModListGroup
function ModListFolderEntry:ApplyMove(ui, destination)
    self:ApplyHidden(ui, destination.isHidden)
end

local ENTRY_CLASSES = {
    [ModListEntry.KIND_MOD] = ModListModEntry,
    [ModListEntry.KIND_FOLDER] = ModListFolderEntry,
}

--- Instantiate the concrete entry subclass for a kind string, or nil for non-entry kinds.
---@param kind string|nil
---@param props ModListFolderEntryProps
---@return ModListEntry|nil
function ModListEntry.FromKind(kind, props)
    local cls = ENTRY_CLASSES[kind or ModListEntry.KIND_MOD]
    if not cls then return nil end
    return cls:New(props)
end

---@class ModListGroup
---@field id string
---@field items ModListEntry[]
---@field canContainFolders boolean
---@field defaultExpanded boolean
---@field persistExpanded boolean
---@field isHidden boolean
---@field folder? ModListFolderEntry
---@field KIND_GROUP "group"
---@field New fun(self: ModListGroup, props: ModListGroupProps): ModListGroup
---@field CanAccept fun(self: ModListGroup, entry: ModListEntry): boolean, ModListMoveFailure|nil
---@field CountMods fun(self: ModListGroup): integer
---@field FindEntry fun(self: ModListGroup, id: string, kind?: string): ModListEntry|nil, integer|nil
---@field IsExpanded fun(self: ModListGroup, windowState: table<string, boolean>, preferences: ModListPreferences): boolean
---@field SetExpanded fun(self: ModListGroup, expanded: boolean, windowState: table<string, boolean>, preferences: ModListPreferences): boolean
ModListGroup = _Class:Create("ModListGroup", nil, {
    id = "",
    items = nil,
    canContainFolders = false,
    defaultExpanded = true,
    persistExpanded = false,
    isHidden = false,
    folder = nil,
})

---@type "group"
ModListGroup.KIND_GROUP = "group"

---@param _self ModListGroup
---@param props ModListGroupProps
---@return ModListGroup
function ModListGroup.New(_self, props)
    return _MetaClass.New(ModListGroup, {
        id = props.id,
        items = props.items or {},
        canContainFolders = props.canContainFolders == true,
        defaultExpanded = props.defaultExpanded ~= false,
        persistExpanded = props.persistExpanded == true,
        isHidden = props.isHidden == true,
        folder = props.folder,
    })
end

--- Create the container view for a folder entry.
---@return ModListGroup
function ModListFolderEntry:ToGroup()
    return ModListGroup:New({
        id = self.id,
        items = self.items,
        canContainFolders = false,
        defaultExpanded = not self.hidden,
        persistExpanded = not self.hidden,
        isHidden = false,
        folder = self,
    })
end

--- Whether this group can receive the given entry.
---@param entry ModListEntry
---@return boolean allowed
---@return ModListMoveFailure|nil reason
function ModListGroup:CanAccept(entry)
    if entry:IsContainer() and not self.canContainFolders then return false, "nested" end
    return true, nil
end

--- Count all mods contained directly or inside nested folders in this group.
---@return integer
function ModListGroup:CountMods()
    local count = 0
    for _, entry in ipairs(self.items) do
        count = count + entry:CountMods()
    end
    return count
end

--- Find an entry by ID and optional kind, returning the entry and its 1-based position.
---@param id string
---@param kind? string
---@return ModListEntry|nil entry
---@return integer|nil position
function ModListGroup:FindEntry(id, kind)
    for index, entry in ipairs(self.items) do
        if entry.id == id and (kind == nil or entry.kind == kind) then return entry, index end
    end
    return nil, nil
end

--- Resolve whether this group is currently expanded using window state, saved preferences, or default.
---@param windowState table<string, boolean>
---@param preferences ModListPreferences
---@return boolean
function ModListGroup:IsExpanded(windowState, preferences)
    local current = windowState[self.id]
    if current ~= nil then return current == true end
    if self.persistExpanded then return preferences:IsFolderExpanded(self.id) end
    return self.defaultExpanded
end

--- Apply an open/closed toggle to window state and, when persistent, save it to preferences.
--- Collapsing a hidden container resets nested folders so reopening reveals them collapsed.
---@param expanded boolean
---@param windowState table<string, boolean>
---@param preferences ModListPreferences
---@return boolean saved False when persisting to preferences was refused
function ModListGroup:SetExpanded(expanded, windowState, preferences)
    windowState[self.id] = expanded
    if self.isHidden and not expanded then
        for _, entry in ipairs(self.items) do
            if entry:IsContainer() then windowState[entry.id] = nil end
        end
    end
    if self.persistExpanded then return preferences:SetFolderExpanded(self.id, expanded) end
    return true
end
