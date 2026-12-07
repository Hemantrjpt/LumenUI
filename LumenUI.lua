--[[
	Lumen UI  -  v1.0.0
	A single-file Roblox (Luau) UI library.

	Window, sidebar tabs, sections, search, notifications, profile/stats/server cards,
	toggle, slider, dropdown (single + multi + search), textbox, keybind, color picker,
	button, button rows, label, paragraph, divider, Lucide icons and a JSON config system
	with debounced auto-save + autoload.

	Quick start: see Example.lua
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local StatsService = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer

local Lumen = {
	Version = "1.0.0",
	Flags = {},
	Options = {},
	Windows = {},
	CustomIcons = {},
	-- Lucide spritesheet loader (used when an icon name like "house" is requested).
	-- Replace with your own mirror if you want, or call Lumen:SetIconLibrary(...).
	IconSource = "https://raw.githubusercontent.com/deividcomsono/lucide-roblox-direct/refs/heads/main/source.lua",
	-- true on phones/tablets without a keyboard (touch-only). Window layout adapts automatically.
	IsMobile = game:GetService("UserInputService").TouchEnabled
		and not game:GetService("UserInputService").KeyboardEnabled,
}

--------------------------------------------------------------------------------
-- Theme
--------------------------------------------------------------------------------

local Theme = {
	Background = Color3.fromRGB(29, 29, 31),
	Sidebar = Color3.fromRGB(25, 25, 27),
	Card = Color3.fromRGB(34, 34, 36),
	Element = Color3.fromRGB(42, 42, 45),
	ElementHover = Color3.fromRGB(51, 51, 55),
	Stroke = Color3.fromRGB(52, 52, 56),
	Text = Color3.fromRGB(240, 240, 243),
	SubText = Color3.fromRGB(150, 150, 158),
	Muted = Color3.fromRGB(104, 104, 112),
	Accent = Color3.fromRGB(158, 222, 52),
	AccentText = Color3.fromRGB(18, 24, 8),
	ToggleOff = Color3.fromRGB(66, 66, 72),
	Success = Color3.fromRGB(94, 204, 126),
	Warning = Color3.fromRGB(240, 180, 60),
	Danger = Color3.fromRGB(232, 83, 83),
}
Lumen.Theme = Theme

local Fonts = {
	Regular = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular),
	Medium = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium),
	SemiBold = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold),
	Bold = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold),
}

local TI = {
	Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Normal = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Slow = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
}

--------------------------------------------------------------------------------
-- Core helpers
--------------------------------------------------------------------------------

local Binds = {}

local function Create(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function Tween(inst, props, info)
	local t = TweenService:Create(inst, info or TI.Normal, props)
	t:Play()
	return t
end

-- Binds instance properties to theme keys (or functions) so SetTheme/SetAccent can repaint everything.
local function Bind(inst, map)
	for prop, src in pairs(map) do
		local fn = type(src) == "function" and src or function()
			return Theme[src]
		end
		inst[prop] = fn()
		table.insert(Binds, { inst, prop, fn })
	end
	return inst
end

local function Repaint()
	for _, b in ipairs(Binds) do
		if b[1] and b[1]:IsDescendantOf(game) then
			pcall(function()
				b[1][b[2]] = b[3]()
			end)
		end
	end
end

local function Corner(parent, radius)
	return Create("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function Stroke(parent, key, thickness)
	local s = Create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Thickness = thickness or 1,
		Parent = parent,
	})
	Bind(s, { Color = key or "Stroke" })
	return s
end

local function Pad(parent, l, t, r, b)
	return Create("UIPadding", {
		PaddingLeft = UDim.new(0, l),
		PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r),
		PaddingBottom = UDim.new(0, b),
		Parent = parent,
	})
end

local function List(parent, gap, dir, halign, valign)
	return Create("UIListLayout", {
		Padding = UDim.new(0, gap or 0),
		FillDirection = dir or Enum.FillDirection.Vertical,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

local function Label(parent, text, size, font, color, props)
	local l = Create("TextLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = text or "",
		TextSize = size or 13,
		FontFace = font or Fonts.Regular,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, 0, 0, (size or 13) + 4),
	})
	Bind(l, { TextColor3 = color or "Text" })
	for k, v in pairs(props or {}) do
		l[k] = v
	end
	l.Parent = parent
	return l
end

local function Fire(callback, ...)
	if type(callback) ~= "function" then
		return
	end
	local args = table.pack(...)
	task.spawn(function()
		local ok, err = pcall(callback, table.unpack(args, 1, args.n))
		if not ok then
			warn("[Lumen] callback error: " .. tostring(err))
		end
	end)
end

local function RandomName()
	return HttpService:GenerateGUID(false):gsub("%-", ""):sub(1, 14)
end

local function GuiParent()
	if type(gethui) == "function" then
		local ok, res = pcall(gethui)
		if ok and res then
			return res
		end
	end
	local ok = pcall(function()
		local probe = Instance.new("Folder")
		probe.Parent = CoreGui
		probe:Destroy()
	end)
	if ok then
		return CoreGui
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local function Hover(button, target, from, to)
	button.MouseEnter:Connect(function()
		Tween(target, { BackgroundColor3 = Theme[to] }, TI.Fast)
	end)
	button.MouseLeave:Connect(function()
		Tween(target, { BackgroundColor3 = Theme[from] }, TI.Fast)
	end)
end

-- Drag helper for sliders / pickers. Returns a function telling whether a drag is active.
local function MakeDrag(window, target, onMove)
	local dragging = false
	local locked -- ScrollingFrame we froze while a finger is dragging a control
	local function unlock()
		if locked then
			locked.ScrollingEnabled = true
			locked = nil
		end
	end
	target.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			-- On touch, stop the page from scrolling under the finger while dragging a slider/picker.
			local sf = target:FindFirstAncestorOfClass("ScrollingFrame")
			if sf and sf.ScrollingEnabled then
				sf.ScrollingEnabled = false
				locked = sf
			end
			onMove(input.Position)
		end
	end)
	window:_Connect(UserInputService.InputChanged, function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			onMove(input.Position)
		end
	end)
	window:_Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			unlock()
		end
	end)
	return function()
		return dragging
	end
end

--------------------------------------------------------------------------------
-- Icons (Lucide)
--------------------------------------------------------------------------------

local IconLib
local IconTried = false

function Lumen:SetIconLibrary(lib)
	IconLib = lib
	IconTried = true
end

local function LoadIcons()
	if IconTried then
		return IconLib
	end
	IconTried = true
	local ok, res = pcall(function()
		return loadstring(game:HttpGet(Lumen.IconSource))()
	end)
	if ok and type(res) == "table" then
		IconLib = res
	else
		warn("[Lumen] Lucide icon library could not be loaded; icons will be blank. Use Lumen:SetIconLibrary().")
	end
	return IconLib
end

local function ApplyIcon(img, icon)
	img.Image = ""
	img.ImageRectOffset = Vector2.zero
	img.ImageRectSize = Vector2.zero
	if icon == nil or icon == "" then
		return
	end
	local kind = type(icon)
	if kind == "number" then
		img.Image = "rbxassetid://" .. icon
	elseif kind == "table" then
		img.Image = icon.Url or icon.Image or ""
		img.ImageRectOffset = icon.ImageRectOffset or Vector2.zero
		img.ImageRectSize = icon.ImageRectSize or Vector2.zero
	elseif kind == "string" then
		if icon:find("^rbxasset") or icon:find("^https?://") then
			img.Image = icon
			return
		end
		local name = icon:gsub("^lucide:", "")
		if Lumen.CustomIcons[name] then
			return ApplyIcon(img, Lumen.CustomIcons[name])
		end
		local lib = LoadIcons()
		if lib and lib.GetAsset then
			local ok, asset = pcall(lib.GetAsset, name)
			if ok and asset and asset.Url then
				img.Image = asset.Url
				img.ImageRectOffset = asset.ImageRectOffset
				img.ImageRectSize = asset.ImageRectSize
			end
		end
	end
end

local function Icon(parent, icon, size, colorKey, props)
	local img = Create("ImageLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(size, size),
	})
	Bind(img, { ImageColor3 = colorKey or "SubText" })
	for k, v in pairs(props or {}) do
		img[k] = v
	end
	ApplyIcon(img, icon)
	img.Parent = parent
	return img
end

--------------------------------------------------------------------------------
-- Config system
--------------------------------------------------------------------------------

local Config = {
	Folder = "Lumen",
	AutoSave = true,
	Current = "default",
	Loading = false,
	_pending = false,
	_dirty = false,
}
Lumen.Config = Config

local function FsOK()
	return type(writefile) == "function"
		and type(readfile) == "function"
		and type(isfile) == "function"
		and type(isfolder) == "function"
		and type(makefolder) == "function"
end
Config.Supported = FsOK

local function ConfigDir()
	return Config.Folder .. "/configs"
end

local function EnsureFolders()
	if not isfolder(Config.Folder) then
		makefolder(Config.Folder)
	end
	if not isfolder(ConfigDir()) then
		makefolder(ConfigDir())
	end
end

local function ConfigPath(name)
	return ConfigDir() .. "/" .. name .. ".json"
end

local function CleanName(name)
	name = tostring(name or ""):gsub("[^%w%-%_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	return name
end

function Config:List()
	local out = {}
	if not FsOK() or type(listfiles) ~= "function" then
		return out
	end
	pcall(function()
		EnsureFolders()
		for _, path in ipairs(listfiles(ConfigDir())) do
			local name = path:match("([^/\\]+)%.json$")
			if name then
				table.insert(out, name)
			end
		end
	end)
	table.sort(out)
	return out
end

function Config:Exists(name)
	return FsOK() and isfile(ConfigPath(name))
end

function Config:Save(name)
	if not FsOK() then
		return false, "file functions unavailable"
	end
	name = CleanName(name or self.Current)
	if name == "" then
		return false, "invalid name"
	end
	local data = {}
	for flag, obj in pairs(Lumen.Options) do
		if not obj.Ignore and obj.Serialize then
			local ok, value = pcall(obj.Serialize, obj)
			if ok and value ~= nil then
				data[flag] = value
			end
		end
	end
	local ok, err = pcall(function()
		EnsureFolders()
		writefile(ConfigPath(name), HttpService:JSONEncode(data))
	end)
	if not ok then
		return false, tostring(err)
	end
	self.Current = name
	return true
end

function Config:Load(name)
	if not FsOK() then
		return false, "file functions unavailable"
	end
	name = CleanName(name or self.Current)
	if name == "" or not isfile(ConfigPath(name)) then
		return false, "config not found"
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(ConfigPath(name)))
	end)
	if not ok or type(data) ~= "table" then
		return false, "config is corrupted"
	end
	self.Loading = true
	for flag, value in pairs(data) do
		local obj = Lumen.Options[flag]
		if obj and obj.Deserialize and not obj.Ignore then
			pcall(obj.Deserialize, obj, value)
		end
	end
	self.Loading = false
	self.Current = name
	return true
end

function Config:Delete(name)
	if not FsOK() or type(delfile) ~= "function" then
		return false
	end
	name = CleanName(name)
	if isfile(ConfigPath(name)) then
		delfile(ConfigPath(name))
		return true
	end
	return false
end

function Config:SetAutoload(name)
	if not FsOK() then
		return false
	end
	local ok = pcall(function()
		EnsureFolders()
		writefile(Config.Folder .. "/autoload.txt", CleanName(name))
	end)
	return ok
end

function Config:GetAutoload()
	if FsOK() and isfile(Config.Folder .. "/autoload.txt") then
		local ok, name = pcall(readfile, Config.Folder .. "/autoload.txt")
		if ok then
			return CleanName(name)
		end
	end
	return nil
end

-- Called by every option when the user changes it. Debounced so dragging a slider is one write.
function Lumen:_Changed()
	if Config.Loading or not Config.AutoSave or not FsOK() then
		return
	end
	Config._dirty = true
	if Config._pending then
		return
	end
	Config._pending = true
	task.delay(0.75, function()
		Config._pending = false
		if Config._dirty then
			Config._dirty = false
			Config:Save()
		end
	end)
end

-- Call this once, after your script has created every element.
function Lumen:LoadAutoConfig()
	if not FsOK() then
		return false
	end
	local name = Config:GetAutoload() or Config.Current
	if name and Config:Exists(name) then
		local ok = Config:Load(name)
		return ok
	end
	return false
end

--------------------------------------------------------------------------------
-- Theme API / GUI root
--------------------------------------------------------------------------------

function Lumen:SetTheme(overrides)
	for k, v in pairs(overrides) do
		if Theme[k] ~= nil then
			Theme[k] = v
		end
	end
	Repaint()
end

function Lumen:SetAccent(color)
	Theme.Accent = color
	-- pick readable text color for accent-filled controls
	local lum = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	Theme.AccentText = lum > 0.55 and Color3.fromRGB(18, 22, 10) or Color3.fromRGB(250, 250, 250)
	Repaint()
end

function Lumen:_GetGui()
	if self._gui and self._gui.Parent then
		return self._gui
	end
	local gui = Create("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true,
		DisplayOrder = 1000,
	})
	gui.Parent = GuiParent()
	self._gui = gui
	return gui
end

--------------------------------------------------------------------------------
-- Notifications
--------------------------------------------------------------------------------

function Lumen:Notify(cfg)
	if type(cfg) == "string" then
		cfg = { Content = cfg }
	end
	cfg = cfg or {}
	local gui = self:_GetGui()
	local holder = gui:FindFirstChild("LumenNotifications")
	if not holder then
		holder = Create("Frame", {
			Name = "LumenNotifications",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -20, 1, -20),
			Size = UDim2.new(
				0,
				math.min(320, (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 800) - 40),
				1,
				-40
			),
			BackgroundTransparency = 1,
			Parent = gui,
		})
		List(holder, 8, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
	end

	local kind = cfg.Type or "info"
	local colorKey = ({ info = "Accent", success = "Success", warning = "Warning", error = "Danger" })[kind] or "Accent"
	local iconName = cfg.Icon
		or ({ info = "info", success = "circle-check", warning = "triangle-alert", error = "circle-x" })[kind]
		or "info"
	local duration = cfg.Duration or 4

	local card = Create("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		GroupTransparency = 1,
		BorderSizePixel = 0,
	})
	Bind(card, { BackgroundColor3 = "Card" })
	Corner(card, 10)
	Stroke(card, "Stroke")

	Icon(card, iconName, 18, colorKey, { Position = UDim2.fromOffset(14, 13) })

	local content = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = card,
	})
	Pad(content, 42, 12, 14, 15)
	List(content, 3)

	Label(content, cfg.Title or "Notification", 13, Fonts.SemiBold, "Text", {
		Size = UDim2.new(1, 0, 0, 17),
		LayoutOrder = 1,
	})
	if cfg.Content and cfg.Content ~= "" then
		Label(content, cfg.Content, 12, Fonts.Regular, "SubText", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 2,
		})
	end

	local bar = Create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 2),
		BorderSizePixel = 0,
		Parent = card,
	})
	Bind(bar, { BackgroundColor3 = colorKey })

	card.Parent = holder
	Tween(card, { GroupTransparency = 0 }, TI.Normal)
	Tween(bar, { Size = UDim2.new(0, 0, 0, 2) }, TweenInfo.new(duration, Enum.EasingStyle.Linear))

	task.delay(duration, function()
		if card.Parent then
			Tween(card, { GroupTransparency = 1 }, TI.Normal).Completed:Wait()
			card:Destroy()
		end
	end)
end

--------------------------------------------------------------------------------
-- Element containers (shared by Tab and Section)
--------------------------------------------------------------------------------

local Container = {}
Container.__index = Container

local Tab = {}
Tab.__index = Tab
setmetatable(Tab, { __index = Container })

local Section = {}
Section.__index = Section
setmetatable(Section, { __index = Container })

local Window = {}
Window.__index = Window

function Container:_Next()
	self._order = (self._order or 0) + 1
	return self._order
end

function Container:_Register(frame, text)
	table.insert(self.Tab.Searchable, { Frame = frame, Text = tostring(text or ""):lower(), Section = self.Section })
end

function Container:_Row(height)
	local row = Create("Frame", {
		Size = UDim2.new(1, 0, 0, height or 44),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = self:_Next(),
		Parent = self.Frame,
	})
	Bind(row, { BackgroundColor3 = "Element" })
	Corner(row, 8)
	Stroke(row, "Stroke")
	return row
end

local function Panel(parent, height, order)
	local f = Create("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BorderSizePixel = 0,
		LayoutOrder = order or 0,
		Parent = parent,
	})
	Bind(f, { BackgroundColor3 = "Card" })
	Corner(f, 10)
	Stroke(f, "Stroke")
	return f
end

local function Header(row, title, desc, reserve)
	local hasDesc = desc ~= nil and desc ~= ""
	reserve = reserve or 0
	local t = Label(row, title, 13, Fonts.Medium, "Text", {
		Position = UDim2.fromOffset(14, hasDesc and 9 or 0),
		Size = UDim2.new(1, -(28 + reserve), 0, hasDesc and 17 or 44),
	})
	local d
	if hasDesc then
		d = Label(row, desc, 12, Fonts.Regular, "SubText", {
			Position = UDim2.fromOffset(14, 27),
			Size = UDim2.new(1, -(28 + reserve), 0, 16),
		})
	end
	return t, d
end

local function Finish(obj, cfg, container, row, title)
	obj.Row = row
	obj.Callback = cfg.Callback
	container:_Register(row, (cfg.Title or "") .. " " .. (cfg.Description or ""))
	if cfg.Flag then
		obj.Flag = cfg.Flag
		obj.Ignore = cfg.IgnoreConfig
		Lumen.Options[cfg.Flag] = obj
		Lumen.Flags[cfg.Flag] = obj.Value
	end
	function obj:SetTitle(text)
		if title then
			title.Text = text
		end
	end
	function obj:SetVisible(state)
		row.Visible = state
	end
	function obj:Destroy()
		row:Destroy()
		if obj.Flag then
			Lumen.Options[obj.Flag] = nil
			Lumen.Flags[obj.Flag] = nil
		end
	end
end

local function Sync(obj)
	if obj.Flag then
		Lumen.Flags[obj.Flag] = obj.Value
	end
end

-- Label / Paragraph / Divider ---------------------------------------------------

function Container:AddLabel(text)
	local l = Label(self.Frame, text, 12, Fonts.Regular, "SubText", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = self:_Next(),
	})
	self:_Register(l, text)
	local obj = {}
	function obj:SetText(t)
		l.Text = t
	end
	function obj:SetVisible(b)
		l.Visible = b
	end
	return obj
end

function Container:AddParagraph(cfg)
	cfg = cfg or {}
	local box = Create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BorderSizePixel = 0,
		LayoutOrder = self:_Next(),
		Parent = self.Frame,
	})
	Bind(box, { BackgroundColor3 = "Element" })
	Corner(box, 8)
	Stroke(box, "Stroke")
	Pad(box, 14, 12, 14, 13)
	List(box, 4)
	local t = Label(box, cfg.Title or "", 13, Fonts.Medium, "Text", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 17) })
	local c = Label(box, cfg.Content or "", 12, Fonts.Regular, "SubText", {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	self:_Register(box, (cfg.Title or "") .. " " .. (cfg.Content or ""))
	local obj = {}
	function obj:Set(title, content)
		t.Text = title or t.Text
		c.Text = content or c.Text
	end
	return obj
end

function Container:AddDivider()
	local d = Create("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BorderSizePixel = 0,
		LayoutOrder = self:_Next(),
		Parent = self.Frame,
	})
	Bind(d, { BackgroundColor3 = "Stroke" })
	self:_Register(d, "")
end

-- Button ------------------------------------------------------------------------

function Container:AddButton(cfg)
	cfg = cfg or {}
	local primary = cfg.Style == "Primary"
	local HH = cfg.Description and 54 or 44
	local row = self:_Row(HH)
	Bind(row, { BackgroundColor3 = primary and "Accent" or "Element" })

	local btn = Create("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		Parent = row,
	})
	local title = Header(row, cfg.Title or "Button", cfg.Description, cfg.Icon and 40 or 0)
	if primary then
		Bind(title, { TextColor3 = "AccentText" })
	end
	if cfg.Icon then
		Icon(row, cfg.Icon, 16, primary and "AccentText" or "SubText", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
		})
	end

	btn.MouseEnter:Connect(function()
		Tween(row, {
			BackgroundColor3 = primary and Theme.Accent:Lerp(Color3.new(1, 1, 1), 0.12) or Theme.ElementHover,
		}, TI.Fast)
	end)
	btn.MouseLeave:Connect(function()
		Tween(row, { BackgroundColor3 = primary and Theme.Accent or Theme.Element }, TI.Fast)
	end)

	local obj = {}
	btn.MouseButton1Click:Connect(function()
		Fire(obj.Callback)
	end)
	Finish(obj, cfg, self, row, title)
	return obj
end

-- Tile-style button groups (like Rejoin / Hop / Lowest / Job ID) -----------------

local function Tiles(parent, buttons, height)
	local n = #buttons
	local gap = 8
	local holder = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height),
		Parent = parent,
	})
	List(holder, gap, Enum.FillDirection.Horizontal)
	for i, b in ipairs(buttons) do
		local t = Create("TextButton", {
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			Size = UDim2.new(1 / n, -(gap * (n - 1)) / n, 1, 0),
			LayoutOrder = i,
			Parent = holder,
		})
		Bind(t, { BackgroundColor3 = "Element" })
		Corner(t, 8)
		Stroke(t, "Stroke")
		Icon(t, b.Icon, 18, "SubText", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12) })
		Label(t, b.Title or "", 12, Fonts.Medium, "SubText", {
			Position = UDim2.new(0, 4, 0, height - 26),
			Size = UDim2.new(1, -8, 0, 16),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		Hover(t, t, "Element", "ElementHover")
		t.MouseButton1Click:Connect(function()
			Fire(b.Callback)
		end)
	end
	return holder
end

function Container:AddButtonRow(buttons)
	local holder = Tiles(self.Frame, buttons, 62)
	holder.LayoutOrder = self:_Next()
	local text = ""
	for _, b in ipairs(buttons) do
		text = text .. " " .. (b.Title or "")
	end
	self:_Register(holder, text)
	return holder
end

-- Toggle ------------------------------------------------------------------------

function Container:AddToggle(cfg)
	cfg = cfg or {}
	local HH = cfg.Description and 54 or 44
	local row = self:_Row(HH)
	local title = Header(row, cfg.Title or "Toggle", cfg.Description, 56)

	local state = cfg.Default == true
	local track = Create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(38, 20),
		BorderSizePixel = 0,
		Parent = row,
	})
	Corner(track, 10)
	Bind(track, {
		BackgroundColor3 = function()
			return state and Theme.Accent or Theme.ToggleOff
		end,
	})
	local knob = Create("Frame", {
		Size = UDim2.fromOffset(14, 14),
		Position = state and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = track,
	})
	Corner(knob, 7)

	local btn = Create("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		Parent = row,
	})

	local obj = { Type = "Toggle", Value = state }
	local function apply(v, animate)
		state = v and true or false
		obj.Value = state
		Sync(obj)
		local pos = state and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3)
		local col = state and Theme.Accent or Theme.ToggleOff
		if animate then
			Tween(knob, { Position = pos }, TI.Fast)
			Tween(track, { BackgroundColor3 = col }, TI.Fast)
		else
			knob.Position = pos
			track.BackgroundColor3 = col
		end
	end

	function obj:Set(v, silent)
		local changed = (v and true or false) ~= obj.Value
		apply(v, true)
		if not silent and changed then
			Fire(obj.Callback, obj.Value)
			Lumen:_Changed()
		end
	end
	function obj:Get()
		return obj.Value
	end
	function obj:Serialize()
		return obj.Value
	end
	function obj:Deserialize(v)
		obj:Set(v == true)
	end

	btn.MouseButton1Click:Connect(function()
		obj:Set(not obj.Value)
	end)
	Hover(btn, row, "Element", "ElementHover")

	Finish(obj, cfg, self, row, title)
	if cfg.Default ~= nil then
		task.defer(Fire, obj.Callback, obj.Value)
	end
	return obj
end

-- Slider ------------------------------------------------------------------------

function Container:AddSlider(cfg)
	cfg = cfg or {}
	local min, max = cfg.Min or 0, cfg.Max or 100
	local inc = cfg.Increment or 1
	local suffix = cfg.Suffix or ""
	local decimals = (tostring(inc):match("%.(%d+)") or ""):len()
	local hasDesc = cfg.Description ~= nil
	local row = self:_Row(hasDesc and 78 or 62)
	local title = Header(row, cfg.Title or "Slider", cfg.Description, 90)
	title.Size = UDim2.new(1, -118, 0, 17)
	title.Position = UDim2.fromOffset(14, 9)

	local valueBox = Create("TextBox", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 8),
		Size = UDim2.fromOffset(76, 20),
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		TextSize = 12,
		FontFace = Fonts.Medium,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = row,
	})
	Bind(valueBox, { TextColor3 = "Text" })

	local trackY = hasDesc and 58 or 42
	local track = Create("Frame", {
		Position = UDim2.new(0, 14, 0, trackY),
		Size = UDim2.new(1, -28, 0, 6),
		BorderSizePixel = 0,
		Parent = row,
	})
	Bind(track, { BackgroundColor3 = "ToggleOff" })
	Corner(track, 3)
	local fill = Create("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, Parent = track })
	Bind(fill, { BackgroundColor3 = "Accent" })
	Corner(fill, 3)
	local knob = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = track,
	})
	Corner(knob, 7)
	Stroke(knob, "Accent", 2)
	local hit = Create("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -6, 0.5, 0),
		Size = UDim2.new(1, 16, 0, Lumen.IsMobile and 38 or 24),
		Parent = track,
	})

	local function snap(v)
		v = math.clamp(v, min, max)
		v = min + math.floor((v - min) / inc + 0.5) * inc
		return tonumber(string.format("%." .. decimals .. "f", math.clamp(v, min, max)))
	end
	local function fmt(v)
		return string.format("%." .. decimals .. "f", v) .. suffix
	end

	local obj = { Type = "Slider", Value = snap(cfg.Default or min) }

	local function render()
		local a = max > min and (obj.Value - min) / (max - min) or 0
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.new(a, 0, 0.5, 0)
		valueBox.Text = fmt(obj.Value)
	end

	function obj:Set(v, silent)
		v = tonumber(v)
		if not v then
			return
		end
		v = snap(v)
		local changed = v ~= obj.Value
		obj.Value = v
		Sync(obj)
		render()
		if not silent and changed then
			Fire(obj.Callback, v)
			Lumen:_Changed()
		end
	end
	function obj:Get()
		return obj.Value
	end
	function obj:Serialize()
		return obj.Value
	end
	function obj:Deserialize(v)
		obj:Set(v)
	end

	MakeDrag(self.Window, hit, function(pos)
		local a = math.clamp((pos.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		obj:Set(min + a * (max - min))
	end)
	valueBox.FocusLost:Connect(function()
		local n = tonumber((valueBox.Text:gsub("[^%d%.%-]", "")))
		if n then
			obj:Set(n)
		end
		render()
	end)

	render()
	Finish(obj, cfg, self, row, title)
	if cfg.Default ~= nil then
		task.defer(Fire, obj.Callback, obj.Value)
	end
	return obj
end

-- Dropdown (single / multi / searchable) -----------------------------------------

function Container:AddDropdown(cfg)
	cfg = cfg or {}
	local multi = cfg.Multi == true
	local values = cfg.Values or {}
	local HH = cfg.Description and 54 or 44
	local OPT_H = 28
	local row = self:_Row(HH)

	local head = Create("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, HH),
		Parent = row,
	})
	local title = Header(row, cfg.Title or "Dropdown", cfg.Description, 200)
	local valueLabel = Label(row, "", 12, Fonts.Regular, "SubText", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -38, 0, HH / 2),
		Size = UDim2.fromOffset(180, 16),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local chevron = Icon(row, "chevron-down", 16, "SubText", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -22, 0, HH / 2),
	})

	local body = Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, HH),
		Size = UDim2.new(1, 0, 1, -HH),
		Parent = row,
	})
	local searchable = cfg.Searchable
	if searchable == nil then
		searchable = #values > 7
	end
	local top = 0
	local search
	if searchable then
		search = Create("TextBox", {
			PlaceholderText = "Search...",
			Text = "",
			ClearTextOnFocus = false,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -20, 0, 28),
			TextSize = 12,
			FontFace = Fonts.Regular,
			TextXAlignment = Enum.TextXAlignment.Left,
			BorderSizePixel = 0,
			Parent = body,
		})
		Bind(search, { BackgroundColor3 = "Card", TextColor3 = "Text", PlaceholderColor3 = "Muted" })
		Corner(search, 6)
		Stroke(search, "Stroke")
		Pad(search, 8, 0, 8, 0)
		top = 34
	end
	local list = Create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(10, top),
		Size = UDim2.new(1, -20, 0, OPT_H),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 2,
		Parent = body,
	})
	Bind(list, { ScrollBarImageColor3 = "Muted" })
	List(list, 2)

	local selected = {}
	local buttons = {}
	local open = false
	local empty = true
	local obj = { Type = "Dropdown", Multi = multi }
	Bind(valueLabel, {
		TextColor3 = function()
			return empty and Theme.Muted or Theme.SubText
		end,
	})

	local function picks()
		local out = {}
		for _, v in ipairs(values) do
			if selected[v] then
				table.insert(out, v)
			end
		end
		return out
	end

	local function commit()
		local p = picks()
		obj.Value = multi and p or p[1]
		Sync(obj)
		empty = #p == 0
		valueLabel.TextColor3 = empty and Theme.Muted or Theme.SubText
		if #p == 0 then
			valueLabel.Text = cfg.Placeholder or "None"
		else
			if multi then
				valueLabel.Text = #p <= 2 and table.concat(p, ", ") or (p[1] .. ", " .. p[2] .. " +" .. (#p - 2))
			else
				valueLabel.Text = p[1]
			end
		end
	end

	local function visibleCount()
		local n = 0
		for _, b in pairs(buttons) do
			if b.Frame.Visible then
				n = n + 1
			end
		end
		return n
	end
	local function listHeight()
		local n = math.min(math.max(visibleCount(), 1), cfg.MaxVisible or 6)
		return n * OPT_H + (n - 1) * 2
	end
	local function openHeight()
		return HH + top + listHeight() + 10
	end
	local function relayout()
		list.Size = UDim2.new(1, -20, 0, listHeight())
		if open then
			Tween(row, { Size = UDim2.new(1, 0, 0, openHeight()) }, TI.Fast)
		end
	end

	local function paint()
		for v, b in pairs(buttons) do
			local on = selected[v] == true
			b.Check.Visible = on
			b.Label.TextColor3 = on and Theme.Accent or Theme.Text
		end
	end

	local function build()
		for _, b in pairs(buttons) do
			b.Frame:Destroy()
		end
		table.clear(buttons)
		for i, v in ipairs(values) do
			local f = Create("TextButton", {
				AutoButtonColor = false,
				Text = "",
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, OPT_H),
				LayoutOrder = i,
				Parent = list,
			})
			Bind(f, { BackgroundColor3 = "ElementHover" })
			f.BackgroundTransparency = 1
			Corner(f, 6)
			local lbl = Label(f, tostring(v), 12, Fonts.Medium, "Text", {
				Position = UDim2.fromOffset(10, 0),
				Size = UDim2.new(1, -36, 1, 0),
			})
			Bind(lbl, {
				TextColor3 = function()
					return selected[v] and Theme.Accent or Theme.Text
				end,
			})
			local check = Icon(f, "check", 14, "Accent", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Visible = false,
			})
			f.MouseEnter:Connect(function()
				Tween(f, { BackgroundTransparency = 0.5 }, TI.Fast)
			end)
			f.MouseLeave:Connect(function()
				Tween(f, { BackgroundTransparency = 1 }, TI.Fast)
			end)
			f.MouseButton1Click:Connect(function()
				if multi then
					selected[v] = not selected[v] or nil
				else
					selected = { [v] = true }
				end
				paint()
				commit()
				Fire(obj.Callback, obj.Value)
				Lumen:_Changed()
				if not multi and cfg.CloseOnSelect ~= false then
					obj:Close()
				end
			end)
			buttons[v] = { Frame = f, Label = lbl, Check = check }
		end
		paint()
		relayout()
	end

	function obj:Open()
		open = true
		Tween(chevron, { Rotation = 180 }, TI.Fast)
		Tween(row, { Size = UDim2.new(1, 0, 0, openHeight()) }, TI.Normal)
	end
	function obj:Close()
		open = false
		Tween(chevron, { Rotation = 0 }, TI.Fast)
		Tween(row, { Size = UDim2.new(1, 0, 0, HH) }, TI.Normal)
	end
	function obj:Toggle()
		if open then
			obj:Close()
		else
			obj:Open()
		end
	end

	function obj:Set(v, silent)
		local before = obj.Value
		selected = {}
		local function add(x)
			for _, val in ipairs(values) do
				if val == x then
					selected[val] = true
				end
			end
		end
		if type(v) == "table" then
			for _, x in ipairs(v) do
				add(x)
				if not multi then
					break
				end
			end
		elseif v ~= nil then
			add(v)
		end
		paint()
		commit()
		local changed = HttpService:JSONEncode({ before }) ~= HttpService:JSONEncode({ obj.Value })
		if not silent and changed then
			Fire(obj.Callback, obj.Value)
			Lumen:_Changed()
		end
	end
	function obj:Get()
		return obj.Value
	end
	function obj:Refresh(newValues, keep)
		values = newValues or {}
		if keep then
			for v in pairs(selected) do
				if not table.find(values, v) then
					selected[v] = nil
				end
			end
		else
			selected = {}
		end
		build()
		commit()
	end
	function obj:Serialize()
		return obj.Value
	end
	function obj:Deserialize(v)
		obj:Set(v)
	end

	head.MouseButton1Click:Connect(function()
		obj:Toggle()
	end)
	Hover(head, row, "Element", "ElementHover")
	if search then
		search:GetPropertyChangedSignal("Text"):Connect(function()
			local q = search.Text:lower()
			for v, b in pairs(buttons) do
				b.Frame.Visible = q == "" or tostring(v):lower():find(q, 1, true) ~= nil
			end
			relayout()
		end)
	end

	-- initial state
	if type(cfg.Default) == "table" then
		for _, x in ipairs(cfg.Default) do
			if multi or next(selected) == nil then
				selected[x] = true
			end
		end
	elseif cfg.Default ~= nil then
		selected[cfg.Default] = true
	end
	build()
	commit()

	Finish(obj, cfg, self, row, title)
	if cfg.Default ~= nil then
		task.defer(Fire, obj.Callback, obj.Value)
	end
	return obj
end

-- Textbox -----------------------------------------------------------------------

function Container:AddTextbox(cfg)
	cfg = cfg or {}
	local HH = cfg.Description and 54 or 44
	local row = self:_Row(HH)
	local title = Header(row, cfg.Title or "Textbox", cfg.Description, 170)

	local holder = Create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(150, 26),
		BorderSizePixel = 0,
		Parent = row,
	})
	Bind(holder, { BackgroundColor3 = "Card" })
	Corner(holder, 6)
	local stroke = Stroke(holder, "Stroke")
	local box = Create("TextBox", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = cfg.Default ~= nil and tostring(cfg.Default) or "",
		PlaceholderText = cfg.Placeholder or "",
		ClearTextOnFocus = cfg.ClearOnFocus == true,
		TextSize = 12,
		FontFace = Fonts.Regular,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = holder,
	})
	Bind(box, { TextColor3 = "Text", PlaceholderColor3 = "Muted" })
	Pad(box, 8, 0, 8, 0)

	local obj = { Type = "Textbox", Value = box.Text }

	function obj:Set(v, silent)
		v = tostring(v == nil and "" or v)
		if cfg.Numeric then
			v = v:gsub("[^%d%.%-]", "")
		end
		local changed = v ~= obj.Value
		obj.Value = v
		box.Text = v
		Sync(obj)
		if not silent and changed then
			Fire(obj.Callback, v)
			Lumen:_Changed()
		end
	end
	function obj:Get()
		return obj.Value
	end
	function obj:Serialize()
		return obj.Value
	end
	function obj:Deserialize(v)
		obj:Set(v)
	end

	box.Focused:Connect(function()
		Tween(stroke, { Color = Theme.Accent }, TI.Fast)
	end)
	box.FocusLost:Connect(function(enter)
		Tween(stroke, { Color = Theme.Stroke }, TI.Fast)
		obj:Set(box.Text)
		if cfg.Finished and enter then
			Fire(cfg.Finished, obj.Value)
		end
	end)
	if cfg.Numeric then
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local clean = box.Text:gsub("[^%d%.%-]", "")
			if clean ~= box.Text then
				box.Text = clean
			end
		end)
	end

	Finish(obj, cfg, self, row, title)
	return obj
end

-- Keybind -----------------------------------------------------------------------

local KeyAlias = {
	LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
	LeftAlt = "LAlt", RightAlt = "RAlt", Return = "Enter", Backspace = "Bksp", Escape = "Esc",
}
local function KeyName(k)
	if not k then
		return "None"
	end
	return KeyAlias[k.Name] or k.Name
end

function Container:AddKeybind(cfg)
	cfg = cfg or {}
	local HH = cfg.Description and 54 or 44
	local row = self:_Row(HH)
	local title = Header(row, cfg.Title or "Keybind", cfg.Description, 110)
	local mode = cfg.Mode or "Press" -- Press | Toggle | Hold

	local key = cfg.Default
	if type(key) == "string" then
		key = Enum.KeyCode[key]
	end

	local btn = Create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = KeyName(key),
		TextSize = 12,
		FontFace = Fonts.Medium,
		Parent = row,
	})
	Bind(btn, { BackgroundColor3 = "Card", TextColor3 = "SubText" })
	Corner(btn, 6)
	Stroke(btn, "Stroke")
	Pad(btn, 10, 0, 10, 0)
	btn.Size = UDim2.new(0, 0, 0, 26)

	local obj = { Type = "Keybind", Value = key, Active = false }
	local listening = false

	function obj:Set(k, silent)
		if type(k) == "string" then
			k = Enum.KeyCode[k]
		end
		obj.Value = k
		key = k
		btn.Text = KeyName(k)
		Sync(obj)
		if not silent then
			Fire(cfg.Changed, k)
			Lumen:_Changed()
		end
	end
	function obj:Get()
		return obj.Value
	end
	function obj:Serialize()
		return obj.Value and obj.Value.Name or "None"
	end
	function obj:Deserialize(v)
		obj:Set(v ~= "None" and Enum.KeyCode[v] or nil)
	end

	btn.MouseButton1Click:Connect(function()
		listening = true
		btn.Text = "..."
		Tween(btn, { TextColor3 = Theme.Accent }, TI.Fast)
	end)

	self.Window:_Connect(UserInputService.InputBegan, function(input, gpe)
		if listening then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				Tween(btn, { TextColor3 = Theme.SubText }, TI.Fast)
				obj:Set(input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode or nil)
			end
			return
		end
		if gpe or not key or input.KeyCode ~= key then
			return
		end
		if mode == "Toggle" then
			obj.Active = not obj.Active
			Fire(obj.Callback, obj.Active)
		elseif mode == "Hold" then
			obj.Active = true
			Fire(obj.Callback, true)
		else
			Fire(obj.Callback)
		end
	end)
	self.Window:_Connect(UserInputService.InputEnded, function(input)
		if mode == "Hold" and key and input.KeyCode == key and obj.Active then
			obj.Active = false
			Fire(obj.Callback, false)
		end
	end)

	Finish(obj, cfg, self, row, title)
	return obj
end

-- Color picker ------------------------------------------------------------------

function Container:AddColorPicker(cfg)
	cfg = cfg or {}
	local HH = cfg.Description and 54 or 44
	local BODY = 156
	local row = self:_Row(HH)
	local head = Create("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, HH),
		Parent = row,
	})
	local title = Header(row, cfg.Title or "Color", cfg.Description, 70)
	local swatch = Create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0, HH / 2),
		Size = UDim2.fromOffset(36, 20),
		BorderSizePixel = 0,
		Parent = row,
	})
	Corner(swatch, 5)
	Stroke(swatch, "Stroke")

	local body = Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, HH),
		Size = UDim2.new(1, 0, 0, BODY),
		Parent = row,
	})

	local sv = Create("Frame", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -44, 0, 112),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = body,
	})
	Corner(sv, 6)
	local white = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = sv,
	})
	Create("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
	local black = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Parent = sv,
	})
	Create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
	local svCursor = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundTransparency = 1,
		Parent = sv,
	})
	Corner(svCursor, 6)
	Create("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Parent = svCursor })

	local hueBar = Create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0, 16, 0, 112),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = body,
	})
	Corner(hueBar, 6)
	local stops = {}
	for i = 0, 6 do
		table.insert(stops, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1)))
	end
	Create("UIGradient", { Rotation = 90, Color = ColorSequence.new(stops), Parent = hueBar })
	local hueCursor = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(1, 4, 0, 4),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = hueBar,
	})
	Corner(hueCursor, 2)
	Create("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5, Parent = hueCursor })

	local hexBox = Create("TextBox", {
		Position = UDim2.fromOffset(10, 122),
		Size = UDim2.new(1, -20, 0, 26),
		ClearTextOnFocus = false,
		TextSize = 12,
		FontFace = Fonts.Regular,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "#RRGGBB",
		BorderSizePixel = 0,
		Text = "",
		Parent = body,
	})
	Bind(hexBox, { BackgroundColor3 = "Card", TextColor3 = "Text", PlaceholderColor3 = "Muted" })
	Corner(hexBox, 6)
	Stroke(hexBox, "Stroke")
	Pad(hexBox, 8, 0, 8, 0)

	local start = cfg.Default or Color3.fromRGB(255, 255, 255)
	local h, s, v = start:ToHSV()
	local obj = { Type = "ColorPicker", Value = start }
	local open = false

	local function render()
		local c = Color3.fromHSV(h, s, v)
		obj.Value = c
		Sync(obj)
		swatch.BackgroundColor3 = c
		sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svCursor.Position = UDim2.fromScale(s, 1 - v)
		hueCursor.Position = UDim2.fromScale(0.5, h)
		hexBox.Text = "#" .. c:ToHex():upper()
	end
	local function emit()
		render()
		Fire(obj.Callback, obj.Value)
		Lumen:_Changed()
	end

	function obj:Set(color, silent)
		if typeof(color) ~= "Color3" then
			return
		end
		h, s, v = color:ToHSV()
		if silent then
			render()
		else
			emit()
		end
	end
	function obj:Get()
		return obj.Value
	end
	function obj:Serialize()
		return obj.Value:ToHex()
	end
	function obj:Deserialize(hex)
		local ok, c = pcall(Color3.fromHex, "#" .. tostring(hex):gsub("#", ""))
		if ok then
			obj:Set(c)
		end
	end

	MakeDrag(self.Window, sv, function(pos)
		s = math.clamp((pos.X - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
		v = 1 - math.clamp((pos.Y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
		emit()
	end)
	MakeDrag(self.Window, hueBar, function(pos)
		h = math.clamp((pos.Y - hueBar.AbsolutePosition.Y) / math.max(hueBar.AbsoluteSize.Y, 1), 0, 1)
		emit()
	end)
	hexBox.FocusLost:Connect(function()
		local ok, c = pcall(Color3.fromHex, "#" .. hexBox.Text:gsub("#", ""))
		if ok then
			obj:Set(c)
		else
			render()
		end
	end)

	head.MouseButton1Click:Connect(function()
		open = not open
		Tween(row, { Size = UDim2.new(1, 0, 0, open and (HH + BODY + 10) or HH) }, TI.Normal)
	end)
	Hover(head, row, "Element", "ElementHover")

	render()
	Finish(obj, cfg, self, row, title)
	if cfg.Default ~= nil then
		task.defer(Fire, obj.Callback, obj.Value)
	end
	return obj
end

-- Profile card ------------------------------------------------------------------

function Container:AddProfileCard(cfg)
	cfg = cfg or {}
	local panel = Panel(self.Frame, 140, self:_Next())
	panel.ClipsDescendants = true

	local avatar = Create("ImageLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.4, 0, 1, 0),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = cfg.Image
			or ("rbxthumb://type=AvatarBust&id=" .. LocalPlayer.UserId .. "&w=420&h=420"),
		Parent = panel,
	})
	Create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = avatar,
	})

	Label(panel, cfg.Caption or "WELCOME BACK", 11, Fonts.Medium, "SubText", {
		Position = UDim2.fromOffset(24, 22),
		Size = UDim2.new(0.6, 0, 0, 14),
	})
	local nameLabel = Label(panel, cfg.Name or LocalPlayer.DisplayName, 24, Fonts.Bold, "Text", {
		Position = UDim2.fromOffset(24, 38),
		Size = UDim2.new(0.6, 0, 0, 30),
	})
	local handleLabel = Label(panel, cfg.Handle or ("@" .. LocalPlayer.Name), 12, Fonts.Regular, "Muted", {
		Position = UDim2.fromOffset(24, 68),
		Size = UDim2.new(0.6, 0, 0, 16),
	})

	local hidden = false
	local chips = cfg.Chips
	if not chips then
		chips = {
			{ Text = cfg.Version or "v1.0", Icon = "zap", Accent = true },
			{
				Text = "Name",
				Icon = "eye-off",
				Callback = function()
					hidden = not hidden
					nameLabel.Text = hidden and "Hidden" or (cfg.Name or LocalPlayer.DisplayName)
					handleLabel.Text = hidden and "@hidden" or (cfg.Handle or ("@" .. LocalPlayer.Name))
				end,
			},
		}
	end

	local chipRow = Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(24, 98),
		Size = UDim2.new(0.6, 0, 0, 26),
		Parent = panel,
	})
	List(chipRow, 6, Enum.FillDirection.Horizontal)
	for i, c in ipairs(chips) do
		local pill = Create("TextButton", {
			AutoButtonColor = false,
			Text = "",
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BorderSizePixel = 0,
			LayoutOrder = i,
			Parent = chipRow,
		})
		Bind(pill, { BackgroundColor3 = "Element" })
		Corner(pill, 6)
		Stroke(pill, "Stroke")
		Pad(pill, 9, 0, 10, 0)
		List(pill, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		local tint = c.Accent and "Accent" or "SubText"
		Icon(pill, c.Icon, 12, tint, { LayoutOrder = 1 })
		Label(pill, c.Text or "", 11, Fonts.Medium, tint, {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 26),
			TextTruncate = Enum.TextTruncate.None,
			LayoutOrder = 2,
		})
		pill.Size = UDim2.new(0, 0, 0, 26)
		Hover(pill, pill, "Element", "ElementHover")
		pill.MouseButton1Click:Connect(function()
			Fire(c.Callback)
		end)
	end
	self:_Register(panel, "profile")
	return panel
end

-- Live stats card (FPS / ping graphs, players, session) -----------------------------

function Container:AddStatsCard(cfg)
	cfg = cfg or {}
	local N = 48
	local GH = 40
	local panel = Panel(self.Frame, 158, self:_Next())
	local started = os.clock()

	local function column(xScale, xOffset, name, unit, colorKey)
		local col = Create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new(xScale, xOffset, 0, 0),
			Size = UDim2.new(0.5, -27, 1, 0),
			Parent = panel,
		})
		Label(col, name, 11, Fonts.Medium, "SubText", { Position = UDim2.fromOffset(0, 14), Size = UDim2.new(0.3, 0, 0, 14) })
		local range = Label(col, "", 11, Fonts.Regular, "SubText", {
			Position = UDim2.new(0.3, 0, 0, 14),
			Size = UDim2.new(0.7, 0, 0, 14),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local big = Label(col, "--", 22, Fonts.Bold, "Text", {
			Position = UDim2.fromOffset(0, 30),
			Size = UDim2.new(1, 0, 0, 28),
			TextTruncate = Enum.TextTruncate.None,
			RichText = true,
		})
		local graph = Create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 66),
			Size = UDim2.new(1, 0, 0, GH),
			Parent = col,
		})
		local bars = {}
		for i = 1, N do
			local b = Create("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new((i - 1) / N, 0, 1, 0),
				Size = UDim2.new(1 / N, -1, 0, 1),
				BorderSizePixel = 0,
				Parent = graph,
			})
			Bind(b, { BackgroundColor3 = colorKey })
			b.BackgroundTransparency = 0.55
			bars[i] = b
		end
		return { Big = big, Range = range, Bars = bars, Col = col, Unit = unit, Samples = {} }
	end

	local fps = column(0, 18, "FPS", "fps", "Accent")
	local ping = column(0.5, 9, "Ping", "ms", "Danger")

	local function foot(col, y, value, caption)
		local v = Label(col, value, 13, Fonts.SemiBold, "Text", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 16) })
		Label(col, caption, 11, Fonts.Regular, "SubText", { Position = UDim2.fromOffset(0, y + 16), Size = UDim2.new(1, 0, 0, 14) })
		return v
	end
	local playersLabel = foot(fps.Col, 114, "-", "Players")
	local sessionLabel = foot(ping.Col, 114, "-", "Session")

	local function push(series, value)
		table.insert(series.Samples, value)
		if #series.Samples > N then
			table.remove(series.Samples, 1)
		end
	end

	local function draw(series, floor)
		local samples = series.Samples
		local peak = floor
		local mn, mx, sum = math.huge, 0, 0
		for _, sample in ipairs(samples) do
			peak = math.max(peak, sample)
			mn = math.min(mn, sample)
			mx = math.max(mx, sample)
			sum = sum + sample
		end
		local count = #samples
		for i = 1, N do
			local sample = samples[i - (N - count)]
			local bar = series.Bars[i]
			if sample then
				bar.Size = UDim2.new(1 / N, -1, 0, math.max(1, math.floor(sample / peak * GH)))
				bar.BackgroundTransparency = (i == N) and 0 or 0.55
			else
				bar.Size = UDim2.new(1 / N, -1, 0, 0)
			end
		end
		if count > 0 then
			series.Range.Text = string.format("min %d   avg %d   max %d", mn, math.floor(sum / count + 0.5), mx)
			series.Big.Text = string.format(
				'%d <font size="12" color="rgb(150,150,158)">%s</font>',
				samples[count],
				series.Unit
			)
		end
	end

	local function sessionText(sec)
		sec = math.floor(sec)
		if sec < 60 then
			return sec .. "s"
		elseif sec < 3600 then
			return string.format("%dm %ds", sec // 60, sec % 60)
		end
		return string.format("%dh %dm", sec // 3600, (sec % 3600) // 60)
	end

	local frames, acc = 0, 0
	self.Window:_Connect(RunService.Heartbeat, function(dt)
		if not panel.Parent or not panel.Visible then
			return
		end
		frames = frames + 1
		acc = acc + dt
		if acc < 0.5 then
			return
		end
		push(fps, math.floor(frames / acc + 0.5))
		local p = 0
		pcall(function()
			p = math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)
		end)
		push(ping, p)
		frames, acc = 0, 0
		draw(fps, 60)
		draw(ping, 100)
		playersLabel.Text = #Players:GetPlayers() .. "/" .. Players.MaxPlayers
		sessionLabel.Text = sessionText(os.clock() - started)
	end)

	self:_Register(panel, "fps ping players session stats")
	return panel
end

-- Server card ---------------------------------------------------------------------

function Container:AddServerCard(cfg)
	cfg = cfg or {}
	local panel = Panel(self.Frame, 192, self:_Next())

	local icon = Create("ImageLabel", {
		Position = UDim2.fromOffset(18, 16),
		Size = UDim2.fromOffset(56, 56),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Image = "rbxthumb://type=GameIcon&id=" .. game.GameId .. "&w=150&h=150",
		Parent = panel,
	})
	Bind(icon, { BackgroundColor3 = "Element" })
	Corner(icon, 8)

	local nameLabel = Label(panel, cfg.Title or game.Name, 15, Fonts.SemiBold, "Text", {
		Position = UDim2.fromOffset(88, 20),
		Size = UDim2.new(1, -106, 0, 20),
	})
	local subLabel = Label(panel, "", 12, Fonts.Regular, "SubText", {
		Position = UDim2.fromOffset(88, 42),
		Size = UDim2.new(1, -106, 0, 16),
	})
	local creator = ""
	local function refreshSub()
		subLabel.Text = (creator ~= "" and ("by " .. creator .. "  ·  ") or "")
			.. #Players:GetPlayers() .. "/" .. Players.MaxPlayers .. " players"
	end
	refreshSub()
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, game.PlaceId)
		if ok and info then
			if not cfg.Title then
				nameLabel.Text = info.Name
			end
			creator = info.Creator and info.Creator.Name or ""
			refreshSub()
		end
	end)
	self.Window:_Connect(Players.PlayerAdded, refreshSub)
	self.Window:_Connect(Players.PlayerRemoving, function()
		task.defer(refreshSub)
	end)

	local buttons = cfg.Buttons
		or {
			{
				Title = "Rejoin",
				Icon = "refresh-ccw",
				Callback = function()
					TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
				end,
			},
			{
				Title = "Job ID",
				Icon = "copy",
				Callback = function()
					if type(setclipboard) == "function" then
						setclipboard(game.JobId)
						Lumen:Notify({ Title = "Copied", Content = "Job ID copied to clipboard.", Type = "success", Duration = 2.5 })
					else
						Lumen:Notify({ Title = "Unavailable", Content = "Clipboard access isn't available here.", Type = "warning" })
					end
				end,
			},
		}
	local tiles = Tiles(panel, buttons, 64)
	tiles.Position = UDim2.fromOffset(18, 86)
	tiles.Size = UDim2.new(1, -36, 0, 64)

	local jobId = game.JobId ~= "" and game.JobId or "studio"
	local shortId = #jobId > 14 and (jobId:sub(1, 8) .. "…" .. jobId:sub(-4)) or jobId
	Label(panel, "Job " .. shortId .. "   ·   Place " .. game.PlaceId, 11, Fonts.Regular, "Muted", {
		Position = UDim2.fromOffset(18, 162),
		Size = UDim2.new(1, -36, 0, 16),
	})
	self:_Register(panel, "server job place rejoin")
	return panel
end

--------------------------------------------------------------------------------
-- Section / Tab
--------------------------------------------------------------------------------

function Tab:AddSection(cfg)
	if type(cfg) == "string" then
		cfg = { Title = cfg }
	end
	cfg = cfg or {}
	local card = Create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BorderSizePixel = 0,
		LayoutOrder = self:_Next(),
		Parent = self.Frame,
	})
	Bind(card, { BackgroundColor3 = "Card" })
	Corner(card, 10)
	Stroke(card, "Stroke")
	Pad(card, 12, 12, 12, 12)
	List(card, 8)

	local head = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 0,
		Parent = card,
	})
	local x = 2
	if cfg.Icon then
		Icon(head, cfg.Icon, 14, "SubText", { Position = UDim2.fromOffset(2, 2) })
		x = 22
	end
	Label(head, (cfg.Title or "Section"):upper(), 11, Fonts.SemiBold, "SubText", {
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.new(1, -x, 1, 0),
	})

	local section = setmetatable({
		Window = self.Window,
		Tab = self,
		Frame = card,
		Card = card,
		Title = cfg.Title or "Section",
		_order = 0,
	}, Section)
	section.Section = section
	table.insert(self.Sections, section)
	return section
end

function Tab:_Filter(query)
	query = (query or ""):lower()
	local shown = {}
	for _, e in ipairs(self.Searchable) do
		local titleHit = e.Section and query ~= "" and e.Section.Title:lower():find(query, 1, true) ~= nil
		local show = query == "" or titleHit or e.Text:find(query, 1, true) ~= nil
		e.Frame.Visible = show
		if show and e.Section then
			shown[e.Section] = true
		end
	end
	for _, s in ipairs(self.Sections) do
		s.Card.Visible = query == "" or shown[s] == true
	end
end

--------------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------------

function Window:_Connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(self._conns, c)
	return c
end

-- Switches between the full sidebar and the icon-only sidebar (small windows / phones).
function Window:_Layout()
	local compact = self.ForceCompact == true or self.Root.Size.X.Offset < 640
	if self.Compact == compact then
		return
	end
	self.Compact = compact
	local SB = compact and 60 or 190
	self._sidebar.Size = UDim2.new(0, SB, 1, 0)
	self._sideLine.Position = UDim2.fromOffset(SB, 0)
	self._content.Position = UDim2.fromOffset(SB + 1, 0)
	self._content.Size = UDim2.new(1, -(SB + 1), 1, 0)
	self._sideText.Visible = not compact
	self._sideLogo.Position = compact and UDim2.new(0.5, -13, 0, 21) or UDim2.fromOffset(18, 21)
	self._tabPad.PaddingLeft = UDim.new(0, compact and 8 or 12)
	self._tabPad.PaddingRight = UDim.new(0, compact and 8 or 12)
	for _, tab in ipairs(self.Tabs) do
		tab._label.Visible = not compact
		tab._icon.AnchorPoint = compact and Vector2.new(0.5, 0.5) or Vector2.new(0, 0.5)
		tab._icon.Position = compact and UDim2.fromScale(0.5, 0.5) or UDim2.new(0, 12, 0.5, 0)
	end
	for _, d in ipairs(self._dividers) do
		d.Visible = not compact
	end
	local f = self._footer
	if f then
		f.Frame.Position = UDim2.new(0, compact and 8 or 12, 1, -12)
		f.Frame.Size = UDim2.new(1, compact and -16 or -24, 0, compact and 44 or 52)
		f.Avatar.Position = compact and UDim2.new(0.5, -16, 0.5, -16) or UDim2.fromOffset(10, 10)
		f.Dot.Position = compact and UDim2.new(0.5, 12, 0.5, 12) or UDim2.fromOffset(40, 40)
		for _, o in ipairs(f.Extras) do
			o.Visible = not compact
		end
	end
	self._title.Size = UDim2.new(1, -54 - (compact and 260 or 330), 1, 0)
	if self._searchFrame then
		self._searchFrame.Size = UDim2.fromOffset(compact and 140 or 210, 32)
	end
end

-- Fits the window inside the viewport (real size shrink, no tiny text) and applies the layout.
function Window:_Fit()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local avail = Vector2.new(vp.X - 24, vp.Y - 24) / self.UserScale
	local w = math.floor(math.min(self._target.X, avail.X))
	local h = math.floor(math.min(self._target.Y, avail.Y))
	self.Root.Size = UDim2.fromOffset(w, h)
	self._scale.Scale = self.UserScale
	self:_Layout()
end

function Window:SetCompact(state)
	self.ForceCompact = state == true
	self.Compact = nil
	self:_Fit()
end

function Window:SetScale(v)
	self.UserScale = v
	self:_Fit()
end

function Window:SetVisible(state)
	self.Visible = state
	self.Root.Visible = state
	if self._syncFloating then
		self._syncFloating()
	end
end

function Window:Toggle()
	self:SetVisible(not self.Visible)
end

function Window:Notify(cfg)
	Lumen:Notify(cfg)
end

function Window:Destroy()
	for _, c in ipairs(self._conns) do
		c:Disconnect()
	end
	table.clear(self._conns)
	if self._mobile then
		self._mobile:Destroy()
	end
	self.Root:Destroy()
	local idx = table.find(Lumen.Windows, self)
	if idx then
		table.remove(Lumen.Windows, idx)
	end
	if type(self.OnClose) == "function" then
		Fire(self.OnClose)
	end
end

local function PaintTab(tab)
	local on = tab._selected
	Tween(tab._btn, { BackgroundTransparency = on and 0 or 1 }, TI.Fast)
	Tween(tab._label, { TextColor3 = on and Theme.Text or Theme.SubText }, TI.Fast)
	Tween(tab._icon, { ImageColor3 = on and Theme.Accent or Theme.SubText }, TI.Fast)
	Tween(tab._bar, { BackgroundTransparency = on and 0 or 1 }, TI.Fast)
end

function Window:SelectTab(tab)
	if self.CurrentTab == tab then
		return
	end
	local old = self.CurrentTab
	if old then
		old._selected = false
		old.Page.Visible = false
		PaintTab(old)
	end
	self.CurrentTab = tab
	tab._selected = true
	tab.Page.Visible = true
	PaintTab(tab)
	self._title.Text = tab.Name
	ApplyIcon(self._titleIcon, tab.Icon)
	tab:_Filter(self._query)
end

function Window:AddTabDivider(text)
	self._tabOrder = self._tabOrder + 1
	local l = Label(self._tabList, (text or ""):upper(), 10, Fonts.SemiBold, "Muted", {
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = self._tabOrder,
		Visible = not self.Compact,
	})
	Pad(l, 10, 6, 0, 0)
	table.insert(self._dividers, l)
end

function Window:AddTab(cfg)
	if type(cfg) == "string" then
		cfg = { Name = cfg }
	end
	cfg = cfg or {}
	self._tabOrder = self._tabOrder + 1

	local btn = Create("TextButton", {
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, Lumen.IsMobile and 42 or 36),
		BackgroundTransparency = 1,
		LayoutOrder = self._tabOrder,
		Parent = self._tabList,
	})
	Bind(btn, { BackgroundColor3 = "Element" })
	Corner(btn, 8)

	local tab = setmetatable({
		Window = self,
		Name = cfg.Name or "Tab",
		Icon = cfg.Icon,
		Sections = {},
		Searchable = {},
		_selected = false,
		_order = 0,
		_btn = btn,
	}, Tab)
	tab.Tab = tab

	tab._bar = Create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(3, 16),
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Parent = btn,
	})
	Bind(tab._bar, { BackgroundColor3 = "Accent" })
	Corner(tab._bar, 2)
	tab._icon = Icon(btn, cfg.Icon, 16, "SubText", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
	})
	Bind(tab._icon, {
		ImageColor3 = function()
			return tab._selected and Theme.Accent or Theme.SubText
		end,
	})
	tab._label = Label(btn, tab.Name, 13, Fonts.Medium, "SubText", {
		Position = UDim2.fromOffset(38, 0),
		Size = UDim2.new(1, -46, 1, 0),
	})
	Bind(tab._label, {
		TextColor3 = function()
			return tab._selected and Theme.Text or Theme.SubText
		end,
	})

	btn.MouseEnter:Connect(function()
		if not tab._selected then
			Tween(btn, { BackgroundTransparency = 0.6 }, TI.Fast)
		end
	end)
	btn.MouseLeave:Connect(function()
		if not tab._selected then
			Tween(btn, { BackgroundTransparency = 1 }, TI.Fast)
		end
	end)
	btn.MouseButton1Click:Connect(function()
		self:SelectTab(tab)
	end)

	local page = Create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		Parent = self._pages,
	})
	Bind(page, { ScrollBarImageColor3 = "Muted" })
	local gutter = Lumen.IsMobile and 10 or 16
	Pad(page, gutter, 2, gutter, 16)
	List(page, 10)
	tab.Page = page
	tab.Frame = page

	table.insert(self.Tabs, tab)
	if self.Compact then
		tab._label.Visible = false
		tab._icon.AnchorPoint = Vector2.new(0.5, 0.5)
		tab._icon.Position = UDim2.fromScale(0.5, 0.5)
	end
	if not self.CurrentTab then
		self:SelectTab(tab)
	end
	return tab
end

-- Built-in settings tab: accent color, UI key, scale, and the full config manager.
function Window:AddSettingsTab(cfg)
	cfg = cfg or {}
	local window = self
	local tab = self:AddTab({ Name = cfg.Name or "Settings", Icon = cfg.Icon or "settings" })

	local ui = tab:AddSection({ Title = "Interface", Icon = "palette" })
	ui:AddColorPicker({
		Title = "Accent color",
		Description = "Highlights, toggles and active controls",
		Default = Theme.Accent,
		Flag = "Lumen_Accent",
		Callback = function(c)
			Lumen:SetAccent(c)
		end,
	})
	ui:AddKeybind({
		Title = "Toggle UI",
		Description = "Show or hide this window",
		Default = self.ToggleKey,
		Flag = "Lumen_ToggleKey",
		Changed = function(k)
			if k then
				window.ToggleKey = k
			end
		end,
	})
	ui:AddSlider({
		Title = "UI scale",
		Min = 0.6,
		Max = 1.4,
		Increment = 0.05,
		Default = 1,
		Flag = "Lumen_Scale",
		Callback = function(v)
			window:SetScale(v)
		end,
	})

	local cs = tab:AddSection({ Title = "Configuration", Icon = "save" })
	if not FsOK() then
		cs:AddParagraph({
			Title = "Configs unavailable",
			Content = "This environment doesn't expose file functions (writefile / readfile), so settings can't be saved.",
		})
		return tab
	end

	local active = cs:AddLabel("Active config: " .. Config.Current)
	local nameBox = cs:AddTextbox({ Title = "Config name", Placeholder = "my-config" })
	local picker = cs:AddDropdown({
		Title = "Saved configs",
		Values = Config:List(),
		Placeholder = "Select a config",
		Searchable = false,
	})

	local function refresh()
		picker:Refresh(Config:List(), false)
		active:SetText("Active config: " .. Config.Current)
	end
	local function target()
		local n = CleanName(picker.Value or nameBox.Value)
		return n ~= "" and n or nil
	end

	cs:AddButtonRow({
		{
			Title = "Create",
			Icon = "file-plus",
			Callback = function()
				local n = CleanName(nameBox.Value)
				if n == "" then
					return Lumen:Notify({ Title = "Config", Content = "Enter a name first.", Type = "warning" })
				end
				local ok, err = Config:Save(n)
				Lumen:Notify({
					Title = "Config",
					Content = ok and ("Created '" .. n .. "'.") or ("Couldn't save: " .. tostring(err)),
					Type = ok and "success" or "error",
				})
				refresh()
			end,
		},
		{
			Title = "Save",
			Icon = "save",
			Callback = function()
				local n = target() or Config.Current
				local ok, err = Config:Save(n)
				Lumen:Notify({
					Title = "Config",
					Content = ok and ("Saved '" .. n .. "'.") or ("Couldn't save: " .. tostring(err)),
					Type = ok and "success" or "error",
				})
				refresh()
			end,
		},
		{
			Title = "Load",
			Icon = "download",
			Callback = function()
				local n = target()
				if not n then
					return Lumen:Notify({ Title = "Config", Content = "Select a config first.", Type = "warning" })
				end
				local ok, err = Config:Load(n)
				Lumen:Notify({
					Title = "Config",
					Content = ok and ("Loaded '" .. n .. "'.") or ("Couldn't load: " .. tostring(err)),
					Type = ok and "success" or "error",
				})
				refresh()
			end,
		},
		{
			Title = "Delete",
			Icon = "trash",
			Callback = function()
				local n = target()
				if not n then
					return
				end
				local ok = Config:Delete(n)
				Lumen:Notify({
					Title = "Config",
					Content = ok and ("Deleted '" .. n .. "'.") or "Nothing was deleted.",
					Type = ok and "success" or "warning",
				})
				picker:Set(nil, true)
				refresh()
			end,
		},
	})

	cs:AddToggle({
		Title = "Auto-save",
		Description = "Write changes to the active config as you make them",
		Default = Config.AutoSave,
		Callback = function(v)
			Config.AutoSave = v
		end,
	})
	cs:AddButton({
		Title = "Set as autoload",
		Description = "Loaded automatically the next time the script runs",
		Icon = "check",
		Callback = function()
			local n = target() or Config.Current
			local ok = Config:SetAutoload(n)
			Lumen:Notify({
				Title = "Autoload",
				Content = ok and ("'" .. n .. "' will load on startup.") or "Couldn't write autoload file.",
				Type = ok and "success" or "error",
			})
		end,
	})
	return tab
end

function Lumen:CreateWindow(cfg)
	cfg = cfg or {}
	local gui = self:_GetGui()

	Config.Folder = cfg.ConfigFolder or Config.Folder
	if cfg.AutoSave ~= nil then
		Config.AutoSave = cfg.AutoSave
	end
	if cfg.Accent then
		self:SetAccent(cfg.Accent)
	end

	local size = cfg.Size or UDim2.fromOffset(780, 520)
	local SB = 190

	local window = setmetatable({
		Tabs = {},
		_conns = {},
		_dividers = {},
		_tabOrder = 0,
		_query = "",
		_target = Vector2.new(size.X.Offset, size.Y.Offset),
		ForceCompact = cfg.Compact == true,
		UserScale = 1,
		Visible = true,
		ToggleKey = cfg.ToggleKey or Enum.KeyCode.RightShift,
		OnClose = cfg.OnClose,
	}, Window)
	table.insert(self.Windows, window)

	local root = Create("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = size,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	window.Root = root
	window._scale = Create("UIScale", { Parent = root })

	Create("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 56, 1, 56),
		BackgroundTransparency = 1,
		Image = "rbxassetid://6014261993",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 0.5,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450),
		ZIndex = 0,
		Parent = root,
	})

	local main = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = root,
	})
	Bind(main, { BackgroundColor3 = "Background" })
	Corner(main, 12)
	Stroke(main, "Stroke")

	-- Sidebar ---------------------------------------------------------------
	local sidebar = Create("Frame", {
		Size = UDim2.new(0, SB, 1, 0),
		BorderSizePixel = 0,
		Parent = main,
	})
	Bind(sidebar, { BackgroundColor3 = "Sidebar" })
	window._sidebar = sidebar
	local sideLine = Create("Frame", {
		Position = UDim2.fromOffset(SB, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BorderSizePixel = 0,
		Parent = main,
	})
	Bind(sideLine, { BackgroundColor3 = "Stroke" })
	window._sideLine = sideLine

	local sideHead = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 68),
		Parent = sidebar,
	})
	window._sideLogo = Icon(sideHead, cfg.Icon or "zap", 26, "Accent", { Position = UDim2.fromOffset(18, 21) })
	local sideText = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = sideHead,
	})
	window._sideText = sideText
	Label(sideText, cfg.Title or "Lumen UI", 14, Fonts.SemiBold, "Text", {
		Position = UDim2.fromOffset(56, 19),
		Size = UDim2.new(1, -66, 0, 17),
	})
	Label(sideText, cfg.Subtitle or ("v" .. Lumen.Version), 11, Fonts.Regular, "Muted", {
		Position = UDim2.fromOffset(56, 36),
		Size = UDim2.new(1, -66, 0, 14),
	})

	local tabList = Create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 72),
		Size = UDim2.new(1, 0, 1, -72 - 74),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 0,
		Parent = sidebar,
	})
	window._tabPad = Pad(tabList, 12, 4, 12, 4)
	List(tabList, 4)
	window._tabList = tabList

	if cfg.User ~= false then
		local foot = Create("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -12),
			Size = UDim2.new(1, -24, 0, 52),
			BorderSizePixel = 0,
			Parent = sidebar,
		})
		Bind(foot, { BackgroundColor3 = "Card" })
		Corner(foot, 10)
		Stroke(foot, "Stroke")
		local av = Create("ImageLabel", {
			Position = UDim2.fromOffset(10, 10),
			Size = UDim2.fromOffset(32, 32),
			BorderSizePixel = 0,
			Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150",
			Parent = foot,
		})
		Bind(av, { BackgroundColor3 = "Element" })
		Corner(av, 16)
		local dot = Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(10, 10),
			BorderSizePixel = 0,
			Parent = foot,
		})
		Bind(dot, { BackgroundColor3 = "Success" })
		Corner(dot, 5)
		Stroke(dot, "Card", 2)
		local n1 = Label(foot, LocalPlayer.DisplayName, 12, Fonts.SemiBold, "Text", {
			Position = UDim2.fromOffset(52, 9),
			Size = UDim2.new(1, -78, 0, 16),
		})
		local n2 = Label(foot, cfg.FooterText or ("@" .. LocalPlayer.Name), 11, Fonts.Regular, "Muted", {
			Position = UDim2.fromOffset(52, 26),
			Size = UDim2.new(1, -78, 0, 14),
		})
		local chev = Icon(foot, "chevron-right", 14, "Muted", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
		})
		window._footer = { Frame = foot, Avatar = av, Dot = dot, Extras = { n1, n2, chev } }
	end

	-- Content ---------------------------------------------------------------
	local content = Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(SB + 1, 0),
		Size = UDim2.new(1, -(SB + 1), 1, 0),
		Parent = main,
	})
	window._content = content
	local topbar = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 64),
		Parent = content,
	})
	window._titleIcon = Icon(topbar, nil, 22, "Accent", { Position = UDim2.fromOffset(22, 21) })
	window._title = Label(topbar, "", 19, Fonts.SemiBold, "Text", {
		Position = UDim2.fromOffset(54, 0),
		Size = UDim2.new(1, -54 - 330, 1, 0),
	})

	local function topButton(iconName, offsetX)
		local b = Create("TextButton", {
			AutoButtonColor = false,
			Text = "",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, offsetX, 0.5, 0),
			Size = UDim2.fromOffset(32, 32),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = topbar,
		})
		Bind(b, { BackgroundColor3 = "Element" })
		Corner(b, 8)
		Icon(b, iconName, 16, "SubText", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		b.MouseEnter:Connect(function()
			Tween(b, { BackgroundTransparency = 0 }, TI.Fast)
		end)
		b.MouseLeave:Connect(function()
			Tween(b, { BackgroundTransparency = 1 }, TI.Fast)
		end)
		return b
	end
	local closeBtn = topButton("x", -16)
	local minBtn = topButton("minus", -54)
	closeBtn.MouseButton1Click:Connect(function()
		window:Destroy()
	end)
	minBtn.MouseButton1Click:Connect(function()
		window:SetVisible(false)
		if cfg.MinimizeNotice ~= false then
			Lumen:Notify({
				Title = "Hidden",
				Content = window._mobile and "Tap the floating button to show the window again."
					or ("Press " .. KeyName(window.ToggleKey) .. " to show the window again."),
				Duration = 3,
			})
		end
	end)

	local searchBox
	if cfg.Search ~= false then
		local sf = Create("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -96, 0.5, 0),
			Size = UDim2.fromOffset(210, 32),
			BorderSizePixel = 0,
			Parent = topbar,
		})
		Bind(sf, { BackgroundColor3 = "Card" })
		window._searchFrame = sf
		Corner(sf, 8)
		local sstroke = Stroke(sf, "Stroke")
		Icon(sf, "search", 14, "Muted", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) })
		searchBox = Create("TextBox", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(32, 0),
			Size = UDim2.new(1, -40, 1, 0),
			Text = "",
			PlaceholderText = "Search",
			ClearTextOnFocus = false,
			TextSize = 12,
			FontFace = Fonts.Regular,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = sf,
		})
		Bind(searchBox, { TextColor3 = "Text", PlaceholderColor3 = "Muted" })
		searchBox.Focused:Connect(function()
			Tween(sstroke, { Color = Theme.Accent }, TI.Fast)
		end)
		searchBox.FocusLost:Connect(function()
			Tween(sstroke, { Color = Theme.Stroke }, TI.Fast)
		end)
		searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			window._query = searchBox.Text
			if window.CurrentTab then
				window.CurrentTab:_Filter(window._query)
			end
		end)
	end

	local pages = Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 64),
		Size = UDim2.new(1, 0, 1, -64),
		ClipsDescendants = true,
		Parent = content,
	})
	window._pages = pages

	-- Resize grip -------------------------------------------------------------
	if cfg.Resizable ~= false then
		local grip = Create("TextButton", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.fromOffset(18, 18),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 5,
			Parent = main,
		})
		Icon(grip, "grip", 10, "Muted", { Position = UDim2.fromOffset(6, 6), ZIndex = 5 })
		local resizing, startMouse, startSize = false, nil, nil
		grip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing, startMouse, startSize = true, input.Position, root.Size
			end
		end)
		window:_Connect(UserInputService.InputChanged, function(input)
			if
				resizing
				and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
			then
				local d = (input.Position - startMouse) / window._scale.Scale
				local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
				local w = math.clamp(startSize.X.Offset + d.X, 340, math.min(1400, vp.X - 24))
				local h = math.clamp(startSize.Y.Offset + d.Y, 260, math.min(900, vp.Y - 24))
				window._target = Vector2.new(w, h)
				root.Size = UDim2.fromOffset(w, h)
				window:_Layout()
			end
		end)
		window:_Connect(UserInputService.InputEnded, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if resizing then
					resizing = false
					window:_Fit()
				end
			end
		end)
	end

	-- Dragging ----------------------------------------------------------------
	local dragging, dragStart, startPos = false, nil, nil
	local function dragHandle(handle)
		handle.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging, dragStart, startPos = true, input.Position, root.Position
			end
		end)
	end
	dragHandle(sideHead)
	dragHandle(topbar)
	window:_Connect(UserInputService.InputChanged, function(input)
		if
			dragging
			and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
		then
			local d = input.Position - dragStart
			root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	window:_Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	-- Toggle key / mobile button / scale ------------------------------------------
	window:_Connect(UserInputService.InputBegan, function(input, gpe)
		if not gpe and window.ToggleKey and input.KeyCode == window.ToggleKey then
			window:Toggle()
		end
	end)
	-- Floating circle button -------------------------------------------------------
	-- Shown while the window is hidden. Tap to reopen, drag to move. Enabled by default on touch-only devices.
	--   FloatingButton = true | { Image = "rbxassetid://123" | 123, Size = 52, Position = UDim2, Always = false, Enabled = true }
	--   FloatingImage  = "rbxassetid://123"   (shorthand for FloatingButton.Image)
	local fb = cfg.FloatingButton
	if type(fb) ~= "table" then
		fb = { Enabled = fb }
	end
	local fbEnabled = fb.Enabled
	if fbEnabled == nil then
		fbEnabled = cfg.MobileButton == true or Lumen.IsMobile
	end
	if fbEnabled then
		local diameter = fb.Size or (Lumen.IsMobile and 52 or 48)
		local holder = Create("Frame", {
			Name = "FloatingButton",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = fb.Position or UDim2.new(0, 36, 0.5, 0),
			Size = UDim2.fromOffset(diameter, diameter),
			BackgroundTransparency = 1,
			ZIndex = 50,
			Parent = gui,
		})
		local pop = Create("UIScale", { Scale = 1, Parent = holder })

		local btn = Create("ImageButton", {
			AutoButtonColor = false,
			Size = UDim2.fromScale(1, 1),
			BorderSizePixel = 0,
			BackgroundTransparency = 0,
			ScaleType = Enum.ScaleType.Crop,
			ZIndex = 50,
			Parent = holder,
		})
		Bind(btn, { BackgroundColor3 = "Card" })
		Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = btn }) -- scale 1 = perfect circle
		local ring = Stroke(btn, "Accent", 2)
		ring.Transparency = 0.15

		local logo = fb.Image or cfg.FloatingImage
		local fallback
		local function setImage(id)
			if id == nil or id == "" then
				btn.Image = ""
				if not fallback then
					fallback = Icon(btn, cfg.Icon or "zap", math.floor(diameter * 0.42), "Accent", {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						ZIndex = 51,
					})
				end
				fallback.Visible = true
			else
				if fallback then
					fallback.Visible = false
				end
				btn.Image = type(id) == "number" and ("rbxassetid://" .. id) or tostring(id)
			end
		end
		setImage(logo)

		local always = fb.Always == true
		local function sync()
			local show = always or not window.Visible
			if show and not holder.Visible then
				holder.Visible = true
				pop.Scale = 0.6
				Tween(pop, { Scale = 1 }, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
			elseif not show then
				holder.Visible = false
			end
		end
		window._syncFloating = sync
		holder.Visible = always or not window.Visible

		-- tap vs drag
		local startPos, startUdim, moved
		btn.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				startPos, startUdim, moved = input.Position, holder.Position, false
				Tween(pop, { Scale = 0.92 }, TI.Fast)
			end
		end)
		window:_Connect(UserInputService.InputChanged, function(input)
			if
				startPos
				and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement)
			then
				local d = input.Position - startPos
				if d.Magnitude > 8 then
					moved = true
				end
				if moved and fb.Draggable ~= false then
					local vp = gui.AbsoluteSize
					local half = diameter / 2
					local x = math.clamp(startUdim.X.Offset + d.X, half, vp.X - half)
					local y = math.clamp(startUdim.Y.Offset + d.Y, half, vp.Y - half)
					holder.Position = UDim2.fromOffset(x, y)
				end
			end
		end)
		window:_Connect(UserInputService.InputEnded, function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				if startPos then
					Tween(pop, { Scale = 1 }, TI.Fast)
					if not moved then
						window:SetVisible(true)
					end
					startPos = nil
				end
			end
		end)

		window._mobile = holder
		function window:SetFloatingImage(id)
			setImage(id)
		end
	end
	if workspace.CurrentCamera then
		window:_Connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
			window:_Fit()
		end)
	end
	window:_Fit()

	return window
end

function Lumen:Unload()
	for i = #self.Windows, 1, -1 do
		self.Windows[i]:Destroy()
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
	table.clear(self.Options)
	table.clear(self.Flags)
	table.clear(Binds)
end

return Lumen
