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
local STATUS_INFO_COLOR = { 205, 205, 205, 1 }
local STATUS_SUCCESS_COLOR = { 140, 220, 150, 1 }
local STATUS_ERROR_COLOR = { 240, 125, 125, 1 }
local FOOTER_MIN_HEIGHT = 76
local FOOTER_PADDING = 60
local FOOTER_CELL_PADDING_X = 4
local FOOTER_CELL_PADDING_Y = 2
local POPUP_TITLE = "h3f8c2b71ga94dg4d6bg8e13g5c7a2f9b0d18"
local POPUP_TOOLTIP = "h7a1d9e34gb6c2g4f5ag9d78g1e3f6c0a2b95"
local APPLY_ALL = "h9c4e1a72gb3d5g4f8ag8e21g6a5b3c9d0e41"
local APPLY_ALL_TOOLTIP = "h9c4e1a72gb3d5g4f8ag8e21g6a5b3c9d0e42"
local FILE_FILTER_HINT = "h9c4e1a72gb3d5g4f8ag8e21g6a5b3c9d0e47"
local MAX_COMBO_FILES = 100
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

--- Keep the root, parent and current group on one line. Longer paths get an ancestor menu.
---@param bar ExtuiGroup
---@param name string
---@param path ValueKey[]
---@param go fun(depth:integer)
local function breadcrumbs(bar, name, path, go)
    bar:RemoveAllChildren()
    local iconSize = IMGUIWidget.GetIconSizes()
    local function divider()
        bar:AddImage("ico_browse", iconSize).SameLine = true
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
        local trailText = name
        for i = 1, #path - VISIBLE_LEVELS do
            ---@type string
            local label = tree.Label(path[i])
            trailText = trailText .. " > " .. label
            local indent = string.rep(" ", math.min(i - 1, ANCESTOR_MAX_INDENT) * ANCESTOR_INDENT_WIDTH)
            local entry = popup:AddSelectable(indent .. shorten(label, MAX_ANCESTOR_LENGTH), nil, {
                0,
                ANCESTOR_ROW_HEIGHT,
            })
            entry.IDContext = "Ancestor" .. i
            entry:SetStyle("SelectableTextAlign", 0, TEXT_VERTICAL_CENTER)
            entry:Tooltip():AddText(trailText)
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

---@alias ValueRequestDraft { path?: ValueKey[], page?: integer, index?: integer, key?: ValueKey, expected?: ValueScalar, value?: ValueScalar, edits?: ValueEditItem[], refresh?: boolean }
---@alias PendingValueEdit ValueEditItem

---@param key ValueKey
---@return string
local function encodeSegment(key)
    if type(key) == "number" then return "n:" .. tostring(key) end
    return "s:" .. #key .. ":" .. key
end

---@param targetPath ValueKey[]
---@param leafKey ValueKey
---@return string
local function editId(targetPath, leafKey)
    ---@type string[]
    local parts = {}
    for i, segment in ipairs(targetPath) do
        parts[i] = encodeSegment(segment)
    end
    parts[#parts + 1] = encodeSegment(leafKey)
    return table.concat(parts, "/")
end

---@param basePath ValueKey[]
---@param prefix ValueKey[]
---@return ValueKey[]
local function combinePath(basePath, prefix)
    local target = { table.unpack(basePath) }
    for _, key in ipairs(prefix) do
        target[#target + 1] = key
    end
    return target
end

---@class ValueEditorFileSelector : ExtuiCombo
---@field OnChange fun()

---@class ValueEditorFileFilterInput : ExtuiInputText
---@field OnChange fun()

---@param parent ExtuiChildWindow
---@return ExtuiText
---@return ExtuiButton
---@return string
local function createStatusBar(parent)
    local footer = parent:AddTable("ValueStatusBar", 2)
    footer:SetStyle("CellPadding", FOOTER_CELL_PADDING_X, FOOTER_CELL_PADDING_Y)
    footer:AddColumn("StatusText", "WidthStretch")
    footer:AddColumn("StatusAction", "WidthFixed")
    local footerRow = footer:AddRow()
    local status = footerRow:AddCell():AddText("")
    local applyAllBase = Ext.Loca.GetTranslatedString(APPLY_ALL)
    local applyAll = footerRow:AddCell():AddButton(applyAllBase)
    applyAll.IDContext = "ApplyAll"
    applyAll.Disabled = true
    applyAll:Tooltip():AddText(Ext.Loca.GetTranslatedString(APPLY_ALL_TOOLTIP))
    return status, applyAll, applyAllBase
end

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

---@param parent ExtuiChildWindow
---@param alive fun():boolean
---@return fun(document:SettingsDocument, fileName?:string)
---@return fun():string|nil
---@return fun(text:string, color?:number[])
function Editor.New(parent, alive)
    local serial = 0
    ---@type SettingsDocument
    local document
    local fileFilter = parent:AddInputText("##JsonFileFilter", "")
    fileFilter.Visible = false
    fileFilter.ItemWidth = -1
    fileFilter.Hint = Ext.Loca.GetTranslatedString(FILE_FILTER_HINT)
    local files = parent:AddCombo("##JsonFile")
    files.Visible = false
    files.ItemWidth = -1
    ---@type integer[]
    local visibleIndices = {}
    local iconSize = IMGUIWidget.GetIconSizes()
    local refresh = parent:AddImageButton("##RefreshValues", "ico_randomize_d", iconSize)
    refresh:Tooltip():AddText(Ext.Loca.GetTranslatedString("h04c15429g95afg4a86g822ag8a1677ce51de"))
    local trail = parent:AddGroup("Path")
    trail.SameLine = true
    parent:AddSeparator()
    local viewport = parent:AddChildWindow("ValueViewport")
    viewport.Size = { 0, -math.max(FOOTER_MIN_HEIGHT, iconSize[2] + FOOTER_PADDING) }
    local content = viewport:AddGroup("ValueRows")
    parent:AddSeparator()
    local status, applyAll, applyAllBase = createStatusBar(parent)
    ---@type ValueKey[]
    local path = {}
    ---@type integer[]
    local history = {}
    ---@type table<string, PendingValueEdit>
    local pendingEdits = {}
    local page = 1
    local crumbsDirty = true
    local applying = false
    refresh.Disabled = true

    ---@param text string
    ---@param color? number[]
    local function setStatus(text, color)
        status.Label = text
        status:SetColor("Text", Color.NormalizedRGBA(table.unpack(color or STATUS_INFO_COLOR)))
    end

    local function clearStatus()
        status.Label = ""
    end

    local function updateApplyAll()
        local count = 0
        for _ in pairs(pendingEdits) do
            count = count + 1
        end
        applyAll.Disabled = applying or count == 0
        if count > 0 then
            applyAll.Label = applyAllBase .. " (" .. count .. ")"
        else
            applyAll.Label = applyAllBase
        end
    end

    local function clearPendingEdits()
        applying = false
        pendingEdits = {}
        updateApplyAll()
    end

    ---@return integer?
    local function selectedFileIndex()
        local slot = math.tointeger(files.SelectedIndex + 1)
        if not slot then return nil end
        return visibleIndices[slot]
    end

    ---@param request ValueRequestDraft
    ---@param receive fun(result:ValueReply)
    ---@param requestPath? ValueKey[]
    ---@param onError? fun(errorKey:string, response:ValueReply)
    local function send(request, receive, requestPath, onError)
        request.path, request.page = requestPath or path, page
        if document.files then request.index = selectedFileIndex() end
        serial = serial + 1
        local current = serial
        local pending = true
        clearStatus()
        content.Disabled = true
        ---@cast request ValueRequest
        document.request(request, function(response)
            pending = false
            if current ~= serial or not alive() then return end
            serial = serial + 1
            if not applying then content.Disabled = false end
            if response.error and not response.saved then
                setStatus(
                    Ext.Loca.GetTranslatedString(messages[response.error] or messages.unavailable),
                    STATUS_ERROR_COLOR
                )
                if onError then onError(response.error, response) end
                return
            end
            clearStatus()
            receive(response)
        end)
        if pending then
            Ext.Timer.WaitForRealtime(LOADING_DELAY_MS, function()
                if current == serial and alive() then
                    setStatus(Ext.Loca.GetTranslatedString(messages.loading), STATUS_INFO_COLOR)
                end
            end)
        end
    end

    ---@param prefix ValueKey[]
    ---@param row ValueRow
    ---@param value ValueScalar?
    ---@param saved fun()
    local function apply(prefix, row, value, saved)
        if not tree.ValidEdit(row.value, value) then
            setStatus(Ext.Loca.GetTranslatedString(messages.invalid), STATUS_ERROR_COLOR)
            return
        end
        local target = combinePath(path, prefix)
        local id = editId(target, row.key)
        send(
            { key = row.key, expected = row.value, value = value },
            function()
                pendingEdits[id] = nil
                updateApplyAll()
                saved()
                setStatus(Ext.Loca.GetTranslatedString(document.saved), STATUS_SUCCESS_COLOR)
            end,
            target,
            function(err)
                if err == "changed" then
                    pendingEdits[id] = nil
                    updateApplyAll()
                end
            end
        )
    end

    ---@type ValueTreeRenderOptions
    local renderOptions = {
        onDraft = function(prefix, row, value)
            clearStatus()
            local target = combinePath(path, prefix)
            local id = editId(target, row.key)
            if value == nil or value == row.value or row.value == nil then
                pendingEdits[id] = nil
            else
                pendingEdits[id] = { path = target, key = row.key, expected = row.value, value = value }
            end
            updateApplyAll()
        end,
        getDraft = function(prefix, row)
            local id = editId(combinePath(path, prefix), row.key)
            local entry = pendingEdits[id]
            if not entry then return nil end
            if entry.expected == row.value then return entry.value end
            pendingEdits[id] = nil
            updateApplyAll()
            return nil
        end,
    }

    ---@param nextPage integer
    ---@param key? ValueKey
    ---@param refreshing? boolean
    ---@param postStatus? { text: string, color: number[] }
    local function loadPage(nextPage, key, refreshing, postStatus)
        if applying then return end
        if key ~= nil then
            history[#history + 1] = page
            path[#path + 1] = key
            crumbsDirty = true
        end
        page = nextPage
        viewport:SetScroll({ 0, 0 })
        if crumbsDirty then
            crumbsDirty = false
            breadcrumbs(trail, document.name, path, function(depth)
                if depth == #path then
                    loadPage(page, nil, true)
                    return
                end
                local previous = assert(history[depth + 1])
                for i = #path, depth + 1, -1 do
                    history[i], path[i] = nil, nil
                end
                crumbsDirty = true
                loadPage(previous)
            end)
        end
        refresh.Disabled = false
        if not refreshing then content.Visible = false end
        send({ refresh = refreshing or nil }, function(result)
            ---@cast result ValuePage
            content.Visible = true
            IMGUIHelpers.DestroyChildren(content)
            page = result.page
            widget.Render(content, result, loadPage, apply, renderOptions)
            if postStatus then setStatus(postStatus.text, postStatus.color) end
        end)
    end

    ---@param firstError string?
    local function finishBatch(firstError)
        applying = false
        content.Disabled = false
        updateApplyAll()
        if firstError then
            loadPage(page, nil, true, {
                text = Ext.Loca.GetTranslatedString(messages[firstError] or messages.unavailable),
                color = STATUS_ERROR_COLOR,
            })
        else
            loadPage(page, nil, true, {
                text = Ext.Loca.GetTranslatedString(document.saved),
                color = STATUS_SUCCESS_COLOR,
            })
        end
    end

    ---@param ids string[]
    local function applyBatchJson(ids)
        ---@type ValueEditItem[]
        local edits = {}
        for i, id in ipairs(ids) do
            edits[i] = pendingEdits[id]
        end
        ---@param reply ValueReply
        local function pruneBatch(reply)
            ---@cast reply { saved: boolean, applied?: integer[], changed?: integer[], error?: string }
            if reply.applied then
                for _, idx in ipairs(reply.applied) do
                    pendingEdits[ids[idx]] = nil
                end
            end
            if reply.changed then
                for _, idx in ipairs(reply.changed) do
                    pendingEdits[ids[idx]] = nil
                end
            end
        end
        send(
            { edits = edits },
            function(reply)
                pruneBatch(reply)
                finishBatch(reply.error)
            end,
            nil,
            function(err, reply)
                pruneBatch(reply)
                finishBatch(err)
            end
        )
    end

    ---@param ids string[]
    local function applySequential(ids)
        ---@type string?
        local firstError
        local index = 1
        local stepping = false
        local function pump()
            if stepping then return end
            stepping = true
            while index <= #ids do
                local id = ids[index]
                local edit = pendingEdits[id]
                index = index + 1
                if edit then
                    if not tree.ValidEdit(edit.expected, edit.value) then
                        firstError = firstError or "invalid"
                    else
                        local completedSync = false
                        send(
                            { key = edit.key, expected = edit.expected, value = edit.value },
                            function()
                                pendingEdits[id] = nil
                                completedSync = true
                                if not stepping then pump() end
                            end,
                            edit.path,
                            function(err)
                                if err == "changed" then pendingEdits[id] = nil end
                                firstError = firstError or err
                                completedSync = true
                                if not stepping then pump() end
                            end
                        )
                        if not completedSync then
                            stepping = false
                            return
                        end
                    end
                end
            end
            stepping = false
            finishBatch(firstError)
        end
        pump()
    end

    applyAll.OnClick = function()
        if applying then return end
        ---@type string[]
        local ids = {}
        for id in pairs(pendingEdits) do
            ids[#ids + 1] = id
        end
        if #ids == 0 then return end
        applying = true
        content.Disabled = true
        updateApplyAll()
        table.sort(ids)
        if document.files then
            applyBatchJson(ids)
        else
            applySequential(ids)
        end
    end

    ---@param allFiles string[]
    ---@param options string[]
    ---@param indices integer[]
    ---@param preferredFile string
    local function prependPreferred(allFiles, options, indices, preferredFile)
        for index, name in ipairs(allFiles) do
            if name == preferredFile then
                table.insert(indices, 1, index)
                table.insert(options, 1, name)
                if #options > MAX_COMBO_FILES then
                    indices[#indices] = nil
                    options[#options] = nil
                end
                return
            end
        end
    end

    ---@param preferredFile string|nil
    local function rebuildFileOptions(preferredFile)
        visibleIndices = {}
        ---@type string[]
        local options = {}
        if not document or not document.files then
            files.Options = options
            return
        end
        local query = fileFilter.Text:lower()
        local selectedSlot = 0
        local foundPreferred = false
        for index, name in ipairs(document.files) do
            if fuzzyMatch(name:lower(), query) then
                visibleIndices[#visibleIndices + 1] = index
                options[#options + 1] = name
                if preferredFile and name == preferredFile then
                    selectedSlot = #options - 1
                    foundPreferred = true
                end
                if #options >= MAX_COMBO_FILES then break end
            end
        end
        if preferredFile and not foundPreferred and fuzzyMatch(preferredFile:lower(), query) then
            prependPreferred(document.files, options, visibleIndices, preferredFile)
            selectedSlot = 0
        end
        files.Options = options
        files.SelectedIndex = selectedSlot
    end

    refresh.OnClick = function()
        clearPendingEdits()
        loadPage(page, nil, true)
    end
    local selector = files --[[@as ValueEditorFileSelector]]
    selector.OnChange = function()
        clearPendingEdits()
        path, history = {}, {}
        crumbsDirty = true
        loadPage(1, nil, true)
    end
    ---@return string|nil
    local function currentFile()
        if document and document.files then
            local index = selectedFileIndex()
            if index then return document.files[index] end
        end
    end
    local filterInput = fileFilter --[[@as ValueEditorFileFilterInput]]
    filterInput.OnChange = function()
        local previous = currentFile()
        rebuildFileOptions(previous)
        local after = currentFile()
        if after == previous then return end
        clearPendingEdits()
        path, history = {}, {}
        crumbsDirty = true
        if not after then
            refresh.Disabled = true
            IMGUIHelpers.DestroyChildren(content)
            content.Visible = true
            setStatus(Ext.Loca.GetTranslatedString("h609dd2b9g4d1fg48dag8494g3a4ada1dfce4"), STATUS_INFO_COLOR)
            return
        end
        loadPage(1, nil, true)
    end
    ---@param selected SettingsDocument
    ---@param fileName string|nil
    local function selectDocument(selected, fileName)
        document = selected
        clearPendingEdits()
        local hasFiles = selected.files ~= nil
        files.Visible = hasFiles
        fileFilter.Text = ""
        fileFilter.Visible = hasFiles and #selected.files > MAX_COMBO_FILES
        if hasFiles then rebuildFileOptions(fileName) end
        path, history = {}, {}
        crumbsDirty = true
        loadPage(1, nil, true)
    end
    return selectDocument, currentFile, setStatus
end

return Editor
