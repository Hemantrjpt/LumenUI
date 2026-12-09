# Lumen UI — Documentation

Lumen UI is a single-file Roblox (Luau) UI library: a dark sidebar window with tabs, sections, a full set of controls, notifications, live info cards, theming, Lucide icons, JSON configs with auto-save, and a mobile layout.

- Library: `LumenUI.lua`
- Working example: `Example.lua`
- Version: `Lumen.Version` (1.0.0)

---

## Contents

1. [Quick start](#1-quick-start)
2. [Loading the library](#2-loading-the-library)
3. [Window](#3-window)
4. [Tabs and sections](#4-tabs-and-sections)
5. [Elements](#5-elements)
6. [Flags and configs](#6-flags-and-configs)
7. [Notifications](#7-notifications)
8. [Icons](#8-icons)
9. [Theming](#9-theming)
10. [Mobile support](#10-mobile-support)
11. [Cleanup and lifecycle](#11-cleanup-and-lifecycle)
12. [Full API reference](#12-full-api-reference)
13. [Environment requirements and limitations](#13-environment-requirements-and-limitations)
14. [Troubleshooting](#14-troubleshooting)
15. [Images and carousel](#15-images-and-carousel)
16. [Animations](#16-animations)
17. [Tooltips, disabled state and dependencies](#17-tooltips-disabled-state-and-dependencies)
18. [Theme presets and editor](#18-theme-presets-and-editor)
19. [Config import and export](#19-config-import-and-export)
20. [HUD overlay](#20-hud-overlay)
21. [Dependent dropdowns and refresh](#21-dependent-dropdowns-and-refresh)

---

## 1. Quick start

```lua
local Lumen = loadstring(game:HttpGet("https://raw.githubusercontent.com/Hemantrjpt/LumenUI/refs/heads/main/LumenUI.lua"))()

local Window = Lumen:CreateWindow({
	Title = "My Script",
	Subtitle = "v1.0",
	Icon = "zap",
	ConfigFolder = "MyScript",
})

local Main = Window:AddTab({ Name = "Main", Icon = "layout-grid" })
local Section = Main:AddSection({ Title = "General", Icon = "sliders-horizontal" })

Section:AddToggle({
	Title = "Enabled",
	Default = false,
	Flag = "Enabled",
	Callback = function(state)
		print("Enabled:", state)
	end,
})

Section:AddSlider({
	Title = "Speed",
	Min = 0, Max = 100, Increment = 1, Default = 16,
	Flag = "Speed",
	Callback = function(v) print(v) end,
})

Window:AddSettingsTab()   -- accent, UI key, scale, themes, config manager, import/export
Lumen:LoadAutoConfig()    -- call once, after every element exists
```

`Example.lua` shows every element and the Home page cards.

---

## 2. Loading the library

```lua

-- from a URL you host
local Lumen = loadstring(game:HttpGet("https://raw.githubusercontent.com/Hemantrjpt/LumenUI/refs/heads/main/LumenUI.lua"))()
```

The module returns the `Lumen` table. It creates its own `ScreenGui` on first use (via `gethui()`, then `CoreGui`, then `PlayerGui`, whichever works) with a randomized name.

---

## 3. Window

```lua
local Window = Lumen:CreateWindow(config)
```

### Window config

| Key | Type | Default | Description |
|---|---|---|---|
| `Title` | string | `"Lumen UI"` | Name in the sidebar header. |
| `Subtitle` | string | `"v1.0.0"` | Small text under the title. |
| `Icon` | icon | `"zap"` | Logo in the sidebar header and the fallback icon of the floating button. See [Icons](#8-icons). |
| `Size` | UDim2 | `780 x 520` offset | Preferred window size. It shrinks automatically to fit the screen. |
| `ToggleKey` | Enum.KeyCode | `RightShift` | Key that shows/hides the window. |
| `ConfigFolder` | string | `"Lumen"` | Folder in the executor workspace for configs. |
| `AutoSave` | boolean | `true` | Save the active config automatically when a flagged element changes. |
| `Accent` | Color3 | lime | Starting accent color. |
| `Compact` | boolean | `false` | Force the icon-only sidebar even on large windows. |
| `User` | boolean | `true` | Set `false` to hide the player card at the bottom of the sidebar. |
| `FooterText` | string | `"@Username"` | Second line of the player card. |
| `Search` | boolean | `true` | Set `false` to remove the search box. |
| `Resizable` | boolean | `true` | Set `false` to remove the resize grip. |
| `MinimizeNotice` | boolean | `true` | Show a toast explaining how to reopen after minimizing. |
| `FloatingButton` | boolean / table | touch devices only | Round floating logo shown while the window is hidden. See [Floating button](#floating-button). |
| `FloatingImage` | asset | `nil` | Shorthand for `FloatingButton.Image`. |
| `MobileButton` | boolean | `false` | Legacy switch; `true` forces the floating button on. |
| `ConfirmClose` | boolean | `true` | Ask "Close this window?" before the X button unloads the UI. |
| `ConfirmCloseText` | string | auto | Custom body text for that dialog. |
| `OnClose` | function | `nil` | Called after the window is destroyed. |

### Window behavior

- Drag by the sidebar header or the top bar.
- Minimize (`–`) hides the window; close (`x`) asks for confirmation, then unloads it.
- Resize with the grip in the bottom-right corner.
- **Size and position are saved** in the config (as a flagless built-in option), so the window reopens where you left it. If the screen is smaller than the saved size, the window shrinks to fit and still remembers the larger size.
- The search box filters the current tab's sections and elements by title/description.

### Window methods

| Method | Description |
|---|---|
| `Window:AddTab(config)` | Create a tab. Returns a [Tab](#4-tabs-and-sections). |
| `Window:AddTabDivider(text)` | Small uppercase heading between tabs in the sidebar. |
| `Window:AddSettingsTab(config?)` | Built-in tab with accent color, toggle key, UI scale, theme editor, config manager and import/export. `config`: `{ Name, Icon, Hud }`. |
| `Window:SelectTab(tab)` | Switch to a tab. |
| `Window:SetVisible(bool, instant?)` | Show or hide with the open/close animation (`instant = true` skips it). Also updates the floating button. |
| `Window:Toggle()` | Flip visibility. |
| `Window:SetScale(number)` | UI scale multiplier (0.6 to 1.4 is sensible). |
| `Window:SetCompact(bool)` | Force or release the icon-only sidebar. |
| `Window:SetFloatingImage(asset)` | Change the floating button image at runtime (only exists when the button is enabled). |
| `Window:Notify(config)` | Same as `Lumen:Notify`. |
| `Window:Close()` | Same as pressing X: shows the confirm dialog (unless `ConfirmClose = false`), then destroys. |
| `Window:Confirm(config)` | Show your own modal dialog inside the window. See below. |
| `Window:Destroy(instant?)` | Save pending changes, play the close animation, then remove the window and disconnect its events. |

Fields: `Window.Visible`, `Window.CurrentTab`, `Window.Tabs`, `Window.ToggleKey`, `Window.Compact`.

### Confirm dialog

```lua
Window:Confirm({
	Title = "Reset everything?",
	Content = "This puts every option back to its default.",
	Confirm = "Reset",      -- right button text (default "Confirm")
	Cancel = "Keep",        -- left button text (default "Cancel")
	Danger = true,          -- red confirm button + warning icon (default true); false = accent colored
	Icon = "triangle-alert",
	OnConfirm = function() end,
	OnCancel = function() end,
})
```

Clicking the dimmed background counts as cancel. Only one dialog can be open at a time.

---

## 4. Tabs and sections

```lua
local Tab = Window:AddTab({ Name = "Main", Icon = "layout-grid" })
local Section = Tab:AddSection({ Title = "General", Icon = "sliders-horizontal" })
```

- A **tab** is a scrolling page. A **section** is a titled card on that page.
- Every element method (`AddToggle`, `AddSlider`, and so on) works on both a tab and a section. Add elements to a tab directly if you don't want a card.
- `Tab:AddSection("Title")` also accepts a plain string.
- Search matches element titles, descriptions and section titles.

The Home-style cards (`AddProfileCard`, `AddStatsCard`, `AddServerCard`) are meant to be added to a tab directly.

---

## 5. Elements

Every control takes a config table. Shared keys:

| Key | Description |
|---|---|
| `Title` | Main text. |
| `Description` | Optional second line. |
| `Flag` | String name. Makes the value readable at `Lumen.Flags[Flag]` and saved in configs. |
| `IgnoreConfig` | `true` keeps a flagged element out of config files. |
| `Callback` | Function called when the value changes (and once at creation if a `Default` was given). |

Every element object returned has:

| Member | Description |
|---|---|
| `obj.Value` | Current value. |
| `obj:Get()` | Returns the current value (toggle, slider, dropdown, textbox, keybind, color picker). |
| `obj:Set(value, silent?)` | Set the value. `silent = true` skips the callback and auto-save. |
| `obj:SetTitle(text)` | Change the title. |
| `obj:SetVisible(bool)` | Show or hide the row. |
| `obj:Destroy()` | Remove the row and its flag. |

### Toggle

```lua
local t = Section:AddToggle({
	Title = "Auto farm",
	Description = "Optional text",
	Default = false,
	Flag = "AutoFarm",
	Callback = function(state) end,
})
t:Set(true)
```

### Slider

```lua
Section:AddSlider({
	Title = "Walk speed",
	Min = 0, Max = 200,
	Increment = 1,     -- 0.05 gives two decimals
	Default = 16,
	Suffix = " st/s",
	Flag = "WalkSpeed",
	Callback = function(value) end,
})
```

Drag the bar or click the number to type an exact value. The value snaps to `Increment` and clamps to `Min`/`Max`.

### Dropdown

```lua
-- single select
Section:AddDropdown({
	Title = "Mode",
	Values = { "Legit", "Balanced", "Aggressive" },
	Default = "Balanced",
	Flag = "Mode",
	Callback = function(value) end,       -- string
})

-- multi select with search
local d = Section:AddDropdown({
	Title = "Targets",
	Values = { "Players", "NPCs", "Chests" },
	Multi = true,
	Default = { "Players" },
	Searchable = true,                    -- default: true when more than 7 values
	MaxVisible = 6,                       -- rows before the list scrolls
	Placeholder = "Select targets",
	Flag = "Targets",
	Callback = function(list) end,        -- table of strings, in Values order
})

d:Refresh({ "New", "Values" }, true)      -- second arg keeps the current selection where still valid
d:Open(); d:Close(); d:Toggle()
```

Single select closes after a pick; set `CloseOnSelect = false` to keep it open.

### Textbox

```lua
Section:AddTextbox({
	Title = "Username",
	Placeholder = "Enter name...",
	Default = "",
	Numeric = false,      -- true restricts input to digits, ".", "-"
	ClearOnFocus = false,
	Flag = "Username",
	Callback = function(text) end,   -- fires on focus lost
	Finished = function(text) end,   -- fires only when Enter is pressed
})
```

Values are always strings; use `tonumber` for numeric boxes.

### Keybind

```lua
Section:AddKeybind({
	Title = "Action key",
	Default = Enum.KeyCode.E,
	Mode = "Press",                  -- "Press", "Toggle" or "Hold"
	Flag = "ActionKey",
	Callback = function(arg) end,    -- Press: no arg. Toggle/Hold: boolean state
	Changed = function(keyCode) end, -- fires when the user rebinds
})
```

Click the button, then press a key. Escape clears the binding. The saved value is the key name.

### Color picker

```lua
Section:AddColorPicker({
	Title = "ESP color",
	Default = Color3.fromRGB(94, 204, 126),
	Flag = "EspColor",
	Callback = function(color) end,
})
```

Saturation/value square, hue bar and a hex field. Saved as a hex string.

### Button

```lua
Section:AddButton({
	Title = "Run",
	Description = "Optional",
	Icon = "chevron-right",
	Style = "Primary",   -- optional, accent-filled
	Callback = function() end,
})
```

### Button row

```lua
Section:AddButtonRow({
	{ Title = "Copy",    Icon = "copy",        Callback = function() end },
	{ Title = "Refresh", Icon = "refresh-ccw", Callback = function() end },
	{ Title = "Shuffle", Icon = "shuffle",     Callback = function() end },
})
```

Equal-width icon tiles in one row, like the Rejoin / Hop / Lowest row in the reference.

### Label, paragraph, divider

```lua
local l = Section:AddLabel("Plain text")
l:SetText("Changed")

local p = Section:AddParagraph({ Title = "Heading", Content = "Body text that wraps." })
p:Set("New heading", "New body")

Section:AddDivider()
```

### Profile card

```lua
Tab:AddProfileCard({
	Caption = "WELCOME BACK",       -- optional
	Name = "Shin",                  -- default: your display name
	Handle = "@shin",               -- default: @username
	Image = nil,                    -- default: your avatar bust
	Version = "v1.0",
	Chips = { { Text = "v1.0", Icon = "zap", Accent = true, Callback = function() end } },
})
```

The default chips are a version badge and a "Name" button that hides your name and handle.

### Stats card

```lua
Tab:AddStatsCard()
```

Live FPS and ping bar graphs (min / avg / max), player count and session time. It updates twice a second and pauses while hidden.

### Server card

```lua
Tab:AddServerCard({
	Title = nil,    -- default: the game's name
	Buttons = {     -- optional; default is Rejoin + Job ID
		{ Title = "Rejoin", Icon = "refresh-ccw", Callback = function() end },
		{ Title = "Hop",    Icon = "shuffle",     Callback = function() end },
		{ Title = "Lowest", Icon = "users",       Callback = function() end },
		{ Title = "Job ID", Icon = "copy",        Callback = function() end },
	},
})
```

Shows the game icon, name, creator, player count, job ID and place ID. Only Rejoin and Job ID (copy) are built in. Server hop and lowest-population logic depend on your game and executor, so you supply those callbacks.

---

## 6. Flags and configs

### Flags

Give an element a `Flag` and it is:

1. Readable at `Lumen.Flags.YourFlag` (always the current value).
2. Reachable as an object at `Lumen.Options.YourFlag`, for example `Lumen.Options.Speed:Set(50)`.
3. Saved to and loaded from configs.

Elements without a `Flag` still work but are not saved.

Reserved flags used by the settings tab: `Lumen_Accent`, `Lumen_ToggleKey`, `Lumen_Scale`.

### Auto-save

When `AutoSave` is on and a flagged element changes through user input, the active config is written 0.75 seconds later (debounced, so dragging a slider is one write). Programmatic `Set(value, true)` does not trigger it.

The active config name defaults to `default` and changes when you save, create or load another config.

### Config files

```
<workspace>/<ConfigFolder>/configs/<name>.json
<workspace>/<ConfigFolder>/autoload.txt
```

### Loading on startup

```lua
-- after creating every element
Lumen:LoadAutoConfig()
```

It loads the config named in `autoload.txt` if that file exists, otherwise the active config (`default`). Loading before an element exists means that element is skipped, so call it last.

**Set autoload** in the settings tab saves the chosen config first (so the file is guaranteed to exist) and then records its name. The settings tab shows the current autoload, and **Clear autoload** removes it.

**What a loaded config restores:** every flagged element, the accent color, UI scale, toggle key, and the window's size and position.

**Callbacks and loading:** loading a config calls each element's callback with the loaded value, but only when the value differs from its default. An element's creation-time callback (from `Default`) only runs if nothing has already delivered a value, so your callback is never handed a stale default after a config loads, and never runs twice for the same value.

### Config API

```lua
local Config = Lumen.Config

Config:Save("name")        -- returns ok, err
Config:Load("name")        -- returns ok, err
Config:Delete("name")
Config:Exists("name")
Config:List()              -- sorted array of names
Config:SetAutoload("name") -- saves it first if needed; returns ok, err
Config:ClearAutoload()
Config:GetAutoload()       -- name or nil
Config:Flush()             -- write pending auto-save changes right now
Config.AutoSave = false
Config.Current             -- active config name
Config.Supported()         -- true if file functions exist
```

Names are limited to letters, digits, space, `-` and `_`. The settings tab provides Create / Save / Load / Delete buttons, an auto-save toggle and "Set as autoload".

---

## 7. Notifications

```lua
Lumen:Notify({
	Title = "Saved",
	Content = "Config saved.",
	Type = "success",     -- "info" (default), "success", "warning", "error"
	Icon = nil,           -- optional icon override
	Duration = 4,         -- seconds
})

Lumen:Notify("Quick message")   -- string shortcut, uses it as Content
```

Toasts stack in the bottom-right, slide in with a spring, slide out when done, and show a progress bar. On phones the stack narrows to fit the screen.

---

## 8. Icons

Anywhere an `Icon` is accepted you can pass:

| Value | Example |
|---|---|
| Lucide name | `"house"`, `"settings"`, `"refresh-ccw"` (also `"lucide:house"`) |
| Asset id string | `"rbxassetid://1234567890"` |
| Number | `1234567890` |
| Spritesheet table | `{ Url = "rbxassetid://...", ImageRectOffset = Vector2.new(..), ImageRectSize = Vector2.new(..) }` |
| Custom name | `Lumen.CustomIcons.logo = 1234567890`, then `Icon = "logo"` |

Lucide names are resolved through a loader fetched with `game:HttpGet` the first time an icon is requested. Browse names at lucide.dev.

```lua
Lumen:SetIconLibrary(myIconModule)   -- must expose GetAsset(name) -> { Url, ImageRectOffset, ImageRectSize }
Lumen.IconSource = "https://your-host/icons.lua"   -- change the loader URL before creating a window
```

If the loader can't be fetched, a warning is printed and icons stay blank; everything else still works.

---

## 9. Theming

```lua
Lumen:SetAccent(Color3.fromRGB(120, 160, 255))   -- also fixes text contrast on accent fills

Lumen:SetTheme({
	Background = Color3.fromRGB(20, 20, 24),
	Card = Color3.fromRGB(28, 28, 33),
})
```

`SetTheme` and `SetAccent` repaint every existing element immediately.

Theme keys: `Background`, `Sidebar`, `Card`, `Element`, `ElementHover`, `Stroke`, `Text`, `SubText`, `Muted`, `Accent`, `AccentText`, `ToggleOff`, `Success`, `Warning`, `Danger`.

The settings tab includes a live accent color picker, a theme preset dropdown and a full theme editor. See [section 18](#18-theme-presets-and-editor).

---

## 10. Mobile support

Lumen detects touch-only devices (`Lumen.IsMobile`) and adapts:

- **Fit to screen.** The window shrinks to fit the viewport and re-fits when it changes (rotation, resize). Text is never scaled down.
- **Compact layout.** Below about 640 px wide, or with `Compact = true`, the sidebar collapses to an icon-only rail and the search box narrows.
- **Touch targets.** Tabs and slider hit areas get taller on touch devices; page gutters get tighter.
- **No scroll fights.** While a finger drags a slider or color picker, the page's scrolling is paused so the control doesn't fight the scroll.
- **Touch dragging and resizing.** The window drags from the header and top bar, and resizes from the grip, with a finger.
- **Notifications.** Toasts narrow to the screen width.

### Floating button

A round logo that appears while the window is hidden. Tap to reopen, drag to reposition (it stays inside the screen). It is on by default on touch-only devices.

```lua
local Window = Lumen:CreateWindow({
	Title = "My Script",
	FloatingButton = {
		Enabled = true,                       -- force on for desktop too; false turns it off everywhere
		Image = "rbxassetid://1234567890",    -- your logo; a number also works
		Size = 52,                            -- diameter in pixels
		Position = UDim2.new(0, 36, 0.5, 0),  -- starting position (center point)
		Draggable = true,
		Always = false,                       -- true keeps it visible even while the window is open
	},
})

-- change it later
Window:SetFloatingImage("rbxassetid://9876543210")
```

The image is cropped into a circle with an accent ring. With no `Image` it shows the window `Icon`. Because a keyboard may not exist, the minimize toast on mobile tells people to tap the floating button.

Tips for the logo asset: use a square image, with the artwork centered, since the corners are cropped by the circle.

---

## 11. Cleanup and lifecycle

```lua
Window:Destroy()     -- one window
Lumen:Unload()       -- every window, the ScreenGui, all flags and options
```

Call `Lumen:Unload()` when your script re-executes so you don't stack duplicate windows:

```lua
if getgenv().MyScriptLumen then getgenv().MyScriptLumen:Unload() end
getgenv().MyScriptLumen = Lumen
```

---

## 12. Full API reference

### `Lumen`

| Member | Description |
|---|---|
| `Lumen:CreateWindow(config)` | Create a window. |
| `Lumen:Notify(config)` | Show a toast. |
| `Lumen:SetTheme(table)` | Override theme colors. |
| `Lumen:SetAccent(Color3)` | Set accent color. |
| `Lumen:ApplyTheme(name)` | Apply a built-in or added preset (`Lime`, `Midnight`, `Ocean`, `Rose`, `Light`). Returns boolean. |
| `Lumen:AddTheme(name, colors)` | Register your own preset. Missing keys fall back to `Lime`. |
| `Lumen:CreateHud(config)` | Create the draggable FPS/ping overlay. Returns a HUD object. |
| `Lumen.Config:Export()` | Returns a shareable `LUMEN1:...` string of the current settings. |
| `Lumen.Config:Import(string)` | Applies an exported string. Returns `true` or `false, reason`. |
| `Lumen.Themes` / `Lumen.ThemeOrder` | Preset tables and their display order. |
| `Lumen:SetIconLibrary(lib)` | Provide your own Lucide module. |
| `Lumen:LoadAutoConfig()` | Load autoload/default config. Returns boolean. |
| `Lumen:GetImage(source, callback)` | Resolve a link/asset to image content. `callback(content, err)`. |
| `Lumen:PreloadImages(list)` | Start downloading links in the background. |
| `Lumen:ClearImageCache()` | Delete cached downloads. |
| `Lumen:Unload()` | Destroy everything. |
| `Lumen.Flags` | `{ [flag] = value }`. |
| `Lumen.Options` | `{ [flag] = element object }`. |
| `Lumen.Config` | Config manager. |
| `Lumen.Theme` | Current theme table. |
| `Lumen.CustomIcons` | Name to icon map. |
| `Lumen.IconSource` | Lucide loader URL. |
| `Lumen.IsMobile` | `true` on touch-only devices. |
| `Lumen.Windows` | Array of open windows. |
| `Lumen.Version` | Version string. |

### Element methods (on Tab and Section)

`AddToggle`, `AddSlider`, `AddDropdown`, `AddTextbox`, `AddKeybind`, `AddColorPicker`, `AddButton`, `AddButtonRow`, `AddLabel`, `AddParagraph`, `AddDivider`, `AddProfileCard`, `AddStatsCard`, `AddServerCard`, `AddImage`, `AddCarousel`.

### Tab

`Tab:AddSection(config | string)`, plus all element methods. Fields: `Name`, `Icon`, `Sections`, `Page`.

---

## 13. Environment requirements and limitations

- **Executor functions used:** `loadstring`, `readfile` (to load the file), `game:HttpGet` (Lucide icons), `writefile` / `readfile` / `isfile` / `isfolder` / `makefolder` / `listfiles` / `delfile` (configs), `setclipboard` (Job ID button), `gethui` (optional, GUI parent), and for external images `request` (or `HttpGet`) plus `getcustomasset`. Missing ones degrade gracefully: no configs, blank icons, or a "clipboard unavailable" toast.
- **Roblox Studio:** works as a ModuleScript-style load with `PlayerGui` as the parent, but configs and HTTP icons are unavailable there unless you supply your own.
- **Shadow image:** the window shadow uses `rbxassetid://6014261993`; if that asset is unavailable you lose only the shadow.
- **Server hop / lowest players:** not built in (see [Server card](#server-card)).
- **Not yet run:** this version was written without access to a Luau interpreter or a Roblox client, so it has had a structural check only. Expect to report and fix a few runtime issues on first launch.

---

## 14. Troubleshooting

| Symptom | Likely cause and fix |
|---|---|
| Icons are blank | `game:HttpGet` blocked or the loader URL is down. Check the output for the `[Lumen] Lucide icon library...` warning, set `Lumen.IconSource`, or call `Lumen:SetIconLibrary`. |
| Settings aren't remembered | Element has no `Flag`, `IgnoreConfig` is set, the executor lacks `writefile`, or `LoadAutoConfig()` was called before the elements were created. |
| Callback runs at startup | Elements with a `Default` call their callback once on creation so your logic starts in sync (skipped if a loaded config already delivered a value). Guard it if you don't want that. |
| Autoload does nothing | Run **Set autoload** from the settings tab (it saves the config first), call `Lumen:LoadAutoConfig()` after all elements exist, and keep the same `ConfigFolder`. The settings tab's "Autoload:" line shows what is set. |
| Color / size / scale reset on rejoin | Fixed in this version: creation-time callbacks no longer overwrite a loaded config. Make sure `LoadAutoConfig()` runs and `AutoSave` is on. |
| Images show the "image" icon forever | Link isn't a direct PNG/JPG, the executor lacks `getcustomasset`/`writefile`, or the request was blocked. The placeholder shows the reason once it fails. |
| Config says "not found" | Names are sanitized (only letters, digits, space, `-`, `_`). Check `Config:List()`. |
| Window is off-screen or too big | It auto-fits the viewport. Reset position by re-running, or use a smaller `Size`. |
| Can't reopen on phone | Make sure the floating button is enabled (`FloatingButton.Enabled = true`) and not dragged under the Roblox top bar. |
| Duplicate windows after re-execute | Call `Lumen:Unload()` first (see [Cleanup](#11-cleanup-and-lifecycle)). |
| Callback errors | Callbacks run in protected threads; errors print as `[Lumen] callback error: ...` instead of breaking the UI. |

---

## 15. Images and carousel

Roblox can't display a web link directly, so Lumen downloads the image once, stores it in `<ConfigFolder>/cache`, and shows it through `getcustomasset`. After the first download it loads from disk instantly. While loading, a pulsing placeholder is shown; if it fails, the placeholder shows why.

**Works with:** direct links to **PNG, JPG or BMP** (for example `https://i.imgur.com/xxxx.png`, a Discord CDN `.png`, a GitHub raw file). Also asset ids (`rbxassetid://123` or `123`) and `rbxthumb://` links.
**Doesn't work with:** WebP, GIF, or pages that merely contain an image. The detected type comes from the file contents, not the link.
**Needs:** an executor with `request` (or `HttpGet`), `writefile` and `getcustomasset`.

Add images to any tab or section, so the Home tab is just `Home:AddCarousel(...)`.

### Single image

```lua
local banner = Tab:AddImage({
	Image = "https://example.com/banner.png",
	Height = 120,          -- default 160
	Fit = "Crop",          -- "Crop" (fill, default), "Fit" (show all), "Stretch"
	Corner = 10,
	Title = "Optional caption",
	Description = "Optional second line",
	Callback = function() end,   -- makes the whole image clickable
})

banner:Set("https://example.com/other.png")   -- swap the image later
banner:SetVisible(false)
banner:Destroy()
```

### Carousel

```lua
local gallery = Tab:AddCarousel({
	Height = 170,
	Images = {
		"https://example.com/1.png",                       -- plain link
		{ Image = "https://example.com/2.png", Title = "Update", Description = "Patch notes", Callback = function() end },
		"rbxassetid://1234567890",                         -- asset ids work too
	},
	Transition = "Slide",   -- "Slide" or "Fade"
	AutoPlay = true,
	Interval = 4,           -- seconds per slide
	Loop = true,            -- wrap from the last slide back to the first
	Arrows = true,          -- hover arrows on desktop, always visible on touch
	Dots = true,
	Fit = "Crop",
	Corner = 10,
	Changed = function(index, item) end,
})
```

| Method | Description |
|---|---|
| `gallery:Next()` / `gallery:Prev()` | Move one slide. |
| `gallery:GoTo(index)` | Jump to a slide (1-based). |
| `gallery:Play()` / `gallery:Pause()` | Control autoplay. |
| `gallery:SetImages(list)` | Replace all slides. |
| `gallery:SetVisible(bool)` / `gallery:Destroy()` | Show/hide or remove. |
| `gallery.Index` | Current slide. |

Behavior: swipe or drag to change slide, tap or click a slide to run its `Callback`, autoplay pauses while the mouse is over the carousel, while dragging, and while its tab isn't showing.

### Other ways to use remote images

```lua
Tab:AddProfileCard({ Image = "https://example.com/avatar.png" })   -- custom artwork on the profile card

Lumen:PreloadImages({ "https://example.com/1.png", "https://example.com/2.png" })   -- warm the cache
Lumen:GetImage("https://example.com/1.png", function(content, err)
	if content then someImageLabel.Image = content end
end)
Lumen:ClearImageCache()
```

---

## 16. Animations

| Where | Animation |
|---|---|
| Window open / hide / close | Fades and springs in (scale 0.92 to 1), fades and shrinks out; the shadow fades with it. |
| Tabs | The new page slides up while the content area fades in. |
| Confirm dialog | Background dims, card springs in, reverses on dismiss. |
| Notifications | Slide in from the right with a spring, slide out when done. |
| Buttons and tiles | Press in to 97% and spring back. |
| Toggles, dropdowns, color pickers | Knob slide, smooth open/close height. |
| Carousel | Eased slide or crossfade, animated dots, fading arrows. |
| Images | Pulsing placeholder, then fade-in once loaded. |
| Floating button | Pops in when the window hides. |

---

## 17. Tooltips, disabled state and dependencies

These options work on **every** element (toggle, slider, dropdown, button, keybind, and so on).

| Option | Description |
|---|---|
| `Tooltip = "text"` | Hover popup on desktop (after about 0.45 s). On touch, press and hold for half a second; scrolling cancels it. |
| `Disabled = true` | Row is dimmed and ignores input. Values can still be loaded from configs. |
| `ShowIf = spec` | Row is hidden until the condition is true. Hidden rows stay hidden while searching. |
| `EnableIf = spec` | Row is disabled until the condition is true. |

A `spec` can be any of:

```lua
ShowIf = "Advanced"                     -- the flag "Advanced" is truthy (a toggle that is on, a non-empty multi-select, ...)
ShowIf = "!Advanced"                    -- the flag is falsy
ShowIf = { "Mode", "Aggressive" }       -- the flag equals "Aggressive" (for a multi-select: contains "Aggressive")
ShowIf = { Flag = "Mode", Value = "Aggressive", Not = true }
EnableIf = function(flags)              -- any logic over Lumen.Flags
	return (flags.Speed or 0) > 50
end
```

Dependencies are re-evaluated whenever any element changes and after a config loads. The flag you point at needs a `Flag` on its element.

Methods on every element: `obj:SetDisabled(bool)`, `obj:SetVisible(bool)`, `obj:SetTooltip(text)`, plus the field `obj.Disabled`. `SetVisible` is the manual override; if the element also has `ShowIf`, the next re-evaluation wins.

---

## 18. Theme presets and editor

Built-in presets: `Lime` (default), `Midnight`, `Ocean`, `Rose`, `Light`.

```lua
Lumen:ApplyTheme("Midnight")

-- Your own preset. Any key you leave out falls back to Lime.
Lumen:AddTheme("Sunset", {
	Background = Color3.fromRGB(32, 24, 26),
	Accent = Color3.fromRGB(255, 120, 80),
	Accent2 = Color3.fromRGB(255, 190, 90),
})
Lumen:ApplyTheme("Sunset")
```

Preset keys: `Background`, `Sidebar`, `Card`, `Element`, `ElementHover`, `Stroke`, `Text`, `SubText`, `Muted`, `ToggleOff`, `Accent`, `Accent2`.

**Gradient accent.** Set `Theme.GradientOn = true` (or use the toggle in Settings) and slider fills and the active-tab bar blend from `Accent` to `Accent2`.

**Saved with the config.** The preset name, every color above (except the accent), the gradient switch and `Accent2` are stored in each config under the reserved key `Lumen_Theme`. The accent itself is stored by `Lumen_Accent`. Applying a preset also updates the accent picker, so both stay in sync.

**Settings tab.** `Window:AddSettingsTab()` adds a Theme section with a preset dropdown, color pickers for the main surfaces and text, the gradient toggle and the second accent color. Editing a color switches the dropdown to "Custom".

---

## 19. Config import and export

Share settings as a single text string.

```lua
local str = Lumen.Config:Export()       -- "LUMEN1:eyJ..." (window size and position are not included)
setclipboard(str)

local ok, err = Lumen.Config:Import(str)
if not ok then
	warn("Import failed: " .. err)
end
```

`Import` applies values to the matching flags, skips flags that no longer exist, re-evaluates `ShowIf`/`EnableIf`, and triggers auto-save. It works even when the executor has no file functions.

The Settings tab has a **Share** section: **Export** fills the box and copies to the clipboard when `setclipboard` exists; paste a string into the box and press **Import** to apply it.

---

## 20. HUD overlay

```lua
local Hud = Lumen:CreateHud({
	Title = "My Script",
	ShowFps = true,          -- default true
	ShowPing = true,         -- default true
	ShowKeybinds = true,     -- list keybinds that are currently active (Toggle / Hold mode)
	Draggable = true,        -- default true
	Position = UDim2.fromOffset(16, 16),
	Visible = true,
})

Hud:AddField(function() return "Kills " .. kills end)   -- custom live segment, refreshed twice a second
Hud:SetTitle("New title")
Hud:SetVisible(false)
Hud:Toggle()
Hud:Destroy()
```

The HUD closes together with the UI when the last window is closed or unloaded. Pass `KeepOnClose = true` to keep it on screen after the window is gone. Hiding the window with the toggle key never hides the HUD; use `Hud:SetVisible(false)` or the Settings toggle for that.

The first HUD you create remembers its dragged position in configs (`Lumen_HudPos`). Pass it to the settings tab for an on/off toggle that is saved too:

```lua
Window:AddSettingsTab({ Hud = Hud })
```

The HUD follows the theme and uses the same accent (or gradient) as the rest of the UI.

---

## 21. Dependent dropdowns and refresh

### Dependent dropdowns

A dropdown can take its list from another element. The parent needs a `Flag`.

```lua
Tab:AddDropdown({ Title = "Mission type", Values = { "Missions", "Raids" }, Flag = "MissionType" })

Tab:AddDropdown({
	Title = "Objective",
	DependsOn = "MissionType",
	Map = {
		Missions = { "Collect items", "Defeat the boss" },
		Raids = { "Clear waves", "Capture point" },
	},
	WaitText = "Pick a mission type first",   -- shown while the parent is empty
	Flag = "MissionObjective",
})
```

| Option | Description |
|---|---|
| `DependsOn = "Flag"` | Flag of the parent element (dropdown, toggle, textbox, any flag). |
| `Map = { [parentValue] = list }` | Static lists per parent value. |
| `Resolve = function(parentValue, flags)` | Computed list instead of `Map`. |
| `WaitText` | Placeholder while the dropdown is locked. |

Behavior:

- The dropdown is locked (dimmed) until the parent has a value, and its list updates the moment the parent changes.
- A selection that is still valid after the change is kept; otherwise it is cleared and the callback fires with `nil`.
- A multi-select parent gives the union of every chosen entry's list.
- Chains work: a dependent dropdown can be the parent of another one.
- Configs load parents first, so dependent values restore correctly. Auto-save and import/export work the same way.

### Refresh button and dynamic lists

```lua
Tab:AddDropdown({
	Title = "Target player",
	Values = function()                        -- a function is re-run on every refresh
		local out = {}
		for _, p in ipairs(game.Players:GetPlayers()) do out[#out + 1] = p.Name end
		return out
	end,
	Refreshable = true,                        -- shows a refresh icon on the row
	AutoRefresh = 5,                           -- optional: also refresh every 5 s while open
	-- OnRefresh = function() return {...} end -- alternative to a Values function
	Flag = "Target",
})
```

Methods: `dropdown:RefreshValues()` (runs `OnRefresh` / the `Values` function), `dropdown:SetValues(list)` (replace the list, keep valid selections, fire the callback if the value changed), and the existing `dropdown:Refresh(list, keep)` (no callback).

---

## 22. Rich text in labels

`AddLabel` and `AddParagraph` (title and content) support Roblox rich text, including after `SetText` / `Set`:

```lua
local status = Tab:AddLabel("Status: ok")
status:SetText('Status: <font color="#FF0000">banned</font>')
status:SetText("Status: <b>online</b> <i>(3 players)</i>")
```

Color names such as `#FFA500` or `rgb(255,165,0)` both work. Search ignores the tags. If you show text from users or the game (player names, chat), escape `<` and `&` first, because they are read as markup.

---

## 23. Window logo color

The logo in the sidebar header (`Icon` in `CreateWindow`) is tinted with the accent only when it is a Lucide name such as `"zap"`. A custom image (asset id, `rbxassetid://...` or a link) keeps its original colors. Pass `IconTint = true` to force the accent tint on an image, or `IconTint = false` to leave a Lucide icon uncolored.

---

## 24. Floating button logo

The logo is drawn inside the round button and clipped to the circle. It fills the circle by default; use `FloatingButton = { Image = ..., ScaleType = "Fit" }` to show the whole image instead. `Image` can be an asset id or a direct link (downloaded and cached). If an asset id doesn't load within a few seconds, a warning in the output explains it; the usual cause is a Decal id, so use the Image id.

If you don't set `FloatingButton.Image`, the window `Icon` is used when it is an image (asset id or link), at full size in the circle. Lucide names show as a small accent-colored icon instead.
