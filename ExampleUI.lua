--[[
	Lumen UI - example
	Load the library however you host it:

		local Lumen = loadstring(readfile("LumenUI.lua"))()
		-- or: loadstring(game:HttpGet("https://raw.githubusercontent.com/Hemantrjpt/LumenUI/refs/heads/main/LumenUI.lua"))()
]]
--[[
	Lumen UI - example
	Load the library however you host it:

		local Lumen = loadstring(readfile("LumenUI.lua"))()
		-- or: loadstring(game:HttpGet("https://your-host/LumenUI.lua"))()
]]

local Lumen = loadstring(game:HttpGet("https://raw.githubusercontent.com/Hemantrjpt/LumenUI/refs/heads/main/LumenUI.lua"))()

local Window = Lumen:CreateWindow({
	Title = "Titanic Hub",
	Subtitle = "dsc.gg/titanichub",
	Icon = 129352385328090, -- any Lucide name, rbxassetid://..., or number
	Size = UDim2.fromOffset(780, 530),
	ToggleKey = Enum.KeyCode.RightShift,
	ConfigFolder = "ExampleUI", -- configs live in <workspace>/ExampleUI/configs
	AutoSave = true,
	ConfirmClose = true, -- ask before the X button unloads the UI (default)

	-- Round floating logo that appears while the window is hidden (on by default for phones/tablets).
	-- Tap it to reopen the UI, drag it to move it. Put your own asset id in Image.
	FloatingButton = {
		Enabled = true, -- set false to disable; leave out to enable on touch devices only
		Image = 129352385328090, -- e.g. "rbxassetid://1234567890" or 1234567890 (falls back to the window icon)
		Size = 52,
	},
})

----------------------------------------------------------------------------
-- Home
----------------------------------------------------------------------------
local Home = Window:AddTab({ Name = "Home", Icon = "house" })

Home:AddProfileCard({ Sub = "dsc.gg/titanichub" })

-- Sliding images from any direct PNG/JPG link. Replace these placeholder links with your own.
-- Each entry is a link, or a table with Title / Description / Callback.
Home:AddCarousel({
	Height = 170,
	AutoPlay = true,
	Interval = 4,
	Transition = "Fade", -- or "Fade"
	Images = {
		{
			Image = "https://i.ibb.co/d4tyhnKr/aotr1.jpg",
		},
		{
			Image = "https://i.ibb.co/XfCDzBW8/aotr2.jpg",
			
		},
		"https://i.ibb.co/JjDmbk90/images-3.jpg", -- a plain link works too
	},
})

-- A single banner image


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

local Actions = Main:AddSection({ Title = "Actions", Icon = "mouse-pointer-click" })

Actions:AddButton({
	Title = "Run action",
	Description = "A standard button",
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
-- Settings (accent color, UI keybind, scale, config manager) - built in
----------------------------------------------------------------------------
Window:AddSettingsTab()

-- Call once, after every element exists: loads the autoload config (or the last active one).
Lumen:LoadAutoConfig()

Lumen:Notify({
	Title = "Example UI loaded",
	Content = "Press RightShift to hide or show the window.",
	Type = "success",
})
