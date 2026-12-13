---@type NativeKeybindings
local NativeKeybindings = Ext.Require("Client/Helpers/Keybindings/NativeKeybindings.lua")

-- Dark plate behind the binding label.
local BINDING_BUTTON_COLOR = { 18, 18, 18, 1 }
-- Gap above and below a category header.
local CATEGORY_HEADER_PADDING = 5

---@class NativeKeybindingCategoryAction
---@field ActionId string?
---@field ActionName string?
---@field Description string?
---@field Bindings NativeKeybindingBinding[]?

---@class NativeKeybindingCategory
---@field CategoryName string?
---@field Actions NativeKeybindingCategoryAction[]

---@class SortedNativeCategory
---@field original NativeKeybindingCategory
---@field translatedName string

---@class SortedNativeAction
---@field action NativeKeybindingCategoryAction
---@field displayName string

---@class NativeKeybindingDynamicElements
---@field ModHeaders ExtuiCollapsingHeader[]
---@field NoResultsText ExtuiText|nil

---@class NativeKeybindingWidgetState
---@field Group ExtuiGroup
---@field DynamicElements NativeKeybindingDynamicElements
---@field SearchText string

---@class NativeKeybindingIMGUIWidget: IMGUIWidget
---@field Widget NativeKeybindingWidgetState
---@field private _searchSubscription? Subscription
---@field new fun(self: NativeKeybindingIMGUIWidget, group: ExtuiGroup): NativeKeybindingIMGUIWidget
---@field ClearDynamicElements fun(self: NativeKeybindingIMGUIWidget)
---@field Destroy fun(self: NativeKeybindingIMGUIWidget)
---@field RefreshUI fun(self: NativeKeybindingIMGUIWidget)
---@field SortCategoriesByTranslatedName fun(categories: NativeKeybindingCategory[]): SortedNativeCategory[]
---@field SortActionsByTranslatedName fun(actions: NativeKeybindingCategoryAction[]): SortedNativeAction[]
---@field RenderKeybindingCell fun(cell: ExtuiTableCell, action: NativeKeybindingCategoryAction)
---@field RenderCategory fun(nativeHeader: ExtuiCollapsingHeader, categoryItem: SortedNativeCategory)
---@field RenderKeybindingTables fun(self: NativeKeybindingIMGUIWidget)
---@field FilterCategories fun(self: NativeKeybindingIMGUIWidget, categories: NativeKeybindingCategory[]): NativeKeybindingCategory[]
NativeKeybindingIMGUIWidget = _Class:Create("NativeKeybindingIMGUIWidget", IMGUIWidget)

---@param group ExtuiGroup The IMGUI group to attach this widget to
---@return NativeKeybindingIMGUIWidget
function NativeKeybindingIMGUIWidget:new(group)
    local instance = setmetatable({}, { __index = NativeKeybindingIMGUIWidget })
    ---@cast instance NativeKeybindingIMGUIWidget
    instance.Widget = {
        Group = group,
        DynamicElements = { ModHeaders = {}, NoResultsText = nil },
        SearchText = "",
    }
    if KeybindingsUI.SearchBar and KeybindingsUI.SearchBar.SearchSubject then
        instance._searchSubscription = KeybindingsUI.SearchBar.SearchSubject:Subscribe(function(searchText)
            instance.Widget.SearchText = searchText
            instance:RefreshUI()
        end)
    end
    return instance
end

--- Clears dynamically created UI elements
function NativeKeybindingIMGUIWidget:ClearDynamicElements()
    if not self.Widget or not self.Widget.DynamicElements then return end
    local headers = self.Widget.DynamicElements.ModHeaders or {}
    local noResults = self.Widget.DynamicElements.NoResultsText
    -- Reset dynamic lists to avoid reentrancy
    self.Widget.DynamicElements.ModHeaders = {}
    self.Widget.DynamicElements.NoResultsText = nil
    for _, header in ipairs(headers) do
        header:Destroy()
    end
    -- The text is a sibling of the root header, so the header does not own it
    if noResults then noResults:Destroy() end
end

--- Retires this widget. The page owner must call this before it destroys any ancestor of the group.
function NativeKeybindingIMGUIWidget:Destroy()
    if self._searchSubscription then
        self._searchSubscription:Unsubscribe()
        self._searchSubscription = nil
    end
    self:ClearDynamicElements()
    self.Widget.Group:Destroy()
end

--- Refreshes the UI to reflect current state
function NativeKeybindingIMGUIWidget:RefreshUI()
    self:RenderKeybindingTables()
end

--- Sorts categories by their translated names
---@param categories NativeKeybindingCategory[] List of category objects
---@return SortedNativeCategory[] Sorted list of categories with translated names
function NativeKeybindingIMGUIWidget.SortCategoriesByTranslatedName(categories)
    ---@type SortedNativeCategory[]
    local sortedCategories = {}
    for _, category in ipairs(categories) do
        local catName = Ext.Loca.GetTranslatedString("hf3ff49ff1f6745f3baab4ed65795b61a300b") or "Uncategorized"
        ---@type string|nil
        local categoryName = category.CategoryName
        if categoryName and categoryName ~= "" then
            catName = NativeKeybindingsTranslator.GetCategoryString(categoryName) or categoryName
        end
        table.insert(sortedCategories, {
            original = category,
            translatedName = catName,
        })
    end

    table.sort(sortedCategories, function(a, b)
        return VCString.NaturalOrderCompare(a.translatedName, b.translatedName)
    end)

    return sortedCategories
end

--- Sorts actions by their translated names
---@param actions NativeKeybindingCategoryAction[] List of action objects
---@return SortedNativeAction[] Sorted list of actions with display names
function NativeKeybindingIMGUIWidget.SortActionsByTranslatedName(actions)
    ---@type SortedNativeAction[]
    local sortedActions = {}
    for _, action in ipairs(actions) do
        local displayName = ""
        if action.ActionName then displayName = NativeKeybindingsTranslator.GetEventString(action.ActionName) or "" end
        table.insert(sortedActions, {
            action = action,
            displayName = displayName,
        })
    end

    table.sort(sortedActions, function(a, b)
        return VCString.NaturalOrderCompare(a.displayName, b.displayName)
    end)

    return sortedActions
end

--- Renders the keybinding cell for an action
---@param cell ExtuiTableCell The IMGUI cell to render into
---@param action NativeKeybindingCategoryAction The action to render bindings for
function NativeKeybindingIMGUIWidget.RenderKeybindingCell(cell, action)
    if not action.Bindings or #action.Bindings == 0 then
        -- Show unassigned state if no bindings at all
        local kbButton = cell:AddButton(ClientGlobals.UNASSIGNED_KEYBOARD_MOUSE_STRING)
        kbButton.SameLine = false
        kbButton:SetColor("Button", Color.NormalizedRGBA(table.unpack(BINDING_BUTTON_COLOR)))
        kbButton:SetColor("Text", Color.HEXToRGBA("#777777"))
        kbButton.IDContext = "Native_KBMouse_" .. (action.ActionId or action.ActionName or "") .. "_unassigned"
        return
    end

    -- Render each binding
    local firstButton = true
    for i, binding in ipairs(action.Bindings) do
        local bindingText = ClientGlobals.UNASSIGNED_KEYBOARD_MOUSE_STRING

        if binding.InputId then
            ---@type integer|nil
            local mouseButton = nil
            if binding.InputType == "Mouse" then
                mouseButton = NativeKeybindings.GetVerifiedMouseButton(binding.InputId)
            end
            if mouseButton then
                bindingText = KeyPresentationMapping:GetMouseViewKey({
                    Button = mouseButton,
                    ModifierKeys = binding.Modifiers,
                })
            else
                local keyPrefix = ""
                if binding.InputType == "Mouse" then keyPrefix = "Mouse " end
                bindingText = KeyPresentationMapping:GetKBViewKey({
                    Key = keyPrefix .. tostring(binding.InputId),
                    ModifierKeys = binding.Modifiers,
                })
            end
        end

        -- Only add spacing if this isn't the first button
        if not firstButton then cell:AddDummy(0, 1) end

        local kbButton = cell:AddButton(bindingText)
        kbButton.SameLine = false
        kbButton:SetColor("Button", Color.NormalizedRGBA(table.unpack(BINDING_BUTTON_COLOR)))
        kbButton:SetColor("ButtonActive", Color.NormalizedRGBA(table.unpack(BINDING_BUTTON_COLOR)))
        kbButton:SetColor("ButtonHovered", Color.NormalizedRGBA(table.unpack(BINDING_BUTTON_COLOR)))
        kbButton.IDContext = string.format("Native_KBMouse_%s_%d", action.ActionId or action.ActionName or "", i)

        firstButton = false
    end
end

--- Renders a single category with its actions
---@param nativeHeader ExtuiCollapsingHeader The parent header to add the category to
---@param categoryItem SortedNativeCategory The category item to render
function NativeKeybindingIMGUIWidget.RenderCategory(nativeHeader, categoryItem)
    local category = categoryItem.original
    local catName = categoryItem.translatedName

    if not (category.Actions and #category.Actions > 0) then return end

    -- Add category header as a collapsible header
    local categoryHeader = nativeHeader:AddCollapsingHeader(catName)
    categoryHeader.DefaultOpen = false
    categoryHeader:AddDummy(CATEGORY_HEADER_PADDING, CATEGORY_HEADER_PADDING)

    -- Sort actions by translated names
    local sortedActions = NativeKeybindingIMGUIWidget.SortActionsByTranslatedName(category.Actions)

    -- Create table for this category
    local imguiTable = categoryHeader:AddTable(catName .. "_table", 2)
    imguiTable.BordersOuter = true
    imguiTable.BordersInner = true
    imguiTable.RowBg = true

    -- Define the columns
    imguiTable:AddColumn(
        Ext.Loca.GetTranslatedString("h037fe64fb38a45dfb6e3d27ad038f48028a3") or "Action",
        "WidthStretch"
    )
    imguiTable:AddColumn(
        Ext.Loca.GetTranslatedString("h68057d690e2f44ae98c31cb07f8074fb7134") or "Keybinding",
        "WidthStretch"
    )

    -- Render sorted actions
    for _, item in ipairs(sortedActions) do
        local action = item.action
        local row = imguiTable:AddRow()

        -- Render action name cell
        local nameCell = row:AddCell()
        local nameText = nameCell:AddText(item.displayName)
        IMGUIHelpers.StyleLabel(nameText, "SettingTitle")
        nameText.TextWrapPos = 0

        ---@type string|nil
        local description = action.Description
        if description and description ~= "" then
            local descriptionText = nameCell:AddText(description)
            IMGUIHelpers.ApplyTextStyle(descriptionText, "SettingDescription")
            descriptionText.TextWrapPos = 0
            nameText.IDContext = "Native_ActionName_" .. (action.ActionId or action.ActionName or "")
            descriptionText.IDContext = "Native_ActionDesc_" .. (action.ActionId or action.ActionName or "")
        end

        -- Render keybinding cell
        local kbCell = row:AddCell()
        NativeKeybindingIMGUIWidget.RenderKeybindingCell(kbCell, action)
    end
end

--- Renders the native keybinding tables grouped by category
function NativeKeybindingIMGUIWidget:RenderKeybindingTables()
    local group = self.Widget.Group
    self:ClearDynamicElements()

    -- Get native keybindings
    local categories = KeybindingsUI.GetNativeKeybindings()

    -- Apply search filter if any
    if self.Widget.SearchText and self.Widget.SearchText ~= "" then categories = self:FilterCategories(categories) end

    -- Show message if no keybindings found
    if not categories or #categories == 0 then
        ---@type string|nil
        local msg = nil
        if self.Widget.SearchText and self.Widget.SearchText ~= "" then
            msg = VCString:InterpolateLocalizedMessage("h57485812cafd494fb9760145f24a4545529e", self.Widget.SearchText)
        end
        if not msg then
            msg = Ext.Loca.GetTranslatedString("h8b7aadb821514fb2afdd0f2e6f5db0a4c17g")
                or "No native keybindings found."
        end
        ---@cast msg string
        local noResults = group:AddText(msg)
        IMGUIHelpers.StyleLabel(noResults, "Hint")
        self.Widget.DynamicElements.NoResultsText = noResults
        return
    end

    -- Create a collapsible header for native keybindings; it is the only root, and owns all category headers
    local nativeHeader =
        group:AddCollapsingHeader(Ext.Loca.GetTranslatedString("h692c5bc059d841ccba0bc66c92f5bb09e53g"))
    table.insert(self.Widget.DynamicElements.ModHeaders, nativeHeader)
    nativeHeader.DefaultOpen = false
    nativeHeader:AddText(Ext.Loca.GetTranslatedString("hef97155533604ba6adf42a09c666469c0c4c"))

    -- Sort and render categories
    local sortedCategories = NativeKeybindingIMGUIWidget.SortCategoriesByTranslatedName(categories)
    for _, categoryItem in ipairs(sortedCategories) do
        NativeKeybindingIMGUIWidget.RenderCategory(nativeHeader, categoryItem)
    end

    -- group:AddDummy(0, 5)

    -- group:AddSeparator()
end

---@param action NativeKeybindingCategoryAction
---@param searchText string
---@return boolean
local function actionMatchesSearch(action, searchText)
    local nameUp = (action.ActionName or ""):upper()
    local idUp = (action.ActionId or ""):upper()
    if VCString:FuzzyMatch(nameUp, searchText) or VCString:FuzzyMatch(idUp, searchText) then return true end
    if not action.Bindings then return false end
    for _, b in ipairs(action.Bindings) do
        if VCString:FuzzyMatch(tostring(b.InputId):upper(), searchText) then return true end
    end
    return false
end

--- filters native categories based on search text
---@param categories NativeKeybindingCategory[]
---@return NativeKeybindingCategory[]
function NativeKeybindingIMGUIWidget:FilterCategories(categories)
    ---@type NativeKeybindingCategory[]
    local filtered = {}
    local searchText = (self.Widget.SearchText or ""):upper()
    for _, category in ipairs(categories) do
        local catNameUp = (category.CategoryName or ""):upper()
        if VCString:FuzzyMatch(catNameUp, searchText) then
            table.insert(filtered, category)
        else
            local filteredActions = {}
            for _, action in ipairs(category.Actions) do
                if actionMatchesSearch(action, searchText) then table.insert(filteredActions, action) end
            end
            if #filteredActions > 0 then
                table.insert(filtered, { CategoryName = category.CategoryName, Actions = filteredActions })
            end
        end
    end
    return filtered
end

return NativeKeybindingIMGUIWidget
