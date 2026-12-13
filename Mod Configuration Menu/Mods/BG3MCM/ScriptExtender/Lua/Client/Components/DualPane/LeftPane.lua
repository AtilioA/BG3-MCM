------------------------------------------------------------
-- LeftPane Component
-- Manages the left pane (menu) of the dual-pane layout.
------------------------------------------------------------
---@class ModListDragPayload
---@field kind "mod"|"folder"|"group"
---@field id string
---@field group string
---@field section boolean|nil True for a Pinned heading or boundary, whose reference entry only positions the drop

---@class MenuEntryUserData
---@field originalText? string

---@class LeftPane
---@field parent ExtuiTreeParent
---@field expandedGroups table<string, boolean>
---@field entryButtons table<string, ExtuiButton>
---@field modEntriesGroup ExtuiGroup|nil Holds only mod entries, so they can be rebuilt without touching other entries
---@field hiddenModsHeader ExtuiTree|nil Hidden mods header inside modEntriesGroup
---@field modEntryMenu ExtuiPopup|nil Right-click menu shared by all mod entries
---@field mods table<string, ModSettings>|nil Mods from the last RebuildModEntries call
---@field visibility ModListState
---@field activeUUID string|nil UUID of the highlighted entry
---@field mainDropTargets table<string, ExtuiButton|nil> Main-list destinations placed after their source groups
---@field newFolderId string|nil Folder created last; its header blinks once on the next render
---@field listSettings ModListSettings|nil Mod list section on MCM's Sidebar tab, once rendered
---@field namePopup ExtuiPopup|nil Folder name popup while it is open
---@field resolved ResolvedModList|nil Last resolved mod list
---@field listGeneration integer|nil Bumped on every rebuild so stale drag callbacks can tell
---@field New fun(parent: unknown): LeftPane
---@field AddMenuSeparator fun(self: LeftPane, text: unknown)
---@field CreateMenuButton fun(self: LeftPane, text: string, description: string|nil, uuid: string, parent: ExtuiTreeParent|nil): ExtuiButton
---@field OpenFromList fun(self: LeftPane, button: ExtuiButton, uuid: string)
---@field StartRankingSession fun(self: LeftPane)
---@field OpenFolderNamePopup fun(self: LeftPane, folderId: string|nil, modUUID: string|nil)
---@field SaveFolderName fun(self: LeftPane, text: string, folderId: string|nil, modUUID: string|nil, selectedFolder: ResolvedModListEntry|nil): boolean, string|nil
---@field resetEntryMenu fun(self: LeftPane): ExtuiPopup
---@field FinishModListChange fun(self: LeftPane, saved: boolean|nil)
---@field beginMenuPopup fun(self: LeftPane, titleText: string): ExtuiPopup
---@field OpenBlankSpaceMenu fun(self: LeftPane)
---@field OpenFolderMenu fun(self: LeftPane, folder: ResolvedModListEntry)
---@field OpenModEntryMenu fun(self: LeftPane, modUUID: string, isHidden: boolean)
---@field AddModMenuAction fun(self: LeftPane, label: string, action: function, selected: boolean|nil, ...)
---@field AddVisibilityAction fun(self: LeftPane, modUUID: string, isHidden: boolean)
---@field FindModGroup fun(self: LeftPane, modUUID: string): ResolvedModListEntry|nil, string
---@field AddOrganizationActions fun(self: LeftPane, modUUID: string, isHidden: boolean)
---@field ConfigureModListDrag fun(self: LeftPane, widget: ExtuiStyledRenderable, kind: "mod"|"folder"|"group", id: string, groupId: string, entry?: ModListEntry)
---@field ConfigureModListDropTarget fun(self: LeftPane, widget: ExtuiStyledRenderable, kind: string, id: string, groupId: string, section: boolean|nil)
---@field FlashBorder fun(self: LeftPane, widget: ExtuiStyledRenderable, color: vec4, generation: integer|nil)
---@field RefuseModListDrop fun(self: LeftPane, widget: ExtuiStyledRenderable, generation: integer|nil, reason: ModListMoveFailure)
---@field FindDropEntry fun(self: LeftPane, data: ModListDragPayload): ResolvedModListEntry|nil
---@field ApplyModListDrop fun(self: LeftPane, widget: ExtuiStyledRenderable, source: ModListDragPayload, generation: integer|nil)
---@field createModEntries fun(self: LeftPane, modUUIDs: string[], container: ExtuiTreeParent, isHidden: boolean, createdUUIDs: table<string, boolean>, groupId: string)
---@field ResolveModEntries fun(self: LeftPane, mods: table<string, ModSettings>): ResolvedModList
---@field RebuildModEntries fun(self: LeftPane, mods: table<string, ModSettings>): table<string, boolean>
---@field resolveGroup fun(self: LeftPane, groupOrId: ModListGroup|string): ModListGroup
---@field isGroupExpanded fun(self: LeftPane, groupOrId: ModListGroup|string): boolean
---@field setGroupExpanded fun(self: LeftPane, groupOrId: ModListGroup|string, expanded: boolean)
---@field RenderModListGroup fun(self: LeftPane, group: ModListGroup, label: string, createdUUIDs: table<string, boolean>, container?: ExtuiTreeParent): ExtuiTree
---@field CreateEmptyFolderDropTarget fun(self: LeftPane, cell: ExtuiTreeParent, folderId: string)
---@field renderFolderEntry fun(self: LeftPane, item: ResolvedModListEntry, container: ExtuiTreeParent, group: ModListGroup, createdUUIDs: table<string, boolean>)
---@field renderModEntry fun(self: LeftPane, item: ResolvedModListEntry, container: ExtuiTreeParent, group: ModListGroup, createdUUIDs: table<string, boolean>)
---@field RenderModListItems fun(self: LeftPane, container: ExtuiTreeParent, group: ModListGroup, createdUUIDs: table<string, boolean>)
---@field CreateMainDropTarget fun(self: LeftPane, sourceGroup: string, container?: ExtuiTreeParent)
---@field RenderHiddenGroup fun(self: LeftPane, group: ModListGroup, createdUUIDs: table<string, boolean>)
---@field CreateBlankSpaceMenuTarget fun(self: LeftPane)
---@field SetActiveItem fun(self: LeftPane, uuid: string)
---@field __index LeftPane
LeftPane = _Class:Create("LeftPane", nil, {
    parent = nil,
    modEntriesGroup = nil,
    hiddenModsHeader = nil,
    modEntryMenu = nil,
    mods = nil,
    visibility = nil,
    activeUUID = nil,
})
LeftPane.__index = LeftPane

-- Template that marks the menu item matching the author default, such as "Hide (Default)"
local DEFAULT_SUFFIX_HANDLE = "hcb10ab3d15cd177683b0b8c2076b4499ccdc"

-- Height of a mod list row; a negative width makes SE fill the available space.
local LIST_ROW_HEIGHT = 50
local LIST_STRETCH_WIDTH = -2
-- Height of a bulleted context menu row.
local MENU_ROW_HEIGHT = 28
-- White text used by menu buttons and popup titles.
local HEADER_TEXT_COLOR = { 255, 255, 255, 1 }
-- Styling shared by the folder-name and context popups.
local POPUP_STYLE = {
    windowPaddingX = 12,
    windowPaddingY = 10,
    itemSpacingX = 8,
    itemSpacingY = 6,
    minWidth = 200,
}
-- Vertical text alignment that centres a label on its row.
local TEXT_VERTICAL_CENTER = 0.5
-- Seconds that a mod-list notification stays on screen.
local NOTIFICATION_DURATION_S = 5
-- Border blink: fades in over this share of the duration, then out.
local FLASH_HALF_PROGRESS = 0.5
-- Horizontal gap between the widgets of a collapsing or separator header.
local HEADER_ITEM_SPACING_X = 8
-- Gap below the pinned heading.
local PINNED_HEADER_ITEM_SPACING_Y = 3
-- Padding inside the table cell that holds a group's entries.
local GROUP_CELL_PADDING_X = 4
local GROUP_CELL_PADDING_Y = 6
-- Component indexes of a vec4 colour.
local COLOR_BLUE_INDEX = 3
local COLOR_ALPHA_INDEX = 4

--- Create the left pane menu host.
---@param parent unknown
---@return LeftPane
function LeftPane.New(parent)
    local self = setmetatable({}, LeftPane)
    self.parent = parent -- Should:tm: be the menuScrollChildWindow
    self.expandedGroups = {}
    self.entryButtons = {}
    self.visibility = ModListState:New(MCM.Store)
    return self
end

--- Add a separator heading to the menu.
---@param text unknown
function LeftPane:AddMenuSeparator(text)
    IMGUIHelpers.AddSectionHeading(self.parent, text)
end

---@param text string
---@param description string|nil
---@param uuid string
---@param parent ExtuiTreeParent|nil Container for the button. Defaults to self.parent
---@return ExtuiButton
function LeftPane:CreateMenuButton(text, description, uuid, parent)
    local button = (parent or self.parent):AddButton(text)
    button.Size = { LIST_STRETCH_WIDTH, LIST_ROW_HEIGHT }
    button:SetStyle("ButtonTextAlign", 0, TEXT_VERTICAL_CENTER)
    button.IDContext = "MenuButton_" .. text .. "_" .. uuid
    button:SetColor("Text", Color.NormalizedRGBA(table.unpack(HEADER_TEXT_COLOR)))
    button.OnClick = function()
        self:OpenFromList(button, uuid)
    end
    if description and description ~= "" then
        IMGUIHelpers.AddTooltip(button, description, "MenuButton_" .. text .. "_" .. uuid .. "_TOOLTIP")
    end
    return button
end

--- The player's activation of a list entry; IMGUI runs OnClick for mouse, keyboard and controller alike.
--- API and restoration navigation skip this path, so only this path counts usage.
---@param button ExtuiButton
---@param uuid string
function LeftPane:OpenFromList(button, uuid)
    local changesPage = self.activeUUID ~= uuid
    -- Auto-reattach if mod is currently detached
    if DualPane.rightPane.detachedWindows[uuid] then DualPane.rightPane:ReattachModGroup(uuid) end
    DualPane:SwitchVisibleContent(button, uuid)
    -- Tools such as Hotkeys and Profiles have no entry in self.mods.
    if not changesPage or uuid == ModuleUUID or not (self.mods and self.mods[uuid]) then return end
    local preferences = self.visibility.preferences
    -- Usage modes reorder at once; RefreshRanks is false for Alphabetical and Manual.
    if preferences:RecordOpen(uuid) and preferences:RefreshRanks() then self:RebuildModEntries(self.mods) end
end

--- Re-rank when MCM closes or the visibility hotkey hides it.
function LeftPane:StartRankingSession()
    if self.visibility.preferences:RefreshRanks() and self.mods then self:RebuildModEntries(self.mods) end
end

-- Width of the folder name input
local FOLDER_NAME_INPUT_WIDTH = 320

---@param key string
---@param held boolean
local function holdSidebar(key, held)
    ---@type DualPaneController|nil
    local dualPane = DualPane
    if dualPane and dualPane.HoldSidebar then dualPane:HoldSidebar(key, held) end
end

--- Keep the sidebar open while the pointer is on a popup widget; a popup can extend outside the sidebar.
---@param widget ExtuiStyledRenderable
local function holdSidebarWhileHovered(widget)
    ---@type ExtuiTreeParent
    local renderable = widget
    renderable.OnHoverEnter = function()
        holdSidebar("menuRow", true)
    end
    renderable.OnHoverLeave = function()
        holdSidebar("menuRow", false)
    end
end

--- A click can close the popup without a hover leave, so the hold also ends with the click.
---@param row ExtuiStyledRenderable
---@param action fun()
local function setPopupRowAction(row, action)
    holdSidebarWhileHovered(row)
    ---@type ExtuiTreeParent
    local renderableRow = row
    renderableRow.OnClick = function()
        holdSidebar("menuRow", false)
        action()
    end
end

--- Create a sidebar popup with the MCM tooltip frame, so all sidebar popovers read as one family
---@param parent ExtuiTreeParent
---@param id string
---@return ExtuiPopup
local function addStyledPopup(parent, id)
    local popup = parent:AddPopup(id)
    popup:SetColor("Border", UIStyle.UnofficialColors["TooltipBorder"])
    -- Match the configured window opacity while avoiding the sidebar fade
    ---@type number
    local alpha = 1
    ---@type DualPaneController|nil
    local dualPane = DualPane
    if dualPane and dualPane.windowOpacity then alpha = dualPane.windowOpacity end
    popup:SetStyle("Alpha", alpha)
    popup:SetStyle("PopupBorderSize", 2)
    popup:SetStyle("WindowPadding", POPUP_STYLE.windowPaddingX, POPUP_STYLE.windowPaddingY)
    popup:SetStyle("ItemSpacing", POPUP_STYLE.itemSpacingX, POPUP_STYLE.itemSpacingY)
    popup:SetSizeConstraints({ POPUP_STYLE.minWidth, 0 })
    return popup
end

--- Collect all resolved folders from both Main and Hidden groups.
---@param resolved ResolvedModList|nil
---@return ResolvedModListEntry[]
local function resolvedFolders(resolved)
    local folders = {}
    if not resolved then return folders end
    for _, list in ipairs({ resolved.main, resolved.hidden }) do
        for _, entry in ipairs(list or {}) do
            if entry.IsContainer and entry:IsContainer() or entry.kind == ModListEntry.KIND_FOLDER then
                table.insert(folders, entry)
            end
        end
    end
    return folders
end

---@param folderId string|nil
---@param modUUID string|nil
function LeftPane:OpenFolderNamePopup(folderId, modUUID)
    if self.namePopup then self.namePopup:Destroy() end
    local popup = addStyledPopup(self.parent, "MCM_FolderName")
    self.namePopup = popup
    local initial = ""
    ---@type ResolvedModListEntry|nil
    local selectedFolder
    for _, folder in ipairs(resolvedFolders(self.resolved)) do
        if folder.id == folderId then
            initial = folder.name
            selectedFolder = folder
        end
    end
    local titleHandle = "h3528e5d91a66432f89f8a43cf3c33feac579"
    if folderId then titleHandle = "h24ca58cb5e534e658e3ff773c73b12c4e522" end
    local title = popup:AddText(Ext.Loca.GetTranslatedString(titleHandle))
    IMGUIHelpers.StyleLabel(title, "SectionTitle")
    popup:AddSeparator()
    popup:AddText(Ext.Loca.GetTranslatedString("h77a53621d61b4a3d92c841adaec0a86be116"))
    local input = popup:AddInputText("##MCM_FolderNameInput", initial)
    input.ItemWidth = FOLDER_NAME_INPUT_WIDTH
    input.EnterReturnsTrue = true
    -- Keep the sidebar open while the player types; the popup can close without an event, so the hold ends with the input focus
    input.OnActivate = function()
        holdSidebar("folderName", true)
    end
    input.OnDeactivate = function()
        holdSidebar("folderName", false)
    end
    local errorText = popup:AddText("")
    errorText:SetColor("Text", UIStyle.TextStyles.Error)
    errorText.Visible = false
    local function submit()
        ---@type boolean, string|nil
        local saved, message = self:SaveFolderName(input.Text, folderId, modUUID, selectedFolder)
        if not saved then
            errorText.Label = message or ""
            errorText.Visible = true
            return
        end
        holdSidebar("folderName", false)
        popup:Destroy()
        self.namePopup = nil
        self:RebuildModEntries(assert(self.mods))
    end
    ---@type ExtuiStyledRenderable
    local styledInput = input
    styledInput.OnChange = submit
    local save = popup:AddButton(Ext.Loca.GetTranslatedString("h7c4ad5e52894403493e8470672f35ebe429c"))
    save.Size = { -1, 0 }
    setPopupRowAction(save, submit)
    local cancel = popup:AddButton(Ext.Loca.GetTranslatedString("hb2cb29912b4449e29cf5f44be0101b2c311f"))
    cancel.Size = { -1, 0 }
    setPopupRowAction(cancel, function()
        holdSidebar("folderName", false)
        popup:Destroy()
        self.namePopup = nil
    end)
    popup:Open()
    input:Activate()
end

--- Validate and save a folder name without closing the editor on failure.
---@param text string
---@param folderId string|nil
---@param modUUID string|nil
---@param selectedFolder ResolvedModListEntry|nil
---@return boolean saved
---@return string|nil message
function LeftPane:SaveFolderName(text, folderId, modUUID, selectedFolder)
    local name = text:gsub("#", ""):match("^%s*(.-)%s*$")
    if name == "" then return false, Ext.Loca.GetTranslatedString("hc2051a2144174d438a0acb3adf71ff909a10") end
    for _, folder in ipairs(resolvedFolders(self.resolved)) do
        if folder.id ~= folderId and folder.name:lower() == name:lower() then
            return false, Ext.Loca.GetTranslatedString("h2c86290fc915472a86f8bc681f6b485d253b")
        end
    end
    ---@type boolean
    local saved
    if folderId then
        saved = self.visibility:RenameFolder(folderId, name, selectedFolder)
    else
        local id = self.visibility:NextFolderId(self.resolved)
        if not id then return false, Ext.Loca.GetTranslatedString("h3f26d5e1a4c74fd19a2b3c4d5e6f7890abcd") end
        saved = self.visibility:CreateFolder(id, name, nil, modUUID)
        if saved then
            -- This window may still remember a failed close for a deleted folder that had this ID.
            self.expandedGroups[id] = nil
            self.newFolderId = id
        end
    end
    ---@type string|nil
    local err = nil
    if not saved then err = Ext.Loca.GetTranslatedString("h3f26d5e1a4c74fd19a2b3c4d5e6f7890abcd") end
    return saved, err
end

--- Return the shared right-click menu, emptied
---@return ExtuiPopup
function LeftPane:resetEntryMenu()
    if not self.modEntryMenu then self.modEntryMenu = addStyledPopup(self.parent, "MCM_ModEntryMenu") end
    IMGUIHelpers.DestroyChildren(self.modEntryMenu)
    return self.modEntryMenu
end

--- Rebuild navigation after a menu action, or warn when its save was refused; the open settings page stays intact.
---@param saved boolean|nil False when the save was refused
function LeftPane:FinishModListChange(saved)
    if saved ~= false then
        self:RebuildModEntries(assert(self.mods))
        return
    end
    NotificationManager:CreateIMGUINotification({
        id = "MCM_ModListSave",
        severity = "warning",
        title = Ext.Loca.GetTranslatedString("h3f26d5e1a4c74fd19a2b3c4d5e6f7890abcd"),
        message = Ext.Loca.GetTranslatedString("h07852b32f9c54a09a559289344164f8ag005"),
        options = { duration = NOTIFICATION_DURATION_S, dontShowAgainButton = false },
        modUUID = ModuleUUID,
    })
end

--- Prepare the shared right-click popup with a styled title and separator.
---@private
---@param titleText string
---@return ExtuiPopup popup
function LeftPane:beginMenuPopup(titleText)
    local popup = self:resetEntryMenu()
    local title = popup:AddText(titleText)
    IMGUIHelpers.StyleLabel(title, "SectionTitle")
    holdSidebarWhileHovered(title)
    popup:AddSeparator()
    return popup
end

--- Append a bulleted selectable row to a context popup.
---@param popup ExtuiPopup
---@param label string
---@param action fun()
---@return ExtuiSelectable
local function addMenuRow(popup, label, action)
    popup:AddBulletText("")
    local row = popup:AddSelectable(label, nil, { 0, MENU_ROW_HEIGHT })
    row.SameLine = true
    setPopupRowAction(row, action)
    return row
end

--- Open the blank-space context menu for creating a new folder in the main list.
function LeftPane:OpenBlankSpaceMenu()
    local popup = self:beginMenuPopup(Ext.Loca.GetTranslatedString("hb06aed8109a44f689d9351a1c469d09ae769"))
    addMenuRow(popup, Ext.Loca.GetTranslatedString("h2e65dd988a5e44f38060c645f30dd7c53fa1"), function()
        self:OpenFolderNamePopup(nil, nil)
    end)
    popup:Open()
end

--- Delete a folder, clearing its expansion state when the save succeeds.
---@param pane LeftPane
---@param folder ResolvedModListEntry
---@return boolean
local function deleteFolder(pane, folder)
    local ids = {}
    for _, id in ipairs(folder.members or {}) do
        table.insert(ids, id)
    end
    local deleted = pane.visibility:DeleteFolder(folder.id, ids)
    if deleted then pane.expandedGroups[folder.id] = nil end
    return deleted
end

--- Toggle a folder's pin and save the choice.
---@param visibility ModListState
---@param folder ResolvedModListEntry
---@return boolean
local function toggleFolderPin(visibility, folder)
    return visibility:SetPinned(folder.id, not folder.pinned, "folder", folder)
end

--- Save a folder's hidden choice, clearing its expansion state when the save succeeds.
---@param visibility ModListState
---@param pane LeftPane
---@param folder ResolvedModListEntry
---@return boolean
local function setFolderHidden(visibility, pane, folder)
    local saved = visibility:SetHidden(folder.id, not folder.hidden, "folder", folder)
    ---@type table<string, boolean>|nil
    local expandedGroups = pane.expandedGroups
    if saved == true and expandedGroups then expandedGroups[folder.id] = nil end
    return saved
end

---@param folder ResolvedModListEntry
function LeftPane:OpenFolderMenu(folder)
    local name = VCString:InterpolateLocalizedMessage("h28a91f4d4dcb4a7ea27baed764cc50c8g001", folder.name or folder.id)
    local popup = self:beginMenuPopup(name)
    addMenuRow(popup, Ext.Loca.GetTranslatedString("h5387de4db5e84639ba0b992e7358f5de9bb1"), function()
        self:OpenFolderNamePopup(folder.id, nil)
    end)
    addMenuRow(popup, Ext.Loca.GetTranslatedString("hd504cdce3ff34f55a7fc0718b6788648a37e"), function()
        self:FinishModListChange(deleteFolder(self, folder))
    end)
    local pinHandle = "h9a9e01f5b3e7445da14639b5f43a0416bf07"
    if folder.pinned then pinHandle = "h145bc3f780224f429de5914b2c83fe2ef99b" end
    addMenuRow(popup, Ext.Loca.GetTranslatedString(pinHandle), function()
        self:FinishModListChange(toggleFolderPin(self.visibility, folder))
    end)
    local hiddenHandle = "h31655a10d04449dfb90946ebe22da383f8a2"
    if folder.hidden then hiddenHandle = "h541de1bd8d8d4be8a188742c9011da27b110" end
    addMenuRow(popup, Ext.Loca.GetTranslatedString(hiddenHandle), function()
        self:FinishModListChange(setFolderHidden(self.visibility, self, folder))
    end)
    popup:Open()
end

--- Detach the mod's content group, or reattach it when already detached.
---@param modUUID string
---@param isDetached boolean
local function toggleModDetach(modUUID, isDetached)
    if isDetached then
        DualPane.rightPane:ReattachModGroup(modUUID)
    else
        DualPane.rightPane:DetachModGroup(modUUID)
    end
end

--- Save a mod's visibility choice, or clear it to follow the author default.
---@param visibility ModListState
---@param modUUID string
---@param targetHidden boolean
---@param matchesDefault boolean
---@return boolean
local function saveVisibilityChoice(visibility, modUUID, targetHidden, matchesDefault)
    if matchesDefault then return visibility:UseDefault(modUUID) end
    return visibility:SetHidden(modUUID, targetHidden)
end

--- Toggle a mod's pin state and save the choice.
---@param visibility ModListState
---@param modUUID string
---@param pinned boolean Current pin state; the action toggles it
---@return boolean
local function toggleModPin(visibility, modUUID, pinned)
    return visibility:SetPinned(modUUID, not pinned)
end

--- Save a mod's folder membership from the list menu.
---@param visibility ModListState
---@param modUUID string
---@param folder string|false
---@param folderItem ResolvedModListEntry|nil
---@return boolean
local function setModFolder(visibility, modUUID, folder, folderItem)
    return visibility:SetFolder(modUUID, folder, folderItem)
end

--- Show the right-click menu for one mod entry; opening it does not select the mod
---@param modUUID string
---@param isHidden boolean Whether the entry is in Hidden mods
function LeftPane:OpenModEntryMenu(modUUID, isHidden)
    local menu = self:resetEntryMenu()
    local mods = assert(self.mods)
    local title = menu:AddText(mods[modUUID].blueprint:GetModName() or modUUID)
    IMGUIHelpers.StyleLabel(title, "SectionTitle")
    holdSidebarWhileHovered(title)
    menu:AddSeparator()
    local isDetached = DualPane.rightPane.detachedWindows[modUUID] ~= nil
    local detachHandle = "hee272f8489fe4bc7a5591935c5710013efc0"
    if isDetached then detachHandle = "h70c2cfe1a408491b8190b0bdfe7be9eb7116" end
    self:AddModMenuAction(Ext.Loca.GetTranslatedString(detachHandle), toggleModDetach, nil, modUUID, isDetached)
    if modUUID ~= ModuleUUID then
        menu:AddSeparator()
        self:AddVisibilityAction(modUUID, isHidden)
        self:AddOrganizationActions(modUUID, isHidden)
    end
    menu:Open()
end

--- Add a menu row that finishes the mod-list change its action makes.
---@param label string
---@param action function
---@param selected boolean|nil
---@param ... any Context passed to the action when the row is chosen
function LeftPane:AddModMenuAction(label, action, selected, ...)
    local menu = assert(self.modEntryMenu)
    local args = { ... }
    menu:AddBulletText("")
    local item = menu:AddSelectable(label, nil, { 0, MENU_ROW_HEIGHT })
    item.SameLine = true
    item.Selected = selected == true
    item.Disabled = selected == true
    item:SetStyle("SelectableTextAlign", 0, TEXT_VERTICAL_CENTER)
    setPopupRowAction(item, function()
        self:FinishModListChange(action(table.unpack(args)))
    end)
end

--- Returning to the author default removes the explicit player override.
---@param modUUID string
---@param isHidden boolean
function LeftPane:AddVisibilityAction(modUUID, isHidden)
    local targetHidden = not isHidden
    local mods = assert(self.mods)
    local authorHidden = mods[modUUID].blueprint:GetHiddenFromList() == true
    local matchesDefault = targetHidden == authorHidden
    local visibilityHandle = "h541de1bd8d8d4be8a188742c9011da27b110"
    if targetHidden then visibilityHandle = "h31655a10d04449dfb90946ebe22da383f8a2" end
    local label = Ext.Loca.GetTranslatedString(visibilityHandle)
    if matchesDefault then label = VCString:InterpolateLocalizedMessage(DEFAULT_SUFFIX_HANDLE, label) end
    self:AddModMenuAction(label, saveVisibilityChoice, nil, self.visibility, modUUID, targetHidden, matchesDefault)
end

--- Find the current displayed group, including the Hidden group before folder membership.
---@param modUUID string
---@return ResolvedModListEntry|nil entry
---@return string groupId
function LeftPane:FindModGroup(modUUID)
    for _, entry in ipairs((self.resolved or {}).main or {}) do
        if entry.id == modUUID then return entry, ModListState.MAIN_GROUP end
        for _, child in ipairs(entry.items or {}) do
            if child.id == modUUID then return child, entry.id end
        end
    end
    for _, entry in ipairs((self.resolved or {}).hidden or {}) do
        if entry.id == modUUID then return entry, ModListState.HIDDEN_GROUP end
        for _, child in ipairs(entry.items or {}) do
            if child.id == modUUID then return child, entry.id end
        end
    end
    return nil, ModListState.MAIN_GROUP
end

--- Offer pinning and membership actions for the selected mod's displayed group.
---@param modUUID string
---@param isHidden boolean
function LeftPane:AddOrganizationActions(modUUID, isHidden)
    local menu = assert(self.modEntryMenu)
    local current, currentGroup = self:FindModGroup(modUUID)
    if not current and isHidden then currentGroup = ModListState.HIDDEN_GROUP end
    local pinned = current and current.pinned == true
    local pinHandle = "h9a9e01f5b3e7445da14639b5f43a0416bf07"
    if pinned then pinHandle = "h145bc3f780224f429de5914b2c83fe2ef99b" end
    self:AddModMenuAction(Ext.Loca.GetTranslatedString(pinHandle), toggleModPin, nil, self.visibility, modUUID, pinned)
    menu:AddText(Ext.Loca.GetTranslatedString("ha573c62e2a4a4da1889f6c01adcb3d18e044"))
    self:AddModMenuAction(
        Ext.Loca.GetTranslatedString("hb06aed8109a44f689d9351a1c469d09ae769"),
        setModFolder,
        currentGroup == ModListState.MAIN_GROUP,
        self.visibility,
        modUUID,
        false
    )
    for _, folder in ipairs(resolvedFolders(self.resolved)) do
        self:AddModMenuAction(
            folder.name .. "##folder_" .. folder.id,
            setModFolder,
            currentGroup == folder.id,
            self.visibility,
            modUUID,
            folder.id,
            folder
        )
    end
    menu:AddBulletText("")
    local newFolder = menu:AddSelectable(
        Ext.Loca.GetTranslatedString("h2e65dd988a5e44f38060c645f30dd7c53fa1"),
        nil,
        { 0, MENU_ROW_HEIGHT }
    )
    newFolder.SameLine = true
    setPopupRowAction(newFolder, function()
        self:OpenFolderNamePopup(nil, modUUID)
    end)
end

--- Connect a sidebar item to the resolved state at the time of the drop.
---@param widget ExtuiStyledRenderable
---@param kind "mod"|"folder"|"group"
---@param id string
---@param groupId string
---@param entry? ModListEntry
function LeftPane:ConfigureModListDrag(widget, kind, id, groupId, entry)
    self:ConfigureModListDropTarget(widget, kind, id, groupId)
    local dragEntry = entry or ModListEntry.FromKind(kind, { id = id, name = id })
    widget.CanDrag = dragEntry ~= nil and dragEntry:CanDrag()
    local generation = self.listGeneration
    ---@type ExtuiButton|nil
    local dropTarget
    if widget.CanDrag and dragEntry then
        ---@type ExtuiTreeParent
        local renderable = widget
        renderable.OnDragStart = function(_, preview)
            holdSidebar("drag", true)
            preview:AddText((widget.Label:gsub("^> ", ""):gsub("##.*$", "")))
            -- Place the escape destination below its source group, keeping the dragged row in place.
            local group = self.resolved and self.resolved.groups and self.resolved.groups[groupId]
            if dragEntry:HasEscapeTarget(group) then
                dropTarget = self.mainDropTargets[groupId]
                if dropTarget then dropTarget.Visible = true end
            end
        end
        renderable.OnDragEnd = function()
            holdSidebar("drag", false)
            local currentGeneration = self.listGeneration
            if dropTarget and currentGeneration == generation then dropTarget.Visible = false end
        end
    end
end

--- Non-draggable section labels and empty rows use the same destination rules as entries.
---@param widget ExtuiStyledRenderable
---@param kind string
---@param id string
---@param groupId string
---@param section boolean|nil Whether the entry only positions a drop on a section divider
function LeftPane:ConfigureModListDropTarget(widget, kind, id, groupId, section)
    local data = widget.UserData or {}
    data.kind, data.id, data.group, data.section = kind, id, groupId, section
    widget.UserData = data
    widget.DragDropType = "MCM_ModList"
    widget.CanDrag = false
    local generation = self.listGeneration
    ---@type ExtuiTreeParent
    local renderable = widget
    renderable.OnDragDrop = function(_, source)
        if source.UserData then self:ApplyModListDrop(widget, source.UserData, generation) end
    end
end

-- REFACTOR: Handle loca just not unlike CPF
local DROP_REASON_HANDLES = {
    nested = "h07852b32f9c54a09a559289344164f8ag002",
    unchanged = "h07852b32f9c54a09a559289344164f8ag003",
    save = "h07852b32f9c54a09a559289344164f8ag005",
    unavailable = "h07852b32f9c54a09a559289344164f8ag006",
    partial = "h07852b32f9c54a09a559289344164f8ag008",
}

--- Fade a border in and out once, unless the list rebuilds first.
---@param widget ExtuiStyledRenderable
---@param color vec4
---@param generation integer|nil
function LeftPane:FlashBorder(widget, color, generation)
    -- Total length of one border blink
    local FLASH_DURATION_MS = 2000
    -- SE returns only explicit overrides; absent values need the sidebar's normal border style.
    local originalColor = widget:GetColor("Border")
    local originalSize = widget:GetStyle("FrameBorderSize")
    widget:SetStyle("FrameBorderSize", 1)
    local startTime = Ext.Timer.MonotonicTime()
    local function step()
        if self.listGeneration ~= generation then return end
        local progress = math.min((Ext.Timer.MonotonicTime() - startTime) / FLASH_DURATION_MS, 1)
        if progress < 1 then
            -- Ease in and out on each half
            local half = (1 - progress) * 2
            if progress < FLASH_HALF_PROGRESS then half = progress * 2 end
            widget:SetColor("Border", {
                color[1],
                color[2],
                color[COLOR_BLUE_INDEX],
                color[COLOR_ALPHA_INDEX] * Animation.EaseOutQuad(half),
            })
            Ext.Timer.WaitFor(0, step)
        else
            widget:SetColor("Border", originalColor or UIStyle.UnofficialColors["TooltipBorder"])
            widget:SetStyle("FrameBorderSize", originalSize or 0)
        end
    end
    step()
end

--- Explain a refused move and flash only the current generation of its target.
---@param widget ExtuiStyledRenderable
---@param generation integer|nil
---@param reason ModListMoveFailure
function LeftPane:RefuseModListDrop(widget, generation, reason)
    NotificationManager:CreateIMGUINotification({
        id = "MCM_ModListDrop",
        severity = "warning",
        title = Ext.Loca.GetTranslatedString("h07852b32f9c54a09a559289344164f8ag007"),
        message = Ext.Loca.GetTranslatedString(DROP_REASON_HANDLES[reason]),
        options = { duration = NOTIFICATION_DURATION_S, dontShowAgainButton = false },
        modUUID = ModuleUUID,
    })
    self:FlashBorder(widget, UIStyle.TextStyles.Error, generation)
end

--- Find an entry from the drag payload in the current resolved list.
---@param data ModListDragPayload
---@return ResolvedModListEntry|nil entry
function LeftPane:FindDropEntry(data)
    local group = self.resolved and self.resolved.groups and self.resolved.groups[data.group]
    if group then return group:FindEntry(data.id, data.kind) end
    return nil
end

--- Resolve the effective destination group ID and target entry for a drop payload.
---@param dragged ResolvedModListEntry
---@param target ResolvedModListEntry|nil
---@param destinationData ModListDragPayload
---@return string destination
---@return ResolvedModListEntry|nil target
local function resolveDropDestination(dragged, target, destinationData)
    -- A mod can enter a folder through its header; a section divider or folder drop reorders in the current group.
    local entersFolder = target ~= nil
        and target:IsContainer()
        and dragged:CanEnterFolder()
        and not destinationData.section
    if destinationData.kind == ModListGroup.KIND_GROUP or entersFolder then return destinationData.id, nil end
    return destinationData.group, target
end

--- Interpret header drops before asking the state owner to save the move.
---@param widget ExtuiStyledRenderable
---@param source ModListDragPayload
---@param generation integer|nil
function LeftPane:ApplyModListDrop(widget, source, generation)
    -- Resolve payload IDs again: the navigation may have rebuilt since dragging started.
    local destinationData = widget.UserData
    local dragged = self:FindDropEntry(source)
    local target = self:FindDropEntry(destinationData)
    if not dragged or (destinationData.kind ~= ModListGroup.KIND_GROUP and not target) then return end
    local destination
    destination, target = resolveDropDestination(dragged, target, destinationData)
    local resolved = assert(self.resolved)
    local destGroup = resolved.groups and resolved.groups[destination]
    ---@type boolean
    local allowed = true
    ---@type ModListMoveFailure|nil
    local refusal = nil
    if destGroup then
        allowed, refusal = destGroup:CanAccept(dragged)
    end
    if not allowed and refusal then
        self:RefuseModListDrop(widget, generation, refusal)
        return
    end
    local _, reason = self.visibility:Move(dragged, source.group, destination, target, resolved)
    if reason then self:RefuseModListDrop(widget, generation, reason) end
    -- Rebuild only for saved layouts, including a partial save; the current settings page stays intact.
    if not reason or reason == "partial" then
        if dragged:IsContainer() and source.group ~= destination and self.expandedGroups then
            self.expandedGroups[dragged.id] = nil
        end
        self:RebuildModEntries(assert(self.mods))
        if self.listSettings then self.listSettings:Sync() end
    end
end

--- Create mod entries in the given order
---@private
---@param modUUIDs string[]
---@param container ExtuiTreeParent
---@param isHidden boolean Whether the entries go in Hidden mods
---@param createdUUIDs table<string, boolean> Receives the UUIDs whose entry was created
---@param groupId string
function LeftPane:createModEntries(modUUIDs, container, isHidden, createdUUIDs, groupId)
    for _, modUUID in ipairs(modUUIDs) do
        -- Expects an error from a broken mod entry; the warning below logs it and the loop continues.
        local success, err = xpcall(function()
            local blueprint = assert(self.mods)[modUUID].blueprint
            local modDescription = VCString:AddNewlinesAfterPeriods(blueprint:GetModDescription())
            local button = self:CreateMenuButton(blueprint:GetModName() or modUUID, modDescription, modUUID, container)
            self.entryButtons[modUUID] = button
            self:ConfigureModListDrag(button, "mod", modUUID, groupId)
            button.OnRightClick = function()
                self:OpenModEntryMenu(modUUID, isHidden)
            end
        end, debug.traceback)
        if success then
            createdUUIDs[modUUID] = true
        else
            MCMWarn(0, "Error creating mod entry for %s: %s", modUUID, err)
        end
    end
end

--- Resolve navigation entries from blueprint defaults and saved player choices.
---@param mods table<string, ModSettings>
---@return ResolvedModList result
function LeftPane:ResolveModEntries(mods)
    ---@type table<string, ModListAuthorDefaults>
    local authorDefaults = {}
    for modUUID, modSettings in pairs(mods) do
        authorDefaults[modUUID] = {
            HiddenFromList = modSettings.blueprint and modSettings.blueprint:GetHiddenFromList(),
            ListFolder = modSettings.blueprint and modSettings.blueprint:GetListFolder(),
        }
    end
    local entries = {}
    for _, id in ipairs(MCMUtils.SortModsByName(mods)) do
        table.insert(entries, { id = id, name = mods[id].blueprint:GetModName() })
    end
    return self.visibility:Resolve(entries, authorDefaults)
end

--- Rebuild navigation while preserving the active settings page and group expansion.
---@param mods table<string, ModSettings>
---@return table<string, boolean> createdUUIDs
function LeftPane:RebuildModEntries(mods)
    if not self.modEntriesGroup then self.modEntriesGroup = self.parent:AddGroup("MCM_ModEntries") end
    local result = self:ResolveModEntries(mods)
    self.listGeneration = (self.listGeneration or 0) + 1
    IMGUIHelpers.DestroyChildren(self.modEntriesGroup)
    self.hiddenModsHeader = nil
    self.mods = mods
    self.resolved = result
    local createdUUIDs = {}
    self.entryButtons = {}
    self.mainDropTargets = {}
    -- A rebuild can destroy a drag source before its drag end event arrives
    holdSidebar("drag", false)
    -- Drop targets otherwise use the near-black style color, which is invisible on the sidebar
    self.modEntriesGroup:SetColor("DragDropTarget", UIStyle.UnofficialColors["TooltipBorder"])
    local groups = assert(result.groups)
    self:RenderModListItems(self.modEntriesGroup, groups[ModListState.MAIN_GROUP], createdUUIDs)
    self:RenderHiddenGroup(groups[ModListState.HIDDEN_GROUP], createdUUIDs)
    self:CreateBlankSpaceMenuTarget()
    if self.activeUUID then self:SetActiveItem(self.activeUUID) end
    return createdUUIDs
end

--- Resolve a ModListGroup from a group instance or string ID (used by unit tests without Resolve).
---@private
---@param groupOrId ModListGroup|string
---@return ModListGroup
function LeftPane:resolveGroup(groupOrId)
    if type(groupOrId) == "table" then return groupOrId end
    ---@cast groupOrId string
    local existing = self.resolved and self.resolved.groups and self.resolved.groups[groupOrId]
    if existing then return existing end
    local isHidden = groupOrId == ModListState.HIDDEN_GROUP
    return ModListGroup:New({
        id = groupOrId,
        defaultExpanded = not isHidden,
        persistExpanded = not isHidden,
        isHidden = isHidden,
    })
end

--- Keep the draggable header childless; SE checks container drops after rendering children.
--- Delegates expansion resolution to ModListGroup.
---@param groupOrId ModListGroup|string
---@return boolean
function LeftPane:isGroupExpanded(groupOrId)
    return self:resolveGroup(groupOrId):IsExpanded(self.expandedGroups, self.visibility.preferences)
end

--- Apply a player's open or close at once, and warn if a persistent save was refused.
---@param groupOrId ModListGroup|string
---@param expanded boolean
function LeftPane:setGroupExpanded(groupOrId, expanded)
    if not self:resolveGroup(groupOrId):SetExpanded(expanded, self.expandedGroups, self.visibility.preferences) then
        self:FinishModListChange(false)
    end
end

---@param group ModListGroup
---@param label string
---@param createdUUIDs table<string, boolean>
---@param container? ExtuiTreeParent
---@return ExtuiTree header
function LeftPane:RenderModListGroup(group, label, createdUUIDs, container)
    local parent = assert(container or self.modEntriesGroup)
    local header = parent:AddTree(label)
    header.CollapsingHeader = true
    if group.isHidden then
        IMGUIHelpers.StyleLabel(header, "SectionTitle")
    else
        IMGUIHelpers.ApplyTextStyle(header, "SettingTitle")
    end
    local expanded = self:isGroupExpanded(group)
    if expanded then header:SetStyle("ItemSpacing", HEADER_ITEM_SPACING_X, 2) end
    local box = parent:AddTable("MCM_Group_" .. group.id, 1)
    box.BordersOuter = true
    box.RowBg = true
    box:SetColor("TableBorderStrong", UIStyle.UnofficialColors["GroupBoxBorder"])
    box:SetColor("TableRowBg", UIStyle.UnofficialColors["GroupBoxBg"])
    local cellPaddingX = GROUP_CELL_PADDING_X
    if group.isHidden then cellPaddingX = 2 end
    box:SetStyle("CellPadding", cellPaddingX, GROUP_CELL_PADDING_Y)
    box.Visible = expanded
    header:SetOpen(expanded, "Always")
    ---@type ExtuiTreeParent
    local treeHeader = header
    treeHeader.OnExpand = function()
        self:setGroupExpanded(group, true)
        header:SetStyle("ItemSpacing", HEADER_ITEM_SPACING_X, 2)
        box.Visible = true
    end
    treeHeader.OnCollapse = function()
        self:setGroupExpanded(group, false)
        box.Visible = false
        -- Recreate the header to restore inherited spacing; SE cannot unset the override.
        self:RebuildModEntries(assert(self.mods))
    end
    local cell = box:AddRow():AddCell()
    if not group.isHidden and #group.items == 0 then self:CreateEmptyFolderDropTarget(cell, group.id) end
    self:RenderModListItems(cell, group, createdUUIDs)
    self:CreateMainDropTarget(group.id, parent)
    if group.id == self.newFolderId then
        self.newFolderId = nil
        self:FlashBorder(header, UIStyle.UnofficialColors["TooltipBorder"], self.listGeneration)
    end
    return header
end

--- Give the entire empty-folder row a drop target
---@param cell ExtuiTreeParent
---@param folderId string
function LeftPane:CreateEmptyFolderDropTarget(cell, folderId)
    -- Selectable uses zero for available width; negative widths collapse its hit area.
    local target = cell:AddSelectable(
        Ext.Loca.GetTranslatedString("hb54d982efdb448d18ff18a5930b68857g892"),
        nil,
        { 0, LIST_ROW_HEIGHT }
    )
    target.IDContext = "MCM_EmptyFolder_" .. folderId
    target:SetColor("Text", UIStyle.TextStyles.SettingDescription)
    self:ConfigureModListDropTarget(target, "group", folderId, folderId)
end

--- Add the styled label above a group's pinned entries.
---@param container ExtuiTreeParent
---@return ExtuiSeparatorText pinnedHeader
local function addPinnedHeader(container)
    local pinnedHeader =
        IMGUIHelpers.AddSectionHeading(container, Ext.Loca.GetTranslatedString("h3cccb7751f1e4b80955f55634c6a55fc524c"))
    pinnedHeader.PositionOffset = { 0, -1 }
    pinnedHeader:SetColor("Separator", UIStyle.UnofficialColors.PinnedHeaderSeparator)
    pinnedHeader:SetStyle("SeparatorTextBorderSize", 1)
    pinnedHeader:SetStyle("SeparatorTextPadding", UIStyle.Styles.SeparatorTextPadding[1], 0)
    pinnedHeader:SetStyle("ItemSpacing", HEADER_ITEM_SPACING_X, PINNED_HEADER_ITEM_SPACING_Y)
    return pinnedHeader
end

---@private
---@param item ResolvedModListEntry
---@param container ExtuiTreeParent
---@param group ModListGroup
---@param createdUUIDs table<string, boolean>
function LeftPane:renderFolderEntry(item, container, group, createdUUIDs)
    local folderGroup = self:resolveGroup(item.id)
    local header = self:RenderModListGroup(
        folderGroup,
        (item.name or item.id):gsub("#", "") .. "##folder_" .. item.id,
        createdUUIDs,
        container
    )
    self:ConfigureModListDrag(header, ModListEntry.KIND_FOLDER, item.id, group.id, item)
    header.OnRightClick = function()
        self:OpenFolderMenu(item)
    end
end

---@private
---@param item ResolvedModListEntry
---@param container ExtuiTreeParent
---@param group ModListGroup
---@param createdUUIDs table<string, boolean>
function LeftPane:renderModEntry(item, container, group, createdUUIDs)
    self:createModEntries({ item.id }, container, group.isHidden, createdUUIDs, group.id)
end

---@type table<string, fun(self: LeftPane, item: ResolvedModListEntry, container: ExtuiTreeParent, group: ModListGroup, createdUUIDs: table<string, boolean>)>
local ENTRY_RENDERERS = {
    [ModListEntry.KIND_FOLDER] = LeftPane.renderFolderEntry,
    [ModListEntry.KIND_MOD] = LeftPane.renderModEntry,
}

--- Separate pinned entries only when unpinned entries follow in this group.
---@param container ExtuiTreeParent
---@param group ModListGroup
---@param createdUUIDs table<string, boolean>
function LeftPane:RenderModListItems(container, group, createdUUIDs)
    local items = group.items
    for i, item in ipairs(items) do
        local pinned = item.pinned == true
        if pinned and i == 1 then
            self:ConfigureModListDropTarget(addPinnedHeader(container), item.kind, item.id, group.id, true)
        end
        local renderer = ENTRY_RENDERERS[item.kind]
        if renderer then renderer(self, item, container, group, createdUUIDs) end
        local nextItem = items[i + 1]
        if pinned == true and nextItem ~= nil and nextItem.pinned ~= true then
            local separator = container:AddSeparator()
            self:ConfigureModListDropTarget(separator, nextItem.kind, nextItem.id, group.id, true)
        end
    end
end

--- Append a hidden destination after each folder or Hidden group, revealed only for its own drag.
---@param sourceGroup string
---@param container? ExtuiTreeParent
function LeftPane:CreateMainDropTarget(sourceGroup, container)
    local parent = assert(container or self.modEntriesGroup)
    local target = parent:AddButton(Ext.Loca.GetTranslatedString("hb06aed8109a44f689d9351a1c469d09ae769"))
    target.IDContext = "MCM_MainDrop_" .. sourceGroup
    target.Size = { LIST_STRETCH_WIDTH, LIST_ROW_HEIGHT }
    target.Visible = false
    target:SetColor("Button", UIStyle.Colors["FrameBg"])
    target:SetColor("Border", UIStyle.UnofficialColors["TooltipBorder"])
    target:SetStyle("FrameBorderSize", 1)
    self:ConfigureModListDropTarget(target, "group", ModListState.MAIN_GROUP, ModListState.MAIN_GROUP)
    self.mainDropTargets[sourceGroup] = target
end

--- Hidden mods always follow all ordinary groups.
---@param group ModListGroup
---@param createdUUIDs table<string, boolean>
function LeftPane:RenderHiddenGroup(group, createdUUIDs)
    if #group.items > 0 then
        local entriesGroup = assert(self.modEntriesGroup)
        entriesGroup:AddSeparator()
        self.hiddenModsHeader = self:RenderModListGroup(
            group,
            VCString:InterpolateLocalizedMessage("h31b35bbef8544e26b213f5a93c926ecc7865", group:CountMods()),
            createdUUIDs
        )
        self:ConfigureModListDrag(self.hiddenModsHeader, "group", group.id, group.id)
    else
        self.expandedGroups[group.id] = false
    end
end

--- A childless item receives its own right click; containers see their last child instead.
function LeftPane:CreateBlankSpaceMenuTarget()
    local entriesGroup = assert(self.modEntriesGroup)
    local blank = entriesGroup:AddButton("##MCM_SidebarBlank")
    blank.Size = { -1, -1 }
    blank:SetColor("Button", { 0, 0, 0, 0 })
    blank:SetColor("ButtonHovered", { 0, 0, 0, 0 })
    blank:SetColor("ButtonActive", { 0, 0, 0, 0 })
    blank.OnRightClick = function()
        self:OpenBlankSpaceMenu()
    end
end

--- Highlight the entry if its IDContext ends with the UUID; otherwise restore its normal look
---@param entry ExtuiStyledRenderable A menu entry, a mod entry, or a Hidden mods entry
---@param uuid string
---@return nil
local function applyActiveState(entry, uuid)
    ---@type MenuEntryUserData
    local userData = entry.UserData or {}
    entry.UserData = userData
    if entry.IDContext and entry.IDContext:sub(-#uuid) == uuid then
        local originalText = userData.originalText or entry.Label
        userData.originalText = originalText
        entry.Label = "> " .. originalText
        entry:SetColor("Button", UIStyle.Colors["ButtonActive"])
    else
        if userData.originalText then entry.Label = userData.originalText end
        entry:SetColor("Button", UIStyle.Colors["Button"])
    end
end

---@param uuid string
function LeftPane:SetActiveItem(uuid)
    self.activeUUID = uuid
    for _, child in ipairs(self.parent.Children or {}) do
        if child ~= self.modEntriesGroup and child ~= self.modEntryMenu then applyActiveState(child, uuid) end
    end
    for _, button in pairs(self.entryButtons or {}) do
        applyActiveState(button, uuid)
    end
end
