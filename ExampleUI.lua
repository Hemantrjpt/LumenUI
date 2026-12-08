--[[
	Lumen UI - example
	Load the library however you host it:

		local Lumen = loadstring(readfile("LumenUI.lua"))()
		-- or: loadstring(game:HttpGet("https://raw.githubusercontent.com/Hemantrjpt/LumenUI/refs/heads/main/LumenUI.lua"))()
]]

local Lumen = loadstring(game:HttpGet("https://raw.githubusercontent.com/Hemantrjpt/LumenUI/refs/heads/main/LumenUI.lua"))()

local Window = Lumen:CreateWindow({
	Title = "Example UI",
	Subtitle = "v1.0",
	Icon = "zap", -- any Lucide name, rbxassetid://..., or number
	Size = UDim2.fromOffset(780, 530),
	ToggleKey = Enum.KeyCode.RightShift,
	ConfigFolder = "ExampleUI", -- configs live in <workspace>/ExampleUI/configs
	AutoSave = true,
	ConfirmClose = true, -- ask before the X button unloads the UI (default)

	-- Round floating logo that appears while the window is hidden (on by default for phones/tablets).
	-- Tap it to reopen the UI, drag it to move it. Put your own asset id in Image.
	FloatingButton = {
		Enabled = true, -- set false to disable; leave out to enable on touch devices only
		Image = nil, -- e.g. "rbxassetid://1234567890" or 1234567890 (falls back to the window icon)
		Size = 52,
	},
})

-- Always-on strip: title, FPS, ping (+ active Toggle/Hold keybinds). Drag it; position is saved.
local Hud = Lumen:CreateHud({
	Title = "Example UI",
	ShowKeybinds = true,
	Position = UDim2.fromOffset(16, 16),
})
local kills = 0
Hud:AddField(function()
	return "Kills " .. kills
end)

----------------------------------------------------------------------------
-- Home
----------------------------------------------------------------------------
local Home = Window:AddTab({ Name = "Home", Icon = "house" })

Home:AddProfileCard({ Version = "v1.0" })

-- Sliding images from any direct PNG/JPG link. Replace these placeholder links with your own.
-- Each entry is a link, or a table with Title / Description / Callback.
Home:AddCarousel({
	Height = 170,
	AutoPlay = true,
	Interval = 4,
	Transition = "Slide", -- or "Fade"
	Images = {
		{
			Image = "https://picsum.photos/seed/lumen1/960/480.jpg",
			Title = "Welcome",
			Description = "Swipe, click the arrows, or let it play",
		},
		{
			Image = "https://picsum.photos/seed/lumen2/960/480.jpg",
			Title = "Update 1.0",
			Description = "Click this slide to run its Callback",
			Callback = function()
				Lumen:Notify({ Title = "Slide clicked", Content = "Open a link, run code, anything.", Duration = 3 })
			end,
		},
		"https://picsum.photos/seed/lumen3/960/480.jpg", -- a plain link works too
	},
})

-- A single banner image
Home:AddImage({
	Image = "https://picsum.photos/seed/lumen4/960/320.jpg",
	Height = 110,
	Title = "Banner",
	Fit = "Crop", -- "Crop" (fill), "Fit" (whole image) or "Stretch"
})

Home:AddStatsCard()
Home:AddServerCard({
	-- Rejoin + Job ID are built in. Add your own buttons by passing a Buttons table, e.g.:
	-- Buttons = { { Title = "Rejoin", Icon = "refresh-ccw", Callback = ... }, { Title = "Hop", Icon = "shuffle", Callback = ... } },
})

----------------------------------------------------------------------------
-- Main: every control
----------------------------------------------------------------------------
local Main = Window:AddTab({ Name = "Main", Icon = "layout-grid" })

local General = Main:AddSection({ Title = "General", Icon = "sliders-horizontal" })

General:AddToggle({
	Title = "Enable feature",
	Description = "A basic toggle. The Flag makes it save/load with configs.",
	Default = false,
	Flag = "FeatureEnabled",
	Callback = function(state)
		print("Feature:", state)
	end,
})

General:AddSlider({
	Title = "Speed",
	Description = "Click the value to type an exact number",
	Min = 0,
	Max = 100,
	Increment = 1,
	Default = 16,
	Suffix = " st/s",
	Flag = "Speed",
	Callback = function(v)
		print("Speed:", v)
	end,
})

General:AddSlider({
	Title = "Smoothness",
	Min = 0,
	Max = 1,
	Increment = 0.05,
	Default = 0.5,
	Flag = "Smoothness",
})

General:AddDropdown({
	Title = "Mode",
	Values = { "Legit", "Balanced", "Aggressive" },
	Default = "Balanced",
	Flag = "Mode",
	Callback = function(value)
		print("Mode:", value)
	end,
})

General:AddDropdown({
	Title = "Targets",
	Description = "Multi-select with search",
	Values = { "Players", "NPCs", "Animals", "Vehicles", "Chests", "Doors", "Items", "Projectiles", "Zones" },
	Multi = true,
	Default = { "Players", "Items" },
	Flag = "Targets",
	Callback = function(list)
		print("Targets:", table.concat(list, ", "))
	end,
})

local Inputs = Main:AddSection({ Title = "Inputs", Icon = "keyboard" })

Inputs:AddTextbox({
	Title = "Username",
	Placeholder = "Enter name...",
	Flag = "Username",
	Finished = function(text)
		print("Entered:", text)
	end,
})

Inputs:AddTextbox({
	Title = "Delay (s)",
	Numeric = true,
	Default = "0.25",
	Flag = "Delay",
})

Inputs:AddKeybind({
	Title = "Action key",
	Description = "Click, then press a key. Esc clears it.",
	Default = Enum.KeyCode.E,
	Mode = "Press", -- Press | Toggle | Hold
	Flag = "ActionKey",
	Callback = function()
		Lumen:Notify({ Title = "Keybind", Content = "Action key pressed.", Duration = 2 })
	end,
})

Inputs:AddColorPicker({
	Title = "Highlight color",
	Default = Color3.fromRGB(94, 204, 126),
	Flag = "HighlightColor",
	Callback = function(color)
		print("Color:", color)
	end,
})

-- Dependent dropdowns and refresh button ----------------------------------------------
local Missions = Main:AddSection({ Title = "Missions", Icon = "target" })

Missions:AddDropdown({
	Title = "Mission type",
	Values = { "Missions", "Raids", "Dungeons" },
	Placeholder = "Select a type",
	Flag = "MissionType",
})

-- Its list changes with the dropdown above. Nothing to pick until a type is chosen.
Missions:AddDropdown({
	Title = "Objective",
	DependsOn = "MissionType",
	Map = {
		Missions = { "Collect items", "Defeat the boss", "Escort NPC" },
		Raids = { "Clear waves", "Capture point", "Survive 10 minutes" },
		Dungeons = { "Find the key", "Clear all rooms" },
	},
	WaitText = "Pick a mission type first",
	Flag = "MissionObjective",
})

-- A third level: Resolve can compute the list from the parent's value.
Missions:AddDropdown({
	Title = "Difficulty",
	DependsOn = "MissionObjective",
	Resolve = function(objective)
		return objective == "Survive 10 minutes" and { "Normal", "Hard", "Nightmare" } or { "Easy", "Normal", "Hard" }
	end,
	WaitText = "Pick an objective first",
	Flag = "MissionDifficulty",
})

-- Refresh button: re-reads the list on click (and every 5 s while the list is open).
Missions:AddDropdown({
	Title = "Target player",
	Description = "Press the refresh icon to rescan the server",
	Values = function()
		local names = {}
		for _, plr in ipairs(game:GetService("Players"):GetPlayers()) do
			names[#names + 1] = plr.Name
		end
		return names
	end,
	Refreshable = true,
	AutoRefresh = 5,
	Placeholder = "Select a player",
	Flag = "TargetPlayer",
})

local Actions = Main:AddSection({ Title = "Actions", Icon = "mouse-pointer-click" })

-- Tooltip (hover; long-press on mobile), dependencies and disabled state ------------------
local Logic = Main:AddSection({ Title = "Tooltips and dependencies", Icon = "git-branch" })

Logic:AddToggle({
	Title = "Advanced options",
	Description = "Reveals and unlocks the rows below",
	Tooltip = "Turn this on to show the hidden slider and unlock the locked toggle.",
	Flag = "Advanced",
})
Logic:AddSlider({
	Title = "Advanced strength",
	Min = 0,
	Max = 100,
	Default = 50,
	Flag = "AdvancedStrength",
	ShowIf = "Advanced", -- hidden until the Advanced toggle is on
})
Logic:AddToggle({
	Title = "Locked until Advanced",
	Tooltip = "Dimmed and non-interactive while Advanced is off.",
	Flag = "LockedToggle",
	EnableIf = "Advanced",
})
Logic:AddToggle({
	Title = "Always disabled",
	Description = "Disabled = true at creation",
	Disabled = true,
})
Logic:AddButton({
	Title = "Only in Aggressive mode",
	ShowIf = { "Mode", "Aggressive" }, -- shown only while the Mode dropdown equals "Aggressive"
	Callback = function()
		kills += 1
	end,
})
Logic:AddButton({
	Title = "Unlock when speed > 50",
	EnableIf = function(flags) -- any function of Lumen.Flags works
		return (flags.Speed or 0) > 50
	end,
})

local Actions = Main:AddSection({ Title = "Actions", Icon = "mouse-pointer-click" })

Actions:AddButton({
	Title = "Run action",
	Description = "A standard button",
	Tooltip = "Runs the action and shows a notification.",
	Icon = "chevron-right",
	Callback = function()
		Lumen:Notify({ Title = "Done", Content = "The action completed.", Type = "success" })
	end,
})

Actions:AddButton({
	Title = "Primary button",
	Style = "Primary",
	Callback = function()
		Lumen:Notify({ Title = "Heads up", Content = "Primary button clicked.", Type = "warning" })
	end,
})

Actions:AddButtonRow({
	{ Title = "Copy", Icon = "copy", Callback = function() print("copy") end },
	{ Title = "Refresh", Icon = "refresh-ccw", Callback = function() print("refresh") end },
	{ Title = "Shuffle", Icon = "shuffle", Callback = function() print("shuffle") end },
})

----------------------------------------------------------------------------
-- Extra
----------------------------------------------------------------------------
local Extra = Window:AddTab({ Name = "Extra", Icon = "layers" })

local About = Extra:AddSection({ Title = "About", Icon = "info" })
About:AddParagraph({
	Title = "Lumen UI",
	Content = "Everything on this page is searchable from the box in the top bar.",
})
About:AddLabel("Flags are available at Lumen.Flags.<Name>, and objects at Lumen.Options.<Name>.")
About:AddDivider()
About:AddButton({
	Title = "Read a flag",
	Callback = function()
		Lumen:Notify({
			Title = "Flags",
			Content = ("Speed = %s, Mode = %s"):format(tostring(Lumen.Flags.Speed), tostring(Lumen.Flags.Mode)),
		})
	end,
})

----------------------------------------------------------------------------
-- Settings (accent, UI keybind, scale, themes, config manager, import/export) - built in
----------------------------------------------------------------------------
Window:AddSettingsTab({ Hud = Hud }) -- theme editor, config import/export, overlay toggle included

-- Call once, after every element exists: loads the autoload config (or the last active one).
Lumen:LoadAutoConfig()

Lumen:Notify({
	Title = "Example UI loaded",
	Content = "Press RightShift to hide or show the window.",
	Type = "success",
})
