local tree = Ext.Require("Shared/DynamicSettings/ValueTree.lua")
local widget = Ext.Require("Client/Components/IMGUIWidgets/ValueTreeIMGUIWidget.lua")
local Editor = {}
local MAX_CRUMB_LENGTH = 22
local MAX_ANCESTOR_LENGTH = 34
local VISIBLE_LEVELS = 2
local ANCESTOR_ROW_HEIGHT = 28
local ANCESTOR_MIN_WIDTH = 240
local ANCESTOR_INDENT_WIDTH = 2
local ANCESTOR_MAX_INDENT = 3
local TEXT_VERTICAL_CENTER = 0.5
local POPUP_TITLE_COLOR = { 255, 255, 255, 1 }
local POPUP_TITLE = "h3f8c2b71ga94dg4d6bg8e13g5c7a2f9b0d18"
local POPUP_TOOLTIP = "h7a1d9e34gb6c2g4f5ag9d78g1e3f6c0a2b95"
local LOADING_DELAY_MS = 200
local messages = {
    writeFailed = "h54691233g31f7g4579ga638g9e0bf6732ed0",
    invalid = "he0906c23g74acg4170g8452g61663dda20ac",
    denied = "ha4c01f9bg3b97g436fg8f9agf5e024566b9d",
    changed = "hb4efd090gfa17g44feg83a2g19e0bbe2e799",
    refused = "hd7c822a9g2608g48fag89b3g9495a999e76d",
    unavailable = "he3b1d7f9g5eb7g497dg8cfcg7646eb8bf948",
    loading = "ha367c829g8e47g4e3cg85bag3695fe2414be",
    excluded = "h0eff6de9g8127g47a7g80fbg018ee4d6a054",
}

---@param label string
---@param maxLength integer
---@return string
local function shorten(label, maxLength)
    ---@type string
    local short = label:gsub("%s+", " ")
    if #short > maxLength then
        short = short:sub(1, maxLength):gsub("[\194-\244][\128-\191]*$", "") .. "..." --[[@as string]]
    end
    return short
end

---@param name string
---@param path ValueKey[]
---@param depth integer
---@return string
local function fullPath(name, path, depth)
    local parts = { name }
    for i = 1, depth do
        parts[#parts + 1] = tree.Label(path[i])
    end
    return table.concat(parts, " > ")
end

--- Keep the root, parent and current group on one line. Longer paths get an ancestor menu.
---@param bar ExtuiGroup
---@param name string
---@param path ValueKey[]
---@param go fun(depth:integer)
local function breadcrumbs(bar, name, path, go)
    bar:RemoveAllChildren()
    local function divider()
        bar:AddImage("ico_browse", IMGUIWidget.GetIconSizes()).SameLine = true
    end
    ---@param depth integer
    ---@param label string
    local function crumb(depth, label)
        local button = bar:AddButton(shorten(label, MAX_CRUMB_LENGTH))
        button.SameLine = true
        button.IDContext = "Crumb" .. depth
        button:Tooltip():AddText(label)
        if depth == #path then button:SetColor("Button", UIStyle.Colors["ButtonActive"]) end
        button.OnClick = function()
            go(depth)
        end
    end
    crumb(0, name)
    if #path > VISIBLE_LEVELS then
        divider()
        local popup = IMGUIHelpers.AddStyledPopup(bar, "Ancestors", ANCESTOR_MIN_WIDTH)
        local title = popup:AddText(Ext.Loca.GetTranslatedString(POPUP_TITLE))
        title:SetColor("Text", Color.NormalizedRGBA(table.unpack(POPUP_TITLE_COLOR)))
        popup:AddSeparator()
        for i = 1, #path - VISIBLE_LEVELS do
            ---@type string
            local label = tree.Label(path[i])
            local indent = string.rep(" ", math.min(i - 1, ANCESTOR_MAX_INDENT) * ANCESTOR_INDENT_WIDTH)
            local entry = popup:AddSelectable(indent .. shorten(label, MAX_ANCESTOR_LENGTH), nil, {
                0,
                ANCESTOR_ROW_HEIGHT,
            })
            entry.IDContext = "Ancestor" .. i
            entry:SetStyle("SelectableTextAlign", 0, TEXT_VERTICAL_CENTER)
            entry:Tooltip():AddText(fullPath(name, path, i))
            entry.OnClick = function()
                go(i)
            end
        end
        local more = bar:AddButton("...")
        more.SameLine = true
        more.IDContext = "AncestorMenu"
        more:Tooltip():AddText(Ext.Loca.GetTranslatedString(POPUP_TOOLTIP))
        more.OnClick = function()
            popup:Open()
        end
    end
    for i = math.max(1, #path - VISIBLE_LEVELS + 1), #path do
        divider()
        crumb(i, tree.Label(path[i]))
    end
end

---@alias ValueRequestDraft { path?: ValueKey[], page?: integer, index?: integer, key?: ValueKey, expected?: ValueScalar, value?: ValueScalar }

---@class ValueEditorFileSelector : ExtuiCombo
---@field OnChange fun()

---@param parent ExtuiChildWindow
---@param alive fun():boolean
---@return fun(document:SettingsDocument, fileName?:string)
---@return fun():string|nil
function Editor.New(parent, alive)
    local serial = 0
    ---@type SettingsDocument
    local document
    local files = parent:AddCombo("##JsonFile")
    files.Visible = false
    files.ItemWidth = -1
    local refresh = parent:AddImageButton("##RefreshValues", "ico_randomize_d", IMGUIWidget.GetIconSizes())
    refresh:Tooltip():AddText(Ext.Loca.GetTranslatedString("h04c15429g95afg4a86g822ag8a1677ce51de"))
    local trail = parent:AddGroup("Path")
    trail.SameLine = true
    parent:AddSeparator()
    local status = parent:AddText("")
    local content = parent:AddGroup("ValueRows")
    ---@type ValueKey[]
    local path = {}
    ---@type integer[]
    local history = {}
    local page = 1
    refresh.Disabled = true
    status.Visible = false

    ---@param request ValueRequestDraft
    ---@param receive fun(result:ValuePage)
    ---@param requestPath? ValueKey[]
    local function send(request, receive, requestPath)
        request.path, request.page = requestPath or path, page
        if document.files then request.index = math.tointeger(files.SelectedIndex + 1) end
        serial = serial + 1
        local current = serial
        status.Visible = false
        content.Disabled = true
        Ext.Timer.WaitForRealtime(LOADING_DELAY_MS, function()
            if current == serial and alive() then
                status.Visible = true
                status.Label = Ext.Loca.GetTranslatedString(messages.loading)
            end
        end)
        ---@cast request ValueRequest
        document.request(request, function(response)
            if current ~= serial or not alive() then return end
            serial = serial + 1
            content.Disabled = false
            if response.error then
                status.Visible = true
                status.Label = Ext.Loca.GetTranslatedString(messages[response.error] or messages.unavailable)
                return
            end
            status.Visible = false
            ---@cast response ValuePage
            receive(response)
        end)
    end

    ---@param prefix ValueKey[]
    ---@param row ValueRow
    ---@param value ValueScalar?
    ---@param saved fun()
    local function apply(prefix, row, value, saved)
        if not tree.ValidEdit(row.value, value) then
            status.Visible = true
            status.Label = Ext.Loca.GetTranslatedString(messages.invalid)
            return
        end
        local target = { table.unpack(path) }
        for _, key in ipairs(prefix) do
            target[#target + 1] = key
        end
        send({ key = row.key, expected = row.value, value = value }, function()
            saved()
            status.Visible = true
            status.Label = Ext.Loca.GetTranslatedString(document.saved)
        end, target)
    end

    ---@param nextPage integer
    ---@param key? ValueKey
    ---@param refreshing? boolean
    local function loadPage(nextPage, key, refreshing)
        if key ~= nil then
            history[#history + 1] = page
            path[#path + 1] = key
        end
        page = nextPage
        parent:SetScroll({ 0, 0 })
        breadcrumbs(trail, document.name, path, function(depth)
            if depth == #path then
                loadPage(page, nil, true)
                return
            end
            local previous = assert(history[depth + 1])
            for i = #path, depth + 1, -1 do
                history[i], path[i] = nil, nil
            end
            loadPage(previous)
        end)
        refresh.Disabled = false
        if not refreshing then content.Visible = false end
        send({}, function(result)
            content.Visible = true
            IMGUIHelpers.DestroyChildren(content)
            page = result.page
            widget.Render(content, result, loadPage, apply)
        end)
    end
    refresh.OnClick = function()
        loadPage(page, nil, true)
    end
    local selector = files --[[@as ValueEditorFileSelector]]
    selector.OnChange = function()
        path, history = {}, {}
        loadPage(1)
    end
    ---@return string|nil
    local function currentFile()
        if document and document.files then
            local index = math.tointeger(files.SelectedIndex + 1)
            if index then return document.files[index] end
        end
    end
    ---@param selected SettingsDocument
    ---@param fileName string|nil
    local function selectDocument(selected, fileName)
        document = selected
        files.Visible = selected.files ~= nil
        if selected.files then
            files.Options = selected.files
            files.SelectedIndex = 0
            if fileName then
                for index, name in ipairs(selected.files) do
                    if name == fileName then
                        files.SelectedIndex = index - 1
                        break
                    end
                end
            end
        end
        path, history = {}, {}
        loadPage(1)
    end
    return selectDocument, currentFile
end

return Editor
