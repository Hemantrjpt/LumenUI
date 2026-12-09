--[[
	Lumen UI  -  v1.1.0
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
	Version = "1.1.0",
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
	-- optional gradient accent (Accent -> Accent2) used on slider fills and the active-tab bar
	Accent2 = Color3.fromRGB(70, 200, 150),
	GradientOn = false,
	Preset = "Lime",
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
local Gradients = {}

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
		if b[1] and b[1].Parent ~= nil then
			pcall(function()
				b[1][b[2]] = b[3]()
			end)
		end
	end
	for _, g in ipairs(Gradients) do
		if g.Parent ~= nil then
			g.Enabled = Theme.GradientOn == true
			g.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
		end
	end
end

-- Accent-colored fill that switches to an Accent -> Accent2 gradient when the theme enables it.
local function AccentFill(inst)
	local g = Instance.new("UIGradient")
	g.Enabled = Theme.GradientOn == true
	g.Color = ColorSequence.new(Theme.Accent, Theme.Accent2)
	g.Parent = inst
	table.insert(Gradients, g)
	Bind(inst, {
		BackgroundColor3 = function()
			return Theme.GradientOn and Color3.new(1, 1, 1) or Theme.Accent
		end,
	})
	return inst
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

-- Subtle press-in / spring-back feedback on a clickable.
local function Press(button, target)
	local s = Create("UIScale", { Parent = target })
	button.MouseButton1Down:Connect(function()
		Tween(s, { Scale = 0.97 }, TI.Fast)
	end)
	local function release()
		Tween(s, { Scale = 1 }, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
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
	local data = self:_Collect()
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
	self:_Apply(data)
	self.Current = name
	return true
end

-- Collects every serializable option into a plain table.
function Config:_Collect()
	local data = {}
	for flag, obj in pairs(Lumen.Options) do
		if not obj.Ignore and obj.Serialize then
			local ok, value = pcall(obj.Serialize, obj)
			if ok and value ~= nil then
				data[flag] = value
			end
		end
	end
	return data
end

-- Applies a table produced by _Collect. Unknown flags are skipped, so configs survive script updates.
function Config:_Apply(data)
	self.Loading = true
	local later = {}
	for flag, value in pairs(data) do
		local obj = Lumen.Options[flag]
		if obj and obj.Deserialize and not obj.Ignore then
			if obj.Dependent then
				later[#later + 1] = { obj, value }
			else
				pcall(obj.Deserialize, obj, value)
			end
		end
	end
	-- Dependent dropdowns need their parent's value first. Each pass resolves one level of a chain.
	for _ = 1, 3 do
		Lumen:_EvalDeps()
		for _, e in ipairs(later) do
			pcall(e[1].Deserialize, e[1], e[2])
		end
	end
	self.Loading = false
	Lumen:_EvalDeps()
end

-- Base64 (pure Luau, so it works in every executor) ------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64Rev = {}
for i = 1, #B64 do
	B64Rev[B64:byte(i)] = i - 1
end

local function B64Encode(data)
	local out = {}
	for i = 1, #data, 3 do
		local a, b, c = data:byte(i, i + 2)
		local n = bit32.lshift(a, 16) + bit32.lshift(b or 0, 8) + (c or 0)
		local c1 = bit32.rshift(n, 18) % 64
		local c2 = bit32.rshift(n, 12) % 64
		local c3 = bit32.rshift(n, 6) % 64
		local c4 = n % 64
		out[#out + 1] = B64:sub(c1 + 1, c1 + 1)
			.. B64:sub(c2 + 1, c2 + 1)
			.. (b and B64:sub(c3 + 1, c3 + 1) or "=")
			.. (c and B64:sub(c4 + 1, c4 + 1) or "=")
	end
	return table.concat(out)
end

local function B64Decode(text)
	text = text:gsub("[^%w%+/=]", "")
	local out = {}
	for i = 1, #text, 4 do
		local a, b, c, d = text:byte(i, i + 3)
		local va, vb = B64Rev[a], B64Rev[b]
		if va == nil or vb == nil then
			return nil
		end
		local vc, vd = c and B64Rev[c], d and B64Rev[d]
		local n = bit32.lshift(va, 18) + bit32.lshift(vb, 12) + bit32.lshift(vc or 0, 6) + (vd or 0)
		out[#out + 1] = string.char(bit32.rshift(n, 16) % 256)
		if vc then
			out[#out + 1] = string.char(bit32.rshift(n, 8) % 256)
		end
		if vd then
			out[#out + 1] = string.char(n % 256)
		end
	end
	return table.concat(out)
end

local EXPORT_PREFIX = "LUMEN1:"

-- Returns a shareable string for the current settings. Window size/position is left out.
function Config:Export()
	local data = self:_Collect()
	for flag in pairs(data) do
		if flag:sub(1, 12) == "Lumen_Window" then
			data[flag] = nil
		end
	end
	return EXPORT_PREFIX .. B64Encode(HttpService:JSONEncode(data))
end

-- Applies a string made by Config:Export. Returns true, or false + reason.
function Config:Import(text)
	if type(text) ~= "string" then
		return false, "no text given"
	end
	text = text:gsub("%s", "")
	if text:sub(1, #EXPORT_PREFIX) ~= EXPORT_PREFIX then
		return false, "not a Lumen config string"
	end
	local json = B64Decode(text:sub(#EXPORT_PREFIX + 1))
	if not json then
		return false, "string is damaged"
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(data) ~= "table" then
		return false, "string is damaged"
	end
	self:_Apply(data)
	Lumen:_Changed()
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

-- Marks a config to be loaded on startup. The config is saved first so the file is guaranteed to exist.
function Config:SetAutoload(name)
	if not FsOK() then
		return false, "file functions unavailable"
	end
	name = CleanName(name or self.Current)
	if name == "" then
		return false, "invalid name"
	end
	if not isfile(ConfigPath(name)) then
		local saved, err = self:Save(name)
		if not saved then
			return false, err
		end
	end
	local ok, err = pcall(function()
		EnsureFolders()
		writefile(Config.Folder .. "/autoload.txt", name)
	end)
	if not ok then
		return false, tostring(err)
	end
	return true
end

function Config:ClearAutoload()
	if FsOK() and isfile(Config.Folder .. "/autoload.txt") then
		pcall(writefile, Config.Folder .. "/autoload.txt", "")
		return true
	end
	return false
end

function Config:GetAutoload()
	if FsOK() and isfile(Config.Folder .. "/autoload.txt") then
		local ok, name = pcall(readfile, Config.Folder .. "/autoload.txt")
		if ok then
			name = CleanName(name)
			if name ~= "" then
				return name
			end
		end
	end
	return nil
end

-- Writes pending changes immediately (used before the window closes).
function Config:Flush()
	if Config._dirty and Config.AutoSave and FsOK() and not Config.Loading then
		Config._dirty = false
		Config:Save()
	end
end

-- Called by every option when the user changes it. Debounced so dragging a slider is one write.
function Lumen:_Changed()
	if self._EvalDeps then
		self:_EvalDeps()
	end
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
	local name = Config:GetAutoload()
	if not name or not Config:Exists(name) then
		name = Config.Current
	end
	if name and Config:Exists(name) then
		local ok = Config:Load(name)
		return ok
	end
	return false
end

--------------------------------------------------------------------------------
-- Remote images (any http/https link)
--------------------------------------------------------------------------------
-- Roblox can't display a URL directly. A link is downloaded once, written to
-- <ConfigFolder>/cache and shown through getcustomasset. Needs an HTTP function
-- (request / HttpGet), writefile and getcustomasset. Only PNG, JPG and BMP work.

local ImageMem = {} -- url -> content id for this session
local ImageWaiting = {} -- url -> { callbacks } while a download is in flight

local function UrlKey(url)
	local a, b = 5381, 52711
	for i = 1, #url do
		local c = string.byte(url, i)
		a = (a * 33 + c) % 4294967296
		b = (b * 31 + c + i) % 4294967296
	end
	return string.format("%08x%08x", a, b)
end

local function HttpBytes(url)
	local req = (type(request) == "function" and request)
		or (type(http_request) == "function" and http_request)
		or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
		or (type(fluxus) == "table" and type(fluxus.request) == "function" and fluxus.request)
	if req then
		local ok, res = pcall(req, { Url = url, Method = "GET" })
		if
			ok
			and type(res) == "table"
			and type(res.Body) == "string"
			and #res.Body > 0
			and (res.Success == true or res.StatusCode == 200)
		then
			return res.Body
		end
	end
	local ok, body = pcall(function()
		return game:HttpGet(url, true)
	end)
	if ok and type(body) == "string" and #body > 0 then
		return body
	end
	return nil
end

local function ImageType(b)
	if b:sub(1, 4) == "\137PNG" then
		return "png"
	elseif b:sub(1, 3) == "\255\216\255" then
		return "jpg"
	elseif b:sub(1, 2) == "BM" then
		return "bmp"
	elseif b:sub(1, 4) == "RIFF" and b:sub(9, 12) == "WEBP" then
		return nil, "WebP isn't supported by Roblox (use PNG or JPG)"
	elseif b:sub(1, 3) == "GIF" then
		return nil, "GIF isn't supported by Roblox (use PNG or JPG)"
	end
	return nil, "That link isn't a PNG or JPG image"
end

local function FetchImage(url)
	local asset = (type(getcustomasset) == "function" and getcustomasset)
		or (type(getsynasset) == "function" and getsynasset)
	if not asset or not FsOK() then
		return nil, "This executor can't load external images"
	end
	local dir = Config.Folder .. "/cache"
	pcall(function()
		EnsureFolders()
		if not isfolder(dir) then
			makefolder(dir)
		end
	end)
	local key = UrlKey(url)
	for _, ext in ipairs({ "png", "jpg", "bmp" }) do
		local p = dir .. "/" .. key .. "." .. ext
		if isfile(p) then
			local ok, content = pcall(asset, p)
			if ok and content then
				return content
			end
		end
	end
	local body = HttpBytes(url)
	if not body then
		return nil, "Download failed"
	end
	local ext, why = ImageType(body)
	if not ext then
		return nil, why
	end
	local path = dir .. "/" .. key .. "." .. ext
	if not pcall(writefile, path, body) then
		return nil, "Couldn't write the image cache"
	end
	local ok, content = pcall(asset, path)
	if ok and content then
		return content
	end
	return nil, "getcustomasset failed"
end

-- Resolves any image source to something an ImageLabel can show.
-- source: http(s) link | rbxassetid://id | number | rbxthumb:// | rbxasset://
-- callback(content, errorMessage) - runs immediately for non-links, after the download for links.
function Lumen:GetImage(source, callback)
	callback = callback or function() end
	if type(source) == "number" then
		return callback("rbxassetid://" .. source)
	end
	if type(source) ~= "string" or source == "" then
		return callback(nil, "No image")
	end
	if not source:find("^https?://") then
		return callback(source)
	end
	if ImageMem[source] then
		return callback(ImageMem[source])
	end
	if ImageWaiting[source] then
		table.insert(ImageWaiting[source], callback)
		return
	end
	ImageWaiting[source] = { callback }
	task.spawn(function()
		local ok, content, err = pcall(FetchImage, source)
		if not ok then
			content, err = nil, tostring(content)
		end
		local list = ImageWaiting[source]
		ImageWaiting[source] = nil
		if content then
			ImageMem[source] = content
		end
		for _, cb in ipairs(list or {}) do
			task.spawn(cb, content, err)
		end
	end)
end

-- Starts downloading links in the background so they're ready when a page opens.
function Lumen:PreloadImages(list)
	for _, src in ipairs(list or {}) do
		Lumen:GetImage(type(src) == "table" and (src.Image or src.Url) or src)
	end
end

function Lumen:ClearImageCache()
	table.clear(ImageMem)
	if FsOK() and type(listfiles) == "function" and type(delfile) == "function" then
		local dir = Config.Folder .. "/cache"
		if isfolder(dir) then
			for _, f in ipairs(listfiles(dir)) do
				pcall(delfile, f)
			end
		end
	end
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

-- Theme presets -------------------------------------------------------------------

local function RGB(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Lumen.ThemeOrder = { "Lime", "Midnight", "Ocean", "Rose", "Light" }
Lumen.Themes = {
	Lime = {
		Background = RGB(29, 29, 31), Sidebar = RGB(25, 25, 27), Card = RGB(34, 34, 36),
		Element = RGB(42, 42, 45), ElementHover = RGB(51, 51, 55), Stroke = RGB(52, 52, 56),
		Text = RGB(240, 240, 243), SubText = RGB(150, 150, 158), Muted = RGB(104, 104, 112),
		ToggleOff = RGB(66, 66, 72), Accent = RGB(158, 222, 52), Accent2 = RGB(70, 200, 150),
	},
	Midnight = {
		Background = RGB(14, 15, 22), Sidebar = RGB(11, 12, 18), Card = RGB(19, 20, 29),
		Element = RGB(26, 28, 40), ElementHover = RGB(34, 37, 53), Stroke = RGB(38, 41, 58),
		Text = RGB(232, 234, 246), SubText = RGB(138, 143, 168), Muted = RGB(92, 97, 120),
		ToggleOff = RGB(48, 51, 70), Accent = RGB(124, 140, 255), Accent2 = RGB(190, 120, 255),
	},
	Ocean = {
		Background = RGB(15, 24, 30), Sidebar = RGB(12, 20, 25), Card = RGB(20, 31, 38),
		Element = RGB(27, 41, 50), ElementHover = RGB(35, 53, 64), Stroke = RGB(40, 58, 70),
		Text = RGB(230, 244, 248), SubText = RGB(135, 164, 176), Muted = RGB(92, 118, 130),
		ToggleOff = RGB(48, 68, 80), Accent = RGB(56, 200, 220), Accent2 = RGB(80, 140, 255),
	},
	Rose = {
		Background = RGB(30, 24, 27), Sidebar = RGB(25, 20, 23), Card = RGB(36, 29, 33),
		Element = RGB(45, 36, 41), ElementHover = RGB(55, 44, 50), Stroke = RGB(62, 49, 56),
		Text = RGB(246, 238, 241), SubText = RGB(165, 146, 154), Muted = RGB(118, 100, 108),
		ToggleOff = RGB(74, 60, 67), Accent = RGB(240, 96, 140), Accent2 = RGB(255, 160, 90),
	},
	Light = {
		Background = RGB(242, 243, 246), Sidebar = RGB(232, 234, 238), Card = RGB(250, 250, 252),
		Element = RGB(255, 255, 255), ElementHover = RGB(238, 240, 244), Stroke = RGB(212, 215, 222),
		Text = RGB(28, 30, 36), SubText = RGB(98, 103, 114), Muted = RGB(146, 151, 162),
		ToggleOff = RGB(196, 200, 208), Accent = RGB(76, 146, 255), Accent2 = RGB(140, 100, 255),
	},
}

-- keys a theme owns (Accent is handled separately: it has its own picker + config flag)
local ThemeKeys = {
	"Background", "Sidebar", "Card", "Element", "ElementHover", "Stroke",
	"Text", "SubText", "Muted", "ToggleOff",
}

-- Applies a built-in preset. The accent goes through the Accent picker so it's saved like any change.
function Lumen:ApplyTheme(name)
	local preset = self.Themes[name]
	if not preset then
		return false
	end
	for _, k in ipairs(ThemeKeys) do
		Theme[k] = preset[k]
	end
	Theme.Accent2 = preset.Accent2
	Theme.Preset = name
	self:SetAccent(preset.Accent)
	local accent = self.Options.Lumen_Accent
	if accent and accent.Set then
		accent:Set(preset.Accent, true)
	end
	if self._themeSync then
		self._themeSync()
	end
	self:_Changed()
	return true
end

-- Registers a user-made preset (also usable from scripts).
function Lumen:AddTheme(name, colors)
	local base = {}
	for k, v in pairs(self.Themes.Lime) do
		base[k] = v
	end
	for k, v in pairs(colors) do
		base[k] = v
	end
	if not self.Themes[name] then
		table.insert(self.ThemeOrder, name)
	end
	self.Themes[name] = base
	if self._themeSync then
		self._themeSync(true)
	end
end

local function ColorToList(c)
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function ListToColor(t)
	if type(t) == "table" and #t >= 3 then
		return RGB(t[1], t[2], t[3])
	end
end

-- Pseudo-option so the theme travels with every config (Accent is stored by Lumen_Accent).
function Lumen:_RegisterTheme()
	if self.Options.Lumen_Theme then
		return
	end
	self.Options.Lumen_Theme = {
		Type = "Theme",
		Serialize = function()
			local colors = {}
			for _, k in ipairs(ThemeKeys) do
				colors[k] = ColorToList(Theme[k])
			end
			return {
				Preset = Theme.Preset,
				Gradient = Theme.GradientOn,
				Accent2 = ColorToList(Theme.Accent2),
				Colors = colors,
			}
		end,
		Deserialize = function(_, data)
			if type(data) ~= "table" then
				return
			end
			for _, k in ipairs(ThemeKeys) do
				local c = ListToColor(data.Colors and data.Colors[k])
				if c then
					Theme[k] = c
				end
			end
			Theme.Accent2 = ListToColor(data.Accent2) or Theme.Accent2
			Theme.GradientOn = data.Gradient == true
			Theme.Preset = type(data.Preset) == "string" and data.Preset or "Custom"
			Repaint()
			if Lumen._themeSync then
				Lumen._themeSync()
			end
		end,
	}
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

	-- The wrapper lets the list layout size the slot while the card itself slides in from the right.
	local wrap = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	card.Position = UDim2.new(0, 360, 0, 0)
	card.Parent = wrap
	wrap.Parent = holder
	Tween(card, { GroupTransparency = 0, Position = UDim2.new(0, 0, 0, 0) },
		TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
	Tween(bar, { Size = UDim2.new(0, 0, 0, 2) }, TweenInfo.new(duration, Enum.EasingStyle.Linear))

	task.delay(duration, function()
		if wrap.Parent then
			Tween(card, { GroupTransparency = 1, Position = UDim2.new(0, 360, 0, 0) },
				TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In))
			task.wait(0.32)
			wrap:Destroy()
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
	local entry = { Frame = frame, Text = tostring(text or ""):lower(), Section = self.Section }
	table.insert(self.Tab.Searchable, entry)
	return entry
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

-- Fires the creation-time callback for an element that has a Default, but only if the value
-- hasn't already been delivered (for example by a config that loaded first). It reads the
-- value when it runs, so a loaded config is never overwritten by the stale default.
local function InitFire(obj)
	task.defer(function()
		if not obj._fired and obj.Callback then
			Fire(obj.Callback, obj.Value)
		end
	end)
end

-- Tooltips ------------------------------------------------------------------------

local Tip

local function GetTip()
	if Tip and Tip.Frame.Parent then
		return Tip
	end
	local f = Create("Frame", {
		Name = "Tooltip",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 900,
		Parent = Lumen:_GetGui(),
	})
	Bind(f, { BackgroundColor3 = "Card" })
	Corner(f, 6)
	Stroke(f, "Stroke")
	Pad(f, 9, 6, 9, 6)
	local t = Label(f, "", 12, Fonts.Regular, "Text", {
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 901,
	})
	Create("UISizeConstraint", { MaxSize = Vector2.new(240, math.huge), Parent = t })
	Tip = { Frame = f, Text = t }
	return Tip
end

local function PlaceTip(x, y)
	local tip = GetTip()
	local vp = tip.Frame.Parent.AbsoluteSize
	local size = tip.Frame.AbsoluteSize
	tip.Frame.Position = UDim2.fromOffset(
		math.clamp(x, 6, math.max(6, vp.X - size.X - 6)),
		math.clamp(y, 6, math.max(6, vp.Y - size.Y - 6))
	)
end

local function ShowTip(text, x, y)
	local tip = GetTip()
	tip.Text.Text = text
	tip.Frame.Visible = true
	PlaceTip(x, y)
	-- size is computed a frame later, so clamp again once it exists
	task.defer(PlaceTip, x, y)
end

local function HideTip()
	if Tip and Tip.Frame.Parent then
		Tip.Frame.Visible = false
	end
end

-- Hover popup on desktop, long-press on touch.
local function AttachTooltip(row, getText)
	local token = 0
	row.MouseEnter:Connect(function()
		token += 1
		local mine = token
		task.delay(0.45, function()
			local text = getText()
			if mine == token and text and text ~= "" then
				local m = UserInputService:GetMouseLocation()
				ShowTip(text, m.X + 14, m.Y + 18)
			end
		end)
	end)
	row.MouseMoved:Connect(function()
		if Tip and Tip.Frame.Visible then
			local m = UserInputService:GetMouseLocation()
			PlaceTip(m.X + 14, m.Y + 18)
		end
	end)
	row.MouseLeave:Connect(function()
		token += 1
		HideTip()
	end)
	row.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		token += 1
		local mine = token
		task.delay(0.5, function()
			local text = getText()
			if mine == token and text and text ~= "" then
				ShowTip(text, row.AbsolutePosition.X + 12, row.AbsolutePosition.Y + row.AbsoluteSize.Y + 4)
				task.delay(2.5, function()
					if mine == token then
						HideTip()
					end
				end)
			end
		end)
	end)
	row.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and input.UserInputState == Enum.UserInputState.Change then
			-- finger moved: it's a scroll, not a long press
			token += 1
		end
	end)
	row.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			local mine = token
			task.delay(1.8, function()
				if mine == token then
					HideTip()
				end
			end)
		end
	end)
end

-- Dependencies (ShowIf / EnableIf) --------------------------------------------------

local Deps = {}

local function Truthy(v)
	if type(v) == "table" then
		return next(v) ~= nil
	end
	return v ~= nil and v ~= false
end

-- spec: "Flag" | "!Flag" | { "Flag", Value } | { Flag = "x", Value = v, Not = true } | function(flags) -> boolean
local function TestDep(spec)
	local kind = type(spec)
	if kind == "function" then
		local ok, res = pcall(spec, Lumen.Flags)
		return ok and res and true or false
	elseif kind == "string" then
		local negate = spec:sub(1, 1) == "!"
		local result = Truthy(Lumen.Flags[negate and spec:sub(2) or spec])
		return result ~= negate
	elseif kind == "table" then
		local flag = spec.Flag or spec[1]
		local want = spec.Value
		if want == nil then
			want = spec[2]
		end
		local v = Lumen.Flags[flag]
		local result
		if want == nil then
			result = Truthy(v)
		elseif type(v) == "table" then
			result = v[want] == true or table.find(v, want) ~= nil
		else
			result = v == want
		end
		if spec.Not then
			result = not result
		end
		return result
	end
	return true
end

function Lumen:_EvalDeps()
	for i = #Deps, 1, -1 do
		local d = Deps[i]
		if not d.obj.Row or d.obj.Row.Parent == nil then
			table.remove(Deps, i)
		else
			if d.link then
				d.link()
			end
			if d.show ~= nil then
				d.obj:SetVisible(TestDep(d.show))
			end
			if d.enable ~= nil then
				d.obj:SetDisabled(not TestDep(d.enable))
			end
		end
	end
end

local function Finish(obj, cfg, container, row, title)
	obj.Row = row
	obj.Title = cfg.Title
	if type(cfg.Callback) == "function" then
		local userCallback = cfg.Callback
		obj.Callback = function(...)
			obj._fired = true
			return userCallback(...)
		end
	end
	obj._entry = container:_Register(row, (cfg.Title or "") .. " " .. (cfg.Description or ""))
	if cfg.Flag then
		obj.Flag = cfg.Flag
		obj.Ignore = cfg.IgnoreConfig
		Lumen.Options[cfg.Flag] = obj
		Lumen.Flags[cfg.Flag] = obj.Value
	end

	-- Dimmed, input-blocking overlay used for the disabled state.
	local lock = Create("TextButton", {
		Name = "Lock",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = 50,
		Parent = row,
	})
	Bind(lock, { BackgroundColor3 = "Background" })
	Corner(lock, 8)

	obj.Disabled = false
	function obj:SetDisabled(state)
		state = state == true
		obj.Disabled = state
		lock.Visible = state
	end
	function obj:SetTitle(text)
		if title then
			title.Text = text
		end
	end
	function obj:SetVisible(state)
		obj._entry.Hidden = not state
		row.Visible = state
	end
	function obj:SetTooltip(text)
		cfg.Tooltip = text
	end
	function obj:Destroy()
		row:Destroy()
		if obj.Flag then
			Lumen.Options[obj.Flag] = nil
			Lumen.Flags[obj.Flag] = nil
		end
	end

	if cfg.Tooltip then
		AttachTooltip(row, function()
			return cfg.Tooltip
		end)
	end
	if cfg.Disabled then
		obj:SetDisabled(true)
	end
	if cfg.ShowIf ~= nil or cfg.EnableIf ~= nil then
		table.insert(Deps, { obj = obj, show = cfg.ShowIf, enable = cfg.EnableIf })
		task.defer(function()
			Lumen:_EvalDeps()
		end)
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
		RichText = true,
		TextTruncate = Enum.TextTruncate.None,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = self:_Next(),
	})
	self:_Register(l, tostring(text or ""):gsub("<[^>]+>", ""))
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
	local t = Label(box, cfg.Title or "", 13, Fonts.Medium, "Text", { RichText = true, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 17) })
	local c = Label(box, cfg.Content or "", 12, Fonts.Regular, "SubText", {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		RichText = true,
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

	Press(btn, row)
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
		Press(t, t)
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
		InitFire(obj)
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
	AccentFill(fill)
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
		InitFire(obj)
	end
	return obj
end

-- Dropdown (single / multi / searchable) -----------------------------------------

function Container:AddDropdown(cfg)
	cfg = cfg or {}
	local multi = cfg.Multi == true
	-- Values can be a list or a function returning one (re-run by the refresh button / obj:RefreshValues()).
	local function fetchValues()
		if type(cfg.Values) == "function" then
			local ok, res = pcall(cfg.Values)
			return ok and type(res) == "table" and res or {}
		end
		return cfg.Values or {}
	end
	local values = cfg.DependsOn and {} or fetchValues()
	local refreshable = cfg.Refreshable == true or type(cfg.OnRefresh) == "function"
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
		Position = UDim2.new(1, refreshable and -64 or -38, 0, HH / 2),
		Size = UDim2.fromOffset(refreshable and 156 or 180, 16),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local chevron = Icon(row, "chevron-down", 16, "SubText", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -22, 0, HH / 2),
	})

	local refreshBtn, refreshIcon
	if refreshable then
		refreshBtn = Create("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -46, 0, HH / 2),
			Size = UDim2.fromOffset(24, 24),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Parent = row,
		})
		refreshIcon = Icon(refreshBtn, "refresh-cw", 14, "SubText", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		})
		refreshBtn.MouseEnter:Connect(function()
			Tween(refreshIcon, { ImageColor3 = Theme.Accent }, TI.Fast)
		end)
		refreshBtn.MouseLeave:Connect(function()
			Tween(refreshIcon, { ImageColor3 = Theme.SubText }, TI.Fast)
		end)
	end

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
	local waiting = cfg.DependsOn ~= nil -- dependent dropdown with no parent choice yet
	local obj = { Type = "Dropdown", Multi = multi, Dependent = cfg.DependsOn ~= nil }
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
			valueLabel.Text = waiting and (cfg.WaitText or "Choose above first") or (cfg.Placeholder or "None")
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

	-- Replaces the list while keeping selections that are still valid; fires the callback if the value changed.
	function obj:SetValues(newValues)
		local before = HttpService:JSONEncode({ obj.Value })
		obj:Refresh(newValues, true)
		if HttpService:JSONEncode({ obj.Value }) ~= before then
			Fire(obj.Callback, obj.Value)
			Lumen:_Changed()
		end
	end
	-- Re-runs OnRefresh (or the Values function) and applies the result.
	function obj:RefreshValues()
		local list
		if type(cfg.OnRefresh) == "function" then
			local ok, res = pcall(cfg.OnRefresh, obj)
			if ok and type(res) == "table" then
				list = res
			end
		elseif type(cfg.Values) == "function" then
			list = fetchValues()
		end
		if list then
			if cfg.DependsOn then
				return -- dependent lists come from the parent, not from a refresh
			end
			obj:SetValues(list)
		end
		if refreshIcon then
			refreshIcon.Rotation = 0
			Tween(refreshIcon, { Rotation = 360 }, TI.Slow)
		end
	end
	if refreshBtn then
		refreshBtn.MouseButton1Click:Connect(function()
			obj:RefreshValues()
		end)
	end
	if type(cfg.AutoRefresh) == "number" and cfg.AutoRefresh > 0 then
		task.spawn(function()
			while row.Parent do
				task.wait(cfg.AutoRefresh)
				if open and row.Parent then
					obj:RefreshValues()
				end
			end
		end)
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
	if cfg.DependsOn then
		-- Parent choice -> this list. Map = { [parentValue] = { ... } } or Resolve = function(parentValue, flags).
		local lastKey
		local function resolve(pv)
			local function one(v)
				if cfg.Map then
					return cfg.Map[v] or {}
				elseif type(cfg.Resolve) == "function" then
					local ok, res = pcall(cfg.Resolve, v, Lumen.Flags)
					return ok and type(res) == "table" and res or {}
				end
				return {}
			end
			if type(pv) ~= "table" then
				return one(pv)
			end
			local out, seen = {}, {}
			for _, v in ipairs(pv) do -- multi-select parent: union of every chosen entry's list
				for _, item in ipairs(one(v)) do
					if not seen[item] then
						seen[item] = true
						out[#out + 1] = item
					end
				end
			end
			return out
		end
		local function link()
			local pv = Lumen.Flags[cfg.DependsOn]
			local key = HttpService:JSONEncode({ pv })
			if key == lastKey then
				return
			end
			lastKey = key
			local has = pv ~= nil and not (type(pv) == "table" and next(pv) == nil)
			waiting = not has
			obj:SetValues(has and resolve(pv) or {})
			if not has then
				obj:Close()
			end
			obj:SetDisabled(not has)
		end
		table.insert(Deps, { obj = obj, link = link })
		task.defer(function()
			Lumen:_EvalDeps()
		end)
	end
	if cfg.Default ~= nil then
		InitFire(obj)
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

	local obj = { Type = "Textbox", Value = box.Text, Input = box }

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

	local obj = { Type = "Keybind", Value = key, Active = false, Mode = mode }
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
		InitFire(obj)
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
		Image = (type(cfg.Image) == "string" and not cfg.Image:find("^https?://") and cfg.Image)
			or ("rbxthumb://type=AvatarBust&id=" .. LocalPlayer.UserId .. "&w=420&h=420"),
		Parent = panel,
	})
	if type(cfg.Image) == "string" and cfg.Image:find("^https?://") then
		-- external link: shows the avatar until the download finishes
		Lumen:GetImage(cfg.Image, function(content)
			if content and avatar.Parent then
				avatar.Image = content
			end
		end)
	elseif type(cfg.Image) == "number" then
		avatar.Image = "rbxassetid://" .. cfg.Image
	end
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

-- Images and carousel ---------------------------------------------------------------

local FitMap = { Crop = Enum.ScaleType.Crop, Fit = Enum.ScaleType.Fit, Stretch = Enum.ScaleType.Stretch }

local function NormalizeItem(item)
	if type(item) == "table" then
		return {
			Image = item.Image or item.Url or item.Source,
			Title = item.Title,
			Description = item.Description,
			Callback = item.Callback,
		}
	end
	return { Image = item }
end

-- Fills an ImageLabel from any source. A pulsing placeholder shows while loading and a message on failure.
-- Returns a setter so the same label can be pointed at a new source later.
local function LoadInto(img, source, fit)
	img.ScaleType = FitMap[fit or "Crop"] or Enum.ScaleType.Crop
	local ph = Create("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, Parent = img })
	Bind(ph, { BackgroundColor3 = "Element" })
	local icon = Icon(ph, "image", 24, "Muted", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
	})
	local msg = Label(ph, "", 11, Fonts.Regular, "Muted", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 20),
		Size = UDim2.new(1, -24, 0, 14),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	local pulse = TweenService:Create(
		icon,
		TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ ImageTransparency = 0.75 }
	)
	local current = 0

	local function set(src)
		current = current + 1
		local mine = current
		img.Image = ""
		img.ImageTransparency = 1
		ph.Visible = true
		msg.Visible = false
		ApplyIcon(icon, "image")
		if src == nil or src == "" then
			pulse:Cancel()
			icon.ImageTransparency = 0
			return
		end
		pulse:Play()
		Lumen:GetImage(src, function(content, err)
			if mine ~= current or img.Parent == nil then
				return
			end
			pulse:Cancel()
			icon.ImageTransparency = 0
			if content then
				img.Image = content
				ph.Visible = false
				Tween(img, { ImageTransparency = 0 }, TI.Slow)
			else
				ApplyIcon(icon, "image-off")
				msg.Text = err or "Image failed to load"
				msg.Visible = true
			end
		end)
	end
	set(source)
	return set
end

-- Dark gradient with a title (and optional description) across the bottom of an image.
local function Caption(parent, title, desc)
	local grad = Create("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, desc and 84 or 64),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = parent,
	})
	Create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.2), Parent = grad })
	Label(grad, title, 14, Fonts.SemiBold, "Text", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, desc and -32 or -14),
		Size = UDim2.new(1, -32, 0, 18),
		ZIndex = 4,
	})
	if desc then
		Label(grad, desc, 12, Fonts.Regular, "SubText", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 16, 1, -12),
			Size = UDim2.new(1, -32, 0, 16),
			ZIndex = 4,
		})
	end
	return grad
end

-- A single image from a link, asset id or thumbnail.
function Container:AddImage(cfg)
	if type(cfg) ~= "table" then
		cfg = { Image = cfg }
	end
	local card = Create("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, cfg.Height or 160),
		BorderSizePixel = 0,
		LayoutOrder = self:_Next(),
		Parent = self.Frame,
	})
	Bind(card, { BackgroundColor3 = "Element" })
	Corner(card, cfg.Corner or 10)
	Stroke(card, "Stroke")

	local img = Create("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = card,
	})
	local set = LoadInto(img, cfg.Image or cfg.Url, cfg.Fit)
	if cfg.Title then
		Caption(card, cfg.Title, cfg.Description)
	end
	if cfg.Callback then
		local b = Create("TextButton", {
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 6,
			Parent = card,
		})
		b.MouseButton1Click:Connect(function()
			Fire(cfg.Callback)
		end)
		Press(b, card)
	end
	self:_Register(card, (cfg.Title or "") .. " " .. (cfg.Description or ""))

	local obj = {}
	function obj:Set(src)
		set(src)
	end
	function obj:SetVisible(state)
		card.Visible = state
	end
	function obj:Destroy()
		card:Destroy()
	end
	return obj
end

-- Sliding (or fading) image gallery with dots, arrows, swipe and autoplay.
-- Images: list of links/ids, or { Image = link, Title = "...", Description = "...", Callback = fn }
function Container:AddCarousel(cfg)
	cfg = cfg or {}
	local window = self.Window
	local mode = cfg.Transition == "Fade" and "Fade" or "Slide"
	local interval = cfg.Interval or 4
	local loop = cfg.Loop ~= false
	local playing = cfg.AutoPlay ~= false

	local card = Create("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, cfg.Height or 170),
		BorderSizePixel = 0,
		LayoutOrder = self:_Next(),
		Parent = self.Frame,
	})
	Bind(card, { BackgroundColor3 = "Element" })
	Corner(card, cfg.Corner or 10)
	Stroke(card, "Stroke")

	local track = Create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = card })
	local hit = Create("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 6,
		Parent = card,
	})
	local dotsHolder = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(0, 0, 0, 6),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		ZIndex = 8,
		Parent = card,
	})
	List(dotsHolder, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	local items, slides, dotBtns = {}, {}, {}
	local index, n = 1, 0
	local timer, hovering, dragging = 0, false, false
	local obj = { Index = 1 }
	local arrows = {}

	local function paintDots()
		for i, d in ipairs(dotBtns) do
			local on = i == index
			Tween(d, {
				Size = UDim2.fromOffset(on and 18 or 6, 6),
				BackgroundColor3 = on and Theme.Accent or Color3.new(1, 1, 1),
				BackgroundTransparency = on and 0 or 0.45,
			}, TI.Normal)
		end
	end

	local function paintArrows()
		local on = hovering or Lumen.IsMobile
		for _, a in ipairs(arrows) do
			Tween(a.Button, { BackgroundTransparency = on and 0.45 or 1 }, TI.Fast)
			Tween(a.Icon, { ImageTransparency = on and 0 or 1 }, TI.Fast)
			a.Button.Active = on
		end
	end

	local function show(i, instant)
		if n == 0 then
			return
		end
		index = i
		obj.Index = i
		timer = 0
		if mode == "Slide" then
			local pos = UDim2.fromScale(-(i - 1), 0)
			if instant then
				track.Position = pos
			else
				Tween(track, { Position = pos }, TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out))
			end
		else
			for k, s in ipairs(slides) do
				local want = k == i and 0 or 1
				if instant then
					s.Frame.GroupTransparency = want
				else
					Tween(s.Frame, { GroupTransparency = want }, TweenInfo.new(0.6, Enum.EasingStyle.Quad))
				end
			end
		end
		paintDots()
		if not instant then
			Fire(cfg.Changed, i, items[i])
		end
	end

	local function build()
		for _, s in ipairs(slides) do
			s.Frame:Destroy()
		end
		for _, d in ipairs(dotBtns) do
			d:Destroy()
		end
		slides, dotBtns = {}, {}
		n = #items
		track.Size = mode == "Slide" and UDim2.fromScale(math.max(n, 1), 1) or UDim2.fromScale(1, 1)
		if index > n then
			index = math.max(n, 1)
		end
		for i, item in ipairs(items) do
			local f
			if mode == "Slide" then
				f = Create("Frame", {
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ClipsDescendants = true,
					Size = UDim2.fromScale(1 / n, 1),
					Position = UDim2.fromScale((i - 1) / n, 0),
					Parent = track,
				})
			else
				f = Create("CanvasGroup", {
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Size = UDim2.fromScale(1, 1),
					GroupTransparency = i == index and 0 or 1,
					Parent = track,
				})
			end
			local img = Create("ImageLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Parent = f,
			})
			LoadInto(img, item.Image, cfg.Fit)
			if item.Title then
				Caption(f, item.Title, item.Description)
			end
			slides[i] = { Frame = f }

			local d = Create("Frame", {
				Size = UDim2.fromOffset(6, 6),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
				LayoutOrder = i,
				ZIndex = 8,
				Parent = dotsHolder,
			})
			Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = d })
			dotBtns[i] = d
		end
		dotsHolder.Visible = cfg.Dots ~= false and n > 1
		for _, a in ipairs(arrows) do
			a.Button.Visible = cfg.Arrows ~= false and n > 1
		end
		show(index, true)
	end

	function obj:GoTo(i)
		if n == 0 then
			return
		end
		if loop then
			i = (i - 1) % n + 1
		else
			i = math.clamp(i, 1, n)
		end
		if i ~= index then
			show(i)
		end
	end
	function obj:Next()
		obj:GoTo(index + 1)
	end
	function obj:Prev()
		obj:GoTo(index - 1)
	end
	function obj:Play()
		playing = true
		timer = 0
	end
	function obj:Pause()
		playing = false
	end
	function obj:SetImages(list)
		items = {}
		for _, it in ipairs(list or {}) do
			table.insert(items, NormalizeItem(it))
		end
		index = 1
		build()
	end
	function obj:SetVisible(state)
		card.Visible = state
	end
	function obj:Destroy()
		card:Destroy()
	end

	for _, side in ipairs({ -1, 1 }) do
		local right = side == 1
		local b = Create("TextButton", {
			Text = "",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(right and 1 or 0, 0.5),
			Position = UDim2.new(right and 1 or 0, right and -10 or 10, 0.5, 0),
			Size = UDim2.fromOffset(32, 32),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 9,
			Parent = card,
		})
		Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = b })
		local ic = Icon(b, right and "chevron-right" or "chevron-left", 16, "Text", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ImageTransparency = 1,
			ZIndex = 10,
		})
		b.MouseButton1Click:Connect(function()
			if right then
				obj:Next()
			else
				obj:Prev()
			end
		end)
		table.insert(arrows, { Button = b, Icon = ic })
	end

	-- swipe / drag, and tap to run the slide's Callback
	local startX, moved = 0, false
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging, startX, moved = true, input.Position.X, false
		end
	end)
	window:_Connect(UserInputService.InputChanged, function(input)
		if
			dragging
			and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement)
		then
			local dx = input.Position.X - startX
			if math.abs(dx) > 6 then
				moved = true
			end
			if moved and mode == "Slide" and n > 1 then
				track.Position = UDim2.new(-(index - 1), dx, 0, 0)
			end
		end
	end)
	window:_Connect(UserInputService.InputEnded, function(input)
		if
			dragging
			and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1)
		then
			dragging = false
			local dx = input.Position.X - startX
			if moved and math.abs(dx) > 50 and n > 1 then
				if dx < 0 then
					obj:Next()
				else
					obj:Prev()
				end
				if mode == "Slide" and (not loop) then
					show(index)
				end
			elseif moved then
				show(index)
			else
				local item = items[index]
				if item and item.Callback then
					Fire(item.Callback, index, item)
				end
			end
		end
	end)

	-- hover detection + autoplay (pauses while hovering or dragging, and while the page isn't showing)
	task.spawn(function()
		while card.Parent do
			task.wait(0.1)
			if self.Tab.Page.Visible and window.Visible and card.Visible then
				if not Lumen.IsMobile then
					local m = UserInputService:GetMouseLocation()
					local p, s = card.AbsolutePosition, card.AbsoluteSize
					local inside = m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y
					if inside ~= hovering then
						hovering = inside
						paintArrows()
					end
				end
				if playing and not hovering and not dragging and n > 1 then
					timer = timer + 0.1
					if timer >= interval then
						obj:Next()
					end
				end
			end
		end
	end)
	paintArrows()

	obj:SetImages(cfg.Images)
	self:_Register(card, "")
	return obj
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
		e.Frame.Visible = show and not e.Hidden
		if show and not e.Hidden and e.Section then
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
	self:_Clamp()
end

-- Keeps the window fully reachable on screen (rotation, resolution change, restored position).
function Window:_Clamp()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local sz = self.Root.Size
	local s = self._scale.Scale
	local w, h = sz.X.Offset * s, sz.Y.Offset * s
	local pos = self.Root.Position
	local cx = pos.X.Scale * vp.X + pos.X.Offset
	local cy = pos.Y.Scale * vp.Y + pos.Y.Offset
	cx = math.clamp(cx, math.min(w / 2, vp.X / 2), math.max(vp.X - w / 2, vp.X / 2))
	cy = math.clamp(cy, math.min(h / 2, vp.Y / 2), math.max(vp.Y - h / 2, vp.Y / 2))
	self.Root.Position = UDim2.fromOffset(math.floor(cx), math.floor(cy))
end

-- Window size/position, stored in configs as a pseudo-option.
function Window:_GetState()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local pos = self.Root.Position
	local cx = pos.X.Scale * vp.X + pos.X.Offset
	local cy = pos.Y.Scale * vp.Y + pos.Y.Offset
	return {
		W = math.floor(self._target.X),
		H = math.floor(self._target.Y),
		X = math.floor(cx / math.max(vp.X, 1) * 10000) / 10000,
		Y = math.floor(cy / math.max(vp.Y, 1) * 10000) / 10000,
	}
end

function Window:_SetState(v)
	if type(v) ~= "table" then
		return
	end
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if tonumber(v.W) and tonumber(v.H) then
		self._target = Vector2.new(math.clamp(v.W, 340, 1400), math.clamp(v.H, 260, 900))
	end
	if tonumber(v.X) and tonumber(v.Y) then
		self.Root.Position = UDim2.fromOffset(v.X * vp.X, v.Y * vp.Y)
	end
	self:_Fit()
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

function Window:SetVisible(state, instant)
	state = state and true or false
	self.Visible = state
	self._visToken = (self._visToken or 0) + 1
	local token = self._visToken
	local main, pop, shadow = self._main, self._pop, self._shadow
	if state then
		self.Root.Visible = true
		if instant then
			main.GroupTransparency, pop.Scale, shadow.ImageTransparency = 0, 1, 0.5
		else
			main.GroupTransparency, pop.Scale, shadow.ImageTransparency = 1, 0.92, 1
			Tween(main, { GroupTransparency = 0 }, TI.Normal)
			Tween(pop, { Scale = 1 }, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
			Tween(shadow, { ImageTransparency = 0.5 }, TI.Slow)
		end
	elseif instant then
		self.Root.Visible = false
	else
		Tween(main, { GroupTransparency = 1 }, TI.Normal)
		Tween(pop, { Scale = 0.94 }, TI.Normal)
		Tween(shadow, { ImageTransparency = 1 }, TI.Normal)
		task.delay(0.24, function()
			if self._visToken == token and not self.Visible then
				self.Root.Visible = false
			end
		end)
	end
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

-- Small modal dialog inside the window.
-- cfg: Title, Content, Confirm (button text), Cancel (button text), Danger (red confirm), Icon, OnConfirm, OnCancel
function Window:Confirm(cfg)
	cfg = cfg or {}
	if self._confirm then
		return
	end
	local width = math.min(340, self.Root.Size.X.Offset - 40)

	local overlay = Create("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 100,
		Parent = self._main,
	})
	self._confirm = overlay

	local card = Create("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		GroupTransparency = 1,
		BorderSizePixel = 0,
		Parent = overlay,
	})
	Bind(card, { BackgroundColor3 = "Card" })
	Corner(card, 12)
	Stroke(card, "Stroke")
	local cardScale = Create("UIScale", { Scale = 0.9, Parent = card })

	local inner = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = card,
	})
	Pad(inner, 20, 20, 20, 18)
	List(inner, 8)

	local danger = cfg.Danger ~= false
	Icon(inner, cfg.Icon or "triangle-alert", 22, danger and "Warning" or "Accent", { LayoutOrder = 1 })
	Label(inner, cfg.Title or "Are you sure?", 15, Fonts.SemiBold, "Text", {
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 2,
	})
	if cfg.Content and cfg.Content ~= "" then
		Label(inner, cfg.Content, 12, Fonts.Regular, "SubText", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 3,
		})
	end

	local row = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 36),
		LayoutOrder = 4,
		Parent = inner,
	})
	List(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
	Create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 10), LayoutOrder = 3, Parent = inner })

	local closing = false
	local function dismiss(action)
		if closing then
			return
		end
		closing = true
		Tween(overlay, { BackgroundTransparency = 1 }, TI.Fast)
		Tween(card, { GroupTransparency = 1 }, TI.Fast)
		Tween(cardScale, { Scale = 0.94 }, TI.Fast)
		task.delay(0.16, function()
			if self._confirm == overlay then
				self._confirm = nil
			end
			overlay:Destroy()
			if action then
				Fire(action)
			end
		end)
	end

	local function button(text, order, primary)
		local b = Create("TextButton", {
			Text = text,
			AutoButtonColor = false,
			Size = UDim2.fromOffset(0, 34),
			AutomaticSize = Enum.AutomaticSize.X,
			BorderSizePixel = 0,
			TextSize = 13,
			FontFace = Fonts.Medium,
			LayoutOrder = order,
			Parent = row,
		})
		b.Size = UDim2.new(0, 0, 0, 34)
		Pad(b, 16, 0, 16, 0)
		Corner(b, 8)
		if primary then
			local base = danger and "Danger" or "Accent"
			Bind(b, { BackgroundColor3 = base })
			b.TextColor3 = danger and Color3.new(1, 1, 1) or Theme.AccentText
			b.MouseEnter:Connect(function()
				Tween(b, { BackgroundColor3 = Theme[base]:Lerp(Color3.new(1, 1, 1), 0.14) }, TI.Fast)
			end)
			b.MouseLeave:Connect(function()
				Tween(b, { BackgroundColor3 = Theme[base] }, TI.Fast)
			end)
		else
			Bind(b, { BackgroundColor3 = "Element", TextColor3 = "Text" })
			Stroke(b, "Stroke")
			Hover(b, b, "Element", "ElementHover")
		end
		return b
	end

	local cancelBtn = button(cfg.Cancel or "Cancel", 1, false)
	local okBtn = button(cfg.Confirm or "Confirm", 2, true)
	cancelBtn.MouseButton1Click:Connect(function()
		dismiss(cfg.OnCancel)
	end)
	okBtn.MouseButton1Click:Connect(function()
		dismiss(cfg.OnConfirm)
	end)
	overlay.MouseButton1Click:Connect(function()
		dismiss(cfg.OnCancel)
	end)

	Tween(overlay, { BackgroundTransparency = 0.5 }, TI.Normal)
	Tween(card, { GroupTransparency = 0 }, TI.Normal)
	Tween(cardScale, { Scale = 1 }, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
end

-- Asks before closing (unless ConfirmClose = false), then destroys the window.
function Window:Close()
	if self.ConfirmClose == false then
		return self:Destroy()
	end
	local saved = Config.AutoSave and FsOK()
	self:Confirm({
		Title = "Close this window?",
		Content = self.ConfirmCloseText
			or (saved and "The UI will be unloaded. Your settings are already saved to the active config." or "The UI will be unloaded and any unsaved changes will be lost."),
		Confirm = "Close",
		Cancel = "Keep open",
		Danger = true,
		OnConfirm = function()
			self:Destroy()
		end,
	})
end

function Window:Destroy(instant)
	if self._destroying then
		return
	end
	self._destroying = true
	Config:Flush()
	local function finish()
		for _, c in ipairs(self._conns) do
			c:Disconnect()
		end
		table.clear(self._conns)
		if self._mobile then
			self._mobile:Destroy()
		end
		if self._stateKey then
			Lumen.Options[self._stateKey] = nil
		end
		self.Root:Destroy()
		local idx = table.find(Lumen.Windows, self)
		if idx then
			table.remove(Lumen.Windows, idx)
		end
		-- the overlay belongs to the UI: it goes away with the last window unless KeepOnClose = true
		if #Lumen.Windows == 0 then
			for i = #(Lumen._huds or {}), 1, -1 do
				local h = Lumen._huds[i]
				if h and not h.KeepOnClose then
					h:Destroy()
				end
			end
		end
		if type(self.OnClose) == "function" then
			Fire(self.OnClose)
		end
	end
	if instant or not self.Visible then
		finish()
	else
		self:SetVisible(false)
		task.delay(0.26, finish)
	end
	if self._syncFloating then
		self._syncFloating()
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
	if old and self._pages then
		-- page slides up while the content area fades in
		tab.Page.Position = UDim2.fromOffset(0, 14)
		self._pages.GroupTransparency = 1
		Tween(tab.Page, { Position = UDim2.fromOffset(0, 0) }, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out))
		Tween(self._pages, { GroupTransparency = 0 }, TI.Normal)
	end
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
	AccentFill(tab._bar)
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
	if cfg.Hud then
		ui:AddToggle({
			Title = "Overlay",
			Description = "Show the FPS / ping strip",
			Default = cfg.Hud.Visible,
			Flag = "Lumen_HudVisible",
			Callback = function(v)
				cfg.Hud:SetVisible(v)
			end,
		})
	end

	-- Theme ---------------------------------------------------------------
	local th = tab:AddSection({ Title = "Theme", Icon = "paintbrush" })
	local syncing = false
	local pickers = {}

	local function currentPreset()
		return Lumen.Themes[Theme.Preset] and Theme.Preset or nil
	end
	local presetDD = th:AddDropdown({
		Title = "Preset",
		Description = "Custom colors below switch this to Custom",
		Values = Lumen.ThemeOrder,
		Default = currentPreset(),
		Placeholder = "Custom",
		Searchable = false,
		IgnoreConfig = true,
		Callback = function(v)
			if syncing or type(v) ~= "string" or v == Theme.Preset then
				return
			end
			Lumen:ApplyTheme(v)
		end,
	})

	local function markCustom()
		Theme.Preset = "Custom"
		syncing = true
		presetDD:Set(nil, true)
		syncing = false
		Lumen:_Changed()
	end

	local editable = {
		{ "Background", "Window background" },
		{ "Sidebar", "Sidebar" },
		{ "Card", "Cards" },
		{ "Element", "Controls" },
		{ "Stroke", "Borders" },
		{ "Text", "Text" },
		{ "SubText", "Secondary text" },
	}
	for _, def in ipairs(editable) do
		local key = def[1]
		pickers[key] = th:AddColorPicker({
			Title = def[2],
			Default = Theme[key],
			IgnoreConfig = true,
			Callback = function(c)
				if syncing or Theme[key] == c then
					return
				end
				local patch = { [key] = c }
				if key == "Element" then
					local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
					patch.ElementHover = c:Lerp(lum > 0.5 and Color3.new(0, 0, 0) or Color3.new(1, 1, 1), 0.07)
				end
				Lumen:SetTheme(patch)
				markCustom()
			end,
		})
	end

	local gradToggle = th:AddToggle({
		Title = "Gradient accent",
		Description = "Blend the accent into a second color on sliders and the tab bar",
		Default = Theme.GradientOn,
		Flag = "Lumen_ThemeGradient",
		IgnoreConfig = true,
		Callback = function(v)
			if syncing or Theme.GradientOn == v then
				return
			end
			Theme.GradientOn = v
			Lumen:SetTheme({})
			Lumen:_Changed()
		end,
	})
	local accent2 = th:AddColorPicker({
		Title = "Second accent color",
		Default = Theme.Accent2,
		IgnoreConfig = true,
		EnableIf = "Lumen_ThemeGradient",
		Callback = function(c)
			if syncing or Theme.Accent2 == c then
				return
			end
			Theme.Accent2 = c
			Lumen:SetTheme({})
			Lumen:_Changed()
		end,
	})

	Lumen._themeSync = function(listChanged)
		syncing = true
		if listChanged then
			presetDD:Refresh(Lumen.ThemeOrder, false)
		end
		presetDD:Set(currentPreset(), true)
		for key, picker in pairs(pickers) do
			picker:Set(Theme[key], true)
		end
		gradToggle:Set(Theme.GradientOn, true)
		accent2:Set(Theme.Accent2, true)
		syncing = false
		Lumen:_EvalDeps()
	end

	-- Share (import / export) ------------------------------------------------
	local function addShare()
		local sh = tab:AddSection({ Title = "Share", Icon = "share-2" })
		local box = sh:AddTextbox({
			Title = "Config string",
			Description = "Export fills this box. Paste a string here to import",
			Placeholder = "LUMEN1:...",
			IgnoreConfig = true,
		})
		sh:AddButtonRow({
			{
				Title = "Export",
				Icon = "upload",
				Callback = function()
					local str = Config:Export()
					box:Set(str, true)
					local copied = false
					if type(setclipboard) == "function" then
						copied = pcall(setclipboard, str)
					end
					Lumen:Notify({
						Title = "Export",
						Content = copied and "Config string copied to the clipboard."
							or "Copy the string from the box (clipboard isn't available here).",
						Type = copied and "success" or "info",
					})
				end,
			},
			{
				Title = "Import",
				Icon = "download",
				Callback = function()
					local text = box.Input and box.Input.Text or box.Value
					local ok, err = Config:Import(text)
					Lumen:Notify({
						Title = "Import",
						Content = ok and "Config applied." or ("Couldn't import: " .. tostring(err)),
						Type = ok and "success" or "error",
					})
				end,
			},
		})
	end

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

	local autoLabel
	local function refresh()
		picker:Refresh(Config:List(), false)
		active:SetText("Active config: " .. Config.Current)
		if autoLabel then
			autoLabel:SetText("Autoload: " .. (Config:GetAutoload() or "none"))
		end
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
	autoLabel = cs:AddLabel("Autoload: " .. (Config:GetAutoload() or "none"))
	cs:AddButtonRow({
		{
			Title = "Set autoload",
			Icon = "check",
			Callback = function()
				local n = target() or Config.Current
				local ok, err = Config:SetAutoload(n)
				Lumen:Notify({
					Title = "Autoload",
					Content = ok and ("'" .. n .. "' will load next time the script runs.")
						or ("Couldn't set autoload: " .. tostring(err)),
					Type = ok and "success" or "error",
				})
				refresh()
			end,
		},
		{
			Title = "Clear autoload",
			Icon = "x",
			Callback = function()
				local had = Config:GetAutoload() ~= nil
				Config:ClearAutoload()
				Lumen:Notify({
					Title = "Autoload",
					Content = had and "Autoload cleared. The active config loads instead." or "No autoload was set.",
					Type = had and "success" or "info",
				})
				refresh()
			end,
		},
	})
	addShare()
	return tab
end

function Lumen:CreateWindow(cfg)
	cfg = cfg or {}
	local gui = self:_GetGui()

	Config.Folder = cfg.ConfigFolder or Config.Folder
	self:_RegisterTheme()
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
		ConfirmClose = cfg.ConfirmClose ~= false,
		ConfirmCloseText = cfg.ConfirmCloseText,
	}, Window)
	table.insert(self.Windows, window)

	-- Window size/position is saved in configs like any other option.
	window._stateKey = "Lumen_Window" .. #self.Windows
	self.Options[window._stateKey] = {
		Type = "Window",
		Serialize = function()
			return window:_GetState()
		end,
		Deserialize = function(_, v)
			window:_SetState(v)
		end,
	}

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

	window._shadow = Create("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 56, 1, 56),
		BackgroundTransparency = 1,
		Image = "rbxassetid://6014261993",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450),
		ZIndex = 0,
		Parent = root,
	})

	-- A CanvasGroup so the whole window can fade and clip to its rounded corners.
	local main = Create("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Parent = root,
	})
	window._main = main
	window._pop = Create("UIScale", { Scale = 0.92, Parent = main })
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
	-- Lucide names are tinted with the accent. Your own image (asset id / link) keeps its real colors,
	-- unless you pass IconTint = true.
	local logoIsImage = cfg.Icon ~= nil and (type(cfg.Icon) ~= "string" or cfg.Icon:find("^rbxasset") ~= nil or cfg.Icon:find("^https?://") ~= nil)
	local logoTint = cfg.IconTint
	if logoTint == nil then
		logoTint = not logoIsImage
	end
	window._sideLogo = Icon(sideHead, cfg.Icon or "zap", 26, function()
		return logoTint and Theme.Accent or Color3.new(1, 1, 1)
	end, { Position = UDim2.fromOffset(18, 21) })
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
		window:Close()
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

	local pages = Create("CanvasGroup", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 64),
		Size = UDim2.new(1, 0, 1, -64),
		BorderSizePixel = 0,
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
		local resizing, startMouse, startSize, startRootPos = false, nil, nil, nil
		grip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing, startMouse, startSize, startRootPos = true, input.Position, root.Size, root.Position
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
				-- the window is center-anchored, so shift it to keep the top-left corner in place
				local s = window._scale.Scale
				root.Position = UDim2.new(
					startRootPos.X.Scale,
					startRootPos.X.Offset + (w - startSize.X.Offset) * s / 2,
					startRootPos.Y.Scale,
					startRootPos.Y.Offset + (h - startSize.Y.Offset) * s / 2
				)
				window:_Layout()
			end
		end)
		window:_Connect(UserInputService.InputEnded, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if resizing then
					resizing = false
					window:_Fit()
					Lumen:_Changed()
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
			if dragging then
				dragging = false
				window:_Clamp()
				Lumen:_Changed()
			end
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

		-- The image is drawn by the round button itself (UICorner clips it to the circle).
		-- ScaleType: "Crop" (default, fills the circle) or "Fit" (whole image visible, may leave empty edges).
		btn.ScaleType = fb.ScaleType == "Fit" and Enum.ScaleType.Fit or Enum.ScaleType.Crop

		local logo = fb.Image or cfg.FloatingImage
		-- No separate floating image? Reuse the window logo when it's an image (asset id / link), drawn full-size.
		-- Lucide names fall back to a small accent-colored icon in the middle.
		if logo == nil and cfg.Icon ~= nil then
			local ic = cfg.Icon
			if type(ic) == "number" or (type(ic) == "string" and (ic:find("^rbxasset") or ic:find("^https?://"))) then
				logo = ic
			end
		end
		local fallback
		local imageToken = 0
		local function setImage(id)
			imageToken += 1
			local mine = imageToken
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
				if type(id) == "string" and id:find("^https?://") then
					-- external link: download + cache, then show
					Lumen:GetImage(id, function(content)
						if mine == imageToken and content then
							btn.Image = content
						else
							warn("[Lumen] floating logo could not be loaded from the link")
						end
					end)
				else
					btn.Image = type(id) == "number" and ("rbxassetid://" .. id) or tostring(id)
					-- a Decal id (instead of an Image id) or a moderated asset never loads: say so instead of staying blank
					task.delay(4, function()
						if mine == imageToken and not btn.IsLoaded then
							warn("[Lumen] floating logo '" .. tostring(id) .. "' did not load. Use an Image asset id (not a Decal id).")
						end
					end)
				end
			end
		end
		setImage(logo)

		local always = fb.Always == true
		local function sync()
			local show = not window._destroying and (always or not window.Visible)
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
	window:SetVisible(true) -- plays the open animation

	return window
end

--------------------------------------------------------------------------------
-- HUD / watermark
--------------------------------------------------------------------------------

-- Small always-on strip: title, FPS, ping, optional custom fields and an active-keybind list.
-- Draggable; its position is saved in configs under "Lumen_HudPos".
function Lumen:CreateHud(cfg)
	cfg = cfg or {}
	local gui = self:_GetGui()
	local hud = { Visible = cfg.Visible ~= false, KeepOnClose = cfg.KeepOnClose == true, _conns = {}, _fields = {} }

	local frame = Create("Frame", {
		Name = "Hud",
		Position = cfg.Position or UDim2.fromOffset(16, 16),
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BorderSizePixel = 0,
		Visible = hud.Visible,
		ZIndex = 20,
		Parent = gui,
	})
	Bind(frame, { BackgroundColor3 = "Card" })
	Corner(frame, 8)
	Stroke(frame, "Stroke")
	local row = Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BorderSizePixel = 0,
		ZIndex = 21,
		Parent = frame,
	})
	Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})
	Pad(row, 12, 0, 12, 0)

	-- thin accent line, inset so it clears the rounded corners
	local accentLine = Create("Frame", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 0, 2),
		BorderSizePixel = 0,
		ZIndex = 22,
		Parent = frame,
	})
	AccentFill(accentLine)

	local order = 0
	local function segment(text, key, bold)
		order += 1
		return Label(row, text, 12, bold and Fonts.SemiBold or Fonts.Medium, key, {
			Size = UDim2.fromOffset(0, 28),
			AutomaticSize = Enum.AutomaticSize.X,
			TextTruncate = Enum.TextTruncate.None,
			LayoutOrder = order,
			ZIndex = 21,
		})
	end
	local function divider()
		order += 1
		local d = Create("Frame", {
			Size = UDim2.fromOffset(1, 12),
			BorderSizePixel = 0,
			LayoutOrder = order,
			ZIndex = 21,
			Parent = row,
		})
		Bind(d, { BackgroundColor3 = "Stroke" })
		return d
	end

	local title = segment(cfg.Title or "Lumen", "Accent", true)
	local fpsLabel, pingLabel
	if cfg.ShowFps ~= false then
		divider()
		fpsLabel = segment("-- fps", "Text")
	end
	if cfg.ShowPing ~= false then
		divider()
		pingLabel = segment("-- ms", "Text")
	end

	-- Key list under the strip.
	local keyFrame
	local keyLines = {}
	if cfg.ShowKeybinds then
		keyFrame = Create("Frame", {
			Name = "HudKeybinds",
			Position = UDim2.new(0, 0, 1, 6),
			Size = UDim2.fromOffset(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 20,
			Parent = frame,
		})
		Bind(keyFrame, { BackgroundColor3 = "Card" })
		Corner(keyFrame, 8)
		Stroke(keyFrame, "Stroke")
		Pad(keyFrame, 12, 6, 12, 6)
		Create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = keyFrame })
	end

	local function refreshKeys()
		if not keyFrame then
			return
		end
		local lines = {}
		for _, obj in pairs(Lumen.Options) do
			if obj.Type == "Keybind" and obj.Active and obj.Title and obj.Value then
				lines[#lines + 1] = obj.Title .. "  [" .. KeyName(obj.Value) .. "]"
			end
		end
		table.sort(lines)
		keyFrame.Visible = #lines > 0 and hud.Visible
		for i = 1, math.max(#lines, #keyLines) do
			if lines[i] then
				if not keyLines[i] then
					keyLines[i] = Label(keyFrame, "", 12, Fonts.Medium, "Text", {
						Size = UDim2.fromOffset(0, 16),
						AutomaticSize = Enum.AutomaticSize.X,
						TextTruncate = Enum.TextTruncate.None,
						LayoutOrder = i,
						ZIndex = 21,
					})
				end
				keyLines[i].Text = lines[i]
				keyLines[i].Visible = true
			elseif keyLines[i] then
				keyLines[i].Visible = false
			end
		end
	end

	-- Live values -------------------------------------------------------------
	local frames, elapsed, sinceKeys = 0, 0, 0
	table.insert(
		hud._conns,
		RunService.RenderStepped:Connect(function(dt)
			if not hud.Visible then
				return
			end
			frames += 1
			elapsed += dt
			sinceKeys += dt
			if elapsed >= 0.5 then
				if fpsLabel then
					fpsLabel.Text = math.floor(frames / elapsed + 0.5) .. " fps"
				end
				if pingLabel then
					local ok, ping = pcall(function()
						return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
					end)
					pingLabel.Text = (ok and math.floor(ping + 0.5) or 0) .. " ms"
				end
				for _, f in ipairs(hud._fields) do
					local ok, text = pcall(f.fn)
					f.label.Text = ok and tostring(text) or "?"
				end
				frames, elapsed = 0, 0
			end
			if sinceKeys >= 0.2 then
				sinceKeys = 0
				refreshKeys()
			end
		end)
	)

	-- Dragging ------------------------------------------------------------------
	local dragging, dragStart, startPos
	if cfg.Draggable ~= false then
		frame.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = input.Position
				startPos = frame.AbsolutePosition
			end
		end)
		table.insert(
			hud._conns,
			UserInputService.InputChanged:Connect(function(input)
				if
					dragging
					and (
						input.UserInputType == Enum.UserInputType.MouseMovement
						or input.UserInputType == Enum.UserInputType.Touch
					)
				then
					local vp = gui.AbsoluteSize
					local delta = input.Position - dragStart
					local x = math.clamp(startPos.X + delta.X, 0, math.max(0, vp.X - frame.AbsoluteSize.X))
					local y = math.clamp(startPos.Y + delta.Y, 0, math.max(0, vp.Y - frame.AbsoluteSize.Y))
					frame.Position = UDim2.fromOffset(x, y)
				end
			end)
		)
		table.insert(
			hud._conns,
			UserInputService.InputEnded:Connect(function(input)
				if
					dragging
					and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch)
				then
					dragging = false
					Lumen:_Changed()
				end
			end)
		)
	end

	-- API -------------------------------------------------------------------------
	hud.Frame = frame
	function hud:SetVisible(state)
		hud.Visible = state == true
		frame.Visible = hud.Visible
		if keyFrame and not hud.Visible then
			keyFrame.Visible = false
		end
	end
	function hud:Toggle()
		hud:SetVisible(not hud.Visible)
	end
	function hud:SetTitle(text)
		title.Text = text
	end
	-- Adds a custom live segment: hud:AddField(function() return "Kills: " .. kills end)
	function hud:AddField(fn)
		divider()
		local label = segment("...", "Text")
		table.insert(hud._fields, { fn = fn, label = label })
		return label
	end
	function hud:Destroy()
		for _, c in ipairs(hud._conns) do
			c:Disconnect()
		end
		frame:Destroy()
		for i, h in ipairs(Lumen._huds) do
			if h == hud then
				table.remove(Lumen._huds, i)
				break
			end
		end
		if Lumen.Options.Lumen_HudPos and Lumen._hudPrimary == hud then
			Lumen.Options.Lumen_HudPos = nil
			Lumen._hudPrimary = nil
		end
	end

	Lumen._huds = Lumen._huds or {}
	table.insert(Lumen._huds, hud)

	-- Position is remembered by the first HUD created.
	if not Lumen._hudPrimary then
		Lumen._hudPrimary = hud
		Lumen.Options.Lumen_HudPos = {
			Type = "HudPosition",
			Serialize = function()
				local p = frame.AbsolutePosition
				return { math.floor(p.X + 0.5), math.floor(p.Y + 0.5) }
			end,
			Deserialize = function(_, v)
				if type(v) == "table" and tonumber(v[1]) and tonumber(v[2]) then
					local vp = gui.AbsoluteSize
					frame.Position = UDim2.fromOffset(
						math.clamp(v[1], 0, math.max(0, vp.X - 40)),
						math.clamp(v[2], 0, math.max(0, vp.Y - 40))
					)
				end
			end,
		}
	end
	return hud
end

function Lumen:Unload()
	for i = #(self._huds or {}), 1, -1 do
		self._huds[i]:Destroy()
	end
	self._hudPrimary = nil
	for i = #self.Windows, 1, -1 do
		self.Windows[i]:Destroy(true)
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
	table.clear(self.Options)
	table.clear(self.Flags)
	table.clear(Binds)
	table.clear(Gradients)
	table.clear(Deps)
	Tip = nil
end

return Lumen
