local sources = Ext.Require("Client/Services/SettingsSources.lua")
local editor = Ext.Require("Client/Components/ValueEditor.lua")
local Views = {}
local TOOLTIP_WRAP_WIDTH = 55
local MOD_HELP = "h5ff59d7ege1c1g4d7bg81e8g2ac7b26bb264"
local JSON_HELP = "hc1b15993gb1f5g4a30g9b93g24230bb3f68e"

---@param parent ExtuiTreeParent
---@param title string
---@param explanation string
---@param note string
local function introduction(parent, title, explanation, note)
    parent:AddSeparatorText(Ext.Loca.GetTranslatedString(title))
    parent:AddText(Ext.Loca.GetTranslatedString(explanation)).TextWrapPos = 0
    parent:AddText(Ext.Loca.GetTranslatedString(note)).TextWrapPos = 0
    parent:AddSpacing()
end

---@alias ValueEditorShow fun(document: SettingsDocument, fileName?: string)
---@alias ValueEditorGetFile fun(): string|nil
---@alias ValueEditorSetStatus fun(text: string)

---@class OwnerListOptions
---@field owners SettingsDocument[]
---@field selectedUUID string?
---@field selectedFile string?
---@field show fun(owner:SettingsDocument, fileName?:string)

---@class SettingsViewsOwnerSearchInput : ExtuiInputText
---@field OnChange fun()

---@param list ExtuiChildWindow
---@param filter ExtuiInputText
---@param options OwnerListOptions
local function renderOwnerList(list, filter, options)
    local owners, selectedUUID, selectedFile, show =
        options.owners, options.selectedUUID, options.selectedFile, options.show
    list:RemoveAllChildren()
    ---@type { owner: SettingsDocument, button: ExtuiButton, search: string, files?: string[], visible: boolean }[]
    local rows = {}
    ---@type ExtuiButton?
    local selectedButton
    ---@param row { owner: SettingsDocument, button: ExtuiButton, search: string, files?: string[], visible: boolean }
    ---@param fileName string|nil
    local function selectRow(row, fileName)
        if selectedButton then LeftPane.ApplyActiveState(selectedButton, row.owner.uuid) end
        selectedButton = row.button
        LeftPane.ApplyActiveState(row.button, row.owner.uuid)
        show(row.owner, fileName)
    end
    for _, owner in ipairs(owners) do
        local button = LeftPane.CreateListButton(list, owner.name, owner.uuid)
        local tooltip = owner.name
        local search = owner.name
        if not owner.virtual then
            tooltip = tooltip .. "\n" .. owner.uuid
            search = search .. " " .. owner.uuid
        end
        button:Tooltip():AddText(tooltip)
        local row = { owner = owner, button = button, search = search:lower(), files = owner.files, visible = true }
        rows[#rows + 1] = row
        button.OnClick = function()
            if selectedButton == button then return end
            selectRow(row)
        end
    end
    local empty = list:AddText(Ext.Loca.GetTranslatedString("had0eac8bgde2bg49aag8b88g67e881a1e1de"))
    local emptyVisible = false
    empty.Visible = false
    ---@param text string
    ---@param query string
    ---@return boolean
    local function fuzzyMatch(text, query)
        if query == "" then return true end
        local pos = 1
        for i = 1, #query do
            local ch = query:sub(i, i)
            if not ch:match("%s") then
                local found = text:find(ch, pos, true)
                if not found then return false end
                pos = found + 1
            end
        end
        return true
    end
    ---@param row { search: string, files?: string[] }
    ---@param query string
    ---@return boolean
    local function rowMatches(row, query)
        if fuzzyMatch(row.search, query) then return true end
        if row.files then
            for _, file in ipairs(row.files) do
                if fuzzyMatch(file:lower(), query) then return true end
            end
        end
        return false
    end
    local function applyFilter()
        local query = filter.Text:lower()
        local any = false
        for _, row in ipairs(rows) do
            local visible = rowMatches(row, query)
            if visible ~= row.visible then
                row.visible = visible
                row.button.Visible = visible
            end
            if visible then any = true end
        end
        local nextEmpty = not any
        if nextEmpty ~= emptyVisible then
            emptyVisible = nextEmpty
            empty.Visible = nextEmpty
        end
    end
    local searchInput = filter --[[@as SettingsViewsOwnerSearchInput]]
    searchInput.OnChange = applyFilter
    applyFilter()
    ---@type { owner: SettingsDocument, button: ExtuiButton, search: string, files?: string[], visible: boolean }
    local chosen
    for _, row in ipairs(rows) do
        if row.owner.uuid == selectedUUID then
            chosen = row
            break
        end
    end
    chosen = chosen or rows[1]
    ---@type string?
    local fileName
    if chosen.owner.uuid == selectedUUID then fileName = selectedFile end
    selectRow(chosen, fileName)
end

---@param pane DualPaneController
---@param token { active: boolean }
---@return fun():boolean
local function viewAlive(pane, token)
    return function()
        return pane == DualPane and token.active
    end
end

---@param left ExtuiChildWindow
---@param right ExtuiChildWindow
---@param source SettingsSource
---@param pane DualPaneController
---@return nil
local function populate(left, right, source, pane)
    left:AddSeparatorText(Ext.Loca.GetTranslatedString("h47d091e82e1a475b86bbe31555121a22eca7"))
    local status = left:AddText("")
    status.Visible = false
    local controls = left:AddGroup("ListControls")
    local filter = controls:AddInputText("##ModFilter", "")
    filter.Hint = Ext.Loca.GetTranslatedString(source.filter)
    ---@type ExtuiImageButton?
    local refreshButton
    if source.refresh then
        local iconSize = IMGUIWidget.GetIconSizes()
        filter.ItemWidth = -iconSize[1] * 2
        local button = controls:AddImageButton("##RefreshList", "ico_randomize_d", iconSize)
        button.SameLine = true
        button.IDContext = "RefreshList"
        button:Tooltip():AddText(Ext.Loca.GetTranslatedString(source.refresh))
        refreshButton = button
    else
        filter.ItemWidth = -1
    end
    local list = left:AddChildWindow("Owners")
    local discoverySerial = 0
    ---@type { active: boolean }?
    local activeToken
    ---@type string?
    local selectedUUID
    ---@type string?
    local selectedFile
    ---@type (fun():string|nil)?
    local currentFile
    ---@type (fun(text: string))?
    local setEditorStatus
    ---@param mods table<string,boolean|string[]>
    local function render(mods)
        if activeToken then activeToken.active = false end
        activeToken = nil
        setEditorStatus = nil
        right:RemoveAllChildren()
        ---@type SettingsDocument[]
        local owners = sources.Documents(source, mods)
        if #owners == 0 then
            currentFile = nil
            selectedUUID, selectedFile = nil, nil
            local searchInput = filter --[[@as SettingsViewsOwnerSearchInput]]
            searchInput.OnChange = function() end
            list:RemoveAllChildren()
            right:AddText(Ext.Loca.GetTranslatedString("h609dd2b9g4d1fg48dag8494g3a4ada1dfce4"))
            return
        end
        activeToken = { active = true }
        ---@type ValueEditorShow, ValueEditorGetFile, ValueEditorSetStatus
        local show, getFile, setStatus = editor.New(right, viewAlive(pane, activeToken))
        currentFile = getFile
        setEditorStatus = setStatus
        ---@param owner SettingsDocument
        ---@param fileName string|nil
        local function showOwner(owner, fileName)
            selectedUUID = owner.uuid
            show(owner, fileName)
        end
        renderOwnerList(list, filter, {
            owners = owners,
            selectedUUID = selectedUUID,
            selectedFile = selectedFile,
            show = showOwner,
        })
    end
    local function discover()
        discoverySerial = discoverySerial + 1
        local current = discoverySerial
        local pending = true
        status.Visible = false
        status.Label = ""
        source.discover(function(mods, issue)
            pending = false
            if pane ~= DualPane or discoverySerial ~= current then return end
            status.Visible = issue ~= nil
            if issue then
                status.Label = Ext.Loca.GetTranslatedString("he3b1d7f9g5eb7g497dg8cfcg7646eb8bf948")
            else
                status.Label = ""
            end
            render(mods)
        end)
        if pending then
            local loading = Ext.Loca.GetTranslatedString("ha367c829g8e47g4e3cg85bag3695fe2414be")
            if setEditorStatus then
                setEditorStatus(loading)
            else
                status.Visible = true
                status.Label = loading
            end
        end
    end
    if refreshButton then
        refreshButton.OnClick = function()
            if currentFile then selectedFile = currentFile() end
            discover()
        end
    end
    discover()
end

---@class SettingsView
---@field left ExtuiChildWindow
---@field right ExtuiChildWindow
---@field button ExtuiSelectable
---@field populate? fun()

---@param sidebar ExtuiChildWindow
---@param content ExtuiTreeParent
---@param bar ExtuiTableRow
---@param label string
---@param help string
---@return SettingsView
local function view(sidebar, content, bar, label, help)
    local button = bar:AddCell():AddSelectable(Ext.Loca.GetTranslatedString(label))
    button:Tooltip():AddText(VCString:Wrap(Ext.Loca.GetTranslatedString(help), TOOLTIP_WRAP_WIDTH))
    local left = sidebar:AddChildWindow("SourceList" .. label)
    local right = content:AddChildWindow("SourceContent" .. label)
    left.Visible, right.Visible = false, false
    return { button = button, left = left, right = right }
end

---@param views SettingsView[]
---@param onSwitch? fun(selected:SettingsView)
---@return fun()
local function connect(views, onSwitch)
    local first = assert(views[1])
    local active = first
    ---@param choice SettingsView
    local function selectView(choice)
        if active ~= choice then
            active.left.Visible, active.right.Visible, active.button.Selected = false, false, false
            active = choice
            if onSwitch then onSwitch(choice) end
        end
        choice.left.Visible, choice.right.Visible, choice.button.Selected = true, true, true
        if choice.populate then
            choice.populate()
            choice.populate = nil
        end
    end
    for _, choice in ipairs(views) do
        choice.button.OnClick = function()
            selectView(choice)
        end
    end
    local function selectFirst()
        selectView(first)
    end
    selectFirst()
    return selectFirst
end

---@param host SettingsView
---@param pane DualPaneController
local function modVars(host, pane)
    introduction(host.right, "h78d8bd01ge6a3g41a1g8cd7g7d88fa78749c", MOD_HELP, "h4c3d29begd21dg4ca5g86c7g5e29c9dba19e")
    host.left:AddSeparatorText(Ext.Loca.GetTranslatedString("h685e721ag8754g488cg991cgf64d43e6aa5d"))
    ---@type SettingsSource[]
    local sides = { sources.Client }
    if Ext.Net.IsHost() then table.insert(sides, 1, sources.Server) end
    local bar = host.left:AddTable("ModVarSides", #sides):AddRow()
    ---@type SettingsView[]
    local views = {}
    for _, source in ipairs(sides) do
        local help = "hc743a792g5498g4becg8421gd79f69142d34"
        if source == sources.Server then help = "hc454353bg4b6dg4ec5g92acg56d93516287b" end
        local side = view(host.left, host.right, bar, source.label, help)
        side.populate = function()
            populate(side.left, side.right, source, pane)
        end
        views[#views + 1] = side
    end
    connect(views)
end

---@param pane DualPaneController
---@param contentCell ExtuiTableCell
---@param mainContent ExtuiChildWindow
---@return ExtuiChildWindow
---@return fun()
function Views.Attach(pane, contentCell, mainContent)
    local sidebar = pane.menuScrollChildWindow
    local inGame = not MCMProxy.IsMainMenu()
    local count = 2
    if inGame then count = count + 1 end
    local bar = sidebar:AddTable("SettingsSources", count):AddRow()
    local main = {
        button = bar:AddCell():AddSelectable(Ext.Loca.GetTranslatedString("hda1233a6ge623g43beg8717gafd67ffb1045")),
        left = sidebar:AddChildWindow("MainList"),
        right = mainContent,
    }
    local views = { main }
    local json = view(sidebar, contentCell, bar, "hfd7e44aeg29aag477agb8e9g2d3ba6b7baa9", JSON_HELP)
    introduction(
        json.right,
        "h08069c14geab4g4a2fg8129gfc552b7f4d4f",
        JSON_HELP,
        "h9ffd5313g0880g457ag9a34gb51545b2d8a5"
    )
    json.populate = function()
        populate(json.left, json.right:AddChildWindow("JsonEditor"), sources.Json, pane)
    end
    views[#views + 1] = json
    if inGame then
        local vars = view(sidebar, contentCell, bar, "h6866194cgbeceg434fg8bb5g337946fd841c", MOD_HELP)
        vars.populate = function()
            modVars(vars, pane)
        end
        views[#views + 1] = vars
    end
    ---@param selected SettingsView
    local function onSwitch(selected)
        pane:HoldSidebar("settingsSource", selected ~= main)
    end
    local showMain = connect(views, onSwitch)
    return main.left, showMain
end

return Views
