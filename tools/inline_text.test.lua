-- Offline only. Exercise the real widget constructors without changing the game's font atlas.
local function newText(_, label)
	return {
		Label = label,
		SetStyle = function(self, key, x, y)
			self[key] = { x, y }
		end,
		SetColor = function(self, key, color)
			self[key] = color
		end,
	}
end
local parent = { AddText = newText, AddCheckbox = newText, AddSeparatorText = newText }

D.describe("MCM typography", function()
	local loads
	D.beforeEach(function()
		Ext.Require("Client/Helpers/IMGUI/Font.lua")
		Ext.Utils.GetGlobalSwitches = function()
			return { Language = "English" }
		end
		collectgarbage("collect")
		loads = {}
		Ext.IMGUI = {
			LoadFont = function(name, path, size)
				loads[#loads + 1] = { name = name, path = path, size = size }
				return true
			end,
		}
	end)

	D.test("joins only nonempty spans and loads just the requested faces", function()
		Font.ApplySettings("Inter-Regular", 28, false)
		loads = {}
		D.expect(#loads).toBe(0)
		local row = IMGUIHelpers.AddInlineText(parent, {
			{ text = "", style = "italic" },
			{ text = "Use " },
			{ text = "A", style = "bold" },
			{ text = "B", style = "bold" },
			{ text = ".", style = "italic" },
		})
		D.expect(#row).toBe(4)
		D.expect(row[1].SameLine).toBeNil()
		D.expect(row[1].Font).toBeNil()
		D.expect(row[2].SameLine).toBe(true)
		D.expect(row[2].ItemSpacing).toEqual({ 0, UIStyle.Styles.ItemSpacing })
		D.expect(row[2].Font).toBe(row[3].Font)
		D.expect(#loads).toBe(2)
		D.expect(loads[1].path).toBe("Mods/BG3MCM/Assets/Fonts/Inter/Inter-Bold.ttf")
		D.expect(loads[2].path).toBe("Mods/BG3MCM/Assets/Fonts/Inter/Inter-Italic.ttf")
		D.expect(loads[2].size).toBe(28)
		D.expect(row[4].Font).toBe(loads[2].name)
	end)

	D.test("uses semibold Inter settings and regular for families without semibold", function()
		Font.ApplySettings("Inter-Regular", 36, false)
		loads = {}
		local title = IMGUIWidget.CreateTitle(parent, "Volume")
		local heading = IMGUIHelpers.AddSectionHeading(parent, "Audio")
		D.expect(loads[1].path).toBe("Mods/BG3MCM/Assets/Fonts/Inter/Inter-SemiBold.ttf")
		D.expect(loads[2].path).toBe("Mods/BG3MCM/Assets/Fonts/Inter/Inter-Bold.ttf")
		D.expect(title.Font).toBe(loads[1].name)
		D.expect(heading.Font).toBe(loads[2].name)
		Font.ApplySettings("OpenDyslexic", 36, false)
		D.expect(#loads).toBe(4)
		D.expect(heading.Font).toBe(loads[4].name)
		D.expect(title.Font).toBe("")
	end)

	D.test("keeps each tooltip bound on its own line and formats the values", function()
		Font.ApplySettings("Inter-Regular", 32, false)
		loads = {}
		local tooltip = {
			Children = {},
			SetColor = function() end,
			SetStyle = function() end,
			RemoveAllChildren = function() end,
			AddSeparator = newText,
			AddText = function(self, label)
				local text = newText(self, label)
				table.insert(self.Children, text)
				return text
			end,
		}
		local previousLoca, previousEmpty = Ext.Loca, table.isEmpty
		Ext.Loca = {
			GetTranslatedString = function(handle)
				if handle == "h3914d63b7ccb425f950cea47eca955ad9788" then
					return "Max [2].<br>Min [1]."
				end
				return "Hint"
			end,
		}
		table.isEmpty = function(t)
			return next(t) == nil
		end
		IMGUIHelpers.AddTooltipWithRange({
			Tooltip = function()
				return tooltip
			end,
		}, {
			GetTooltip = function()
				return "Range"
			end,
			GetId = function()
				return "volume"
			end,
			GetModUUID = function()
				return ModuleUUID
			end,
			GetOptions = function()
				return { Min = -2.25, Max = 10 }
			end,
		}, "%.2f")
		Ext.Loca, table.isEmpty = previousLoca, previousEmpty
		local items = tooltip.Children
		D.expect(items[3].Label).toBe("10.00")
		D.expect(items[3].Font).toBe(loads[1].name)
		D.expect(items[5].SameLine).toBeNil()
		D.expect(items[6].Label).toBe("-2.25")
		D.expect(items[6].SameLine).toBe(true)
		D.expect(items[8].Font).toBe(loads[2].name)
	end)

	D.test("restyles existing titles, checkbox labels and hints without losing interactions", function()
		Font.ApplySettings("Inter-Regular", 31, false)
		loads = {}
		local title = IMGUIWidget.CreateTitle(parent, "Title")
		local checkbox = CheckboxIMGUIWidget:new(parent, {
			GetLocaName = function()
				return "Check"
			end,
			GetOptions = function()
				return {}
			end,
		}, false, "uuid")
		local label = checkbox.UserData.LabelWidget
		local hint = parent:AddText("Hint")
		IMGUIHelpers.StyleLabel(hint, "Hint")
		D.expect(label.Font).toBe(title.Font)
		D.expect(label.SameLine).toBe(true)
		D.expect(type(label.OnClick)).toBe("function")
		Font.ApplySettings("", 51, false)
		D.expect(label.Font).toBe(title.Font)
		D.expect(title.Font).toBe("MCM__semibold_51")
		D.expect(hint.Font).toBe("MCM__italic_51")
		D.expect(#loads).toBe(5)
		Font.ApplySettings("Inter-Regular", 31, false)
		D.expect(#loads).toBe(5)
	end)

	D.test("uses the native Quadraat faces and scales headings above the slider maximum", function()
		Font.ApplySettings("", 64, false)
		D.expect(loads[1].path).toBe("")
		loads = {}
		local page = parent:AddSeparatorText("Page")
		IMGUIHelpers.StyleLabel(page, "PageTitle")
		IMGUIWidget.CreateTitle(parent, "Setting")
		IMGUIHelpers.StyleLabel(parent:AddText("Hint"), "Hint")
		local prefix = "Public/Game/GUI/Assets/Fonts/QuadraatOffcPro/QuadraatOffcPro-"
		D.expect(loads[1].path).toBe(prefix .. "Bold.ttf")
		D.expect(loads[1].size).toBe(72)
		D.expect(loads[2].path).toBe(prefix .. "Demibold.ttf")
		D.expect(loads[3].path).toBe(prefix .. "Italic.ttf")
	end)

	D.test("keeps CJK native for saved custom families, including global slots", function()
		for _, language in ipairs({ "Chinese", "ChineseTraditional", "Japanese", "Korean" }) do
			Ext.Utils.GetGlobalSwitches = function()
				return { Language = language }
			end
			D.expect(Font.IsCJK()).toBe(true)
			Font.ApplySettings("Inter-Regular", 39, true)
			IMGUIHelpers.StyleLabel(parent:AddText("Title"), "PageTitle")
			IMGUIHelpers.AddSectionHeading(parent, "Section")
			D.expect(IMGUIWidget.CreateTitle(parent, "Label").Font).toBe("")
			IMGUIHelpers.StyleLabel(parent:AddText("Hint"), "Hint")
			Font.ApplySettings("OpenDyslexic", 39, true)
			D.expect(#loads).toBe(9)
			D.expect(loads[8].size).toBe(47)
			D.expect(loads[9].size).toBe(43)
			for _, load in ipairs(loads) do
				D.expect(load.path).toBe("")
			end
		end
	end)

	D.test("restores global defaults and reuses private regular faces", function()
		Font.ApplySettings("Inter-Regular", 16, true)
		Font.ApplySettings("Inter-Regular", 16, false)
		D.expect(#loads).toBe(13)
		local defaults = { Tiny = 24, Small = 28, Medium = 32, Default = 36, Large = 40, Big = 44 }
		for i = 8, 13 do
			D.expect(loads[i].path).toBe("")
			D.expect(loads[i].size).toBe(defaults[loads[i].name])
		end
		Font.ApplySettings("Inter-Regular", 16, false)
		D.expect(#loads).toBe(13)
	end)

	D.test("restores shared fonts after a Lua reset or a failed rollback", function()
		Font.ApplySettings("Inter-Regular", 42, true)
		Ext.Require("Client/Helpers/IMGUI/Font.lua")
		loads = {}
		Font.ApplySettings("Inter-Regular", 42, false)
		D.expect(#loads).toBe(7)
		for i = 2, 7 do
			D.expect(loads[i].path).toBe("")
		end
		local load = Ext.IMGUI.LoadFont
		Ext.IMGUI.LoadFont = function()
			return false
		end
		D.expect(Font.ApplySettings("Inter-Regular", 42, true)).toBe(false)
		Ext.IMGUI.LoadFont = load
		loads = {}
		D.expect(Font.ApplySettings("Inter-Regular", 42, false)).toBe(true)
		D.expect(#loads).toBe(6)
	end)

	D.test("warns once for a missing face and repairs existing labels on retry", function()
		Font.ApplySettings("", 34, false)
		local load, warn = Ext.IMGUI.LoadFont, MCMWarn
		local warnings = 0
		MCMWarn = function()
			warnings = warnings + 1
		end
		Ext.IMGUI.LoadFont = function()
			return false
		end
		local a = IMGUIWidget.CreateTitle(parent, "A")
		local b = IMGUIWidget.CreateTitle(parent, "B")
		Ext.IMGUI.LoadFont, MCMWarn = load, warn
		D.expect(warnings).toBe(1)
		D.expect(a.Font).toBe("")
		Font.ApplySettings("", 34, false)
		D.expect(a.Font).toBe("MCM__semibold_34")
		D.expect(b.Font).toBe(a.Font)
	end)

	D.test("continues refreshing after a widget rejects a font write", function()
		Font.ApplySettings("", 32, false)
		local stale = IMGUIWidget.CreateTitle(parent, "Closed")
		stale.Font = nil
		setmetatable(stale, {
			__newindex = function()
				error("destroyed")
			end,
		})
		local live = IMGUIWidget.CreateTitle(parent, "Open")
		D.expect(Font.ApplySettings("", 37, false)).toBe(true)
		D.expect(live.Font).toBe("MCM__semibold_37")
	end)

	D.test("keeps the previous font after a partial global load failure", function()
		Font.ApplySettings("", 36, true)
		local previous = Font.WindowName
		local calls = 0
		Ext.IMGUI.LoadFont = function(name, path, size)
			calls = calls + 1
			if calls > 3 then
				D.expect(path).toBe("")
				D.expect(size).toBe(36)
			end
			return calls ~= 3
		end
		D.expect(Font.ApplySettings("Inter-Regular", 42, true)).toBe(false)
		D.expect(calls).toBe(9)
		D.expect(Font.WindowName).toBe(previous)
	end)
end)
