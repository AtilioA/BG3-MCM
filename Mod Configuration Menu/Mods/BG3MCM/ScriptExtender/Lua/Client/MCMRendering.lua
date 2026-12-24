---@type { Subject: { Create: fun(): Subject }, ReplaySubject: { Create: fun(bufferSize?: integer): ReplaySubject } }
local RX = {
    Subject = Ext.Require("Lib/reactivex/subjects/subject.lua"),
    ReplaySubject = Ext.Require("Lib/reactivex/subjects/replaysubject.lua"),
}

-- Layout and text values for the menu sections built below.
local VIEWPORT_SIZE_DIVISOR = 3
local ONBOARDING_NOTIFICATION_DURATION_SECONDS = 20
local PROFILE_HEADER_BOTTOM_SPACING = 10
local SETTING_GROUP_SPACING = 10
local SECTION_SPACING = 5
local TAB_ACTIVATION_DEBUG_LEVEL = 3
local FOOTER_TEXT_COLOR = { 255, 255, 255, 0.5 }
local SECTION_HEADER_TEXT_COLOR = { 255, 255, 255, 1 }
local SECTION_HEADER_SEPARATOR_COLOR = { 255, 255, 255, 0.33 }
local SECTION_DESCRIPTION_TEXT_COLOR = { 255, 255, 255, 0.67 }
local MAX_CHECKBOX_COLUMNS = 3
local CHECKBOX_GRID_MIN_COLUMN_WIDTH = 260
---@class ModSettings
---@field blueprint Blueprint The blueprint for the mod
---@field settingsValues table<string, any> A table of settings for the mod
---@field widgets table<string, any> A table of widgets for the mod

---@class MCMRenderingWindowTreeParent : ExtuiTreeParent
---@field OnClose? fun()

--- Class responsible for rendering the MCM UI to manage mods and profiles.
--- A table of mod UUIDs, each associated with a table containing widgets and potentially other blueprints and settings.
-- The MCMRendering class is responsible for creating and managing the IMGUI user interface for MCM.
-- It acts as the bridge between MCM's core business logic and MCM's IMGUI window, handling the rendering and interaction of the mod configuration UI.
-- It relies on settings and profiles managed by the MCM (API) class, and then translates this data into a user-friendly IMGUI interface.
-- MCMRendering provides methods for:
--- Creating the main MCM menu, which contains a tab for each mod that has MCM settings
--- Creating new tabs and sections for each mod, based on the mod's blueprint
--- Creating IMGUI widgets for each setting in the mod's blueprint
--- Sending messages to the server to update setting values
---@class MCMRendering: MetaClass
---@field welcomeText ExtuiText|nil
---@field mods table<string, ModSettings>
---@field UIReady ReplaySubject
---@field private profiles table<string, table>
---@field _pendingModPages table<string, boolean>
---@field _renderedModPages table<string, boolean>
---@field _pendingModTabs table<string, fun()[]>
---@field SetClientStateValue fun(settingId: string, value: any, modUUID: string|nil)
---@field UpdateSettingValue fun(mod: ModSettings, settingId: string, value: any, modUUID: string)
---@field GetMCMFontSize fun(): any
---@field GetMCMFontName fun(): string|nil
---@field ApplyFontSettings fun()
---@field ApplyWindowOpacity fun(): nil
---@field GetModName fun(self: MCMRendering, modUUID: string): string|nil
---@field GetClientStateValue fun(settingId: unknown, modUUID: unknown): MCMSettingValue
---@field GetMCMWindowSizeConstraints fun(): [number, number]
---@field EnsureWindowIsWithinViewport fun(): boolean
---@field EnsureWindowFocused fun()
---@field CreateMainIMGUIWindow fun(self: MCMRendering): boolean
---@field NotifyMCMWindowReady fun()
---@field LoadMods fun(self: MCMRendering, mods: table<string, ModSettings>|nil)
---@field CreateModMenu fun(self: MCMRendering): nil
---@field ConvertModTablesToBlueprints fun(self: MCMRendering): nil
---@field CreateProfileManagementHeader fun(): nil
---@field HasPendingModPage fun(self: MCMRendering, modUUID: string|nil): boolean
---@field RunWhenModPageRendered fun(self: MCMRendering, modUUID: string, fn: fun()): nil
---@field EnsureModPageRendered fun(self: MCMRendering, modUUID: string|nil): boolean
---@field CreateMainTable fun(self: MCMRendering): nil
---@field RenderMenuPageContent fun(self: MCMRendering, modUUID: string)
---@field CreateModMenuSubTab fun(self: MCMRendering, modTabs: ExtuiTabBar|nil, blueprintTab: BlueprintTab, modSettings: table<string, any>, modUUID: string): nil
---@field CreateModMenuSection fun(self: MCMRendering, sectionIndex: number, modGroup: ExtuiTreeParent, section: BlueprintSection, modSettings: table<string, any>, modUUID: string): nil
---@field CreateModMenuSetting fun(self: MCMRendering, modGroup: ExtuiTreeParent, setting: BlueprintSetting, modSettings: table<string, any>, modUUID: string, compactCheckbox?: boolean): ExtuiGroup|nil
---@field SupportsAutoColumns fun(self: MCMRendering, grid: ResponsiveCheckboxTable): boolean
---@field GetAllKeybindings fun(): table<string, table>
---@field RegisterAndInitializeKeybindings fun(self: MCMRendering): nil
---@field CreateKeybindingsPage fun(): ExtuiGroup
MCMRendering = _Class:Create("MCMRendering", nil, {
    mods = {},
    UIReady = RX.ReplaySubject.Create(1),
    _pendingModPages = {},
    _renderedModPages = {},
    _pendingModTabs = {},
})

-- Coupled logic :gladge:
MCMClientState = MCMRendering:New()

---@type DualPaneController
DualPane = nil --[[@as DualPaneController]] -- will be assigned in CreateMainIMGUIWindow

---@type ExtuiWindow
MCM_WINDOW = nil --[[@as ExtuiWindow]] -- will be assigned in CreateMainIMGUIWindow

--- Updates a client-side setting value and refreshes its widget.
---@param settingId string
---@param value any
---@param modUUID string|nil
function MCMRendering.SetClientStateValue(settingId, value, modUUID)
    modUUID = modUUID or ModuleUUID
    if not modUUID or not settingId then return end
    ---@type ModSettings?
    local mod = MCMClientState.mods[modUUID]
    if not mod or not mod.settingsValues then return end

    MCMRendering.UpdateSettingValue(mod, settingId, value, modUUID)
end

--- Update the client-side and server-side value of one setting
---@param mod ModSettings The settings entry of the mod
---@param settingId string The ID of the setting
---@param value any The new value of the setting
---@param modUUID string The UUID of the mod
function MCMRendering.UpdateSettingValue(mod, settingId, value, modUUID)
    -- Update client values for the setting
    mod.settingsValues[settingId] = value
    local apiMod = MCMAPI.mods and MCMAPI.mods[modUUID]
    if apiMod and apiMod.settingsValues then apiMod.settingsValues[settingId] = value end

    local blueprint = MCMAPI:GetModBlueprint(modUUID)
    if not blueprint then return end

    -- Update the displayed value
    IMGUIAPI:UpdateSettingUIValue(settingId, value, modUUID)
end

--- Returns the configured MCM font size, or nil when the window does not exist.
---@return any
function MCMRendering.GetMCMFontSize()
    if not MCM_WINDOW then return end
    return MCMRendering.GetClientStateValue("font_size", ModuleUUID)
end

---@return string|nil
function MCMRendering.GetMCMFontName()
    local typeface = MCMRendering.GetClientStateValue("typeface", ModuleUUID)
    ---@cast typeface string|nil
    local fontSize = MCMRendering.GetClientStateValue("font_size", ModuleUUID)
    ---@cast fontSize string|number|nil
    local sizeAllMods = MCMRendering.GetClientStateValue("font_style_all_mods", ModuleUUID) ~= false
    return Font.ResolveMCMFontName(typeface, fontSize, sizeAllMods)
end

--- Applies the saved typeface to the built-in IMGUI fonts used by MCM and other mods, and the font size to MCM or to all of them
function MCMRendering.ApplyFontSettings()
    local typeface = MCMRendering.GetClientStateValue("typeface", ModuleUUID)
    ---@cast typeface string|nil
    local fontSize = MCMRendering.GetClientStateValue("font_size", ModuleUUID)
    ---@cast fontSize string|number|nil
    local sizeAllMods = MCMRendering.GetClientStateValue("font_style_all_mods", ModuleUUID) ~= false
    local globalTypeface = ""
    local globalFontSize = nil
    if sizeAllMods then
        globalTypeface = typeface or ""
        globalFontSize = fontSize
    end
    local success, errorMessage = Font.ApplyGlobalFont(globalTypeface, globalFontSize)
    if not success then
        MCMWarn(
            0,
            "Could not apply IMGUI font '%s' at size '%s': %s",
            tostring(typeface),
            tostring(fontSize),
            errorMessage
        )
    end

    local targetFont = Font.ResolveMCMFontName(typeface, fontSize, sizeAllMods)
    if targetFont == Font.CUSTOM_FONT_NAME and not Font.ApplyMCMFont(typeface, fontSize) then
        MCMWarn(0, "Could not apply MCM font '%s' at size '%s'", tostring(typeface), tostring(fontSize))
        return
    end

    IMGUIHelpers.SetFont(MCM_WINDOW, targetFont)
    ---@type DualPaneController|nil
    local dualPane = DualPane
    if dualPane and dualPane.rightPane then
        for _, detachedWindow in pairs(dualPane.rightPane.detachedWindows) do
            IMGUIHelpers.SetFont(detachedWindow, targetFont)
        end
    end
end

--- Applies the window opacity (base opacity) setting to the MCM window and its child panes.
---@return nil
function MCMRendering.ApplyWindowOpacity()
    if not MCM_WINDOW then return end

    local opacity = MCM.Get("window_opacity")
    ---@cast opacity number
    MCM_WINDOW:SetStyle("Alpha", opacity)
    DualPane:SetWindowOpacity(opacity)
end

--- Returns the name of the mod with the given UUID
--- @param modUUID string The UUID of the mod
--- @return string|nil The name of the mod, or nil if the mod is not found
function MCMRendering:GetModName(modUUID)
    if not modUUID then
        MCMWarn(1, "GetModName called without mod UUID")
        return nil
    end

    local mod = self.mods and self.mods[modUUID]
    local blueprint = mod and mod.blueprint

    if blueprint and type(blueprint.GetModName) == "function" then return blueprint:GetModName() end

    local modData = Ext.Mod.GetMod(modUUID)
    if modData and modData.Info and modData.Info.Name and modData.Info.Name ~= "" then
        MCMWarn(1, "GetModName fallback for mod '%s': using Ext.Mod metadata", modUUID)
        return modData.Info.Name
    end

    MCMWarn(1, "GetModName fallback for mod '%s': no name source available; using UUID", modUUID)
    return modUUID
end

--- Returns a client-side setting value.
---@param settingId unknown
---@param modUUID unknown
---@return MCMSettingValue
function MCMRendering.GetClientStateValue(settingId, modUUID)
    modUUID = modUUID or ModuleUUID
    if not modUUID or not settingId then return nil end

    ---@type ModSettings?
    local mod = MCMClientState.mods[modUUID]
    if not mod or not mod.settingsValues then return nil end

    return mod.settingsValues[settingId]
end

--- Returns the MCM window size constraints derived from the viewport.
---@return [number, number]
function MCMRendering.GetMCMWindowSizeConstraints()
    local viewportSize = Ext.IMGUI.GetViewportSize()
    return { viewportSize[1] / VIEWPORT_SIZE_DIVISOR, viewportSize[2] / VIEWPORT_SIZE_DIVISOR }
end

--- Ensures the MCM window is within the viewport bounds
--- @return boolean True if window was repositioned, false otherwise
function MCMRendering.EnsureWindowIsWithinViewport()
    if not MCM_WINDOW then return false end

    -- Define margin from screen edges
    local SCREEN_MARGIN = 30
    local DEFAULT_WINDOW_POSITION = { 10, 10 }

    ---@param vec2 number[]
    ---@return boolean
    local function checkVec2IsZero(vec2)
        return vec2[1] == 0 and vec2[2] == 0
    end

    local shouldRepositionWindow = MCMRendering.GetClientStateValue("reposition_window_if_out_of_bounds", ModuleUUID)
    if shouldRepositionWindow == nil then shouldRepositionWindow = true end

    if not shouldRepositionWindow then return false end

    -- Get viewport dimensions
    local viewportSize = Ext.IMGUI.GetViewportSize()

    local shouldReset = false

    -- Check if LastPosition exists and is outside the screen boundaries
    -- REVIEW: "note that window size is only calculated on draw, so you have to wait for 1 frame to get size after creating it"
    local pos = MCM_WINDOW.LastPosition
    local size = MCM_WINDOW.LastSize
    if pos and size and not checkVec2IsZero(pos) and not checkVec2IsZero(size) then
        if
            pos[1] + size[1] <= 0 + SCREEN_MARGIN -- Left edge
            or pos[1] >= viewportSize[1] - SCREEN_MARGIN -- Right edge
            or pos[2] + size[2] <= 0 + SCREEN_MARGIN -- Top edge
            or pos[2] >= viewportSize[2] - SCREEN_MARGIN
        then -- Bottom edge
            shouldReset = true
        end
    end

    -- Reset position if needed
    if shouldReset then
        MCM_WINDOW:SetPos(DEFAULT_WINDOW_POSITION)
        return true
    end

    return false
end

--- Ensure the MCM window is focused under the right conditions
function MCMRendering.EnsureWindowFocused()
    if not MCM_WINDOW then return end

    -- If not in controller mode, don't focus the window
    if MCMProxy.IsMainMenu() and not Gamepad.IsPlayerUsingGamepad() then
        return
    elseif not Gamepad.IsEntityControllerMode(_C()) then
        -- Note: this won't work in the main menu; entity is only available in game
        return
    end

    NotificationManager:CreateIMGUINotification({
        id = "mcm_gamepad_onboarding",
        severity = "info",
        title = VCString:ReplaceBrWithNewlines(Ext.Loca.GetTranslatedString("h0309afa0d6ad410380557d1d911b61f4dg98")),
        message = VCString:ReplaceBrWithNewlines(Ext.Loca.GetTranslatedString("hfd59a213843e4116a1d716a2a8840cd408dc")),
        options = {
            displayOnceOnly = true,
            -- dontShowAgainButtonCountdownInSec = 5,
            dontShowAgainButton = false,
            duration = ONBOARDING_NOTIFICATION_DURATION_SECONDS,
        },
        modUUID = ModuleUUID,
    })
    MCM_WINDOW:SetFocus()
end

--- Create the main IMGUI window for MCM
---@return boolean
function MCMRendering:CreateMainIMGUIWindow()
    if not Ext.IMGUI then
        MCMWarn(0, "IMGUI is not available, skipping MCM window creation.")
        return false
    end

    if self.welcomeText then
        MCMDebug(2, "Welcome text already exists, skipping...")
        return true
    end

    local modMenuTitle = Ext.Loca.GetTranslatedString("hae2bbc06g288dg43dagb3a5g967fa625c769")
    if modMenuTitle == nil or modMenuTitle == "" then modMenuTitle = "Mod Configuration Menu" end

    local modVersion = MCMUtils.FormatModVersion(ModuleUUID)
    ---@type ExtuiWindow
    MCM_WINDOW = Ext.IMGUI.NewWindow(modMenuTitle .. " " .. modVersion)
    MCM_WINDOW.Scaling = "Scaled"
    IMGUIHelpers.SetFont(MCM_WINDOW, MCMRendering.GetMCMFontName())

    MCM_WINDOW.AlwaysAutoResize = false

    IMGUIHelpers:ApplyDefaultStylesToIMGUIElement(MCM_WINDOW)

    ---@type number, number
    local minWidth, minHeight = table.unpack(MCMRendering.GetMCMWindowSizeConstraints())
    MCM_WINDOW:SetStyle("WindowMinSize", minWidth, minHeight)
    MCM_WINDOW.IDContext = "MCM_WINDOW"

    local shouldOpenOnStart = OpenOnStartHelper.ShouldOpenOnStart()

    MCM_WINDOW.NoFocusOnAppearing = true

    MCMRendering.EnsureWindowIsWithinViewport()

    MCM_WINDOW.Visible = shouldOpenOnStart
    MCM_WINDOW.Open = shouldOpenOnStart
    ---@type MCMRenderingWindowTreeParent
    local windowTreeParent = MCM_WINDOW --[[@as MCMRenderingWindowTreeParent]]
    windowTreeParent.OnClose = function()
        ModEventManager:Emit(EventChannels.MCM_WINDOW_CLOSED, {}, true)
    end

    MCM_WINDOW.AlwaysAutoResize = false
    MCM_WINDOW.Closeable = true
    MCM_WINDOW.NoScrollbar = true
    MCM_WINDOW.NoScrollWithMouse = true
    MCM_WINDOW:SetScroll({ 0, 0 })

    if table.isEmpty(self.mods) then
        self.welcomeText = MCM_WINDOW:AddText(
            VCString:ReplaceBrWithNewlines(Ext.Loca.GetTranslatedString("h81a4a9991875424984b876d017675879c959"))
        )
        self.welcomeText.TextWrapPos = 0
    end

    MainMenu.CreateMainMenu()

    DualPane = DualPaneController:InitWithWindow(MCM_WINDOW)

    return true
end

function MCMRendering.NotifyMCMWindowReady()
    ModEventManager:Emit(EventChannels.MCM_WINDOW_READY, {})
end

--- Loads mods and (re)creates the MCM window and menu.
---@param mods table<string, ModSettings>|nil
function MCMRendering:LoadMods(mods)
    self.mods = mods or {}
    self:ConvertModTablesToBlueprints()
    self:RegisterAndInitializeKeybindings()
    -- Apply before the window guard below, so other mods get the font even when MCM is never opened
    MCMRendering.ApplyFontSettings()

    -- if MCM_WINDOW then MCM_WINDOW:Destroy() end
    local createdWindow = self:CreateMainIMGUIWindow()
    if not createdWindow then return end
    MCMRendering.ApplyWindowOpacity()
    self:CreateModMenu()
    MCMRendering.NotifyMCMWindowReady()
end

--- Create the main MCM menu, which contains a tree view for each mod that has MCM settings
---@return nil
function MCMRendering:CreateModMenu()
    -- if not self:ShouldPopulateMenu() then
    --     return
    -- end

    MCMRendering.CreateProfileManagementHeader()
    MCMRendering.CreateKeybindingsPage()
    self:CreateMainTable()

    StateRestorationManager:InitializeServices()
    MCMClientState.UIReady:OnNext(true)
end

--- Convert the mod configs to use the Blueprint class
---@return nil
function MCMRendering:ConvertModTablesToBlueprints()
    for modUUID, config in pairs(self.mods) do
        if type(config) ~= "table" then
            MCMWarn(1, "Skipping blueprint conversion for mod '%s': mod config is not a table", modUUID)
        elseif type(config.blueprint) ~= "table" then
            MCMWarn(1, "Skipping blueprint conversion for mod '%s': blueprint is missing or invalid", modUUID)
        elseif getmetatable(config.blueprint) ~= Blueprint then
            config.blueprint = Blueprint:New(config.blueprint --[[@as table]])
        end
    end
end

--- Create profile management header
---@return nil
function MCMRendering.CreateProfileManagementHeader()
    if MCMProxy:IsMainMenu() or Ext.Net.IsHost() then
        UIProfileManager.CreateProfileContent()
        MCM_WINDOW:AddDummy(0, PROFILE_HEADER_BOTTOM_SPACING)
    end
end

--- Returns whether a mod's right-pane page is queued for deferred rendering.
---@param modUUID string|nil
---@return boolean
function MCMRendering:HasPendingModPage(modUUID)
    return modUUID ~= nil and self._pendingModPages ~= nil and self._pendingModPages[modUUID] == true
end

--- Queues a callback to run once modUUID's deferred page is rendered, or runs it immediately if already rendered.
---@param modUUID string
---@param fn fun()
---@return nil
function MCMRendering:RunWhenModPageRendered(modUUID, fn)
    if self:HasPendingModPage(modUUID) then
        self._pendingModTabs = self._pendingModTabs or {}
        self._pendingModTabs[modUUID] = self._pendingModTabs[modUUID] or {}
        self._pendingModTabs[modUUID][#self._pendingModTabs[modUUID] + 1] = fn
        return
    end
    fn()
end

--- Hides a newly rendered deferred page if another mod is active, restores currentMod, and flushes queued custom tabs.
---@param rendering MCMRendering
---@param modUUID string
---@param rightPane RightPane|nil
---@param prevCurrentMod RightPaneCurrentMod|nil
local function finalizeDeferredModPage(rendering, modUUID, rightPane, prevCurrentMod)
    if rightPane and rightPane.contentGroups then
        local group = rightPane.contentGroups[modUUID]
        if prevCurrentMod and prevCurrentMod.modUUID and prevCurrentMod.modUUID ~= modUUID then
            -- CreateModGroup overwrites rightPane.currentMod; restore the previously active page.
            rightPane.currentMod = prevCurrentMod
            if group and not rightPane.detachedWindows[modUUID] then group.Visible = false end
        end
    end

    local pendingTabs = rendering._pendingModTabs
    local queuedTabs = pendingTabs and pendingTabs[modUUID]
    if not queuedTabs then return end

    pendingTabs[modUUID] = nil
    for _, tabFn in ipairs(queuedTabs) do
        tabFn()
    end
end

--- Ensures a mod's right-pane page is rendered, building it on demand if it was deferred.
---@param modUUID string|nil
---@return boolean rendered Whether the page was rendered by this call
function MCMRendering:EnsureModPageRendered(modUUID)
    if not modUUID or not self._pendingModPages or not self._pendingModPages[modUUID] then return false end

    self._pendingModPages[modUUID] = nil
    self._renderedModPages = self._renderedModPages or {}
    if self._renderedModPages[modUUID] then return false end
    self._renderedModPages[modUUID] = true

    if not self.mods or not self.mods[modUUID] then return false end

    local dualPane = DualPane --[[@as DualPaneController|nil]]
    local rightPane = dualPane and dualPane.rightPane
    local prevCurrentMod = rightPane and rightPane.currentMod

    -- Expects an error while rendering one mod's page; the traceback is logged and other mods still render.
    local success, err = xpcall(function()
        self.mods[modUUID].widgets = {}
        self:RenderMenuPageContent(modUUID)
    end, debug.traceback)
    if not success then MCMWarn(0, "Error processing mod %s: %s", modUUID, err) end

    finalizeDeferredModPage(self, modUUID, rightPane, prevCurrentMod)
    return true
end

--- Returns the set of up to 2 mod UUIDs to render eagerly: MCM itself and the restored last-used page.
---@param createdUUIDs table<string, boolean>
---@return table<string, boolean>
local function resolveEagerModUUIDs(createdUUIDs)
    ---@type table<string, boolean>
    local eager = {}
    if createdUUIDs[ModuleUUID] then eager[ModuleUUID] = true end

    if MCMAPI:GetSettingValue("restore_last_page", ModuleUUID) == true then
        local cfg = Config:getCfg()
        ---@type string|nil
        local lastPage = cfg and cfg.lastUsedPage
        if type(lastPage) == "string" and lastPage ~= "" and createdUUIDs[lastPage] then eager[lastPage] = true end
    end

    return eager
end

--- Create the mod list entries and eagerly render at most 2 mod pages (MCM + last restored page).
--- All other pages stay pending and render on first access via EnsureModPageRendered.
---@return nil
function MCMRendering:CreateMainTable()
    DualPane.leftPane:AddMenuSeparator(Ext.Loca.GetTranslatedString("h47d091e82e1a475b86bbe31555121a22eca7"))
    local createdUUIDs = DualPane.leftPane:RebuildModEntries(self.mods)

    self._pendingModPages = {}
    self._renderedModPages = {}
    for modUUID in pairs(self._pendingModTabs) do
        if not createdUUIDs[modUUID] then self._pendingModTabs[modUUID] = nil end
    end

    local eagerUUIDs = resolveEagerModUUIDs(createdUUIDs)
    for modUUID in pairs(createdUUIDs) do
        self._pendingModPages[modUUID] = true
    end

    for modUUID in pairs(eagerUUIDs) do
        self:EnsureModPageRendered(modUUID)
    end

    local dualPane = DualPane --[[@as DualPaneController|nil]]
    if dualPane then dualPane:SetVisibleFrame(ModuleUUID, false) end
end

--- Add a spacing dummy that is hidden when its visibility condition fails
---@param parent ExtuiTreeParent
---@param modUUID string The UUID of the mod
---@param visibleIf string|VisibleIfConditionGroup|nil Visibility condition, or "" when none
---@param height integer
---@return ExtuiStyledRenderable
local function addConditionalSpacingDummy(parent, modUUID, visibleIf, height)
    local dummy = parent:AddDummy(0, height)
    if type(visibleIf) == "table" and visibleIf.Conditions then
        VisibilityManager.registerCondition(modUUID, dummy, visibleIf)
    end
    return dummy
end

---@param self MCMRendering
---@param parent ExtuiTreeParent
---@param settings BlueprintSetting[]
---@param modSettings table<string, any>
---@param modUUID string
local function renderVerticalSettings(self, parent, settings, modSettings, modUUID)
    -- Gather setting groups to add dummy separators (which makes them go away if visibility conditions are not met)
    ---@type { group: ExtuiGroup, visibleIf: VisibleIfDefinition|string }[]
    local settingGroups = {}
    for _, setting in ipairs(settings) do
        local group = self:CreateModMenuSetting(parent, setting, modSettings, modUUID)
        if group then
            table.insert(settingGroups, {
                group = group,
                visibleIf = setting:GetVisibleIf(),
            })
        end
    end
    for i, settingGroup in ipairs(settingGroups) do
        if i < #settingGroups then
            addConditionalSpacingDummy(settingGroup.group, modUUID, settingGroup.visibleIf, SETTING_GROUP_SPACING)
        end
    end
end

--- Renders one mod's page content into its right-pane group.
---@param modUUID string
function MCMRendering:RenderMenuPageContent(modUUID)
    local modInfo = assert(Ext.Mod.GetMod(modUUID)).Info
    ---@type Blueprint
    local modBlueprint = self.mods[modUUID].blueprint
    ---@type table<string, any>
    local modSettings = self.mods[modUUID].settingsValues
    local blueprintTabs = modBlueprint:GetTabs() or {}
    local hasBlueprintTabs = #blueprintTabs > 0
    ---@type ExtuiGroup|nil
    local uiGroupMod = DualPane.rightPane:GetModGroup(modUUID)
    if not uiGroupMod then
        uiGroupMod = DualPane.rightPane:CreateModGroup(
            modUUID,
            modBlueprint:GetModName(),
            modBlueprint:GetModDescription(),
            hasBlueprintTabs
        )
    end

    -- Footer-like text with mod information
    local function createModTabFooter()
        uiGroupMod:AddSeparator()
        uiGroupMod.IDContext = modUUID .. "_FOOTER"
        local modAuthor = modInfo.Author
        local modVersion = table.concat(modInfo.ModVersion, ".")
        -- local modDescription = modInfo.Description
        -- local modName = modInfo.Name

        local infoText =
            VCString:InterpolateLocalizedMessage("h4c3c735aad0f47c8b13ffee7cc7fcc660338", modAuthor, modVersion)
        local modInfoText = uiGroupMod:AddText(infoText)
        modInfoText.TextWrapPos = 0
        modInfoText:SetColor("Text", Color.NormalizedRGBA(table.unpack(FOOTER_TEXT_COLOR)))
        modInfoText.IDContext = modUUID .. "_FOOTER"
    end

    if hasBlueprintTabs then
        -- Iterate over each tab in the mod blueprint to create a subtab for each
        for _, tabInfo in ipairs(blueprintTabs) do
            self:CreateModMenuSubTab(DualPane.rightPane:GetModTabBar(modUUID), tabInfo, modSettings, modUUID)
        end
    else
        -- Render root settings directly when blueprint has no tabs
        local rootSettings = modBlueprint:GetSettings() or {}
        renderVerticalSettings(self, uiGroupMod, rootSettings, modSettings, modUUID)
    end

    createModTabFooter()
end

--- Create a new tab for a mod in the MCM
---@param modTabs ExtuiTabBar|nil The main tab for the mod
---@param blueprintTab BlueprintTab The tab to create a tab for
---@param modSettings table<string, any> The settings for the mod
---@param modUUID string The UUID of the mod
---@return nil
function MCMRendering:CreateModMenuSubTab(modTabs, blueprintTab, modSettings, modUUID)
    if not modTabs then
        MCMError(0, "No tab bar found for mod %s", modUUID)
        return
    end
    local tabName = blueprintTab:GetLocaName() or blueprintTab:GetTabName()
    local tabDescription = blueprintTab:GetTabDescription()
    local imguiTab = modTabs:AddTabItem(tabName)
    imguiTab.IDContext = DualPaneController:GenerateTabId(modUUID, blueprintTab:GetTabName())
    imguiTab.UserData = {
        tabId = blueprintTab:GetId(),
        tabName = blueprintTab:GetTabName(),
    }

    if tabDescription and tabDescription ~= "" then
        imguiTab:AddText(VCString:ReplaceBrWithNewlines(tabDescription))
        imguiTab.TextWrapPos = 0
    end

    imguiTab.OnActivate = function()
        MCMDebug(TAB_ACTIVATION_DEBUG_LEVEL, "Activating tab %s", tabName)
        ModEventManager:Emit(EventChannels.MCM_MOD_SUBTAB_ACTIVATED, {
            modUUID = modUUID,
            tabName = tabName,
        }, true)
    end

    ---@type VisibleIfConditionGroup|string|nil
    local blueprintVisibleIf = blueprintTab:GetVisibleIf()
    if blueprintVisibleIf then VisibilityManager.registerCondition(modUUID, imguiTab, blueprintVisibleIf) end

    if modUUID == ModuleUUID and blueprintTab:GetId() == "sidebar" then
        ModListSettings:New(imguiTab, DualPane.leftPane)
    end

    local tabSections = blueprintTab:GetSections()
    local tabSettings = blueprintTab:GetSettings()
    if #tabSections > 0 then
        for sectionIndex, section in ipairs(blueprintTab:GetSections()) do
            self:CreateModMenuSection(sectionIndex, imguiTab, section, modSettings, modUUID)
        end
    elseif #tabSettings > 0 then
        renderVerticalSettings(self, imguiTab, tabSettings, modSettings, modUUID)
    end
end

--- Check whether the installed Script Extender exposes responsive auto-column tables.
---@param grid ResponsiveCheckboxTable
---@return boolean
function MCMRendering:SupportsAutoColumns(grid)
    local typeInfo = Ext.Types.TypeOf(grid)
    local members = typeInfo and typeInfo.Members
    return members ~= nil and members.MinAutoColumnWidth ~= nil
end

---@param parent ExtuiTreeParent
---@param id string
---@param columns integer
---@return ResponsiveCheckboxTable grid
---@return boolean autoColumns
local function createCheckboxGrid(parent, id, columns)
    local grid = parent:AddTable(id, columns)
    ---@cast grid ResponsiveCheckboxTable
    -- Older ExtUI builds omit MinAutoColumnWidth; inspect the table type instead of reading the property directly, because reading a missing ExtUI property raises an error.
    if MCMRendering:SupportsAutoColumns(grid) then
        grid.MinAutoColumnWidth = CHECKBOX_GRID_MIN_COLUMN_WIDTH
        grid.SizingStretchSame = true
        grid.NoSavedSettings = true
        return grid, true
    end
    for _ = 1, columns do
        grid:AddColumn("", "WidthStretch")
    end
    return grid, false
end

--- Create a new section for a mod in the MCM
---@param sectionIndex number The index of the section
---@param modGroup ExtuiTreeParent The IMGUI group for the mod
---@param section BlueprintSection The section to create a tab for
---@param modSettings table<string, any> The settings for the mod
---@param modUUID string The UUID of the mod
---@return nil
function MCMRendering:CreateModMenuSection(sectionIndex, modGroup, section, modSettings, modUUID)
    if sectionIndex > 1 then addConditionalSpacingDummy(modGroup, modUUID, section:GetVisibleIf(), SECTION_SPACING) end

    local sectionName = section:GetLocaName()
    ---@cast sectionName string
    local sectionId = section:GetId()
    local sectionDescription = section:GetDescription()
    local sectionOptions = section:GetOptions() --[[@as table<string, any>]]
    local sectionGroup = modGroup:AddGroup(sectionId)
    sectionGroup.IDContext = modUUID .. "_" .. sectionId .. "_Group"

    ---@type VisibleIfConditionGroup|string|nil
    local sectionVisibleIf = section:GetVisibleIf()
    if sectionVisibleIf and type(sectionVisibleIf) == "table" and sectionVisibleIf.Conditions then
        VisibilityManager.registerCondition(modUUID, sectionGroup, sectionVisibleIf)
    end

    ---@type ExtuiTreeParent
    local sectionContentElement = sectionGroup
    if sectionOptions.IsCollapsible then
        local sectionCollapsingHeader = sectionGroup:AddCollapsingHeader(sectionName)
        sectionContentElement = sectionCollapsingHeader
    else
        local sectionHeader = sectionContentElement:AddSeparatorText(sectionName)
        sectionHeader.IDContext = modUUID .. "_" .. sectionName
        sectionHeader:SetColor("Text", Color.NormalizedRGBA(table.unpack(SECTION_HEADER_TEXT_COLOR)))
        sectionHeader:SetColor("Separator", Color.NormalizedRGBA(table.unpack(SECTION_HEADER_SEPARATOR_COLOR)))
    end

    if sectionDescription and sectionDescription ~= "" then
        local sectionDescriptionText = VCString:ReplaceBrWithNewlines(sectionDescription)

        local addedDescription = sectionContentElement:AddText(sectionDescriptionText)
        addedDescription.TextWrapPos = 0
        addedDescription.IDContext = sectionGroup.IDContext .. "_Description_"
        addedDescription:SetColor("Text", Color.NormalizedRGBA(table.unpack(SECTION_DESCRIPTION_TEXT_COLOR)))
        sectionContentElement:AddDummy(0, 2)
    end

    local settings = section:GetSettings()
    local checkboxColumns = sectionOptions.CheckboxColumns
    if (checkboxColumns == 2 or checkboxColumns == MAX_CHECKBOX_COLUMNS) and #settings >= 2 then
        local columns = math.min(checkboxColumns, #settings)
        local grid, autoColumns =
            createCheckboxGrid(sectionContentElement, sectionGroup.IDContext .. "_CheckboxGrid", columns)
        local row = grid:AddRow()
        for index, setting in ipairs(settings) do
            -- Auto columns wrap via TableNextColumn; older builds need explicit rows.
            -- Both use the same reset cell so a wrapped label cannot push Reset past the edge.
            if not autoColumns and index > 1 and (index - 1) % columns == 0 then row = grid:AddRow() end
            self:CreateModMenuSetting(row:AddCell(), setting, modSettings, modUUID, true)
        end
        return
    end

    renderVerticalSettings(self, sectionContentElement, settings, modSettings, modUUID)
end

--- Create a new setting for a mod in the MCM
---@param modGroup ExtuiTreeParent The IMGUI group for the mod
---@param setting BlueprintSetting The setting to create a widget for
---@param modSettings table<string, any> The settings for the mod
---@param modUUID string The UUID of the mod
---@param compactCheckbox? boolean Use a stable inline reset slot inside the grid.
---@return ExtuiGroup|nil
function MCMRendering:CreateModMenuSetting(modGroup, setting, modSettings, modUUID, compactCheckbox)
    if setting:GetType() == "keybinding_v2" then return nil end

    local settingValue = modSettings[setting:GetId()]
    local createWidget = InputWidgetFactory[setting:GetType()]
    if not createWidget then
        local modInfo = assert(Ext.Mod.GetMod(modUUID)).Info
        MCMWarn(
            0,
            "No compatible widget found for setting type '%s'. Please contact %s about this issue (mod %s).",
            setting:GetType(),
            modInfo.Author,
            modInfo.Name
        )
        return nil
    else
        local widgetGroup = modGroup:AddGroup(setting:GetId())
        widgetGroup.IDContext = modUUID .. "_" .. setting:GetId() .. "_Group"

        local widget = createWidget(widgetGroup, setting, settingValue, modUUID, compactCheckbox)
        ---@type VisibleIfConditionGroup|string|nil
        local settingVisibleIf = setting:GetVisibleIf()
        if settingVisibleIf then VisibilityManager.registerCondition(modUUID, widgetGroup, settingVisibleIf) end
        self.mods[modUUID].widgets[setting:GetId()] = widget
        return widgetGroup
    end
end

--- Gets all keybinding settings from loaded mods
---@return table<string, table> A table of keybinding settings organized by mod UUID
function MCMRendering.GetAllKeybindings()
    return KeybindingsUI.GetAllKeybindings()
end

--- Registers mod keybindings and initializes the input dispatcher independently of UI rendering.
---@return nil
function MCMRendering:RegisterAndInitializeKeybindings()
    -- Load and register keybindings
    local allModKeybindings = self.GetAllKeybindings()
    if #allModKeybindings == 0 then MCMDebug(1, "No keybinding settings found for any mod.") end

    -- Register the keybindings in the centralized registry
    KeybindingsRegistry.RegisterModKeybindings(allModKeybindings)

    -- Initialize our reactive input dispatcher.
    if not InputCallbackManager._initialized then
        InputCallbackManager.Initialize()

        -- Notify that keybindings have been loaded
        -- Technically, mods should not worry about this, but we'll emit an event here for them.
        ModEventManager:Emit(EventChannels.MCM_KEYBINDINGS_LOADED, {})

        -- Tell the dispatcher that keybindings have been loaded so it may process any pending callbacks.
        if InputCallbackManager.KeybindingsLoadedSubject then
            InputCallbackManager.KeybindingsLoadedSubject:OnNext(true)
        end

        MCMProxy:RegisterMCMKeybindings()
    end
end

--- Creates the keybindings page in the MCM UI (deferred unless Hotkeys is the restored last-used page)
---@return ExtuiGroup The created hotkeys group
function MCMRendering.CreateKeybindingsPage()
    ---@type ExtuiGroup
    local hotkeysGroup
    local shouldDefer = true
    if MCMAPI:GetSettingValue("restore_last_page", ModuleUUID) == true then
        if Config:getCfg().lastUsedPage == ClientGlobals.MCM_HOTKEYS then shouldDefer = false end
    end
    -- KeybindingsRegistry:GetSubject() replays synchronously into FilterActions()/RefreshUI().
    local success, err = xpcall(function()
        local dualPane = DualPane
        ---@cast dualPane DualPaneController
        hotkeysGroup = KeybindingsUI.CreateKeybindingsPage(dualPane, shouldDefer)
    end, debug.traceback)
    if not success then MCMError(0, "Failed to render keybindings page: %s", err) end

    return hotkeysGroup
end
