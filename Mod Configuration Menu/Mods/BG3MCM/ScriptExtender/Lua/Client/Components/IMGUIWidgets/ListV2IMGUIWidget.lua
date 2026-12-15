---@alias MoveDirection
---| 'up'
---| 'down'

---@alias ElementTable ListV2Element

---@class FilteredElements
---@field element ElementTable
---@field indexInElements integer

---@class ListV2Checkbox : ExtuiCheckbox

---@class ListV2TextInput : ExtuiInputText

---@class ListV2IMGUIWidget: IMGUIWidget
---@field Widget ListV2IMGUIWidget.Widget
---@field new fun(self: ListV2IMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: ListV2SettingValue|nil, ModUUID: string): ListV2IMGUIWidget
---@field RenderHeader fun(self: ListV2IMGUIWidget): nil
---@field ShowDeleteAllConfirmationPopup fun(self: ListV2IMGUIWidget): nil
---@field FilterElements fun(self: ListV2IMGUIWidget): nil
---@field RenderList fun(self: ListV2IMGUIWidget): nil
---@field CreateTable fun(self: ListV2IMGUIWidget, tableGroup: ExtuiGroup): ExtuiTable
---@field AddTableHeader fun(self: ListV2IMGUIWidget, imguiTable: ExtuiTable): nil
---@field RenderTableRow fun(self: ListV2IMGUIWidget, imguiTable: ExtuiTable, entry: table): nil
---@field AddCheckboxCell fun(self: ListV2IMGUIWidget, tableRow: ExtuiTableRow, element: ElementTable): nil
---@field AddMoveButtons fun(self: ListV2IMGUIWidget, tableRow: ExtuiTableRow, indexInElements: integer, element: ElementTable): nil
---@field AddNameCell fun(self: ListV2IMGUIWidget, tableRow: ExtuiTableRow, element: ElementTable): nil
---@field AddRemoveButton fun(self: ListV2IMGUIWidget, tableRow: ExtuiTableRow, indexInElements: integer, element: ElementTable): nil
---@field RenderPaginationControls fun(self: ListV2IMGUIWidget, tableGroup: ExtuiGroup, totalPages: number): nil
---@field AddPaginationButtons fun(self: ListV2IMGUIWidget, paginationGroup: ExtuiGroup, totalPages: number): nil
---@field GetPageText fun(self: ListV2IMGUIWidget): string
---@field UpdateSettings fun(self: ListV2IMGUIWidget): nil
---@field MoveElement fun(self: ListV2IMGUIWidget, index: number, direction: MoveDirection): nil
---@field AddInputAndAddButton fun(self: ListV2IMGUIWidget): nil, nil
---@field CreateSearchResultsTable fun(self: ListV2IMGUIWidget, parentGroup: ExtuiTreeParent): ExtuiTable
---@field AddSearchResultsTableHeader fun(imguiTable: ExtuiTable): nil
---@field RenderSearchResultRow fun(self: ListV2IMGUIWidget, imguiTable: ExtuiTable, result: string): nil
---@field RenderSearchResultsPagination fun(self: ListV2IMGUIWidget, parentGroup: ExtuiTreeParent, totalPages: number): nil
---@field AddSearchResultsPaginationButtons fun(self: ListV2IMGUIWidget, paginationGroup: ExtuiGroup, totalPages: number): nil
---@field GetSearchResults fun(self: ListV2IMGUIWidget, searchText: string): table
---@field FilterSearchResults fun(self: ListV2IMGUIWidget): nil
---@field RefreshSearchResults fun(self: ListV2IMGUIWidget): nil
---@field ElementExists fun(self: ListV2IMGUIWidget, name: string): boolean
---@field NormalizeName fun(name: any): string
---@field TryAddElement fun(self: ListV2IMGUIWidget, name: any): boolean, string|nil
---@field Refresh fun(self: ListV2IMGUIWidget): nil
---@field RefreshList fun(self: ListV2IMGUIWidget): nil
---@field UpdateCurrentValue fun(self: ListV2IMGUIWidget, value: ListV2SettingValue): nil
---@field AddResetButton fun(self: ListV2IMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, ModUUID: string): nil
---@field AddDeleteAllButton fun(self: ListV2IMGUIWidget, group: ExtuiGroup, ModUUID: string): nil
---@field ShowResetConfirmationPopup fun(self: ListV2IMGUIWidget, setting: BlueprintSetting, ModUUID: string): nil
---@field RenderSearchResults fun(self: ListV2IMGUIWidget): nil
ListV2IMGUIWidget = _Class:Create("ListV2IMGUIWidget", IMGUIWidget)

-- Paging defaults: a list shows this many entries per page unless told otherwise.
local DEFAULT_PAGE_SIZE = 5
local MAX_PAGE_SIZE = 20
-- Wait for this long after the last keystroke before filtering the list.
local SEARCH_DEBOUNCE_MS = 50
-- Gap between the controls of a confirmation popup.
local POPUP_ITEM_SPACING_X = 8
local POPUP_ITEM_SPACING_Y = 6
-- Value, actions, up/down and remove columns before the read-only/reorder limits apply.
local COLUMN_COUNT = 4
-- Olive and rust tints that mark rows of a list whose dependency is disabled.
local DISABLED_ROW_BG_COLOR = { 161, 176, 87, 0.15 }
local DISABLED_ROW_BG_ALT_COLOR = { 133, 74, 38, 0.15 }
-- Pages at each end that show plain buttons instead of the page number input.
local PAGE_INPUT_EDGE_PAGES = 2
-- The page number input is this many icon widths wide.
local PAGE_INPUT_WIDTH_MULTIPLIER = 1.5
-- Space that separates the reset and delete-all buttons from the list.
local RESET_BUTTONS_LEADING_WIDTH = 40

---@class ListV2IMGUIWidget.Widget
---@field instance ListV2IMGUIWidget The widget instance
---@field Group ExtuiGroup The main IMGUI group for the widget
---@field ModUUID string The UUID of the mod owning this widget
---@field Setting BlueprintSetting The setting associated with this widget
---@field Enabled boolean Indicates if the list is enabled
---@field Elements ElementTable[] The list of elements
---@field PageSize number Number of elements per page
---@field ShowSearchBar boolean Indicates if the search bar is shown
---@field AllowReordering boolean Indicates if elements can be reordered
---@field ReadOnly boolean Indicates if the list is read-only
---@field CurrentPage number The current page number
---@field FilteredElements FilteredElements[] The filtered elements based on search
---@field SearchText string The current search text
---@field HeaderGroup ExtuiGroup The header group
---@field TableGroup ExtuiGroup The table group
---@field InputGroup ExtuiGroup|nil The input group (nil if ReadOnly)
---@field ResetGroup ExtuiGroup|nil The reset group (nil if ReadOnly)
---@field ConfirmationPopup ExtuiPopup|nil The confirmation popup (if open)
---@field ResetConfirmationPopup ExtuiPopup|nil The reset confirmation popup (if open)
---@field Suggestions string[] The list of suggestions
---@field SearchInput ExtuiInputText|nil The search input field
---@field NewElementInput ExtuiInputText|nil The new element input field
---@field NewElementName string|nil The current text in the new element input
---@field SearchResultsGroup ExtuiGroup|nil The search results group
---@field SearchResultsCurrentPage number|nil The current page of search results
---@field SearchResults string[]|nil The filtered search results

---@param options table|nil
---@return integer
local function resolvePageSize(options)
    local pageSize = math.min((options and options.PageSize) or DEFAULT_PAGE_SIZE, MAX_PAGE_SIZE)
    if pageSize < DEFAULT_PAGE_SIZE then pageSize = DEFAULT_PAGE_SIZE end
    return pageSize
end

---Creates a new instance of ListV2IMGUIWidget
---@param group ExtuiGroup The parent IMGUI group
---@param setting BlueprintSetting The setting associated with this widget
---@param initialValue ListV2SettingValue|nil The initial value for the widget
---@param ModUUID string The UUID of the mod owning this widget
---@return ListV2IMGUIWidget instance The new instance of ListV2IMGUIWidget
function ListV2IMGUIWidget:new(group, setting, initialValue, ModUUID)
    local instance = setmetatable({}, { __index = ListV2IMGUIWidget })
    ---@cast instance ListV2IMGUIWidget

    local resolvedEnabled = initialValue and initialValue.enabled
    local resolvedElements = initialValue and initialValue.elements
    local options = setting:GetOptions()
    local pageSize = resolvePageSize(options)
    local readOnly = (options and options.ReadOnly) == true
    local settingId = setting:GetId()

    instance.Widget = {
        instance = instance,
        Group = group,
        ModUUID = ModUUID,
        Setting = setting,
        Enabled = resolvedEnabled ~= false,
        Elements = resolvedElements or {},
        PageSize = pageSize,
        ShowSearchBar = (options and options.ShowSearchBar) ~= false,
        AllowReordering = (options and options.AllowReordering) == true,
        ReadOnly = readOnly,
        Suggestions = (options and options.Suggestions) or {},
        CurrentPage = 1,
        FilteredElements = {},
        SearchText = "",
        HeaderGroup = group:AddGroup("ListHeaderGroup_" .. settingId),
        TableGroup = group:AddGroup("ListTableGroup_" .. settingId),
        InputGroup = nil,
        ResetGroup = nil,
    }
    if not readOnly then
        instance.Widget.InputGroup = group:AddGroup("ListInputGroup_" .. settingId)
        instance.Widget.ResetGroup = group:AddGroup("ListResetGroup_" .. settingId)
    end

    instance:FilterElements()
    instance:RenderHeader()
    instance:RenderList()
    if not instance.Widget.ReadOnly then
        instance:AddInputAndAddButton()
        -- Not needed since it's called by IMGUIWidget
        -- instance:AddResetButton(instance.Widget.ResetGroup, setting, ModUUID)
    end

    return instance
end

---Renders the header section of the widget, including the enable checkbox and search bar
---@return nil
function ListV2IMGUIWidget:RenderHeader()
    local headerGroup = self.Widget.HeaderGroup

    -- Enable/disable entire list
    local enabledCheckbox =
        headerGroup:AddCheckbox(Ext.Loca.GetTranslatedString("h4ffde733fba3492387caa52d9c585d57f177")) --[[@as ListV2Checkbox]]
    IMGUIHelpers:ApplyInputStyle(enabledCheckbox, "checkbox")
    enabledCheckbox.IDContext = self.Widget.ModUUID .. "_EnableCheckbox_" .. self.Widget.Setting:GetId()
    IMGUIHelpers.AddTooltip(
        enabledCheckbox,
        Ext.Loca.GetTranslatedString("h17e2c93763d54f3f9b5da8722d09cf90fab9"),
        self.Widget.ModUUID .. "_EnableCheckbox_TOOLTIP"
    )
    enabledCheckbox.Checked = self.Widget.Enabled
    enabledCheckbox.OnChange = function(checkbox)
        self.Widget.Enabled = checkbox.Checked
        local settingValue = {
            enabled = self.Widget.Enabled,
            elements = self.Widget.Elements,
        }
        IMGUIAPI:SetSettingValue(self.Widget.Setting:GetId(), settingValue, self.Widget.ModUUID)
        self:Refresh()
    end
    enabledCheckbox.SameLine = false

    -- Search
    if self.Widget.ShowSearchBar then
        headerGroup:AddSpacing()
        headerGroup:AddText(Ext.Loca.GetTranslatedString("h9b0d0bba0bf64006a6dd8ed86a4d5353a3d8"))
        if not self.Widget.SearchInput then
            self.Widget.SearchInput = headerGroup:AddInputText("", self.Widget.SearchText)
            IMGUIHelpers:ApplyInputStyle(self.Widget.SearchInput, "default")
            self.Widget.SearchInput.IDContext = self.Widget.ModUUID .. "_SearchInput_" .. self.Widget.Setting:GetId()
            self.Widget.SearchInput.OnChange = VCTimer:Debounce(SEARCH_DEBOUNCE_MS, function(input)
                self.Widget.SearchText = input.Text
                self:FilterElements()
                self:RefreshList()
            end)
            self.Widget.SearchInput.AutoSelectAll = true
            self.Widget.SearchInput.SameLine = true
        else
            self.Widget.SearchInput.Text = self.Widget.SearchText
        end
        if not self.Widget.Enabled then
            self:ApplyDisabledStyle(self.Widget.SearchInput)
            self.Widget.SearchInput.ReadOnly = true
        end
    end
end

---Displays a confirmation popup before deleting all elements
---@return nil
function ListV2IMGUIWidget:ShowDeleteAllConfirmationPopup()
    -- Check if the popup group exists and destroy it if it does
    xpcall(function()
        if self.Widget.ConfirmationPopup then self.Widget.ConfirmationPopup:Destroy() end
    end, function(_err) end)

    -- Create a new group for popup confirmation
    self.Widget.ConfirmationPopup = self.Widget.Group:AddPopup("ConfirmDeleteAllPopup")
    self.Widget.ConfirmationPopup:SetStyle("ItemSpacing", POPUP_ITEM_SPACING_X, POPUP_ITEM_SPACING_Y)
    self.Widget.ConfirmationPopup.IDContext = self.Widget.ModUUID
        .. "_ConfirmDeleteAllPopup_"
        .. self.Widget.Setting:GetId()

    local text =
        self.Widget.ConfirmationPopup:AddText(Ext.Loca.GetTranslatedString("h60c5e6f97c914061887ad783cccf5ac3371f"))
    text:SetColor("Text", UIStyle.TextStyles.Error)

    local confirmButton =
        self.Widget.ConfirmationPopup:AddButton(Ext.Loca.GetTranslatedString("hb2adccb2f863414991f8475d5b394dbb5f65"))
    confirmButton.IDContext = self.Widget.ModUUID .. "_ConfirmDeleteAll_" .. self.Widget.Setting:GetId()
    confirmButton.Size = { -1, 0 }
    IMGUIHelpers.AddTooltip(
        confirmButton,
        Ext.Loca.GetTranslatedString("he9e1eaf8a127430bba164fd001b3131aa5c1"),
        self.Widget.ModUUID .. "_ConfirmDeleteAll_" .. self.Widget.Setting:GetId() .. "_TOOLTIP"
    )
    confirmButton.OnClick = function()
        self.Widget.Elements = {}
        local settingValue = {
            enabled = self.Widget.Enabled,
            elements = self.Widget.Elements,
        }
        IMGUIAPI:SetSettingValue(self.Widget.Setting:GetId(), settingValue, self.Widget.ModUUID)
        self:FilterElements()
        self:Refresh()
        self.Widget.ConfirmationPopup:Destroy()
    end

    local cancelButton =
        self.Widget.ConfirmationPopup:AddButton(Ext.Loca.GetTranslatedString("h3481631a19f94c1181c338b3ce88cfff5805"))
    cancelButton.IDContext = self.Widget.ModUUID .. "_CancelDeleteAll_" .. self.Widget.Setting:GetId()
    IMGUIHelpers.AddTooltip(
        cancelButton,
        Ext.Loca.GetTranslatedString("h390af8814d814ef89fd24feb697262452agc"),
        self.Widget.ModUUID .. "_CancelDeleteAll_" .. self.Widget.Setting:GetId() .. "_TOOLTIP"
    )
    cancelButton.OnClick = function()
        self.Widget.ConfirmationPopup:Destroy()
    end
    cancelButton.Size = { -1, 0 }

    self.Widget.ConfirmationPopup:Open()
end

---Filters elements based on the current search text (fuzzy)
---@return nil
function ListV2IMGUIWidget:FilterElements()
    local filtered = {}
    local searchText = self.Widget.SearchText:lower()

    for i, value in ipairs(self.Widget.Elements) do
        local elementName = value.name:lower()
        if searchText == "" or VCString:FuzzyMatch(elementName, searchText) then
            table.insert(filtered, { element = value, indexInElements = i })
        end
    end

    self.Widget.FilteredElements = filtered
end

---Renders the list of elements, including the table and pagination controls
---@return nil
function ListV2IMGUIWidget:RenderList()
    local tableGroup = self.Widget.TableGroup
    local elements = self.Widget.FilteredElements
    local pageSize = self.Widget.PageSize
    local totalElements = #elements
    local totalPages = math.ceil(totalElements / pageSize)
    if totalPages == 0 then totalPages = 1 end
    local currentPage = self.Widget.CurrentPage
    if currentPage > totalPages then currentPage = totalPages end

    local imguiTable = self:CreateTable(tableGroup)
    self:AddTableHeader(imguiTable)

    for i = (currentPage - 1) * pageSize + 1, math.min(currentPage * pageSize, totalElements) do
        local entry = elements[i]
        if entry then self:RenderTableRow(imguiTable, entry) end
    end

    self:RenderPaginationControls(tableGroup, totalPages)
end

---Creates the IMGUI table with appropriate columns
---@param tableGroup ExtuiGroup The group to which the table belongs
---@return ExtuiTable imguiTable The created IMGUI table
function ListV2IMGUIWidget:CreateTable(tableGroup)
    local columns = COLUMN_COUNT
    -- No 'Remove' column if the list is read-only
    if self.Widget.ReadOnly then columns = columns - 1 end
    -- No 'Up/down' column if reordering is disabled
    if not self.Widget.AllowReordering then columns = columns - 1 end

    local imguiTable = tableGroup:AddTable("", columns)
    imguiTable.Sortable = true
    imguiTable.BordersOuter = true
    imguiTable.BordersInner = true
    imguiTable.RowBg = true

    if not self.Widget.Enabled then
        imguiTable:SetColor("TableRowBg", Color.NormalizedRGBA(table.unpack(DISABLED_ROW_BG_COLOR)))
        imguiTable:SetColor("TableRowBgAlt", Color.NormalizedRGBA(table.unpack(DISABLED_ROW_BG_ALT_COLOR)))
    end

    -- Auto-fit action columns to their labels and controls instead of a single icon.
    imguiTable:AddColumn(Ext.Loca.GetTranslatedString("h7268106aaf6f4d1d90f279554082e1faedbd"), "WidthFixed")
    if self.Widget.AllowReordering then
        imguiTable:AddColumn(Ext.Loca.GetTranslatedString("h7b51e015aaa54af789c1ee0c3fbfa48eabb5"), "WidthFixed")
    end
    imguiTable:AddColumn(Ext.Loca.GetTranslatedString("h917591f3d3984b62a13f0c6cd6a8d2710de6"), "WidthStretch")
    if not self.Widget.ReadOnly then
        imguiTable:AddColumn(Ext.Loca.GetTranslatedString("hc8ac6fff0508437d936bb1ae51e9a3dfc8a0"), "WidthFixed")
    end

    if not self.Widget.Enabled then self:ApplyDisabledStyle(imguiTable) end

    return imguiTable
end

---Adds the header row to the IMGUI table
---@param imguiTable ExtuiTable The IMGUI table to which the header is added
---@return nil
function ListV2IMGUIWidget:AddTableHeader(imguiTable)
    local headerRow = imguiTable:AddRow()
    headerRow.TextWrapPos = -1
    headerRow:AddCell():AddText(Ext.Loca.GetTranslatedString("h7268106aaf6f4d1d90f279554082e1faedbd"))
    if self.Widget.AllowReordering then
        headerRow:AddCell():AddText(Ext.Loca.GetTranslatedString("h7b51e015aaa54af789c1ee0c3fbfa48eabb5"))
    end
    headerRow:AddCell():AddText(Ext.Loca.GetTranslatedString("h917591f3d3984b62a13f0c6cd6a8d2710de6"))
    if not self.Widget.ReadOnly then
        headerRow:AddCell():AddText(Ext.Loca.GetTranslatedString("hc8ac6fff0508437d936bb1ae51e9a3dfc8a0"))
    end
end

---Renders a single table row for an element
---@param imguiTable ExtuiTable The IMGUI table to which the row is added
---@param entry { element: ElementTable, indexInElements: integer } The entry containing the element and its index
---@return nil
function ListV2IMGUIWidget:RenderTableRow(imguiTable, entry)
    local element = entry.element
    local indexInElements = entry.indexInElements
    local tableRow = imguiTable:AddRow()

    self:AddCheckboxCell(tableRow, element)

    if self.Widget.AllowReordering then self:AddMoveButtons(tableRow, indexInElements, element) end

    self:AddNameCell(tableRow, element)

    if not self.Widget.ReadOnly then self:AddRemoveButton(tableRow, indexInElements, element) end
end

---Adds the checkbox cell to a table row
---@param tableRow ExtuiTableRow The IMGUI table row
---@param element ElementTable The element to which the checkbox corresponds
---@return nil
function ListV2IMGUIWidget:AddCheckboxCell(tableRow, element)
    local checkboxCell = tableRow:AddCell()
    local enabledCheckbox = checkboxCell:AddCheckbox("") --[[@as ListV2Checkbox]]
    IMGUIHelpers:ApplyInputStyle(enabledCheckbox, "checkbox")
    enabledCheckbox.IDContext = self.Widget.ModUUID
        .. "_ElementEnabled_"
        .. self.Widget.Setting:GetId()
        .. "_"
        .. element.name
    enabledCheckbox.Checked = element.enabled ~= false
    enabledCheckbox.OnChange = function(checkbox)
        element.enabled = checkbox.Checked
        self:UpdateSettings()
        self:RefreshList()
    end

    ---@type string
    local tooltipText
    if element.enabled then
        tooltipText = VCString:InterpolateLocalizedMessage("h5fbaa1934264475183db962866b0ffdda1d4", element.name)
    else
        tooltipText = VCString:InterpolateLocalizedMessage("h939aa7402ac94d3a914df12627e0fcf7g6dd", element.name)
    end
    IMGUIHelpers.AddTooltip(
        enabledCheckbox,
        tooltipText,
        self.Widget.ModUUID .. "_ElementEnabled_" .. self.Widget.Setting:GetId() .. "_" .. element.name .. "_TOOLTIP"
    )

    if not self.Widget.Enabled then
        enabledCheckbox.Disabled = true
        self:ApplyDisabledStyle(enabledCheckbox)
    end
end

---Adds the move up and move down buttons to a table row
---@param tableRow ExtuiTableRow The IMGUI table row
---@param indexInElements integer The current index of the element in the list
---@param element ElementTable The element to move
---@return nil
function ListV2IMGUIWidget:AddMoveButtons(tableRow, indexInElements, element)
    local moveCell = tableRow:AddCell()

    -- Move up button
    ---@type ExtuiButton|ExtuiImageButton
    local moveUpButton = moveCell:AddImageButton("^", "panner_up_h", IMGUIWidget.GetIconSizes())
    moveUpButton.IDContext = self.Widget.ModUUID .. "_MoveUp_" .. self.Widget.Setting:GetId() .. "_" .. element.name
    if not moveUpButton.Image or moveUpButton.Image.Icon == "" then
        moveUpButton:Destroy()
        moveUpButton = moveCell:AddButton(Ext.Loca.GetTranslatedString("h9d7807ea594c4e5cb10d616f4a100c94341g"))
        moveUpButton.IDContext = self.Widget.ModUUID
            .. "_MoveUp_Button_"
            .. self.Widget.Setting:GetId()
            .. "_"
            .. element.name
    end
    moveUpButton.OnClick = function()
        self:MoveElement(indexInElements, "up")
    end
    IMGUIHelpers.AddTooltip(
        moveUpButton,
        VCString:InterpolateLocalizedMessage("he22ddc287c2d45b09f226b97c4325995aebe", element.name),
        self.Widget.ModUUID .. "_MoveUp_" .. self.Widget.Setting:GetId() .. "_" .. element.name .. "_TOOLTIP"
    )

    -- Move down button
    ---@type ExtuiButton|ExtuiImageButton
    local moveDownButton = moveCell:AddImageButton("v", "panner_down_h", IMGUIWidget.GetIconSizes())
    moveDownButton.IDContext = self.Widget.ModUUID .. "_MoveDown_" .. self.Widget.Setting:GetId() .. "_" .. element.name
    moveDownButton.SameLine = true
    if not moveDownButton.Image or moveDownButton.Image.Icon == "" then
        moveDownButton:Destroy()
        moveDownButton = moveCell:AddButton(Ext.Loca.GetTranslatedString("h5259f8b44fdd4186bccca1948332cf250ac3"))
        moveDownButton.IDContext = self.Widget.ModUUID
            .. "_MoveDown_Button_"
            .. self.Widget.Setting:GetId()
            .. "_"
            .. element.name
    end
    moveDownButton.OnClick = function()
        self:MoveElement(indexInElements, "down")
    end
    IMGUIHelpers.AddTooltip(
        moveDownButton,
        VCString:InterpolateLocalizedMessage("hdd1c9c4bd6cb4c5bbb4a297c9074019cbdcf", element.name),
        self.Widget.ModUUID .. "_MoveDown_" .. self.Widget.Setting:GetId() .. "_" .. element.name .. "_TOOLTIP"
    )

    if not self.Widget.Enabled or element.enabled == false then
        moveUpButton.Disabled = true
        moveDownButton.Disabled = true
        self:ApplyDisabledStyle(moveUpButton)
        self:ApplyDisabledStyle(moveDownButton)
    end
end

---Adds the name cell to a table row
---@param tableRow ExtuiTableRow The IMGUI table row
---@param element ElementTable The element whose name is being displayed
---@return nil
function ListV2IMGUIWidget:AddNameCell(tableRow, element)
    local nameCell = tableRow:AddCell()
    local nameText = nameCell:AddText(element.name)
    nameText.IDContext = self.Widget.ModUUID .. "_ElementName_" .. self.Widget.Setting:GetId() .. "_" .. element.name
    if not self.Widget.Enabled or element.enabled == false then self:ApplyDisabledStyle(nameText) end
end

---Adds the remove button to a table row
---@param tableRow ExtuiTableRow The IMGUI table row
---@param indexInElements integer The current index of the element in the list
---@param element ElementTable The element to remove
---@return nil
function ListV2IMGUIWidget:AddRemoveButton(tableRow, indexInElements, element)
    local removeCell = tableRow:AddCell()
    ---@type ExtuiButton|ExtuiImageButton
    local removeButton = removeCell:AddImageButton("X", "popin_closeIco_d", IMGUIWidget.GetIconSizes())
    removeButton.IDContext = self.Widget.ModUUID .. "_Remove_" .. self.Widget.Setting:GetId() .. "_" .. element.name
    if not removeButton.Image or removeButton.Image.Icon == "" then
        removeButton:Destroy()
        removeButton = removeCell:AddButton(Ext.Loca.GetTranslatedString("hc8ac6fff0508437d936bb1ae51e9a3dfc8a0"))
        removeButton.IDContext = self.Widget.ModUUID
            .. "_Remove_Button_"
            .. self.Widget.Setting:GetId()
            .. "_"
            .. element.name
    end
    removeButton.OnClick = function()
        table.remove(self.Widget.Elements, indexInElements)
        self:UpdateSettings()
        self:FilterElements()
        self:Refresh()
    end

    IMGUIHelpers.AddTooltip(
        removeButton,
        VCString:InterpolateLocalizedMessage("hb5b5a421b3504260bcd72028b4311c4352a8", element.name),
        self.Widget.ModUUID .. "_Remove_" .. self.Widget.Setting:GetId() .. "_" .. element.name .. "_TOOLTIP"
    )

    if not self.Widget.Enabled then
        removeButton.Disabled = true
        self:ApplyDisabledStyle(removeButton)
    end
end

---Renders the pagination controls below the table
---@param tableGroup ExtuiGroup The group to which pagination controls are added
---@param totalPages number The total number of pages
---@return nil
function ListV2IMGUIWidget:RenderPaginationControls(tableGroup, totalPages)
    local paginationGroup = tableGroup:AddGroup("PaginationGroup")
    paginationGroup.IDContext = self.Widget.ModUUID .. "_PaginationGroup_" .. self.Widget.Setting:GetId()
    paginationGroup:AddSpacing()
    if totalPages > 1 then self:AddPaginationButtons(paginationGroup, totalPages) end
end

---Adds pagination buttons to the pagination group
---@param paginationGroup ExtuiGroup The group to which pagination buttons are added
---@param totalPages number The total number of pages
---@return nil
function ListV2IMGUIWidget:AddPaginationButtons(paginationGroup, totalPages)
    local currentPage = self.Widget.CurrentPage
    --- Adds a page button to the pagination group.
    ---@param label string
    ---@param pageNumber number
    ---@param disabled boolean
    local function addPageButton(label, pageNumber, disabled)
        local paddedLabel = " " .. label .. " "
        local button = paginationGroup:AddButton(paddedLabel)
        button.IDContext = self.Widget.ModUUID .. "_PageButton_" .. self.Widget.Setting:GetId() .. "_" .. pageNumber
        button.OnClick = function()
            self.Widget.CurrentPage = pageNumber
            self:Refresh()
        end
        if disabled then
            button.Disabled = true
            self:ApplyDisabledStyle(button)
        end
        button.SameLine = true
    end

    -- Previous Button
    ---@type ExtuiImageButton|ExtuiButton
    local prevButton = paginationGroup:AddImageButton("<", "input_slider_arrowL_d", IMGUIWidget.GetIconSizes())
    prevButton.IDContext = self.Widget.ModUUID .. "_PrevPage_" .. self.Widget.Setting:GetId()
    if not prevButton.Image or prevButton.Image.Icon == "" then
        prevButton:Destroy()
        prevButton = paginationGroup:AddButton("<")
        prevButton.IDContext = self.Widget.ModUUID .. "_PrevPage_Button_" .. self.Widget.Setting:GetId()
    end
    prevButton.OnClick = function()
        if self.Widget.CurrentPage > 1 then
            self.Widget.CurrentPage = self.Widget.CurrentPage - 1
            self:Refresh()
        end
    end
    if currentPage == 1 then
        prevButton.Disabled = true
        self:ApplyDisabledStyle(prevButton)
    end
    prevButton.SameLine = true

    -- First Page
    addPageButton("1", 1, currentPage == 1)

    -- Input for page number
    if currentPage <= totalPages - PAGE_INPUT_EDGE_PAGES or currentPage > PAGE_INPUT_EDGE_PAGES then
        local pageInput = paginationGroup:AddInputText("", tostring(currentPage)) --[[@as ListV2TextInput]]
        IMGUIHelpers:ApplyInputStyle(pageInput, "default")
        pageInput.IDContext = self.Widget.ModUUID .. "_PageInput_" .. self.Widget.Setting:GetId()
        pageInput.Text = tostring(currentPage or "...")
        pageInput.SizeHint = { IMGUIWidget.GetIconSizes()[1] * PAGE_INPUT_WIDTH_MULTIPLIER, 0 }
        pageInput:Tooltip():AddText(Ext.Loca.GetTranslatedString("hb22eb0c6c4ed41b28966287ab5b20c7b35a3"))
        pageInput.AutoSelectAll = true
        pageInput.EnterReturnsTrue = true
        pageInput.OnChange = function(input)
            local pageNumber = tonumber(input.Text)
            if not pageNumber then return end
            pageNumber = math.min(pageNumber, totalPages)
            pageNumber = math.max(pageNumber, 1)
            self.Widget.CurrentPage = pageNumber
            self:Refresh()
        end
        pageInput.SameLine = true
    end

    -- Current Page
    if currentPage > 1 and currentPage < totalPages then addPageButton(tostring(currentPage), currentPage, true) end

    -- Last Page
    if totalPages > 1 then addPageButton(tostring(totalPages), totalPages, currentPage == totalPages) end

    -- Next Button
    ---@type ExtuiImageButton|ExtuiButton
    local nextButton = paginationGroup:AddImageButton(">", "input_slider_arrowR_d", IMGUIWidget.GetIconSizes())
    nextButton.IDContext = self.Widget.ModUUID .. "_NextPage_" .. self.Widget.Setting:GetId()
    if not nextButton.Image or nextButton.Image.Icon == "" then
        nextButton:Destroy()
        nextButton = paginationGroup:AddButton(">")
        nextButton.IDContext = self.Widget.ModUUID .. "_NextPage_Button_" .. self.Widget.Setting:GetId()
    end
    nextButton.OnClick = function()
        if self.Widget.CurrentPage < totalPages then
            self.Widget.CurrentPage = self.Widget.CurrentPage + 1
            self:Refresh()
        end
    end
    if currentPage == totalPages then
        nextButton.Disabled = true
        self:ApplyDisabledStyle(nextButton)
    end
    nextButton.SameLine = true
end

---Generates a status text showing the current page and element count
---@return string The formatted page status text
function ListV2IMGUIWidget:GetPageText()
    local isFiltered = self.Widget.SearchText and self.Widget.SearchText ~= ""
    local totalElementCount = #self.Widget.Elements
    local filterText = ""
    if isFiltered then
        totalElementCount = #self.Widget.FilteredElements
        filterText = Ext.Loca.GetTranslatedString("hb95bf2a27ec04873b561c53aa35066a75b83")
    end
    local currentElementCount = math.min(self.Widget.CurrentPage * self.Widget.PageSize, totalElementCount)
    local totalPages = math.ceil(totalElementCount / self.Widget.PageSize)
    self.Widget.CurrentPage = math.min(self.Widget.CurrentPage, totalPages)

    return VCString:InterpolateLocalizedMessage(
        "he13476240f764b7d909142a61c47883da0eb",
        self.Widget.CurrentPage,
        totalPages,
        filterText,
        currentElementCount,
        totalElementCount
    )
end

---Updates local state and settings in IMGUIAPI with the current widget state
---@return nil
function ListV2IMGUIWidget:UpdateSettings()
    local settingValue = {
        enabled = self.Widget.Enabled,
        elements = self.Widget.Elements,
    }
    IMGUIAPI:SetSettingValue(self.Widget.Setting:GetId(), settingValue, self.Widget.ModUUID)
end

---Moves an element within the list
---@param index number The current index of the element
---@param direction MoveDirection The direction to move ('up' or 'down')
---@return nil
function ListV2IMGUIWidget:MoveElement(index, direction)
    local directionIncrement = -1
    if direction == "down" then directionIncrement = 1 end

    local newIndex = index + directionIncrement

    if newIndex < 1 or newIndex > #self.Widget.Elements then return end

    -- Swap elements
    self.Widget.Elements[index], self.Widget.Elements[newIndex] =
        self.Widget.Elements[newIndex], self.Widget.Elements[index]

    -- Update the setting value state
    self:UpdateSettings()

    -- Refresh the widget
    self:FilterElements()
    self:RefreshList()
end

-- TODO: reduce code duplication (table + pagination), this is terrible

---Adds the input field and add button to allow adding new elements
---@return nil
---Adds the input field, add button, and the collapsible header for search results
---@return nil
function ListV2IMGUIWidget:AddInputAndAddButton()
    local inputGroup = self.Widget.InputGroup
    ---@cast inputGroup ExtuiGroup
    inputGroup:AddText(Ext.Loca.GetTranslatedString("hf10161d75da04360907b151e4eb07054f8cb"))

    -- Input field for adding new elements; NewElementName outlives the input across rebuilds
    self.Widget.NewElementInput = inputGroup:AddInputText("", self.Widget.NewElementName or "")
    IMGUIHelpers:ApplyInputStyle(self.Widget.NewElementInput, "default")
    self.Widget.NewElementInput.IDContext = self.Widget.ModUUID .. "_AddElementInput_" .. self.Widget.Setting:GetId()
    self.Widget.NewElementInput.AutoSelectAll = true
    self.Widget.NewElementInput.SameLine = true
    self.Widget.NewElementInput.OnChange = function(input)
        self.Widget.NewElementName = input.Text
        -- Refresh search results when input changes
        self:FilterSearchResults()
        self:RefreshSearchResults()
    end

    -- Add button
    ---@type ExtuiImageButton|ExtuiButton
    local addButton = inputGroup:AddImageButton(
        Ext.Loca.GetTranslatedString("h4b543fe6f0fd4d8199950d7a16b3879ca7d1"),
        "ico_plus_d",
        IMGUIWidget.GetIconSizes()
    )
    addButton.IDContext = self.Widget.ModUUID .. "_AddElementButton_" .. self.Widget.Setting:GetId()
    if not addButton.Image or addButton.Image.Icon == "" then
        addButton:Destroy()
        addButton = inputGroup:AddButton(Ext.Loca.GetTranslatedString("h4b543fe6f0fd4d8199950d7a16b3879ca7d1"))
        addButton.IDContext = self.Widget.ModUUID .. "_AddElement_Button_" .. self.Widget.Setting:GetId()
    end
    addButton.SameLine = true
    addButton.OnClick = function()
        xpcall(function() -- A save or rebuild can fail after the element was inserted: contain and log it here
            local ok = self:TryAddElement(self.Widget.NewElementName)
            if ok then
                -- Clear only after the rebuild, so a failed save or rebuild keeps the typed text
                self.Widget.NewElementName = ""
                self.Widget.NewElementInput.Text = ""
                self:FilterSearchResults()
                self:RefreshSearchResults()
            end
        end, function(err)
            MCMDebug(1, "Error adding new element: %s", err)
        end)
    end

    if not self.Widget.Enabled then
        self.Widget.NewElementInput.ReadOnly = true
        addButton.Disabled = true
        self:ApplyDisabledStyle(self.Widget.NewElementInput)
        self:ApplyDisabledStyle(addButton)
    end

    -- Recreate the search results group: Refresh() destroys the previous one with the rest of InputGroup
    self.Widget.SearchResultsGroup = inputGroup:AddGroup("SearchResultsGroup_" .. self.Widget.Setting:GetId())
    self.Widget.SearchResultsGroup.IDContext = self.Widget.ModUUID
        .. "_SearchResultsGroup_"
        .. self.Widget.Setting:GetId()

    self:RenderSearchResults()
end

---Creates the search results table
---@param parentGroup ExtuiTreeParent The parent group to which the table is added
---@return ExtuiTable imguiTable The created IMGUI table
function ListV2IMGUIWidget:CreateSearchResultsTable(parentGroup)
    local imguiTable = parentGroup:AddTable("", 2)
    imguiTable.Sortable = false
    imguiTable.BordersOuter = true
    imguiTable.BordersInner = true
    imguiTable.RowBg = true

    if not self.Widget.Enabled then self:ApplyDisabledStyle(imguiTable) end

    imguiTable:AddColumn(Ext.Loca.GetTranslatedString("h917591f3d3984b62a13f0c6cd6a8d2710de6"), "WidthStretch")
    imguiTable:AddColumn(Ext.Loca.GetTranslatedString("h4b543fe6f0fd4d8199950d7a16b3879ca7d1"), "WidthFixed")

    return imguiTable
end

---Adds the header row to the search results table
---@param imguiTable ExtuiTable The IMGUI table to which the header is added
---@return nil
function ListV2IMGUIWidget.AddSearchResultsTableHeader(imguiTable)
    local headerRow = imguiTable:AddRow()
    headerRow.TextWrapPos = -1
    headerRow:AddCell():AddText(Ext.Loca.GetTranslatedString("h917591f3d3984b62a13f0c6cd6a8d2710de6"))
    headerRow:AddCell():AddText(Ext.Loca.GetTranslatedString("h4b543fe6f0fd4d8199950d7a16b3879ca7d1"))
end

---Renders a single row in the search results table
---@param imguiTable ExtuiTable The IMGUI table to which the row is added
---@param result string The search result item
---@return nil
function ListV2IMGUIWidget:RenderSearchResultRow(imguiTable, result)
    local tableRow = imguiTable:AddRow()

    -- Name cell
    local nameCell = tableRow:AddCell()
    local nameText = nameCell:AddText(result)
    nameText.IDContext = self.Widget.ModUUID .. "_SearchResultName_" .. self.Widget.Setting:GetId() .. "_" .. result

    -- Add button cell
    local addCell = tableRow:AddCell()
    ---@type ExtuiButton|ExtuiImageButton
    local addButton = addCell:AddImageButton("+", "ico_plus_d", IMGUIWidget.GetIconSizes())
    addButton.IDContext = self.Widget.ModUUID .. "_AddSearchResult_" .. self.Widget.Setting:GetId() .. "_" .. result
    if not addButton.Image or addButton.Image.Icon == "" then
        addButton:Destroy()
        addButton = addCell:AddButton(Ext.Loca.GetTranslatedString("h4b543fe6f0fd4d8199950d7a16b3879ca7d1"))
        addButton.IDContext = self.Widget.ModUUID
            .. "_AddSearchResult_Button_"
            .. self.Widget.Setting:GetId()
            .. "_"
            .. result
    end

    addButton.OnClick = function()
        local ok, reason = self:TryAddElement(result)
        if not ok and reason == "duplicate" then
            addButton.Disabled = true
            addButton:Tooltip():AddText(Ext.Loca.GetTranslatedString("h35a4dfd6f3a54dc6a1ba9a4c90a4355a6ce6"))
        end
    end
    addButton:Tooltip():AddText(Ext.Loca.GetTranslatedString("h134c0b997c2c47b8a2fcb8975e164bd71e24"))

    if not self.Widget.Enabled then
        addButton.Disabled = true
        self:ApplyDisabledStyle(addButton)
    end
end

---Renders pagination controls for the search results
---@param parentGroup ExtuiTreeParent The parent group to which pagination controls are added
---@param totalPages number The total number of pages
---@return nil
function ListV2IMGUIWidget:RenderSearchResultsPagination(parentGroup, totalPages)
    local paginationGroup = parentGroup:AddGroup("SearchResultsPaginationGroup")
    paginationGroup.IDContext = self.Widget.ModUUID .. "_SearchResultsPaginationGroup_" .. self.Widget.Setting:GetId()
    paginationGroup:AddSpacing()
    if totalPages > 1 then self:AddSearchResultsPaginationButtons(paginationGroup, totalPages) end
end

---Adds pagination buttons to the search results pagination group
---@param paginationGroup ExtuiGroup The group to which pagination buttons are added
---@param totalPages number The total number of pages
---@return nil
function ListV2IMGUIWidget:AddSearchResultsPaginationButtons(paginationGroup, totalPages)
    local currentPage = self.Widget.SearchResultsCurrentPage
    --- Adds a page button to the search results pagination group.
    ---@param label string
    ---@param pageNumber number
    ---@param disabled boolean
    local function addPageButton(label, pageNumber, disabled)
        local paddedLabel = " " .. label .. " "
        local button = paginationGroup:AddButton(paddedLabel)
        button.IDContext = self.Widget.ModUUID
            .. "_SearchResultsPageButton_"
            .. self.Widget.Setting:GetId()
            .. "_"
            .. pageNumber
        button.OnClick = function()
            self.Widget.SearchResultsCurrentPage = pageNumber
            self:RefreshSearchResults()
        end
        if disabled then
            button.Disabled = true
            self:ApplyDisabledStyle(button)
        end
        button.SameLine = true
    end

    -- Previous button
    ---@type ExtuiImageButton|ExtuiButton
    local prevButton = paginationGroup:AddImageButton("<", "input_slider_arrowL_d", IMGUIWidget.GetIconSizes())
    prevButton.IDContext = self.Widget.ModUUID .. "_SearchResultsPrevPage_" .. self.Widget.Setting:GetId()
    if not prevButton.Image or prevButton.Image.Icon == "" then
        prevButton:Destroy()
        prevButton = paginationGroup:AddButton("<")
        prevButton.IDContext = self.Widget.ModUUID .. "_SearchResultsPrevPage_Button_" .. self.Widget.Setting:GetId()
    end
    prevButton.OnClick = function()
        local page = self.Widget.SearchResultsCurrentPage or 1
        if page > 1 then
            self.Widget.SearchResultsCurrentPage = page - 1
            self:RefreshSearchResults()
        end
    end
    if currentPage == 1 then
        prevButton.Disabled = true
        self:ApplyDisabledStyle(prevButton)
    end
    prevButton.SameLine = true

    -- Page buttons
    for page = 1, totalPages do
        addPageButton(tostring(page), page, currentPage == page)
    end

    -- Next button
    ---@type ExtuiImageButton|ExtuiButton
    local nextButton = paginationGroup:AddImageButton(">", "input_slider_arrowR_d", IMGUIWidget.GetIconSizes())
    nextButton.IDContext = self.Widget.ModUUID .. "_SearchResultsNextPage_" .. self.Widget.Setting:GetId()
    if not nextButton.Image or nextButton.Image.Icon == "" then
        nextButton:Destroy()
        nextButton = paginationGroup:AddButton(">")
        nextButton.IDContext = self.Widget.ModUUID .. "_SearchResultsNextPage_Button_" .. self.Widget.Setting:GetId()
    end
    nextButton.OnClick = function()
        local page = self.Widget.SearchResultsCurrentPage or 1
        if page < totalPages then
            self.Widget.SearchResultsCurrentPage = page + 1
            self:RefreshSearchResults()
        end
    end
    if currentPage == totalPages then
        nextButton.Disabled = true
        self:ApplyDisabledStyle(nextButton)
    end
    nextButton.SameLine = true
end

---Fetches search results based on the input text using fuzzy search
---@param searchText string The search text input by the user
---@return table searchResults The list of search results
function ListV2IMGUIWidget:GetSearchResults(searchText)
    local results = {}
    local lowerSearchText = searchText:lower()
    for _, item in ipairs(self.Widget.Suggestions) do
        if not self:ElementExists(item) and VCString:FuzzyMatch(item:lower(), lowerSearchText) then
            table.insert(results, item)
        end
    end

    return results
end

---Filters the search results based on the new element input text
---@return nil
function ListV2IMGUIWidget:FilterSearchResults()
    if not self.Widget.NewElementName or self.Widget.NewElementName == "" then
        self.Widget.SearchResults = {}
    else
        self.Widget.SearchResults = self:GetSearchResults(self.Widget.NewElementName)
    end
    self.Widget.SearchResultsCurrentPage = 1
end

---Refreshes only the search results without re-rendering the entire widget
---@return nil
function ListV2IMGUIWidget:RefreshSearchResults()
    self:RenderSearchResults()
end

---Checks if an element with the given name exists in the list
---@param name string The name of the element to check
---@return boolean True if the element exists, false otherwise
function ListV2IMGUIWidget:ElementExists(name)
    for _, element in ipairs(self.Widget.Elements) do
        if element.name == name then return true end
    end
    return false
end

--- Normalizes a proposed element name (trims whitespace)
---@param name any
---@return string trimmedName
function ListV2IMGUIWidget.NormalizeName(name)
    local s = tostring(name or "")
    local trimmed = s:gsub("^%s*(.-)%s*$", "%1")
    return trimmed
end

--- Attempts to add an element to the list after validation (non-empty, non-duplicate)
---@param name any
---@return boolean ok, string|nil reason
function ListV2IMGUIWidget:TryAddElement(name)
    local trimmed = ListV2IMGUIWidget.NormalizeName(name)
    if trimmed == "" then return false, "empty" end
    if self:ElementExists(trimmed) then return false, "duplicate" end

    table.insert(self.Widget.Elements, 1, { name = trimmed, enabled = true })
    self:UpdateSettings()
    self:FilterElements()
    self:Refresh()
    return true, "added"
end

---Refreshes the entire widget, re-rendering all components
---@return nil
function ListV2IMGUIWidget:Refresh()
    -- IMGUIHelpers.DestroyChildren(self.Widget.HeaderGroup)
    IMGUIHelpers.DestroyChildren(self.Widget.TableGroup)
    if not self.Widget.ReadOnly then
        -- Both die with InputGroup's children; AddInputAndAddButton recreates them
        self.Widget.NewElementInput = nil
        self.Widget.SearchResultsGroup = nil
        IMGUIHelpers.DestroyChildren(self.Widget.InputGroup)
        IMGUIHelpers.DestroyChildren(self.Widget.ResetGroup)
    end
    -- self:RenderHeader()
    self:RenderList()
    if not self.Widget.ReadOnly then
        self:AddInputAndAddButton()
        -- self:AddResetButton(self.Widget.ResetGroup, self.Widget.Setting, self.Widget.ModUUID)
    end
end

---Refreshes only the list table without re-rendering the header or input sections
---@return nil
function ListV2IMGUIWidget:RefreshList()
    IMGUIHelpers.DestroyChildren(self.Widget.TableGroup)
    self:RenderList()
end

---Updates the current value of the widget with new data
---@param value ListV2SettingValue The new value to set
---@return nil
function ListV2IMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Enabled = value.enabled ~= false
    self.Widget.Elements = value.elements or {}
    self:FilterElements()
    self:Refresh()
end

--- Add reset and delete all buttons to the widget
---@param group ExtuiGroup  The IMGUI group to add the button to
---@param setting BlueprintSetting The Setting object that this widget will be responsible for
---@param ModUUID string The UUID of the mod that owns this widget
---@return nil
---@see IMGUIAPI:ResetSettingValue
function ListV2IMGUIWidget:AddResetButton(group, setting, ModUUID)
    group:AddDummy(RESET_BUTTONS_LEADING_WIDTH, 0)
    local resetButton = group:AddButton(Ext.Loca.GetTranslatedString("hefc87cc64ef74547b4ccade4ff1676994d53"))
    resetButton.IDContext = ModUUID .. "_" .. "ResetButton_" .. setting:GetId()
    resetButton:Tooltip():AddText(Ext.Loca.GetTranslatedString("hd2a185ef63ff4c6695b20baf5fd6e08b2b8a"))
    resetButton.OnClick = function()
        self:ShowResetConfirmationPopup(setting, ModUUID)
    end

    if not self.Widget.ReadOnly then self:AddDeleteAllButton(group, ModUUID) end

    if not self.Widget.Enabled then self:ApplyDisabledStyle(resetButton) end
end

---Adds a "Delete All" button to the widget
---@param group ExtuiGroup The group to add the button to
---@param ModUUID string The UUID of the mod owning this widget
---@return nil
function ListV2IMGUIWidget:AddDeleteAllButton(group, ModUUID)
    local deleteAllButton = group:AddButton(Ext.Loca.GetTranslatedString("hfdeffc59d25b4fa0910682fd3bb78f7b4d04"))
    deleteAllButton.IDContext = ModUUID .. "_" .. "DeleteAllButton_" .. self.Widget.Setting:GetId()
    deleteAllButton:Tooltip():AddText(Ext.Loca.GetTranslatedString("he16594af5abf4f44b6545facfa654b669g0a"))
    deleteAllButton.OnClick = function()
        self:ShowDeleteAllConfirmationPopup()
    end
    deleteAllButton.SameLine = true

    if not self.Widget.Enabled then self:ApplyDisabledStyle(deleteAllButton) end
end

---Displays a confirmation popup before resetting the list to default values
---@param setting BlueprintSetting The setting associated with this widget
---@param ModUUID string The UUID of the mod owning this widget
---@return nil
function ListV2IMGUIWidget:ShowResetConfirmationPopup(setting, ModUUID)
    -- Check if the popup group exists and destroy it if it does
    xpcall(function()
        if self.Widget.ResetConfirmationPopup then self.Widget.ResetConfirmationPopup:Destroy() end
    end, function(_err) end)

    -- Create a new group for popup confirmation
    self.Widget.ResetConfirmationPopup = self.Widget.Group:AddPopup("ConfirmResetPopup")
    self.Widget.ResetConfirmationPopup:SetStyle("ItemSpacing", POPUP_ITEM_SPACING_X, POPUP_ITEM_SPACING_Y)
    self.Widget.ResetConfirmationPopup.IDContext = self.Widget.ModUUID
        .. "_ConfirmResetPopup_"
        .. self.Widget.Setting:GetId()

    local text = self.Widget.ResetConfirmationPopup:AddText(
        Ext.Loca.GetTranslatedString("h983f2fd776cd40ab844efcca6300d9c87eb5")
    )
    text:SetColor("Text", UIStyle.TextStyles.Error)

    local confirmButton = self.Widget.ResetConfirmationPopup:AddButton(
        Ext.Loca.GetTranslatedString("hc22c8995c3d34cb69b677e2c52a7ec3a4691")
    )
    confirmButton.IDContext = self.Widget.ModUUID .. "_ConfirmReset_" .. self.Widget.Setting:GetId()
    confirmButton.Size = { -1, 0 }
    IMGUIHelpers.AddTooltip(
        confirmButton,
        Ext.Loca.GetTranslatedString("h6ca43c8ed1ec4292af8c51472528c21ed0gd"),
        self.Widget.ModUUID .. "_ConfirmReset_" .. self.Widget.Setting:GetId() .. "_TOOLTIP"
    )
    confirmButton.OnClick = function()
        IMGUIAPI:ResetSettingValue(setting:GetId(), ModUUID)

        local defaultValue = setting:GetDefault()
        ---@cast defaultValue ListV2SettingValue
        self:UpdateCurrentValue({
            enabled = defaultValue.enabled,
            elements = defaultValue.elements,
        })

        self.Widget.ResetConfirmationPopup:Destroy()

        self:FilterElements()
        self:Refresh()
    end

    local cancelButton = self.Widget.ResetConfirmationPopup:AddButton(
        Ext.Loca.GetTranslatedString("h8886849a4a674633a14df972d408cb71d012")
    )
    cancelButton.IDContext = self.Widget.ModUUID .. "_CancelReset_" .. self.Widget.Setting:GetId()
    IMGUIHelpers.AddTooltip(
        cancelButton,
        Ext.Loca.GetTranslatedString("hdf197961585844d394b3e372417ac6fd66eg"),
        self.Widget.ModUUID .. "_CancelReset_" .. self.Widget.Setting:GetId() .. "_TOOLTIP"
    )
    cancelButton.OnClick = function()
        self.Widget.ResetConfirmationPopup:Destroy()
    end
    cancelButton.Size = { -1, 0 }

    self.Widget.ResetConfirmationPopup:Open()
end

---Renders the search results below the input field
---@return nil
function ListV2IMGUIWidget:RenderSearchResults()
    IMGUIHelpers.DestroyChildren(self.Widget.SearchResultsGroup)

    -- Only render if there is search text
    if not self.Widget.NewElementName or self.Widget.NewElementName == "" then return end

    -- Prepare search results
    self.Widget.SearchResults = self:GetSearchResults(self.Widget.NewElementName)

    if not self.Widget.SearchResults or #self.Widget.SearchResults == 0 then return end

    local searchResultsGroup = self.Widget.SearchResultsGroup
    ---@cast searchResultsGroup ExtuiGroup
    -- Add "suggestions" collapsing header
    local collapsibleHeader = searchResultsGroup:AddCollapsingHeader(
        Ext.Loca.GetTranslatedString("h2e8476727f27406c813c00ae59dfd9d08543") or "Suggestions"
    )
    collapsibleHeader.DefaultOpen = true
    collapsibleHeader.IDContext = self.Widget.ModUUID .. "_SearchResultsHeader_" .. self.Widget.Setting:GetId()

    -- Pagination parameters
    local pageSize = self.Widget.PageSize
    local totalResults = #self.Widget.SearchResults
    local totalPages = math.ceil(totalResults / pageSize)
    if totalPages == 0 then totalPages = 1 end
    local currentPage = self.Widget.SearchResultsCurrentPage or 1
    if currentPage > totalPages then currentPage = totalPages end
    self.Widget.SearchResultsCurrentPage = currentPage

    -- Render the suggestions Table
    local imguiTable = self:CreateSearchResultsTable(collapsibleHeader)
    ListV2IMGUIWidget.AddSearchResultsTableHeader(imguiTable)

    for i = (currentPage - 1) * pageSize + 1, math.min(currentPage * pageSize, totalResults) do
        local result = self.Widget.SearchResults[i]
        if result then self:RenderSearchResultRow(imguiTable, result) end
    end

    -- Render pagination controls
    self:RenderSearchResultsPagination(collapsibleHeader, totalPages)
end
