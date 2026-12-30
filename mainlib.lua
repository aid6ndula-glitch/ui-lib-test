-- Panel 3.2 | Roblox client UI
-- Place this ModuleScript in ReplicatedStorage. Require it from a LocalScript.
-- No external assets, network calls, or UI created on require.
--[[
    local Panel = require(game:GetService("ReplicatedStorage"):WaitForChild("Panel"))
    local window = Panel:CreateWindow({Name = "Preferences", Theme = "Graphite"})
    local tab = window:CreateTab("General", "sliders")
    local switch = tab:CreateToggle({Name = "Show stats", Flag = "Stats", Callback = print})
    tab:CreateRangeSlider({Name = "Distance", Range = {0,100}, CurrentValue = {10,75}})
    tab:CreateSegmented({Name = "Quality", Options = {"Low", "Medium", "High"}})
    window:BuildSettingsTab()

    X folds the window into a top-center pill, then an icon. Tap either to open.
    Use ReopenIcon in CreateWindow to customize the launcher, or ReducedMotion=true
    for instant transitions. Right Shift toggles the window. Ctrl+F searches every tab.
    Set SearchAllTabs = false for local search. Use Escape to clear.
    switch:Set(true, true) suppresses callbacks. Use :Get(), :Reset(), :Lock(),
    :Unlock(), :SetVisible(bool), :OnChanged(fn), or :Destroy() on value controls.
    Flags are shared by this module; use unique names. Session profiles live in memory.
    ExportConfig / ImportConfig exchange JSON. RangeSlider and XYPad use {x,y} pairs.
    Icons: camera, audio, display, grid, keyboard, mark, person, settings, sliders,
    or an asset ID. Supply your own assets only if desired.
]]

local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Http = game:GetService("HttpService")
local Sound = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local U, px, pct = UDim2.new, UDim2.fromOffset, UDim2.fromScale
local V, C = Vector2.new, Color3.fromHex
local full, center = pct(1, 1), V(0.5, 0.5)
local black, white = C("000000"), C("ffffff")
local regular = Font.fromEnum(Enum.Font.BuilderSans)
local semibold = Font.fromEnum(Enum.Font.BuilderSansMedium)
local bold = Font.fromEnum(Enum.Font.BuilderSansBold)
local key = Enum.KeyCode
local mouse = Enum.UserInputType.MouseButton1
local touch = Enum.UserInputType.Touch
local Panel = {
	Version = "3.2.0",
	Font = regular,
	Flags = {},
	ConfigFolder = "Panel",
	Sounds = { Click = "", Notify = "", Toggle = "" },
	_windows = {},
	_fps = 0,
}
local Window, Tab, Control = {}, {}, {}
Window.__index, Tab.__index, Control.__index = Window, Tab, Control
local function clone(x)
	return if type(x) == "table" then table.clone(x) else x
end
local function remove(list, value)
	local i = table.find(list, value)
	if i then
		table.remove(list, i)
	end
end
local function fire(fn, ...)
	if type(fn) == "function" then
		task.spawn(fn, ...)
	end
end
local function play(kind)
	local id = Panel.Sounds[kind]
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.Parent = id, 0.35, Sound
	Debris:AddItem(s, 5)
	s:Play()
end
local function finite(n)
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end
local function trim(s)
	return tostring(s or ""):match("^%s*(.-)%s*$")
end
local function contains(s, q)
	return string.find(string.lower(s), q, 1, true) ~= nil
end
local function hex(c)
	return "#" .. c:ToHex():upper()
end
local function parseHex(s)
	local value = trim(s):gsub("^#", "")
	if #value == 3 then
		value = value:gsub(".", "%0%0")
	end
	if #value == 6 and value:match("^%x+$") then
		return C(value)
	end
	return nil
end
local function parentOf(p)
	if p then
		return p
	end
	assert(Players.LocalPlayer, "Panel needs a LocalScript or an explicit Parent")
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- A palette has separate surface, text, border and interaction colors. The accent
-- never doubles as the text color on a filled button.
local themes, names = {}, {}
local function bright(c)
	return c.R * 0.299 + c.G * 0.587 + c.B * 0.114 > 0.6
end
local function palette(accent, background, surface)
	local bg = background or C("181a1e")
	local light = bright(bg)
	local ink = light and C("1f242c") or C("f2f3f5")
	local row = surface or (light and white or C("22252a"))
	return {
		bg = bg,
		row = row,
		side = light and bg:Lerp(ink, 0.035) or bg:Lerp(black, 0.19),
		text = ink,
		sub = bg:Lerp(ink, light and 0.73 or 0.68),
		faint = bg:Lerp(ink, 0.56),
		border = bg:Lerp(ink, 0.145),
		line = bg:Lerp(ink, 0.10),
		field = light and bg:Lerp(ink, 0.025) or bg:Lerp(black, 0.09),
		hover = row:Lerp(ink, 0.065),
		track = bg:Lerp(ink, 0.25),
		accent = accent,
		onAccent = bright(accent) and C("101b1b") or white,
		accentText = accent:Lerp(ink, (light == bright(accent)) and 0.48 or 0.06),
		selected = bg:Lerp(accent, light and 0.13 or 0.105),
		bad = light and C("ba303b") or C("ff8d8d"),
		top = accent,
		bottom = accent:Lerp(bg, 0.1),
		lip = accent:Lerp(bg, 0.4),
	}
end
function Panel:RegisterTheme(name, top, bottom, lip, bg, row)
	if type(top) == "table" then
		local t = top
		top, bg, row = t.Accent or t.accent, t.Background or t.bg, t.Surface or t.row
	end
	assert(type(name) == "string" and typeof(top) == "Color3", "Expected theme name and accent Color3")
	local t = palette(top, bg, row)
	t.bottom, t.lip = bottom or t.bottom, lip or t.lip
	if not themes[name] then
		table.insert(names, name)
	end
	themes[name] = t
end
function Panel:GetThemeNames()
	return table.clone(names)
end
for _, def in ipairs({
	{ "Graphite", "87dfc1" },
	{ "Ink", "9ab6ff", "151922", "1f2531" },
	{ "Paper", "186951", "f2f4f5", "ffffff" },
	{ "Sand", "965129", "f5f1e9", "fffdf9" },
	{ "Slate", "b7c7d8", "161b21", "20272f" },
	{ "Midnight", "aba7ff", "111324", "1c1f34" },
	{ "Obsidian", "dedee6", "0f1011", "191a1d" },
	{ "Stone", "bfc4cc" },
	{ "Ocean", "69beff" },
	{ "Cobalt", "859fff" },
	{ "Ice", "9ee2ff" },
	{ "Amethyst", "c3a4ff" },
	{ "Rose", "fc90ad" },
	{ "Sakura", "ecaccc" },
	{ "Sunset", "ff9c79" },
	{ "Copper", "e8ab81" },
	{ "Gold", "eec476" },
	{ "Red", "fb8686" },
	{ "Lava", "ff765e" },
	{ "Green", "87df98" },
	{ "Emerald", "61d6a6" },
	{ "Toxic", "bbeb63" },
	{ "Grass", "9ed483" },
	{ "Dirt", "cd9f80" },
	{ "Wood", "deb28e" },
}) do
	Panel:RegisterTheme(def[1], C(def[2]), nil, nil, def[3] and C(def[3]), def[4] and C(def[4]))
end
Panel.CurrentAccent = themes.Graphite
local function tone(t, name, fallback)
	if typeof(name) == "Color3" then
		return name
	end
	if name == "Accent" then
		return t.accent
	end
	if themes[name] then
		return themes[name].accent
	end
	return t[name] or t[fallback or "accent"]
end
local function recolor(t, role)
	if type(role) == "function" then
		return role(t)
	end
	return tone(t, role)
end
local function new(class, parent, props)
	local object = Instance.new(class)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
		object.BackgroundTransparency = 1
	end
	for k, v in pairs(props or {}) do
		object[k] = v
	end
	object.Parent = parent
	return object
end
local function screen(p, name, order)
	return new(
		"ScreenGui",
		p,
		{
			Name = name,
			DisplayOrder = order,
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		}
	)
end
local function anim(w, object, props, seconds)
	if w.reduced or seconds == 0 then
		for k, v in pairs(props) do
			object[k] = v
		end
	else
		Tweens:Create(
			object,
			TweenInfo.new(seconds or 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			props
		):Play()
	end
end
local function scope(t)
	return { accent = t, paints = setmetatable({}, { __mode = "k" }) }
end
local function paint(w, obj, prop, role, smooth)
	local record = w.paints[obj]
	if not record then
		record = {}
		w.paints[obj] = record
	end
	record[prop] = role
	local color = recolor(w.accent, role)
	if smooth then
		anim(w, obj, { [prop] = color })
	else
		obj[prop] = color
	end
end
local function bg(w, object, role, smooth)
	paint(w, object, "BackgroundColor3", role, smooth)
end
local function fg(w, object, role, smooth)
	paint(w, object, "TextColor3", role, smooth)
end
local function repaint(w, theme)
	w.accent = theme
	for obj, record in pairs(w.paints) do
		if obj.Parent then
			for prop, role in pairs(record) do
				obj[prop] = recolor(theme, role)
			end
		else
			w.paints[obj] = nil
		end
	end
end
local function corner(obj, radius)
	if radius and radius > 0 then
		new("UICorner", obj, { CornerRadius = UDim.new(0, radius) })
	end
end
local function outline(w, obj, role, width)
	local stroke =
		new("UIStroke", obj, { Thickness = width or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	paint(w, stroke, "Color", role or "border")
	return stroke
end
local function frame(w, parent, name, pos, size, role, radius, z)
	local f = new("Frame", parent, { Name = name, Position = pos, Size = size, ZIndex = z or 1 })
	if role then
		f.BackgroundTransparency = 0
		bg(w, f, role)
	end
	corner(f, radius)
	return f
end
local function pad(obj, x, y, right, bottom)
	return new(
		"UIPadding",
		obj,
		{
			PaddingLeft = UDim.new(0, x),
			PaddingRight = UDim.new(0, right or x),
			PaddingTop = UDim.new(0, y),
			PaddingBottom = UDim.new(0, bottom or y),
		}
	)
end
local function stack(obj, spacing)
	return new(
		"UIListLayout",
		obj,
		{ SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, spacing) }
	)
end
local function scroller(w, parent, name, pos, size, gap)
	local box = new(
		"ScrollingFrame",
		parent,
		{
			Name = name,
			Position = pos,
			Size = size,
			CanvasSize = U(),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			ScrollBarImageTransparency = 0.28,
			ClipsDescendants = true,
			Active = true,
		}
	)
	paint(w, box, "ScrollBarImageColor3", "track")
	if gap then
		stack(box, gap)
	end
	return box
end
local typefaces = setmetatable({}, { __mode = "k" })
local function font(obj, weight)
	typefaces[obj] = weight or regular
	obj.FontFace = if Panel.Font == regular then typefaces[obj] else Panel.Font
end
function Panel:SetFont(face)
	self.Font = if typeof(face) == "EnumItem" then Font.fromEnum(face) else (face or regular)
	for obj, weight in pairs(typefaces) do
		if obj.Parent then
			font(obj, weight)
		end
	end
end
local left, middle, right = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local function text(w, host, value, pos, size, fontsize, role, weight, align)
	local label = new(
		"TextLabel",
		host,
		{
			Name = "Label",
			Text = tostring(value or ""),
			Position = pos,
			Size = size,
			TextSize = fontsize or 14,
			TextXAlignment = align or left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 2,
		}
	)
	font(label, weight)
	fg(w, label, role or "text")
	return label
end
local function wrap(label)
	label.TextTruncate, label.TextWrapped = Enum.TextTruncate.None, true
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextYAlignment = Enum.TextYAlignment.Top
	return label
end
local function hit(host, name, pos, size, z)
	return new(
		"TextButton",
		host,
		{
			Name = name,
			Text = "",
			AutoButtonColor = false,
			Size = size,
			Position = pos,
			ZIndex = z or 3,
			Active = true,
			Selectable = true,
		}
	)
end
local function field(w, host, placeholder, pos, size)
	local box = new(
		"TextBox",
		host,
		{
			Name = "Input",
			Text = "",
			PlaceholderText = placeholder or "",
			Position = pos,
			Size = size,
			TextSize = 14,
			TextXAlignment = left,
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			BackgroundTransparency = 0,
			ZIndex = 3,
		}
	)
	font(box)
	bg(w, box, "field")
	fg(w, box, "text")
	paint(w, box, "PlaceholderColor3", "faint")
	pad(box, 10, 0)
	corner(box, 6)
	local edge = outline(w, box)
	box.Focused:Connect(function()
		paint(w, edge, "Color", "accent")
	end)
	box.FocusLost:Connect(function()
		paint(w, edge, "Color", "border")
	end)
	return box
end
local function button(w, host, str, pos, size, color, secondary)
	local b = hit(host, "Button", pos, size)
	b.BackgroundTransparency = 0
	corner(b, 7)
	local label = text(w, b, str, px(6, 0), U(1, -12, 1, 0), 14, "text", semibold, middle)
	local edge = outline(w, b)
	local over = false
	local function fill(t)
		local base = if secondary then t.field else tone(t, color)
		return if over then base:Lerp(t.text, 0.09) else base
	end
	local function refresh(c, plain)
		color, secondary = c, plain
		edge.Enabled = secondary == true
		bg(w, b, fill)
		fg(w, label, function(t)
			if secondary then
				return tone(t, color, "text")
			end
			return bright(tone(t, color)) and C("111920") or white
		end)
	end
	b.MouseEnter:Connect(function()
		over = true
		bg(w, b, fill, true)
	end)
	b.MouseLeave:Connect(function()
		over = false
		bg(w, b, fill, true)
	end)
	refresh(color, secondary)
	return b, label, refresh
end

-- Small, asset-free line icons in a 20 x 20 coordinate system.
local function line(w, host, x, y, x2, y2, role, thickness)
	local dx, dy = x2 - x, y2 - y
	local f = frame(
		w,
		host,
		"Line",
		px(math.round((x + x2) / 2), math.round((y + y2) / 2)),
		px(math.max(2, math.round(math.sqrt(dx * dx + dy * dy)) + 1), thickness or 2),
		role,
		1
	)
	f.AnchorPoint, f.Rotation = center, math.deg(math.atan2(dy, dx))
	return f
end
local glyphs = {
	close = { { 5, 5, 15, 15 }, { 5, 15, 15, 5 } },
	minus = { { 4, 10, 16, 10 } },
	plus = { { 4, 10, 16, 10 }, { 10, 4, 10, 16 } },
	menu = { { 3, 5, 17, 5 }, { 3, 10, 17, 10 }, { 3, 15, 17, 15 } },
	down = { { 5, 8, 10, 13 }, { 10, 13, 15, 8 } },
	check = { { 4, 10, 8, 14 }, { 8, 14, 16, 6 } },
	search = { { 13, 13, 17, 17 }, { 3, 3, 10, 10, 5 } },
	sliders = { { 3, 6, 17, 6 }, { 3, 14, 17, 14 }, { 7, 4, 7, 8 }, { 13, 12, 13, 16 } },
	display = { { 2, 3, 16, 11, 2 }, { 10, 14, 10, 17 }, { 6, 17, 14, 17 } },
	camera = { { 2, 6, 16, 11, 2 }, { 7, 3, 13, 3 }, { 7, 8, 6, 6, 3 } },
	audio = { { 3, 8, 3, 12 }, { 7, 4, 7, 16 }, { 11, 7, 11, 13 }, { 15, 5, 15, 15 }, { 19, 9, 19, 11 } },
	keyboard = { { 1, 4, 18, 12, 2 }, { 5, 8, 6, 8 }, { 10, 8, 11, 8 }, { 15, 8, 16, 8 }, { 7, 12, 13, 12 } },
	grid = { { 2, 2, 6, 6, 1 }, { 12, 2, 6, 6, 1 }, { 2, 12, 6, 6, 1 }, { 12, 12, 6, 6, 1 } },
	person = { { 7, 2, 6, 6, 3 }, { 3, 17, 3, 15 }, { 3, 15, 6, 12 }, { 6, 12, 14, 12 }, { 14, 12, 17, 15 }, {
		17,
		15,
		17,
		17,
	} },
	settings = { { 3, 3, 14, 14, 7 }, { 8, 8, 4, 4, 2 }, { 10, 1, 10, 3 }, { 10, 17, 10, 19 }, { 1, 10, 3, 10 }, {
		17,
		10,
		19,
		10,
	} },
	mark = { { 3, 15, 8, 5, 0, 4 }, { 10, 15, 15, 5, 0, 4 } },
}
local function icon(w, host, id, pos, role)
	local box = frame(w, host, "Icon", pos, px(20, 20), nil, nil, 2)
	local glyph = glyphs[id]
	if glyph then
		for _, g in ipairs(glyph) do
			if #g == 5 then
				local ring = frame(w, box, "Outline", px(g[1], g[2]), px(g[3], g[4]), nil, g[5])
				outline(w, ring, role, 1.6)
			else
				line(w, box, g[1], g[2], g[3], g[4], role, g[6])
			end
		end
	elseif tonumber(id) or tostring(id):match("^rbx") then
		local im = new(
			"ImageLabel",
			box,
			{ Size = full, Image = tonumber(id) and ("rbxassetid://" .. tostring(id)) or id }
		)
		paint(w, im, "ImageColor3", role)
	else
		text(w, box, id, px(0, 0), full, 15, role, semibold, middle)
	end
	return box
end
local function tool(w, host, id, pos, fn)
	local b = hit(host, id, pos, px(32, 32), 5)
	corner(b, 6)
	bg(w, b, "hover")
	local i = icon(w, b, id, px(6, 6), "sub")
	b.MouseEnter:Connect(function()
		anim(w, b, { BackgroundTransparency = 0 })
	end)
	b.MouseLeave:Connect(function()
		anim(w, b, { BackgroundTransparency = 1 })
	end)
	b.Activated:Connect(fn)
	return b, i
end

-- Flags use the control's native type. Configuration values use JSON-safe codecs.
function Panel:GetFlag(name)
	local a = self.Flags[name]
	if a and a.Get then
		return a:Get()
	end
	return nil
end
function Panel:SetFlag(name, value, silent)
	local a = self.Flags[name]
	if not a or not a.Set then
		return false
	end
	a:Set(value, silent)
	return true
end
function Panel:ResetFlags(silent)
	local list = table.clone(self.Flags)
	for flag, a in pairs(list) do
		if flag ~= "_PanelTheme" and a.Reset then
			a:Reset(silent)
		end
	end
	if list._PanelTheme then
		list._PanelTheme:Reset(silent)
	end
end
function Panel:ExportConfig()
	local data = {}
	for name, a in pairs(self.Flags) do
		if a.Serialize then
			data[name] = a:Serialize()
		end
	end
	return Http:JSONEncode(data)
end
function Panel:ImportConfig(json, silent)
	local ok, data = pcall(Http.JSONDecode, Http, json)
	if not ok or type(data) ~= "table" then
		return false, "Expected a JSON object"
	end
	local bad, order = {}, {}
	for flag in pairs(data) do
		if type(flag) ~= "string" then
			return false, "Expected named flags"
		end
		if flag ~= "_PanelTheme" then
			table.insert(order, flag)
		end
	end
	-- A saved preset takes precedence over the stored custom swatch.
	if data._PanelTheme ~= nil then
		table.insert(order, "_PanelTheme")
	end
	for _, flag in ipairs(order) do
		local value, a = data[flag], self.Flags[flag]
		if a and a.Deserialize then
			local valid, accepted = pcall(a.Deserialize, a, value, silent)
			if not valid or accepted == false then
				table.insert(bad, flag)
			end
		end
	end
	if #bad > 0 then
		return false, "Invalid values: " .. table.concat(bad, ", ")
	end
	return true
end
local sessions = {}
function Panel:SetConfigFolder(folder)
	self.ConfigFolder = tostring(folder)
end
local function configs()
	local folder = Panel.ConfigFolder
	sessions[folder] = sessions[folder] or {}
	return sessions[folder]
end
function Panel:SaveConfig(name)
	name = trim(name)
	if name == "" then
		return false, "Enter a profile name"
	end
	local ok, result = pcall(self.ExportConfig, self)
	if not ok then
		return false, "Could not encode settings"
	end
	configs()[name] = result
	return true, "Saved for this session: " .. name
end
function Panel:LoadConfig(name)
	name = trim(name)
	if not configs()[name] then
		return false, "Profile not found"
	end
	local ok, err = self:ImportConfig(configs()[name])
	return ok, err or "Loaded: " .. name
end
function Panel:DeleteConfig(name)
	name = trim(name)
	if not configs()[name] then
		return false, "Profile not found"
	end
	configs()[name] = nil
	return true, "Removed: " .. name
end
function Panel:ListConfigs()
	local result = {}
	for name in pairs(configs()) do
		table.insert(result, name)
	end
	table.sort(result)
	return result
end
local fpsConnection
local fpsUsers = 0
local function trackFPS()
	fpsUsers += 1
	if not fpsConnection then
		local frames, elapsed = 0, 0
		fpsConnection = Run.RenderStepped:Connect(function(dt)
			frames += 1
			elapsed += dt
			if elapsed >= 0.5 then
				Panel._fps = math.round(frames / elapsed)
				frames, elapsed = 0, 0
			end
		end)
	end
	return function()
		fpsUsers -= 1
		if fpsUsers == 0 and fpsConnection then
			fpsConnection:Disconnect()
			fpsConnection = nil
		end
	end
end
Panel.Util = {
	Copy = function(s)
		if type(Panel.Clipboard) ~= "function" then
			return false
		end
		local ok, result = pcall(Panel.Clipboard, s)
		return ok and result ~= false
	end,
	GetFPS = function()
		return Panel._fps
	end,
	GetPing = function()
		local ok, ping = pcall(function()
			return Players.LocalPlayer:GetNetworkPing()
		end)
		return ok and math.round(ping * 1000) or 0
	end,
	FormatTime = function(seconds)
		return os.date(seconds and "%H:%M:%S" or "%H:%M")
	end,
	FindPlayer = function(partial)
		local query = string.lower(partial)
		for _, p in ipairs(Players:GetPlayers()) do
			if contains(p.Name, query) or contains(p.DisplayName, query) then
				return p
			end
		end
	end,
	RandomString = function(length)
		local chars, parts = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", {}
		for i = 1, length or 12 do
			local j = math.random(#chars)
			parts[i] = chars:sub(j, j)
		end
		return table.concat(parts)
	end,
}

-- Analytic damped springs. Retargeting keeps the current velocity, including
-- when a click or keystroke reverses an unfinished transition.
local function springStep(x, velocity, target, speed, damping, dt, tolerance)
	local offset = x - target
	local decay = math.exp(-speed * damping * dt)
	local cosine, sine = 1, dt
	if damping < 1 then
		local wd = speed * math.sqrt(1 - damping * damping)
		cosine, sine = math.cos(wd * dt), math.sin(wd * dt) / wd
	end
	local dx = decay * (offset * cosine + (velocity + speed * damping * offset) * sine)
	local dv = decay * (velocity * cosine - (speed * damping * velocity + speed * speed * offset) * sine)
	if math.abs(dx) < tolerance and math.abs(dv) < tolerance * speed * 1.5 then
		return target, 0, true
	end
	return target + dx, dv, false
end
function Window:_cancelEffect(id)
	self.effects[id] = nil
end
function Window:_finishEffects(apply)
	if self.fxConn then
		self.fxConn:Disconnect()
		self.fxConn = nil
	end
	local pending = self.effects
	self.effects = {}
	if apply then
		for _, fx in pairs(pending) do
			fx.draw(fx.goal, true)
		end
	end
end
-- One short-lived driver handles all navigation, focus and disclosure effects.
function Window:_ease(id, from, to, rate, draw, snap, damping)
	if self.dead then
		return
	end
	local current = self.effects[id]
	if self.reduced or snap or (not self.shown and id ~= "touch") or (not current and from == to) then
		self.effects[id] = nil
		draw(to, true)
		return
	end
	local fx = current or { x = from, v = 0 }
	fx.goal, fx.rate, fx.draw, fx.damping = to, rate, draw, damping or 1
	fx.tol = math.max(0.001, math.min(0.075, math.abs(to - fx.x) * 0.001))
	self.effects[id] = fx
	draw(fx.x, false)
	if self.fxConn then
		return
	end
	self.fxConn = Run.RenderStepped:Connect(function(dt)
		if self.dead then
			return
		end
		for token, job in pairs(self.effects) do
			local x, v, done = springStep(job.x, job.v, job.goal, job.rate, job.damping, dt, job.tol)
			job.x, job.v = x, v
			if done then
				self.effects[token] = nil
			end
			job.draw(x, done)
		end
		if not next(self.effects) and self.fxConn then
			self.fxConn:Disconnect()
			self.fxConn = nil
		end
	end)
end

-- Separate spring channels for the panel, the elastic island and the touch response.
local PILL_TIME = 1.2
local TILE, PILL = 50, 202
local islandBlack = C("090a0c")
local function smooth(v)
	v = math.clamp(v, 0, 1)
	return v * v * (3 - 2 * v)
end
local function mix(x, y, t)
	return x + (y - x) * t
end
local function makeLauncher(w, o)
	local b = hit(w.viewport, "Open script", U(0.5, 0, 0, 37), px(TILE, TILE), 4)
	w.reopen = b
	b.AnchorPoint = center
	b.BackgroundTransparency = 0
	b.BackgroundColor3 = islandBlack
	w.shellCorner = new("UICorner", b, { CornerRadius = UDim.new(0, 15) })
	w.shellStroke = outline(w, b, C("383b40"))
	w.pressScale = new("UIScale", b)
	local function press(down)
		if w.dead then
			return
		end
		w:_ease("touch", w.pressScale.Scale, down and 0.935 or 1, down and 46 or 32, function(x)
			w.pressScale.Scale = x
		end, nil, down and 1 or 0.73)
	end
	b.InputBegan:Connect(function(i)
		if not w.shown and (i.UserInputType == mouse or i.UserInputType == touch) then
			press(true)
		end
	end)
	b.InputEnded:Connect(function(i)
		if i.UserInputType == mouse or i.UserInputType == touch then
			press(false)
		end
	end)
	local detail = new(
		"CanvasGroup",
		b,
		{ Name = "Island", Size = px(TILE, TILE), AnchorPoint = center, Position = pct(0.5, 0.5) }
	)
	w.island = detail
	local badge = frame(w, detail, "App icon", px(0, 0), px(TILE, TILE), "accent", nil, 4)
	w.badge = badge
	w.badgeCorner = new("UICorner", badge, { CornerRadius = UDim.new(0, 15) })
	local logo = icon(w, badge, o.ReopenIcon or o.Icon or "mark", pct(0.5, 0.5), "onAccent")
	logo.AnchorPoint = center
	w.logoScale = new("UIScale", logo)
	local caption = new(
		"CanvasGroup",
		detail,
		{ Name = "Caption", Size = px(PILL - 52, TILE), Position = px(52, 0), ZIndex = 2 }
	)
	w.islandCaption = caption
	w.reopenLabel = text(w, caption, o.Name or "Panel", px(0, 0), U(1, -43, 1, 0), 15, C("f4f4f5"), semibold)
	icon(w, caption, "down", U(1, -33, 0.5, -10), C("b9bdc4"))
	b.Activated:Connect(function()
		if not w.shown then
			w:Show()
		end
	end)
	local function hover(on)
		if w.dead or w.shown or w.progress > 0 or w.reduced then
			return
		end
		w.hovering = on
		w:_animateWindow()
	end
	b.MouseEnter:Connect(function()
		if Input.MouseEnabled and Input:GetLastInputType() ~= touch then
			hover(true)
		end
	end)
	b.MouseLeave:Connect(function()
		hover(false)
		press(false)
	end)
end
function Window:_paintWindow()
	if self.dead or not self.w or not self.x then
		return
	end
	local t = math.clamp(self.progress, 0, 1)
	local s = self.fitScale
	local iw, ih = self.w * s, (self.mini and 58 or self.h) * s
	local main, b = self.main, self.reopen
	local dock = self.canReopen or not self.toggleKey
	main.Interactable = self.shown and t >= 0.975
	main.Active = main.Interactable
	b.Interactable = not self.shown and t < 0.2 and dock
	b.Active = b.Interactable
	b.Selectable = b.Interactable
	if t == 1 then
		-- Avoid fractional pixels and leave no invisible input catcher at rest.
		self.scale.Scale = s
		main.Position = px(self.x, self.y)
		main.GroupTransparency = 1 - self.opacity
		self.windowStroke.Transparency = 0
		main.Visible = true
		b.Visible = false
		return
	end
	local view = self.viewport.AbsoluteSize
	local spread = math.clamp(self.spread, -0.025, 1.035)
	local tileWidth = mix(TILE, math.clamp(view.X - 16, TILE, PILL), spread)
	local stretch = math.min(1, math.abs(self.spreadVelocity) / 14)
	local tileHeight = TILE - 3 * stretch
	-- Let the sides lead the vertical expansion. Round off the corners in transit.
	local bow = t * (1 - t)
	local width, height = mix(tileWidth, iw, t + 0.20 * bow), mix(tileHeight, ih, t)
	local cx, cy = mix(view.X / 2, self.x + iw / 2, t), mix(12 + TILE / 2, self.y + ih / 2, t)
	local sizeRatio = math.min(width / iw, height / ih)
	-- The inexpensive shell does the long travel. Only scale the control tree
	-- during the final crossfade, with no layout changes or cloned controls.
	local contentAlpha = smooth((t - 0.17) / 0.83)
	local shellAlpha = (1 - smooth((t - 0.67) / 0.33)) * mix(1, self.opacity, t)
	if not dock then
		shellAlpha *= smooth(t / 0.28)
	end
	if self.intro then
		shellAlpha *= smooth(self.progress / 0.18)
	end
	main.Visible = contentAlpha > 0
	main.GroupTransparency = 1 - self.opacity * contentAlpha
	self.windowStroke.Transparency = 1 - contentAlpha
	if main.Visible then
		self.scale.Scale = math.max(0.001, s * sizeRatio)
		main.Position = px(cx - iw * sizeRatio / 2, cy - ih * sizeRatio / 2)
	end
	b.Visible = dock or t > 0
	b.Position = px(cx, cy)
	b.Size = px(width, height)
	b.BackgroundColor3 = islandBlack:Lerp(self.accent.bg, t)
	b.BackgroundTransparency = 1 - shellAlpha
	self.shellStroke.Transparency = 1 - shellAlpha * 0.8
	self.shellCorner.CornerRadius = UDim.new(0, mix(15 + 10 * spread, 13, t) + 38 * bow)
	local details = self.island
	details.Visible = dock and t < 0.34
	if details.Visible then
		details.Size = px(tileWidth, tileHeight)
		details.GroupTransparency = 1 - (1 - smooth(t / 0.34)) * shellAlpha
		local phase = math.clamp(spread, 0, 1)
		local side = math.min(tileWidth, tileHeight, mix(TILE, 34, phase))
		self.badge.Position = px((tileHeight - side) / 2, (tileHeight - side) / 2)
		self.badge.Size = px(side, side)
		self.badgeCorner.CornerRadius = UDim.new(0, 15 - 4 * phase)
		self.logoScale.Scale = 1.24 - 0.24 * phase + 0.055 * stretch
		-- Keep text width constant while the surrounding shape contracts.
		self.islandCaption.Position = px(52 + 8 * (1 - phase), (tileHeight - TILE) / 2)
		self.islandCaption.Size = px(math.max(1, math.min(PILL, view.X - 16) - 52), TILE)
		self.islandCaption.GroupTransparency = 1 - smooth((phase - 0.44) / 0.56)
		self.islandCaption.Visible = phase > 0.44
	end
end
function Window:_stopMotion()
	if self.motionConn then
		self.motionConn:Disconnect()
		self.motionConn = nil
	end
end
function Window:_animateWindow()
	if self.dead then
		return
	end
	if self.reduced then
		self:_stopMotion()
		self.progress = self.shown and 1 or 0
		self.velocity, self.spreadVelocity = 0, 0
		self.spread, self.hold, self.hovering, self.intro = 0, 0, false, false
	end
	self:_paintWindow()
	if self.reduced or self.motionConn then
		return
	end
	self.motionConn = Run.RenderStepped:Connect(function(dt)
		if self.dead then
			return
		end
		local step = math.min(dt, 0.075)
		local panelDone, islandDone
		self.progress, self.velocity, panelDone = springStep(
			self.progress,
			self.velocity,
			self.shown and 1 or 0,
			self.shown and 20 or 24,
			1,
			step,
			0.0012
		)
		local goal = (not self.shown and (self.hovering or self.hold > 0)) and 1 or 0
		self.spread, self.spreadVelocity, islandDone =
			springStep(self.spread, self.spreadVelocity, goal, 34, 0.78, step, 0.0018)
		if panelDone and self.shown then
			self.intro = false
		end
		if not self.shown and self.hold > 0 and panelDone then
			self.hold = math.max(0, self.hold - dt)
		end
		self:_paintWindow()
		if panelDone and islandDone and self.hold == 0 and (self.shown or self.hovering or goal == 0) then
			self:_stopMotion()
		end
	end)
end

-- Header and navigation use the same spring driver as expandable controls.
function Window:_drawerLayout()
	local active = self.small and self.drawer and not self.mini
	local function draw(v)
		self.drawerAmount = v
		self.sidebar.Position = px(self.small and -176 * (1 - v) or 0, 0)
		self.sidebar.Visible = not self.mini and (not self.small or v > 0 or active)
		self.sidebar.Interactable = not self.locked and (not self.small or active)
		self.shade.Visible = self.small and (v > 0 or active) and not self.mini
		self.shade.BackgroundTransparency = 1 - 0.54 * v
	end
	self:_ease("drawer", self.drawerAmount or 0, active and 1 or 0, 32, draw, not self.small or self.mini)
end
function Window:_searchLayout(snap)
	local eligible = not self.mini and (self.searchEnabled or self.searchOpen)
	local active = eligible and (self.searchOpen or self.search:IsFocused() or self.search.Text ~= "")
	local function render(v)
		v = math.clamp(v, 0, 1)
		self.findAmount = v
		local compact = self.small
		local width = compact and mix(32, self.w - 126, v) or mix(184, math.min(232, self.w - 366), v)
		local visible = eligible and (not compact or v > 0 or active)
		local start = compact and not self.mini and 46 or 20
		local reserve = visible and (width + 92) or ((compact and eligible) and 118 or 82)
		self.heading.Size = U(1, -(start + reserve), 1, 0)
		self.heading.Visible = not (compact and visible and v > 0.75)
		self.heading.TextTransparency = compact and visible and smooth(v / 0.75) or 0
		self.searchFrame.Visible = visible
		self.searchFrame.Size = px(width, 32)
		self.searchFrame.Position = U(1, -80 - width, 0, 13)
		self.searchButton.Visible = eligible and compact and not visible
		self.clearSearch.Visible = visible and width > 96 and (compact or self.search.Text ~= "")
		self.search.TextTransparency = compact and 1 - smooth(v / 0.75) or 0
		self.findIconScale.Scale = 1 + 0.09 * v
	end
	self:_ease("find", self.findAmount or 0, active and 1 or 0, 31, render, snap or not eligible)
end
function Window:_showPage(tab, on, direction, instant)
	local wrap = tab.wrap
	local start = tab.alpha or 0
	if on and not wrap.Visible then
		tab.shift = direction * 26
	end
	local oldOffset = tab.shift or 0
	local endOffset = on and 0 or -direction * 15
	local goal = on and 1 or 0
	wrap.ZIndex = on and 3 or 2
	wrap.Interactable = on
	tab.page.ScrollingEnabled = on
	self:_ease(wrap, start, goal, on and 29 or 39, function(v, done)
		local alpha = math.clamp(v, 0, 1)
		local phase = if math.abs(goal - start) < 0.0001
			then 1
			else math.clamp((alpha - start) / (goal - start), 0, 1)
		tab.alpha, tab.shift = alpha, mix(oldOffset, endOffset, phase)
		wrap.Visible = on or not done
		tab.page.Visible = wrap.Visible
		wrap.GroupTransparency = 1 - alpha
		wrap.Position = px(tab.shift, 0)
	end, instant)
end
function Window:_highlight(instant)
	local i = table.find(self.tabs, self.activeTab)
	self.marker.Visible = i ~= nil
	if not i then
		self:_cancelEffect("indicator")
		return
	end
	local target = (i - 1) * 42 + 1
	self:_ease("indicator", self.markerY or target, target, 32, function(y)
		self.markerY = y
		self.marker.Position = px(10, y)
	end, instant, 0.9)
	-- Automatic tab selection from search should not disappear below the fold.
	local pos = self.nav.CanvasPosition or V(0, 0)
	local height = self.nav.AbsoluteSize.Y / (self.fitScale or 1)
	if height > 38 then
		local y = math.clamp(pos.Y, math.max(0, target + 39 - height), target)
		if y ~= pos.Y then
			self.nav.CanvasPosition = V(0, y)
		end
	end
end
function Window:_activate(target, fromSearch)
	local old = self.activeTab
	local change = old ~= target
	local instant = not old or self.mini or self.progress < 0.95
	local direction = old and old.button.LayoutOrder > target.button.LayoutOrder and -1 or 1
	self.activeTab = target
	if change then
		self:_cancelKey()
		self:_stopDrag()
		self.tip.Visible = false
		for _, tab in ipairs(self.tabs) do
			if tab == target or tab == old or tab.wrap.Visible then
				self:_showPage(tab, tab == target, direction, instant or (tab ~= target and tab ~= old))
				tab:paint()
			end
		end
		self:_highlight(instant)
		self:_ease("heading", instant and 1 or 0, 1, 34, function(v)
			local x = self.small and not self.mini and 46 or 20
			self.heading.Position = px(x, direction * 7 * (1 - v))
			self.heading.TextSize = 20 - 1.5 * (1 - v)
		end, instant)
	end
	if not fromSearch then
		self.drawer = false
	end
	self:_fit()
end
function Window:_emptyState(missing)
	if missing == self.noMatches then
		return
	end
	self.noMatches = missing
	self:_ease("empty", self.emptyAlpha or 0, missing and 1 or 0, 34, function(v, done)
		self.emptyAlpha = v
		self.empty.Visible = missing or not done
		self.empty.TextTransparency = 1 - v
		self.empty.Position = px(0, 16 + 8 * (1 - v))
	end, self.progress < 0.95)
end
-- Search all tab registries, not just the mounted page. Nothing is cloned or
-- reparented: matching controls remain editable with their real flags and state.
function Window:_filter()
	if self.dead or not self.activeTab or self.filtering then
		return
	end
	self.filtering = true
	local q = trim(self.search.Text):lower()
	local was = self.query or ""
	local changed = q ~= was
	self.query = q
	if q ~= "" and was == "" then
		self.beforeSearch = self.activeTab
	end
	local first, total = nil, 0
	for _, tab in ipairs(self.tabs) do
		local localQuery = (self.searchAll or tab == self.activeTab) and q or ""
		if changed and q ~= "" then
			tab.scrollBeforeSearch = tab.scrollBeforeSearch or tab.page.CanvasPosition or V(0, 0)
			tab.page.CanvasPosition = V(0, 0)
		end
		local animate = changed and tab == self.activeTab and self.progress >= 0.95 and not self.mini
		local count = tab:_filter(localQuery, localQuery ~= "" and contains(tab.name, localQuery), animate)
		tab.matches = count
		local showCount = q ~= "" and self.searchAll
		tab.countLabel.Visible = showCount
		tab.countLabel.Text = tostring(count)
		tab.titleLabel.Size = U(1, showCount and -75 or -45, 1, 0)
		tab.titleLabel.TextTransparency = showCount and count == 0 and 0.42 or 0
		if count > 0 and (self.searchAll or tab == self.activeTab) then
			first = first or tab
			total += count
		end
		if q == "" and tab.scrollBeforeSearch then
			local pos = tab.scrollBeforeSearch
			tab.scrollBeforeSearch = nil
			if pos.Y > 0 then
				-- Restore after layout, with no pending restore surviving another search.
				self:_ease(tab.page, 0, 1, 27, function(v)
					if self.query == "" then
						tab.page.CanvasPosition = V(0, pos.Y * v)
					end
				end)
			end
		end
	end
	self.matchCount = total
	if q ~= "" and changed and first and self.activeTab.matches == 0 then
		self:_activate(first, true)
	elseif q == "" and self.beforeSearch then
		local prior = self.beforeSearch
		self.beforeSearch = nil
		if self.searchAll and table.find(self.tabs, prior) and prior ~= self.activeTab then
			self:_activate(prior, true)
		end
	end
	self:_emptyState(q ~= "" and self.activeTab.matches == 0)
	self:_searchLayout()
	self.filtering = false
end

-- One pointer capture and one keyboard dispatcher per window, shared by all tabs.
local function pressed(input)
	return input.UserInputType == touch or input.UserInputType == mouse
end
local function point(input)
	return V(input.Position.X, input.Position.Y)
end
local function matches(input, start)
	return input == start
		or (start.UserInputType == mouse and input.UserInputType == Enum.UserInputType.MouseMovement)
end
local function keyName(k)
	if not k then
		return "None"
	end
	return (
		{ RightShift = "R Shift", LeftShift = "L Shift", LeftControl = "L Ctrl", RightControl = "R Ctrl" }
	)[k.Name] or k.Name
end
function Window:connect(signal, fn)
	local conn = signal:Connect(fn)
	table.insert(self.connections, conn)
	return conn
end
function Window:onTheme(fn)
	self.listeners[fn] = true
	return function()
		self.listeners[fn] = nil
	end
end
function Window:_apply(t, name)
	if self.dead then
		return
	end
	Panel.CurrentAccent, self.themeName = t, name
	repaint(self, t)
	for fn in pairs(self.listeners) do
		fire(fn, t)
	end
end
function Window:SetTheme(name)
	if typeof(name) == "Color3" then
		self:SetCustomTheme(name, false)
		return true
	end
	if not themes[name] then
		return false
	end
	self:_apply(themes[name], name)
	return true
end
function Window:SetCustomTheme(color, tint)
	local base = themes.Graphite
	self:_apply(
		palette(
			color,
			tint ~= false and base.bg:Lerp(color, 0.055) or base.bg,
			tint ~= false and base.row:Lerp(color, 0.065) or base.row
		),
		"Custom"
	)
end
function Window:SetTitle(title)
	self.title.Text = title
	self.reopenLabel.Text = title
	self:_fit()
end
function Window:SetToggleKey(k)
	self.toggleKey = k
	self:_paintWindow()
end
function Window:SetReducedMotion(on)
	self.reduced = on == true
	if self.reduced then
		self:_finishEffects(true)
		self:_animateWindow()
	end
end
function Window:SetBlurEnabled(on)
	self.blurEnabled = on == true
end
function Window:SetBlurStrength(v)
	self.blurStrength = math.clamp(v, 0.4, 2.5)
end
function Window:SetBlurSamples(v)
	self.blurSamples = math.clamp(math.round(v), 1, 12)
end
function Window:SetOpacity(a)
	self.opacity = math.clamp(a, 0.2, 1)
	self:_paintWindow()
end
function Window:_stopDrag()
	local d = self.drag
	if not d then
		return
	end
	self.drag = nil
	if d.scroll and d.scroll.Parent then
		d.scroll.ScrollingEnabled = d.scrolling
	end
	if d.finish then
		d.finish()
	end
end
function Window:_capture(input, move, finish, owner)
	self:_stopDrag()
	local scroll = owner and owner.tab.root.page
	self.drag = {
		input = input,
		move = move,
		finish = finish,
		owner = owner,
		scroll = scroll,
		scrolling = scroll and scroll.ScrollingEnabled,
	}
	if scroll then
		scroll.ScrollingEnabled = false
	end
end
function Window:_cancelKey()
	local a = self.binding
	self.binding = nil
	if a and not a.dead then
		a.draw()
	end
end
function Window:_releaseKeys()
	for a in pairs(self.keys) do
		if a.Mode == "Hold" then
			a:_release()
		end
	end
end
function Window:_interrupt()
	self:_stopDrag()
	self:_cancelKey()
	self:_releaseKeys()
	self.tip.Visible = false
	local focused = Input:GetFocusedTextBox()
	if focused and focused:IsDescendantOf(self.gui) then
		focused:ReleaseFocus()
	end
end
function Window:_place(x, y)
	local view = self.viewport.AbsoluteSize
	local s = self.fitScale
	local h = self.mini and 58 or self.h
	self.x = math.clamp(math.round(x), 0, math.max(0, view.X - self.w * s))
	self.y = math.clamp(math.round(y), 0, math.max(0, view.Y - h * s))
	self:_paintWindow()
end
function Window:_fit()
	if self.dead then
		return
	end
	local view = self.viewport.AbsoluteSize
	if view.X < 2 or view.Y < 2 then
		return
	end
	local bw, bh = math.max(1, view.X - 16), math.max(1, view.Y - 16)
	local scale = math.min(self.userScale, bw / self.minW, bh / self.minH)
	self.fitScale = math.max(0.01, scale)
	self.w = math.min(self.width, math.floor(bw / self.fitScale + 0.01))
	self.h = math.min(self.height, math.floor(bh / self.fitScale + 0.01))
	self.main.Size = px(self.w, self.mini and 58 or self.h)
	local wasSmall = self.small
	self.small = self.w < 568
	if not self.small or self.mini then
		self.drawer = false
	end
	local edge = self.small and 0 or 176
	self:_drawerLayout()
	self.header.Position, self.header.Size =
		px(self.mini and 0 or edge, 0), U(1, self.mini and 0 or -edge, 0, 58)
	self.menu.Visible = self.small and not self.mini
	self.heading.Position = px(self.small and not self.mini and 46 or 20, 0)
	self.heading.Text = self.mini and self.title.Text
		or (self.activeTab and self.activeTab.name or self.title.Text)
	self:_searchLayout(wasSmall ~= self.small)
	self.content.Visible = not self.mini
	self.content.Position, self.content.Size = px(edge, 58), U(1, -edge, 1, -58)
	local allowed = not self.locked
	self.content.Interactable = allowed and not self.drawer
	self.resize.Visible = self.resizable and not self.mini and not self.drawer
	self.plus.Visible = self.mini
	self.minus.Visible = not self.mini
	if self.centered or not self.x then
		self:_place((view.X - self.w * scale) / 2, (view.Y - self.h * scale) / 2)
	else
		self:_place(self.x, self.y)
	end
end
function Window:Center()
	self.centered = true
	self:_fit()
end
function Window:SetSize(width, height)
	if typeof(width) == "Vector2" then
		width, height = width.X, width.Y
	end
	self.width = math.clamp(width, self.minW, self.maxW)
	self.height = math.clamp(height, self.minH, self.maxH)
	self:_fit()
end
function Window:ResetSize()
	self.centered = true
	self:SetSize(self.initial)
end
function Window:SetUIScale(n)
	self.userScale = math.clamp(n, 0.55, 2)
	self:_fit()
end
function Window:Minimize(state)
	if self.modal or self.gated or self.loading then
		return
	end
	self:_interrupt()
	local from = self.fold or (self.mini and 1 or 0)
	self.mini = if state == nil then not self.mini else state == true
	if not self.mini then
		self:_fit()
	end
	self:_ease("minimize", from, self.mini and 1 or 0, 30, function(amount, done)
		self.fold = amount
		if done then
			self:_fit()
			return
		end
		self.resize.Visible = false
		self.main.Size = px(self.w, mix(self.h, 58, amount))
	end, not self.h or self.progress < 1)
end
function Window:IsMinimized()
	return self.mini
end
function Window:IsVisible()
	return not self.dead and self.shown and not self.gated
end
function Window:Show()
	if self.dead or self.shown then
		return
	end
	self.shown, self.hovering, self.hold = true, false, 0
	self:_ease("touch", self.pressScale.Scale, 1, 32, function(v)
		self.pressScale.Scale = v
	end, nil, 0.74)
	self:_fit()
	self:_animateWindow()
end
function Window:Hide()
	if self.dead or self.gated or not self.shown then
		return
	end
	self.shown, self.hovering, self.intro = false, false, false
	self.hold = (self.canReopen or not self.toggleKey) and PILL_TIME or 0
	self:_finishEffects(true)
	self:_interrupt()
	self:_animateWindow()
end
function Window:Toggle()
	if self.shown then
		self:Hide()
	else
		self:Show()
	end
end
function Window:Lock(reason)
	if self.mini then
		self:Minimize(false)
	end
	self:_interrupt()
	self.drawer = false
	self:_fit()
	self.locked = true
	self.cover.Visible = true
	self.lockText.Text = reason or "Locked"
	self.content.Interactable = false
	self.sidebar.Interactable = false
end
function Window:Unlock()
	self.locked = false
	self.cover.Visible = false
	self.content.Interactable = true
	self.sidebar.Interactable = true
end
function Window:SetSearch(value)
	local str = tostring(value or "")
	self.searchOpen = str ~= ""
	self.search.Text = str
	if self.query ~= trim(str):lower() then
		self:_filter()
	else
		self:_searchLayout()
	end
end
function Window:ToggleSearch(state)
	local desired = if state == nil then not self.searchOpen else state == true
	if not desired then
		self.search:ReleaseFocus()
		self.search.Text = ""
	end
	self.searchOpen = desired
	self:_searchLayout()
	if desired then
		self.search:CaptureFocus()
	else
		self:_filter()
	end
end
function Window:_keyDown(input, processed)
	if self.dead then
		return
	end
	local k = input.KeyCode
	if self.binding and input.UserInputType == Enum.UserInputType.Keyboard then
		local a = self.binding
		self:_cancelKey()
		if k == key.Backspace or k == key.Delete then
			a:Set(nil)
		elseif k ~= key.Escape and k.Value ~= 0 then
			a:Set(k)
		end
		return
	end
	if k == key.Escape and self.shown and not self.gated then
		if self.modal then
			self.modal:Close()
		elseif self.drawer then
			self.drawer = false
			self:_fit()
		elseif self.search.Text ~= "" or self.searchOpen then
			self:ToggleSearch(false)
		end
		return
	end
	if processed or Input:GetFocusedTextBox() or self.gated or self.loading or self.modal or k.Value == 0 then
		return
	end
	if k == self.toggleKey then
		self:Toggle()
		return
	end
	if self.locked then
		return
	end
	if
		self:IsVisible()
		and not self.mini
		and self.searchEnabled
		and k == key.F
		and (Input:IsKeyDown(key.LeftControl) or Input:IsKeyDown(key.RightControl))
	then
		self:ToggleSearch(true)
		return
	end
	for a in pairs(self.keys) do
		if a.CurrentKeybind == k and a:_enabled() then
			if a.Mode == "Toggle" then
				a.Active = not a.Active
				fire(a.options.Callback, a.Active)
			elseif a.Mode == "Hold" then
				if not a.Active then
					a.Active = true
					fire(a.options.Callback, true)
				end
			else
				fire(a.options.Callback, true)
			end
		end
	end
end
-- An optional, inexpensive motion trail. No copies of the control tree.
function Window:_trail()
	if self.reduced or not self.blurEnabled or os.clock() - (self.lastTrail or 0) < 0.016 then
		return
	end
	self.lastTrail = os.clock()
	local ghost = frame(
		self,
		self.viewport,
		"Trail",
		self.main.Position,
		px(self.w * self.scale.Scale, (self.mini and 58 or self.h) * self.scale.Scale),
		"row",
		13
	)
	ghost.BackgroundTransparency = 0.84
	local life = self.blurSamples / 60 * self.blurStrength
	anim(self, ghost, { BackgroundTransparency = 1 }, life)
	Debris:AddItem(ghost, life + 0.03)
end
function Window:_inputs()
	self:connect(Input.InputBegan, function(i, processed)
		self:_keyDown(i, processed)
	end)
	self:connect(Input.InputChanged, function(i)
		if self.drag and matches(i, self.drag.input) then
			self.drag.move(point(i))
		end
	end)
	self:connect(Input.InputEnded, function(i)
		if
			self.drag
			and (
				i == self.drag.input or (i.UserInputType == mouse and self.drag.input.UserInputType == mouse)
			)
		then
			self:_stopDrag()
		end
		for a in pairs(self.keys) do
			if a.Mode == "Hold" and a.CurrentKeybind == i.KeyCode then
				a:_release()
			end
		end
	end)
	self:connect(Input.WindowFocusReleased, function()
		self:_interrupt()
	end)
	self:connect(self.viewport:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:_fit()
	end)
	local function dragHeader(i)
		if
			not self.shown
			or self.progress < 1
			or not pressed(i)
			or self.gated
			or self.modal
			or self.loading
		then
			return
		end
		local start, at = point(i), V(self.x or 0, self.y or 0)
		self:_capture(i, function(p)
			self.centered = false
			self:_trail()
			local nextPos = at + p - start
			self:_place(nextPos.X, nextPos.Y)
		end)
	end
	self.handle.InputBegan:Connect(dragHeader)
	self.brand.InputBegan:Connect(dragHeader)
	self.resize.InputBegan:Connect(function(i)
		if not self.shown or self.progress < 1 or not pressed(i) or self.mini or self.modal or self.gated then
			return
		end
		local start, size, scale = point(i), V(self.w, self.h), self.scale.Scale
		self:_capture(i, function(p)
			self.centered = false
			local nextSize = size + (p - start) / scale
			self:SetSize(math.round(nextSize.X), math.round(nextSize.Y))
		end)
	end)
end
local function createChrome(w, o)
	local main = w.main
	local side = frame(w, main, "Sidebar", px(0, 0), U(0, 176, 1, 0), "side", nil, 9)
	w.sidebar = side
	frame(w, side, "Edge", U(1, -1, 0, 0), U(0, 1, 1, 0), "line")
	local brand = frame(w, side, "Brand", px(0, 0), U(1, -1, 0, 58))
	brand.Active = true
	w.brand = brand
	icon(w, brand, o.Icon or "mark", px(18, 19), "accentText")
	w.title = text(
		w,
		brand,
		o.Name or "Panel",
		px(46, o.Subtitle and 10 or 0),
		U(1, -54, 0, o.Subtitle and 21 or 58),
		17,
		"text",
		bold
	)
	if o.Subtitle then
		text(w, brand, o.Subtitle, px(46, 30), U(1, -54, 0, 16), 12, "sub")
	end
	w.nav = scroller(w, side, "Tabs", px(0, 66), U(1, -1, 1, -76))
	w.marker = frame(w, w.nav, "Selection", px(10, 1), U(1, -20, 0, 38), "selected", 7)
	w.marker.Visible = false
	frame(w, w.marker, "Current", px(0, 9), px(3, 20), "accent", 2)
	w.navList = frame(w, w.nav, "Tab list", px(0, 0), U(1, 0, 0, 0), nil, nil, 2)
	w.navList.AutomaticSize = Enum.AutomaticSize.Y
	stack(w.navList, 4)
	pad(w.navList, 10, 1, 10, 4)
	w.shade = hit(main, "Dismiss tabs", px(0, 0), full, 8)
	bg(w, w.shade, black)
	w.shade.BackgroundTransparency = 0.45
	w.shade.Activated:Connect(function()
		w.drawer = false
		w:_fit()
	end)
	local head = frame(w, main, "Header", px(176, 0), U(1, -176, 0, 58), nil, nil, 4)
	w.header = head
	w.handle = frame(w, head, "Drag", px(0, 0), full)
	w.handle.Active = true
	w.heading = text(w, head, "", px(20, 0), U(1, -300, 1, 0), 20, "text", bold)
	frame(w, head, "Rule", U(0, 0, 1, -1), U(1, 0, 0, 1), "line")
	w.menu = tool(w, head, "menu", px(7, 13), function()
		if not w.locked then
			w.drawer = true
			w:_fit()
		end
	end)
	w.searchButton = tool(w, head, "search", U(1, -110, 0, 13), function()
		w:ToggleSearch(true)
	end)
	local searchFrame = frame(w, head, "Find", U(1, -264, 0, 13), px(184, 32), nil, nil, 6)
	w.searchFrame = searchFrame
	w.search = field(w, searchFrame, w.searchAll and "Search all tabs" or "Search this tab", px(0, 0), full)
	w.search:FindFirstChildOfClass("UIPadding").PaddingLeft = UDim.new(0, 32)
	w.search:FindFirstChildOfClass("UIPadding").PaddingRight = UDim.new(0, 30)
	local magnifier = icon(w, searchFrame, "search", px(17, 16), "faint")
	magnifier.ZIndex = 4
	magnifier.AnchorPoint = center
	w.findIconScale = new("UIScale", magnifier)
	w.clearSearch = tool(w, searchFrame, "close", U(1, -32, 0, 0), function()
		w:ToggleSearch(false)
	end)
	w.clearSearch.Visible = false
	w.search.Focused:Connect(function()
		w.searchOpen = true
		w:_searchLayout()
	end)
	w.search.FocusLost:Connect(function()
		w.searchOpen = w.search.Text ~= ""
		w:_searchLayout()
	end)
	w.search:GetPropertyChangedSignal("Text"):Connect(function()
		w:_filter()
	end)
	local minBtn, minus = tool(w, head, "minus", U(1, -72, 0, 13), function()
		w:Minimize()
	end)
	w.minus, w.plus = minus, icon(w, minBtn, "plus", px(6, 6), "sub")
	tool(w, head, "close", U(1, -39, 0, 13), function()
		if o.DestroyOnClose then
			w:Destroy()
		else
			w:Hide()
		end
	end)
	w.content = frame(w, main, "Content", px(176, 58), U(1, -176, 1, -58))
	w.content.ClipsDescendants = true
	w.empty =
		text(w, w.content, "No matching controls", px(0, 16), U(1, 0, 0, 40), 15, "sub", regular, middle)
	w.empty.Visible = false
	w.empty.ZIndex = 6
	w.noMatches = false
	w.resize = hit(main, "Resize", U(1, -21, 1, -21), px(21, 21), 7)
	line(w, w.resize, 5, 16, 16, 5, "track")
	line(w, w.resize, 11, 16, 16, 11, "track")
	w.cover = frame(w, main, "Lock", px(0, 58), U(1, 0, 1, -58), "bg", nil, 15)
	w.cover.Active, w.cover.Visible, w.cover.BackgroundTransparency = true, false, 0.04
	w.lockText = text(w, w.cover, "Locked", px(16, 0), U(1, -32, 1, 0), 16, "text", semibold, middle)
	w.tip = frame(w, w.viewport, "Tooltip", px(0, 0), px(236, 0), "field", 7, 60)
	w.tip.AutomaticSize = Enum.AutomaticSize.Y
	w.tip.Visible = false
	outline(w, w.tip)
	pad(w.tip, 10, 8)
	w.tipText = wrap(text(w, w.tip, "", px(0, 0), U(1, 0, 0, 0), 13, "text"))
	makeLauncher(w, o)
end
function Panel:CreateWindow(o)
	o = o or {}
	local p = parentOf(o.Parent)
	local name = "Panel_" .. (o.Name or "Window")
	for _, old in ipairs(table.clone(self._windows)) do
		if old.gui.Parent == p and old.gui.Name == name then
			old:Destroy()
		end
	end
	local initial = themes[o.Theme] and o.Theme or "Graphite"
	local w = setmetatable(scope(themes[initial]), Window)
	w.themeName, self.CurrentAccent = initial, w.accent
	w.tabs, w.connections, w.listeners, w.keys, w.extras = {}, {}, {}, {}, {}
	w.gui = screen(p, name, o.DisplayOrder or 10)
	w.viewport = frame(w, w.gui, "Viewport", px(0, 0), full)
	w.viewport.Visible = false
	w.main = new(
		"CanvasGroup",
		w.viewport,
		{ Name = "Window", Size = px(704, 536), BackgroundTransparency = 0, ZIndex = 5, Active = true, ClipsDescendants = true }
	)
	bg(w, w.main, "bg")
	corner(w.main, 13)
	w.windowStroke = outline(w, w.main, "border")
	w.scale = new("UIScale", w.main)
	w.initial = o.Size or V(704, 536)
	local minSize, maxSize = o.MinSize or V(320, 252), o.MaxSize or V(1260, 940)
	w.minW, w.minH = math.max(300, minSize.X), math.max(224, minSize.Y)
	w.maxW, w.maxH = math.max(w.minW, maxSize.X), math.max(w.minH, maxSize.Y)
	w.centered, w.userScale = true, math.clamp(o.UIScale or 1, 0.55, 2)
	w.resizable, w.searchEnabled = o.Resizable ~= false, o.SearchButton ~= false
	w.canReopen = o.ReopenButton ~= false
	w.searchAll, w.effects, w.query = o.SearchAllTabs ~= false, {}, ""
	w.velocity, w.spreadVelocity = 0, 0
	w.mini, w.drawer, w.searchOpen, w.locked, w.loading, w.gated = false, false, false, false, false, false
	w.reduced, w.blurEnabled = o.ReducedMotion == true, o.MotionBlur == true
	w.shown, w.intro, w.hovering = true, true, false
	w.progress, w.spread, w.hold = 0, 0, 0
	w:SetBlurStrength(o.BlurStrength or 1)
	w:SetBlurSamples(o.BlurSamples or 6)
	w:SetOpacity(o.Opacity or 1)
	w.toggleKey = if o.ToggleKey == false then nil else o.ToggleKey or key.RightShift
	w.destroyCallback, w.stopFPS = o.OnDestroy, trackFPS()
	createChrome(w, o)
	w:ResetSize()
	w:_inputs()
	w.gui.Destroying:Connect(function()
		w:_dispose()
	end)
	table.insert(self._windows, w)
	if typeof(o.Theme) == "Color3" then
		w:SetCustomTheme(o.Theme, false)
	end
	w:_start(o)
	w:_animateWindow()
	w.viewport.Visible = true
	task.defer(function()
		w:_fit()
	end)
	return w
end
function Window:_dispose()
	if self.dead then
		return
	end
	self.dead = true
	self:_stopMotion()
	self:_finishEffects(false)
	self:_stopDrag()
	self:_releaseKeys()
	for _, c in ipairs(self.connections) do
		c:Disconnect()
	end
	for _, tab in ipairs(table.clone(self.tabs)) do
		tab:Clear()
	end
	for gui in pairs(self.extras) do
		if gui.Parent then
			gui:Destroy()
		end
	end
	self.stopFPS()
	remove(Panel._windows, self)
	table.clear(self.listeners)
	table.clear(self.paints)
	table.clear(self.keys)
	table.clear(self.tabs)
	table.clear(self.connections)
	table.clear(self.extras)
	self.activeTab, self.binding = nil, nil
	fire(self.destroyCallback)
end
function Window:Destroy()
	if self.dead then
		return
	end
	self:_dispose()
	self.gui:Destroy()
end

-- Tabs and nested groups use the same element registry. Search temporarily
-- expands matching groups without changing the user's saved open state.
function Window:SelectTab(which)
	local target = which
	if type(which) == "number" then
		target = self.tabs[which]
	elseif type(which) == "string" then
		for _, t in ipairs(self.tabs) do
			if t.name == which then
				target = t
				break
			end
		end
	end
	if not table.find(self.tabs, target) then
		return false
	end
	self:_activate(target, false)
	self:_filter()
	return true
end
function Window:RemoveTab(tab)
	local i = table.find(self.tabs, tab)
	if not i then
		return
	end
	self:_cancelEffect(tab.wrap)
	self:_cancelEffect(tab.page)
	tab.dead = true
	tab:Clear()
	table.remove(self.tabs, i)
	tab.button:Destroy()
	tab.wrap:Destroy()
	if self.beforeSearch == tab then
		self.beforeSearch = nil
	end
	if self.activeTab == tab then
		self.activeTab = nil
		self.empty.Visible = false
		if #self.tabs > 0 then
			self:SelectTab(math.min(i, #self.tabs))
		else
			self:_fit()
		end
	end
	self:_highlight(false)
end
function Window:CreateTab(name, symbol)
	if type(name) == "table" then
		symbol, name = name.Icon, name.Name
	end
	local tab = setmetatable({ name = name or "Tab", window = self, elements = {}, count = 0 }, Tab)
	tab.root = tab
	local wrap = new(
		"CanvasGroup",
		self.content,
		{ Name = "Page: " .. tab.name, Size = full, Visible = false, Interactable = false, GroupTransparency = 1 }
	)
	local page = scroller(self, wrap, tab.name, px(0, 0), full, 0)
	page.Visible = false
	pad(page, 18, 12, 18, 14)
	tab.page, tab.wrap, tab.alpha = page, wrap, 0
	local b = hit(self.navList, tab.name, px(0, 0), U(1, 0, 0, 38))
	self.tabIndex = (self.tabIndex or 0) + 1
	b.LayoutOrder = self.tabIndex
	corner(b, 7)
	tab.button = b
	local function shade(t)
		return self.activeTab == tab and t.accentText or t.sub
	end
	local glyph = icon(self, b, symbol or "grid", px(10, 9), shade)
	local label = text(self, b, tab.name, px(39, 0), U(1, -45, 1, 0), 15, shade, semibold)
	tab.titleLabel = label
	tab.countLabel = text(self, b, "", U(1, -35, 0, 0), px(24, 38), 13, shade, bold, right)
	tab.countLabel.Visible = false
	function tab:paint()
		bg(self.window, b, "hover")
		b.BackgroundTransparency = 1
		fg(self.window, label, shade)
		fg(self.window, self.countLabel, shade)
		for _, obj in ipairs(glyph:GetDescendants()) do
			local spec = self.window.paints[obj]
			if spec then
				for prop, role in pairs(spec) do
					obj[prop] = recolor(self.window.accent, role)
				end
			end
		end
	end
	function tab:SetName(s)
		self.name, label.Text = s, s
		self.window:_fit()
		self.window:_filter()
	end
	b.MouseEnter:Connect(function()
		if self.activeTab ~= tab then
			b.BackgroundTransparency = 0.55
		end
	end)
	b.MouseLeave:Connect(function()
		if self.activeTab ~= tab then
			b.BackgroundTransparency = 1
		end
	end)
	b.Activated:Connect(function()
		if not self.locked then
			play("Click")
			self:SelectTab(tab)
		end
	end)
	page:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		self.tip.Visible = false
	end)
	table.insert(self.tabs, tab)
	if #self.tabs == 1 then
		self:SelectTab(tab)
	else
		tab:paint()
	end
	return tab
end
local function rowVisibility(w, e, show, animate)
	local slot, f = e.slot, e.frame
	if e.want == show then
		if not e.visibleState then
			w:_cancelEffect(slot)
			f.Visible = false
			slot.Visible = false
		end
		return
	end
	e.want = show
	local function settle()
		slot.AutomaticSize = Enum.AutomaticSize.Y
		slot.Size = U(1, 0, 0, 0)
		slot.ClipsDescendants = false
		f.Visible = show
		slot.Visible = show
		slot.Interactable = show
	end
	if not animate or w.reduced or not e.visibleState then
		w:_cancelEffect(slot)
		settle()
		return
	end
	local height = f.Size.Y.Offset
	if f.AutomaticSize == Enum.AutomaticSize.Y or height <= 0 then
		-- Dynamically measured paragraphs and groups own their content height.
		w:_cancelEffect(slot)
		settle()
		return
	end
	local goal = height + e.gap
	local start = slot.Visible and goal or 0
	f.Visible = true
	slot.Visible = true
	slot.Interactable = show
	slot.AutomaticSize = Enum.AutomaticSize.None
	slot.ClipsDescendants = true
	w:_ease(slot, start, show and goal or 0, 38, function(value, done)
		if done then
			settle()
		else
			slot.Size = U(1, 0, 0, math.max(0, value))
		end
	end)
end
function Tab:_filter(q, all, animate)
	local count, section = 0, false
	for _, e in ipairs(self.elements) do
		local match = q == ""
			or all
			or contains(e.searchText, q)
			or (e.choices and contains(e.choices, q))
			or false
		if e.api.Type == "Section" then
			section = match
		end
		local show = match or section
		local hits = 1
		if e.group then
			local child = e.group:_filter(q, show, false)
			show = show or child > 0
			hits = math.max(1, child)
			e.group:_expand((q ~= "" and show) or e.group.open, animate and q ~= "" and show)
		elseif e.isStatic then
			show = q == ""
			hits = 0
		end
		show = show and e.visibleState
		rowVisibility(self.window, e, show, animate)
		if show then
			count += hits
		end
	end
	return count
end
function Tab:Clear()
	for _, e in ipairs(table.clone(self.elements)) do
		e.api:Destroy()
	end
	self.count = 0
end
function Tab:GetElements()
	return table.clone(self.elements)
end
function Tab:Destroy()
	self.window:RemoveTab(self)
end
local function tooltip(a, value)
	if not value or value == "" then
		return
	end
	local w, f = a.tab.window, a.frame
	local seq = 0
	f.MouseEnter:Connect(function(x, y)
		seq += 1
		local token = seq
		task.delay(0.42, function()
			if
				seq ~= token
				or a.dead
				or not w:IsVisible()
				or w.activeTab ~= a.tab.root
				or w.modal
				or not f.Visible
				or w.drag
			then
				return
			end
			w.tipText.Text = value
			w.tip.Visible = true
			local v, p = w.viewport.AbsoluteSize, w.viewport.AbsolutePosition
			local xx, yy = x - p.X + 12, y - p.Y + 18
			if yy + w.tip.AbsoluteSize.Y > v.Y - 8 then
				yy = y - p.Y - w.tip.AbsoluteSize.Y - 12
			end
			w.tip.Position = px(math.clamp(xx, 4, math.max(4, v.X - 244)), math.max(4, yy))
		end)
	end)
	f.MouseLeave:Connect(function()
		seq += 1
		w.tip.Visible = false
	end)
end
local function entry(tab, kind, o, height, plain)
	local w = tab.window
	tab.count += 1
	local gap = tab.parentControl and 5 or 6
	local slot = frame(w, tab.page, "Row", px(0, 0), U(1, 0, 0, 0))
	slot.AutomaticSize = Enum.AutomaticSize.Y
	slot.LayoutOrder = tab.count
	pad(slot, 0, 0, 0, gap)
	local f = frame(w, slot, kind, px(0, 0), U(1, 0, 0, height), if plain then nil else "row", 8)
	local e = {
		slot = slot,
		gap = gap,
		frame = f,
		visibleState = o.Visible ~= false,
		isStatic = kind == "Divider" or kind == "Section",
		searchText = string.lower(
			table.concat(
				{ o.Name or o.Title or "", o.Description or "", o.Tooltip or "", o.Content or "" },
				" "
			)
		),
	}
	local a = setmetatable(
		{ Type = kind, frame = f, Frame = f, tab = tab, options = o, entry = e, Enabled = true, cleanups = {} },
		Control
	)
	e.api = a
	f.Visible = e.visibleState
	slot.Visible = e.visibleState
	e.want = e.visibleState
	table.insert(tab.elements, e)
	if o.Flag and o.Flag ~= "" then
		a.Flag = o.Flag
		Panel.Flags[o.Flag] = a
	end
	if o.Disabled or o.Enabled == false then
		a:Lock()
	end
	tooltip(a, o.Tooltip)
	if w.search.Text ~= "" then
		w:_filter()
	end
	return a, f, w
end
function Control:_enabled()
	if self.dead or not self.Enabled or self.tab.window.dead then
		return false
	end
	local tab = self.tab
	while tab.parentControl do
		if not tab.parentControl.Enabled then
			return false
		end
		tab = tab.parentControl.tab
	end
	return true
end
function Control:_canUse()
	local w = self.tab.window
	return self:_enabled() and not w.locked and not w.gated and not w.modal and not w.loading
end
function Control:_on(b, fn)
	b.Activated:Connect(function()
		if self:_canUse() then
			fn()
		end
	end)
end
function Control:_track(area, move, finish)
	area.Active = true
	area.InputBegan:Connect(function(input)
		if not pressed(input) or not self:_canUse() then
			return
		end
		local function update(p)
			if not self:_canUse() then
				return
			end
			local v, d = p - area.AbsolutePosition, area.AbsoluteSize
			move(math.clamp(v.X / math.max(d.X, 1), 0, 1), math.clamp(v.Y / math.max(d.Y, 1), 0, 1))
		end
		self.tab.window:_capture(input, update, finish, self)
		update(point(input))
	end)
end
function Control:SetVisible(show)
	self.entry.visibleState = show == true
	self.tab.window:_filter()
	return self
end
function Control:SetEnabled(enabled)
	self.Enabled = enabled == true
	self.frame.Interactable = self.Enabled
	if not self.Enabled then
		local w = self.tab.window
		if w.binding == self then
			w:_cancelKey()
		end
		if w.drag and w.drag.owner == self then
			w:_stopDrag()
		end
		if self._release then
			self:_release()
		end
		if self.Type == "Paragraph" then
			for _, child in ipairs(self.frame:GetChildren()) do
				if child:IsA("TextLabel") then
					child.TextTransparency = 0.5
				end
			end
			return self
		end
		if not self.veil and not self.entry.group then
			self.veil = frame(w, self.frame, "Disabled", px(0, 0), full, "bg", 8, 40)
			self.veil.BackgroundTransparency = 0.37
		end
	end
	if self.veil then
		self.veil.Visible = not self.Enabled
	end
	if self.Enabled and self.Type == "Paragraph" then
		for _, child in ipairs(self.frame:GetChildren()) do
			if child:IsA("TextLabel") then
				child.TextTransparency = 0
			end
		end
	end
	return self
end
function Control:Lock()
	return self:SetEnabled(false)
end
function Control:Unlock()
	return self:SetEnabled(true)
end
function Control:SetName(value)
	if self.nameLabel then
		self.nameLabel.Text = value
	end
	self.entry.searchText = (
		value
		.. " "
		.. (self.options.Description or "")
		.. " "
		.. (self.options.Tooltip or "")
	):lower()
	self.tab.window:_filter()
end
function Control:Destroy()
	if self.dead then
		return
	end
	local w = self.tab.window
	if w.binding == self then
		w:_cancelKey()
	end
	if w.drag and w.drag.owner == self then
		w:_stopDrag()
	end
	self.dead = true
	if self.Flag and Panel.Flags[self.Flag] == self then
		Panel.Flags[self.Flag] = nil
	end
	if self.entry.group then
		self.entry.group:Clear()
	end
	for _, fn in ipairs(self.cleanups) do
		fn()
	end
	remove(self.tab.elements, self.entry)
	w:_cancelEffect(self.entry.slot)
	w:_cancelEffect(self.frame)
	w:_cancelEffect(self)
	if not w.dead then
		w.tip.Visible = false
	end
	self.entry.slot:Destroy()
	if not w.dead and not self.tab.dead and w.query ~= "" then
		w:_filter()
	end
end
function Control:Get()
	return clone(self[self.slot])
end
function Control:Reset(silent)
	self:Set(clone(self.default), silent)
end
function Control:Serialize()
	return self:Get()
end
function Control:Deserialize(v, silent)
	return self:Set(v, silent)
end
function Control:OnChanged(fn)
	self.changed = self.changed or {}
	self.changed[fn] = true
	return function()
		self.changed[fn] = nil
	end
end
function Control:_emit(value, ...)
	fire(self.options.Callback, clone(value), ...)
	if self.changed then
		for fn in pairs(self.changed) do
			fire(fn, clone(value))
		end
	end
	if self.Flag then
		fire(Panel.OnFlagChanged, self.Flag, clone(value))
		if Panel.AutoSaveConfig then
			Panel:SaveConfig(Panel.AutoSaveConfig)
		end
	end
end
local function state(a, initial, draw, convert, slot)
	a.slot, a.default, a.draw = slot or "CurrentValue", clone(initial), draw
	function a:Set(value, silent)
		if self.dead then
			return false
		end
		if convert then
			local converted, why = convert(value)
			if why == false then
				return false
			end
			value = converted
		end
		self[self.slot] = clone(value)
		draw(self[self.slot], silent)
		if not silent then
			self:_emit(value)
		end
		return true
	end
	assert(a:Set(initial, true), "Invalid initial value for " .. a.Type)
	return a
end
local function row(tab, kind, o, width, base)
	local desc = o.Description and o.Description ~= ""
	local h = (base or 48) + (desc and 18 or 0)
	local a, f, w = entry(tab, kind, o, h)
	local fraction = width and width < 1 and width or 0
	local reserve = fraction == 0 and (width or 0) or 0
	local labelWidth = U(1 - fraction, -26 - reserve, 0, 20)
	a.nameLabel =
		text(w, f, o.Name or kind, px(14, h / 2 - (desc and 19 or 10)), labelWidth, 15, "text", semibold)
	if desc then
		text(w, f, o.Description, px(14, h / 2 + 2), U(1 - fraction, -26 - reserve, 0, 17), 13, "sub")
	end
	local slot = frame(
		w,
		f,
		"Value",
		U(1 - fraction, -12 - reserve, 0, h / 2 - 16),
		U(fraction, reserve, 0, 32),
		nil,
		nil,
		3
	)
	a.baseH = h
	return a, f, w, slot
end
function Control:_unfold(inner, open, extra, arrow)
	local w, f = self.tab.window, self.frame
	local instant = self.unfolded == nil or self.tab.root ~= w.activeTab or w.progress < 0.95
	self.unfolded = open
	inner.Interactable = open
	local from = f.Size.Y.Offset - self.baseH
	local target = open and extra or 0
	w:_ease(f, from, target, 34, function(v, done)
		inner.Visible = open or not done
		f.ClipsDescendants = not done
		f.Size = U(1, 0, 0, self.baseH + math.max(0, v))
	end, instant)
	if arrow then
		w:_ease(self, self.angle or 0, open and 180 or 0, 29, function(v)
			self.angle = v
			arrow.Rotation = v
		end, instant, 0.84)
	end
end
function Tab:CreateCollapsible(name, defaultOpen)
	local a, f, w = entry(self, "Collapsible", { Name = name }, 0, true)
	local group = setmetatable(
		{ parentControl = a, window = w, root = self.root, count = 0, elements = {}, open = defaultOpen
			== true },
		Tab
	)
	a.entry.group = group
	f.AutomaticSize = Enum.AutomaticSize.Y
	stack(f, 6)
	local b = hit(f, "Expand", px(0, 0), U(1, 0, 0, 40))
	b.BackgroundTransparency = 0
	bg(w, b, "selected")
	corner(b, 7)
	a.nameLabel = text(w, b, name, px(14, 0), U(1, -55, 1, 0), 15, "accentText", semibold)
	local arrow = icon(w, b, "down", U(1, -34, 0, 10), "accentText")
	group.page = frame(w, f, "Group", px(0, 0), U(1, 0, 0, 0))
	group.page.LayoutOrder = 1
	group.page.AutomaticSize = Enum.AutomaticSize.Y
	stack(group.page, 0)
	pad(group.page, 8, 0, 0, 0)
	function group:_expand(open, animate)
		if self.expanded == open then
			return
		end
		self.expanded = open
		local function height()
			local h = (self.page.AbsoluteSize.Y or 0) / math.max(0.01, w.scale.Scale)
			if h < 1 then
				for _, child in ipairs(self.elements) do
					if child.want then
						h += child.frame.Size.Y.Offset + child.gap
					end
				end
			end
			return 6 + h
		end
		self.page.Interactable = open
		self.page.Visible = true
		w:_ease(f, self.amount or 0, open and 1 or 0, 33, function(t, done)
			self.amount = t
			arrow.Rotation = -90 * (1 - t)
			f.ClipsDescendants = not done
			f.AutomaticSize = done and Enum.AutomaticSize.Y or Enum.AutomaticSize.None
			f.Size = U(1, 0, 0, done and 0 or 40 + height() * t)
			self.page.Visible = open or not done
		end, not animate or w.progress < 0.95)
	end
	function group:SetOpen(open)
		self.open = open == true
		self:_expand(self.open, w.activeTab == self.root and w.query == "")
		w:_filter()
	end
	function group:IsOpen()
		return self.open
	end
	function group:SetVisible(v)
		return a:SetVisible(v)
	end
	function group:SetEnabled(v)
		a:SetEnabled(v)
		if not v then
			w:_interrupt()
		end
	end
	function group:Destroy()
		a:Destroy()
	end
	a:_on(b, function()
		group:SetOpen(not group.open)
	end)
	group:SetOpen(group.open)
	return group
end
function Tab:CreateSection(name)
	local a, f, w = entry(self, "Section", { Name = name }, 25, true)
	a.nameLabel = text(w, f, name:upper(), px(2, 2), U(1, -4, 1, -1), 12, "sub", bold)
	function a:Set(s)
		self:SetName(s)
		self.nameLabel.Text = s:upper()
	end
	return a
end
function Tab:CreateDivider(name)
	local a, f, w = entry(self, "Divider", { Name = name }, name and 24 or 11, true)
	frame(w, f, "Rule", U(0, 0, 0.5, 0), U(1, 0, 0, 1), "border")
	if name then
		local label = text(w, f, name, px(0, 0), U(0, 0, 1, 0), 13, "sub", semibold)
		label.TextTruncate = Enum.TextTruncate.None
		label.AutomaticSize = Enum.AutomaticSize.X
		label.BackgroundTransparency = 0
		bg(w, label, "bg")
		pad(label, 0, 0, 12, 0)
	end
	return a
end
function Tab:CreateLabel(str, color)
	local a, f, w = entry(self, "Label", { Name = str }, 0, true)
	f.AutomaticSize = Enum.AutomaticSize.Y
	pad(f, 2, 4)
	local l = wrap(text(w, f, str, px(0, 0), U(1, 0, 0, 0), 14, color or "text"))
	a.nameLabel = l
	function a:Set(s, c)
		self:SetName(s)
		if c then
			fg(w, l, c)
		end
	end
	function a:Get()
		return l.Text
	end
	return a
end
function Tab:CreateParagraph(o)
	local a, f, w = entry(self, "Paragraph", o, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	pad(f, 14, 12)
	stack(f, 5)
	local title = wrap(text(w, f, o.Title, px(0, 0), U(1, 0, 0, 0), 15, "text", bold))
	local body = wrap(text(w, f, o.Content, px(0, 0), U(1, 0, 0, 0), 14, "sub"))
	body.LayoutOrder = 1
	body.LineHeight = 1.13
	function a:Set(v)
		title.Text, body.Text = v.Title or title.Text, v.Content or body.Text
		title.Visible, body.Visible = title.Text ~= "", body.Text ~= ""
		self.entry.searchText = (title.Text .. " " .. body.Text):lower()
		w:_filter()
	end
	a:Set(o)
	return a
end
function Tab:CreateImage(o)
	local h = o.Height or 132
	local a, f, w = entry(self, "Image", { Name = o.Caption or "Image" }, h + 16)
	local image = new(
		"ImageLabel",
		f,
		{ Position = px(8, 8), Size = U(1, -16, 0, h), ScaleType = o.ScaleType or Enum.ScaleType.Fit }
	)
	corner(image, 6)
	local caption = text(w, f, "", px(10, h + 9), U(1, -20, 0, 23), 13, "sub", regular, middle)
	function a:Set(id, str)
		image.Image = tonumber(id) and ("rbxassetid://" .. tostring(id)) or id or ""
		caption.Text = str or caption.Text
		f.Size = U(1, 0, 0, h + (caption.Text ~= "" and 38 or 16))
		self.entry.searchText = caption.Text:lower()
	end
	a:Set(o.Image, o.Caption)
	return a
end
function Tab:CreateStat(o)
	local a, _, w, slot = row(self, "Stat", o, 0.39)
	local l = text(w, slot, "", px(0, 0), full, 15, o.Color or "accentText", bold, right)
	function a:Set(v, c)
		l.Text = tostring(v)
		if c then
			fg(w, l, c)
		end
	end
	function a:Get()
		return l.Text
	end
	a:Set(o.Value or "--")
	return a
end
function Tab:CreateButton(o)
	local a, f, w = entry(self, "Button", o, 40, true)
	local b, l, refresh = button(w, f, o.Name or "Button", px(0, 0), full, o.Color, o.Secondary)
	a.nameLabel = l
	function a:Set(s)
		self:SetName(s)
	end
	function a:SetColor(color)
		refresh(color, o.Secondary)
	end
	function a:Press()
		if self:_canUse() then
			play("Click")
			fire(o.Callback)
		end
	end
	a:_on(b, function()
		a:Press()
	end)
	return a
end
local function actions(w, host, defs, fn)
	local n = #defs
	for i, d in ipairs(defs) do
		local b = button(
			w,
			host,
			d.Name or d.Text or "OK",
			U((i - 1) / n, (i - 1) * 8 / n, 0, 0),
			U(1 / n, -8 * (n - 1) / n, 1, 0),
			d.Color,
			d.Secondary == true or (not d.Color and not d.Primary and n > 1)
		)
		b.Activated:Connect(function()
			fn(d, i)
		end)
	end
end
function Tab:CreateButtonRow(o)
	local a, f, w = entry(self, "ButtonRow", o, 38, true)
	local words = {}
	for _, d in ipairs(o.Buttons or {}) do
		table.insert(words, d.Name or "")
	end
	a.entry.searchText = table.concat(words, " "):lower()
	actions(w, f, o.Buttons or {}, function(d)
		if a:_canUse() then
			play("Click")
			fire(d.Callback)
		end
	end)
	return a
end
local function boolean(tab, o, check)
	local a, f, w, slot = row(tab, check and "Checkbox" or "Toggle", o, check and 22 or 40)
	local rail = frame(w, slot, "Switch", px(0, 5), px(check and 22 or 40, 22), "track", check and 6 or 11)
	local dot
	if check then
		dot = icon(w, rail, "check", px(1, 1), "onAccent")
	else
		dot = frame(w, rail, "Thumb", px(3, 3), px(16, 16), white, 8)
	end
	local b = hit(f, "Toggle", px(0, 0), full, 5)
	a:_on(b, function()
		play("Toggle")
		a:Set(not a:Get())
	end)
	return state(a, o.CurrentValue == true, function(v, silent)
		bg(w, rail, v and "accent" or "track", not silent)
		if check then
			dot.Visible = v
		else
			bg(w, dot, v and "onAccent" or white)
			anim(w, dot, { Position = px(v and 21 or 3, 3) }, silent and 0 or 0.15)
		end
	end, function(v)
		return v, type(v) == "boolean"
	end)
end
function Tab:CreateToggle(o)
	return boolean(self, o, false)
end
function Tab:CreateCheckbox(o)
	return boolean(self, o, true)
end

-- Numeric controls. Steps are relative to the lower bound, not to zero.
local function bounds(o)
	local r = o.Range or { o.Min or 0, o.Max or 100 }
	local low, high, step = r[1], r[2], o.Increment or o.Step or 1
	assert(finite(low) and finite(high) and low < high, "Range needs two increasing numbers")
	assert(finite(step) and step > 0, "Increment must be positive")
	local function snap(n)
		if not finite(n) then
			return nil, false
		end
		if n <= low then
			return low
		end
		if n >= high then
			return high
		end
		local v = low + math.round((n - low) / step) * step
		return math.clamp(tonumber(string.format("%.12g", v)), low, high)
	end
	return low, high, step, snap
end
local function format(n, o)
	return string.format("%g", n) .. (o.Suffix or "")
end
local function bar(tab, o, dual, progress)
	local low, high, _, snap = bounds(o)
	local name = progress and "ProgressBar" or (dual and "RangeSlider" or "Slider")
	local a, f, w, slot = row(tab, name, o, dual and 0.44 or 0.31, 40)
	local h = a.baseH
	f.Size = U(1, 0, 0, h + 24)
	local value = text(w, slot, "", px(0, 0), full, 14, "accentText", semibold, right)
	local area = frame(w, f, "Track", px(19, h - 6), U(1, -38, 0, 28), nil, nil, 4)
	local rail = frame(w, area, "Rail", px(0, 11), U(1, 0, 0, 5), "track", 3)
	local fill = frame(w, rail, "Fill", px(0, 0), full, o.Color or "accent", 3)
	local function thumb()
		local handle = frame(w, rail, "Thumb", pct(0, 0.5), px(14, 14), "accent", 7, 3)
		handle.AnchorPoint = center
		outline(w, handle, "row", 2)
		return handle
	end
	local first = not progress and thumb()
	local last = dual and thumb()
	local function fraction(n)
		return (n - low) / (high - low)
	end
	local function draw(v)
		local l = dual and fraction(v[1]) or 0
		local r = fraction(dual and v[2] or v)
		fill.Position, fill.Size = pct(l, 0), pct(r - l, 1)
		if first then
			first.Position = pct(dual and l or r, 0.5)
		end
		if last then
			last.Position = pct(r, 0.5)
		end
		if progress then
			value.Text = tostring(math.round(r * 100)) .. "%"
		elseif dual then
			value.Text = string.format("%g  â€“  %g", v[1], v[2]) .. (o.Suffix or "")
		else
			value.Text = format(v, o)
		end
	end
	local function convert(v)
		if dual then
			if type(v) ~= "table" or not finite(v[1]) or not finite(v[2]) then
				return nil, false
			end
			return { snap(math.min(v[1], v[2])), (snap(math.max(v[1], v[2]))) }
		end
		if progress then
			if not finite(v) then
				return nil, false
			end
			return math.clamp(v, low, high)
		end
		return snap(v)
	end
	state(a, o.CurrentValue or (dual and { low, high } or low), draw, convert)
	if progress then
		local set = a.Set
		function a:Set(v, custom)
			local ok = set(self, v, true)
			if ok and type(custom) == "string" then
				value.Text = custom
			end
			return ok
		end
		if o.Text then
			value.Text = o.Text
		end
		return a
	end
	local index
	a:_track(area, function(x)
		local n = snap(low + (high - low) * x)
		if dual then
			local v = a:Get()
			if not index then
				index = if x < (fraction(v[1]) + fraction(v[2])) / 2 then 1 else 2
			end
			local nextValue = if index == 1 then math.min(n, v[2]) else math.max(n, v[1])
			if v[index] ~= nextValue then
				v[index] = nextValue
				a:Set(v)
			end
		elseif n ~= a.CurrentValue then
			a:Set(n)
		end
	end, function()
		index = nil
		fire(o.OnRelease, a:Get())
	end)
	return a
end
function Tab:CreateSlider(o)
	return bar(self, o, false, false)
end
function Tab:CreateRangeSlider(o)
	return bar(self, o, true, false)
end
function Tab:CreateProgressBar(o)
	return bar(self, o, false, true)
end
local function numeric(tab, o, stepper)
	local _, _, step, snap = bounds(o)
	local a, _, w, slot = row(tab, stepper and "Stepper" or "NumberInput", o, stepper and 144 or 0.43)
	local inset = stepper and 37 or 0
	local box = field(w, slot, "0", px(inset, 0), U(1, -2 * inset, 1, 0))
	box.TextXAlignment = middle
	box:FindFirstChildOfClass("UIPadding").PaddingLeft = UDim.new(0, 3)
	box:FindFirstChildOfClass("UIPadding").PaddingRight = UDim.new(0, 3)
	state(a, o.CurrentValue or (o.Range and o.Range[1]) or o.Min or 0, function(v)
		box.Text = format(v, o)
	end, snap)
	box.Focused:Connect(function()
		box.Text = tostring(a:Get())
	end)
	box.FocusLost:Connect(function()
		if a.dead then
			return
		end
		local n = tonumber(box.Text)
		if a:_canUse() and finite(n) and snap(n) ~= a:Get() then
			a:Set(n)
		else
			a.draw(a:Get())
		end
	end)
	if stepper then
		for _, d in ipairs({ -1, 1 }) do
			local b = button(
				w,
				slot,
				d < 0 and "âˆ’" or "+",
				d < 0 and px(0, 0) or U(1, -32, 0, 0),
				px(32, 32),
				"text",
				true
			)
			a:_on(b, function()
				a:Set(a:Get() + d * step)
			end)
		end
	end
	return a
end
function Tab:CreateStepper(o)
	return numeric(self, o, true)
end
function Tab:CreateNumberInput(o)
	return numeric(self, o, false)
end
function Tab:CreateXYPad(o)
	local a, f, w, slot = row(self, "XYPad", o, 0.4, 40)
	local h = math.max(64, o.Height or 116)
	f.Size = U(1, 0, 0, a.baseH + h + 14)
	local value = text(w, slot, "", px(0, 0), full, 14, "accentText", semibold, right)
	local area = frame(w, f, "Pad", px(14, a.baseH), U(1, -28, 0, h), "field", 6)
	outline(w, area)
	for i = 1, 3 do
		frame(w, area, "Grid", pct(i / 4, 0), U(0, 1, 1, 0), "line")
		frame(w, area, "Grid", pct(0, i / 4), U(1, 0, 0, 1), "line")
	end
	local xLine = frame(w, area, "X", px(0, 0), U(0, 1, 1, 0), "accent")
	local yLine = frame(w, area, "Y", px(0, 0), U(1, 0, 0, 1), "accent")
	xLine.BackgroundTransparency, yLine.BackgroundTransparency = 0.48, 0.48
	local dot = frame(w, area, "Point", pct(0.5, 0.5), px(14, 14), "accent", 7, 3)
	dot.AnchorPoint = center
	outline(w, dot, "row", 2)
	local xmin, xmax, _, sx = bounds({ Range = o.XRange or { -1, 1 }, Increment = o.Increment or 0.01 })
	local ymin, ymax, _, sy = bounds({ Range = o.YRange or { -1, 1 }, Increment = o.Increment or 0.01 })
	state(a, o.CurrentValue or { (xmin + xmax) / 2, (ymin + ymax) / 2 }, function(v)
		local x, y = (v[1] - xmin) / (xmax - xmin), 1 - (v[2] - ymin) / (ymax - ymin)
		dot.Position, xLine.Position, yLine.Position = pct(x, y), pct(x, 0), pct(0, y)
		value.Text = string.format("%g,  %g", v[1], v[2])
	end, function(v)
		if type(v) ~= "table" or not finite(v[1]) or not finite(v[2]) then
			return nil, false
		end
		return { sx(v[1]), (sy(v[2])) }
	end)
	a:_track(area, function(x, y)
		a:Set({ xmin + x * (xmax - xmin), ymin + (1 - y) * (ymax - ymin) })
	end, function()
		fire(o.OnRelease, a:Get())
	end)
	return a
end

-- Text and shortcuts
function Tab:CreateInput(o)
	local multi = o.MultiLine == true
	local a, f, w, slot = row(self, "Input", o, multi and 0 or 0.53, multi and 40 or 48)
	local h = multi and (o.Height or 84) or 32
	if multi then
		f.Size = U(1, 0, 0, a.baseH + h + 12)
		slot.Position, slot.Size = px(12, a.baseH), U(1, -24, 0, h)
	end
	local box = field(w, slot, o.PlaceholderText or "Type here", px(0, 0), full)
	a.TextBox = box
	if multi then
		box.MultiLine, box.TextWrapped, box.TextYAlignment = true, true, Enum.TextYAlignment.Top
		box:FindFirstChildOfClass("UIPadding").PaddingTop = UDim.new(0, 8)
	end
	local clear
	if o.ClearButton and not multi then
		clear = tool(w, slot, "close", U(1, -32, 0, 0), function()
			if a:_canUse() then
				a:Set("")
			end
		end)
		box:FindFirstChildOfClass("UIPadding").PaddingRight = UDim.new(0, 30)
	end
	local function clean(s)
		s = tostring(s)
		if o.MaxLength then
			local n = utf8.offset(s, math.max(0, math.floor(o.MaxLength)) + 1)
			if n then
				s = s:sub(1, n - 1)
			end
		end
		return s
	end
	a.default, a.slot = clean(o.CurrentValue or ""), "CurrentValue"
	function a:Set(s, silent, enter)
		s = clean(s)
		if o.Numeric and s ~= "" and not finite(tonumber(s)) then
			box.Text = self.CurrentValue or ""
			return false
		end
		if o.Validate and not o.Validate(s) then
			box.Text = self.CurrentValue or ""
			return false
		end
		self.CurrentValue, box.Text = s, s
		if clear then
			clear.Visible = s ~= ""
		end
		if not silent then
			self:_emit(s, enter == true)
		end
		return true
	end
	a.CurrentValue = ""
	a:Set(a.default, true)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if clear then
			clear.Visible = box.Text ~= ""
		end
		if box:IsFocused() and a:_canUse() then
			if o.MaxLength and clean(box.Text) ~= box.Text then
				box.Text = clean(box.Text)
				return
			end
			fire(o.OnInput, box.Text)
		end
	end)
	box.FocusLost:Connect(function(enter)
		if a:_canUse() and a:Set(box.Text, false, enter) and o.RemoveTextAfterFocusLost then
			box.Text = ""
		end
	end)
	return a
end
function Tab:CreateCopyBox(o)
	local a, _, w, slot = row(self, "CopyBox", o, 0.6)
	local box = field(w, slot, "", px(0, 0), U(1, -72, 1, 0))
	local b, l = button(w, slot, "Copy", U(1, -64, 0, 0), px(64, 32), "text", true)
	a.slot, a.default = "CurrentValue", tostring(o.Text or "")
	function a:Set(v)
		self.CurrentValue = tostring(v)
		box.Text = self.CurrentValue
	end
	a:Set(a.default)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if box.Text ~= a.CurrentValue then
			box.Text = a.CurrentValue
		end
	end)
	a:_on(b, function()
		local done = Panel.Util.Copy(a.CurrentValue)
		if not done then
			box:CaptureFocus()
			box.CursorPosition = #box.Text + 1
			box.SelectionStart = 1
		end
		l.Text = done and "Copied" or "Ctrl+C"
		task.delay(1.6, function()
			if not a.dead then
				l.Text = "Copy"
			end
		end)
		fire(o.Callback, a.CurrentValue, done)
	end)
	return a
end
function Tab:CreateKeybind(o)
	local a, _, w, slot = row(self, "Keybind", o, 106)
	local b, label = button(w, slot, "None", px(0, 0), full, "text", true)
	a.Mode, a.Active, a.slot, a.default = o.Mode or "Press", false, "CurrentKeybind", o.CurrentKeybind
	function a:_release()
		if self.Active then
			self.Active = false
			fire(o.Callback, false)
		end
	end
	function a:SetMode(mode)
		assert(mode == "Press" or mode == "Toggle" or mode == "Hold", "Unknown keybind mode")
		self:_release()
		self.Mode = mode
	end
	function a.draw()
		label.Text = w.binding == a and "Press keyâ€¦" or keyName(a.CurrentKeybind)
		fg(w, label, w.binding == a and "accentText" or "text")
	end
	function a:Set(k, silent)
		if k == "None" then
			k = nil
		end
		if type(k) == "string" then
			local ok, item = pcall(function()
				return key[k]
			end)
			if not ok or not item then
				return false
			end
			k = item
		end
		if k and (typeof(k) ~= "EnumItem" or k.EnumType ~= key or k.Value == 0) then
			return false
		end
		self:_release()
		self.CurrentKeybind = k
		self.draw()
		if not silent then
			fire(o.ChangedCallback, k)
			if self.changed then
				for fn in pairs(self.changed) do
					fire(fn, k)
				end
			end
			if self.Flag then
				fire(Panel.OnFlagChanged, self.Flag, k)
			end
		end
		return true
	end
	function a:Serialize()
		return self.CurrentKeybind and self.CurrentKeybind.Name or "None"
	end
	a:_on(b, function()
		local active = w.binding == a
		w:_cancelKey()
		if not active then
			w.binding = a
			a.draw()
		end
	end)
	a:Set(a.default, true)
	w.keys[a] = true
	table.insert(a.cleanups, function()
		w.keys[a] = nil
		a:_release()
	end)
	return a
end

-- Choice controls share option mutation, pruning and serialization.
local function optionsOf(list)
	local t = {}
	for _, v in ipairs(list or {}) do
		if not table.find(t, v) then
			table.insert(t, v)
		end
	end
	return t
end
local function choices(tab, kind, o)
	local drop, seg, radio = kind == "Dropdown", kind == "Segmented", kind == "RadioGroup"
	local multi = not (seg or radio) and o.MultipleOptions == true
	local a, f, w, slot = row(tab, kind, o, drop and 0.5 or 0, drop and 48 or 38)
	local options = optionsOf(o.Options)
	local opened, items = not drop, {}
	local head, headText, arrow
	if drop then
		head = hit(slot, "Dropdown", px(0, 0), full)
		bg(w, head, "field")
		head.BackgroundTransparency = 0
		corner(head, 6)
		outline(w, head)
		headText = text(w, head, "", px(10, 0), U(1, -40, 1, 0), 14, "text", semibold)
		arrow = icon(w, head, "down", U(1, -28, 0.5, -10), "sub")
	end
	local inner = frame(w, f, "Choices", px(12, a.baseH), U(1, -24, 0, 0))
	local search = not (seg or radio) and field(w, inner, "Filter options", px(0, 1), U(1, 0, 0, 30)) or nil
	local list
	if seg then
		list = frame(w, inner, "Segments", px(0, 0), U(1, 0, 0, 36), "field", 7)
	else
		list = scroller(w, inner, "Options", px(0, 0), U(1, 0, 0, 0), 3)
		pad(list, 0, 0, 6, 0)
	end
	local empty = text(w, inner, "No options", px(0, 0), U(1, 0, 0, 32), 13, "sub", regular, middle)
	local function selected(v)
		if multi then
			return table.find(a.CurrentOption or {}, v) ~= nil
		end
		return a.CurrentOption == v
	end
	local function layout()
		local searchable = search and (o.Searchable == true or (o.Searchable ~= false and #options > 6))
		if search then
			search.Visible = searchable
		end
		local q = searchable and trim(search.Text):lower() or ""
		local count = 0
		for _, item in ipairs(items) do
			item.b.Visible = contains(tostring(item.v), q)
			if item.b.Visible then
				count += 1
			end
		end
		local y = searchable and 39 or 0
		local h = seg and 36
			or math.max(32, math.min(count, math.max(1, o.MaxVisible or (radio and 8 or 5))) * 35 - 3)
		list.Size, list.Position = U(1, 0, 0, h), px(0, y)
		empty.Position, empty.Visible = px(0, y), count == 0
		inner.Size = U(1, -24, 0, h + y)
		a:_unfold(inner, opened, h + y + 12, arrow)
	end
	local function draw(v)
		if headText then
			local display = if multi then table.concat(v, ", ") elseif v ~= nil then tostring(v) else ""
			headText.Text = display ~= "" and display or (o.PlaceholderText or "Selectâ€¦")
			fg(w, headText, display ~= "" and "text" or "sub")
		end
		for _, item in ipairs(items) do
			local yes = selected(item.v)
			item.b.BackgroundTransparency = yes and 0 or 1
			bg(w, item.b, seg and "accent" or "selected")
			fg(w, item.l, yes and (seg and "onAccent" or "accentText") or "sub")
			if item.tick then
				item.tick.Visible = yes
			end
		end
	end
	local function convert(v)
		if not multi then
			if v ~= nil and not table.find(options, v) then
				return nil, false
			end
			return v
		end
		local out = {}
		for _, pick in ipairs(type(v) == "table" and v or { v }) do
			if table.find(options, pick) and not table.find(out, pick) then
				table.insert(out, pick)
			end
		end
		return out
	end
	local function build()
		for _, item in ipairs(items) do
			item.b:Destroy()
		end
		table.clear(items)
		local n = #options
		local terms = {}
		for _, value in ipairs(options) do
			table.insert(terms, tostring(value))
		end
		a.entry.choices = table.concat(terms, " "):lower()
		if w.query ~= "" then
			w:_filter()
		end
		for i, v in ipairs(options) do
			local b = hit(
				list,
				"Option",
				seg and U((i - 1) / n, 3, 0, 3) or px(0, 0),
				seg and U(1 / n, -6, 1, -6) or U(1, 0, 0, 32)
			)
			b.LayoutOrder = i
			corner(b, 5)
			local l = text(
				w,
				b,
				tostring(v),
				px(radio and 32 or 6, 0),
				U(1, seg and -12 or -40, 1, 0),
				14,
				"text",
				semibold,
				seg and middle or left
			)
			local tick
			if radio then
				local circle = frame(w, b, "Radio", px(8, 8), px(16, 16), "field", 8)
				outline(w, circle, "track")
				tick = frame(w, circle, "Dot", px(3, 3), px(10, 10), "accent", 5)
			elseif not seg then
				tick = icon(w, b, "check", U(1, -28, 0, 6), "accentText")
			end
			table.insert(items, { b = b, v = v, l = l, tick = tick })
			b.MouseEnter:Connect(function()
				if not selected(v) then
					bg(w, b, "hover")
					b.BackgroundTransparency = 0
				end
			end)
			b.MouseLeave:Connect(function()
				if not selected(v) then
					b.BackgroundTransparency = 1
				end
			end)
			a:_on(b, function()
				if multi then
					local picked = a:Get()
					local idx = table.find(picked, v)
					if idx then
						table.remove(picked, idx)
					else
						table.insert(picked, v)
					end
					a:Set(picked)
				else
					if drop then
						a:SetOpen(false)
					end
					a:Set(v)
				end
			end)
		end
		layout()
	end
	function a:SetOpen(v)
		if not drop then
			return
		end
		opened = v == true
		if not opened and search then
			search.Text = ""
		end
		layout()
	end
	function a:GetOptions()
		return table.clone(options)
	end
	function a:Refresh(listOptions, keep)
		local prior = self:Get()
		options = optionsOf(listOptions)
		build()
		if not multi and not table.find(options, prior) then
			prior = if keep or prior == nil then nil else options[1]
		end
		self:Set(prior, true)
	end
	function a:Clear()
		self:Refresh({}, false)
	end
	function a:AddOption(v)
		local copy = self:GetOptions()
		table.insert(copy, v)
		self:Refresh(copy, true)
	end
	function a:RemoveOption(v)
		local copy = self:GetOptions()
		remove(copy, v)
		self:Refresh(copy, true)
	end
	if head then
		a:_on(head, function()
			a:SetOpen(not opened)
		end)
	end
	if search then
		search:GetPropertyChangedSignal("Text"):Connect(function()
			list.CanvasPosition = V(0, 0)
			layout()
		end)
	end
	build()
	local initial = o.CurrentOption or o.CurrentValue
	if multi then
		initial = initial or {}
	elseif not table.find(options, initial) then
		initial = if seg or radio then options[1] else nil
	end
	state(a, initial, draw, convert, "CurrentOption")
	function a:Serialize()
		if self.CurrentOption == nil then
			return { empty = true }
		end
		return self:Get()
	end
	function a:Deserialize(v, silent)
		if type(v) == "table" and v.empty then
			return self:Set(nil, silent)
		end
		return self:Set(v, silent)
	end
	return a
end
function Tab:CreateDropdown(o)
	return choices(self, "Dropdown", o)
end
function Tab:CreateSegmented(o)
	return choices(self, "Segmented", o)
end
function Tab:CreateRadioGroup(o)
	return choices(self, "RadioGroup", o)
end
function Tab:CreateListBox(o)
	return choices(self, "ListBox", o)
end

-- Color controls
local swatches =
	{ C("fa8885"), C("ffb778"), C("eed474"), C("87dfc1"), C("81bfff"), C("b09afd"), C("f6a2ce"), white }
local function chips(a, host, colors)
	local w = a.tab.window
	local marks = {}
	local count = #colors
	for i, c in ipairs(colors) do
		local b = hit(host, "Swatch", U((i - 0.5) / count, 0, 0.5, 0), px(22, 22))
		b.AnchorPoint = center
		b.BackgroundTransparency = 0
		bg(w, b, c)
		corner(b, 11)
		local tick = icon(w, b, "check", px(1, 1), bright(c) and black or white)
		tick.Visible = false
		table.insert(marks, { color = c, mark = tick })
		a:_on(b, function()
			a:Set(c)
		end)
	end
	return function(c)
		for _, t in ipairs(marks) do
			t.mark.Visible = hex(c) == hex(t.color)
		end
	end
end
local function colorCodec(a)
	function a:Serialize()
		return { hex = hex(self.Color), rainbow = self.Rainbow == true }
	end
	function a:Deserialize(raw, silent)
		local c = parseHex(type(raw) == "table" and raw.hex or raw)
		if not c then
			return false
		end
		self:Set(c, silent)
		if self.SetRainbow then
			self:SetRainbow(type(raw) == "table" and raw.rainbow == true)
		end
		return true
	end
end
function Tab:CreateSwatches(o)
	local a, f, w, slot = row(self, "Swatches", o, 0.4, 38)
	f.Size = U(1, 0, 0, a.baseH + 42)
	local label = text(w, slot, "", px(0, 0), full, 13, "sub", semibold, right)
	local selectColor =
		chips(a, frame(w, f, "Palette", px(8, a.baseH), U(1, -16, 0, 30)), o.Colors or swatches)
	state(a, o.Color or (o.Colors or swatches)[1] or white, function(c)
		label.Text = hex(c)
		selectColor(c)
	end, function(c)
		return c, typeof(c) == "Color3"
	end, "Color")
	colorCodec(a)
	return a
end
function Tab:CreateColorPicker(o)
	local a, f, w, slot = row(self, "ColorPicker", o, 114)
	local display = text(w, slot, "", px(0, 0), px(73, 32), 13, "sub", semibold, right)
	local sample = frame(w, slot, "Preview", px(81, 5), px(32, 22), white, 6)
	outline(w, sample, "border")
	local head = hit(f, "Pick color", px(0, 0), U(1, 0, 0, a.baseH), 4)
	local panel = frame(w, f, "Picker", px(14, a.baseH), U(1, -28, 0, 212))
	local sv = frame(w, panel, "SaturationValue", px(0, 0), U(1, 0, 0, 100), white, 5)
	local across = frame(w, sv, "Saturation", px(0, 0), full, white, 5)
	new("UIGradient", across, { Transparency = NumberSequence.new(0, 1) })
	local down = frame(w, sv, "Value", px(0, 0), full, black, 5)
	new("UIGradient", down, { Rotation = 90, Transparency = NumberSequence.new(1, 0) })
	local dot = frame(w, sv, "Selection", px(0, 0), px(12, 12), nil, 6, 4)
	dot.AnchorPoint = center
	outline(w, dot, white, 2)
	local hue = frame(w, panel, "Hue", px(0, 102), U(1, 0, 0, 32))
	local strip = frame(w, hue, "Spectrum", px(0, 10), U(1, 0, 0, 12), white, 6)
	local points = {}
	for i = 0, 6 do
		table.insert(points, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1)))
	end
	new("UIGradient", strip, { Color = ColorSequence.new(points) })
	local mark = frame(w, strip, "Hue marker", px(0, 0), px(7, 17), white, 3, 3)
	mark.AnchorPoint = center
	outline(w, mark, black).Transparency = 0.5
	local box = field(w, panel, "#RRGGBB", px(0, 138), U(0.5, -4, 0, 31))
	local rainbow, rl = button(w, panel, "Rainbow", U(0.5, 4, 0, 138), U(0.5, -4, 0, 31), "sub", true)
	local selectColor = chips(a, frame(w, panel, "Palette", px(0, 177), U(1, 0, 0, 30)), o.Colors or swatches)
	local h, s, v = 0, 0, 0
	local connection
	a.slot, a.default = "Color", o.Color or white
	function a:SetOpen(show)
		self:_unfold(panel, show == true, 222)
	end
	local function render(silent)
		a.Color = Color3.fromHSV(h, s, v)
		local color = a.Color
		bg(w, sample, color)
		bg(w, sv, Color3.fromHSV(h, 1, 1))
		mark.Position, dot.Position = pct(h, 0.5), pct(s, 1 - v)
		display.Text = hex(color)
		if not box:IsFocused() then
			box.Text = display.Text
		end
		selectColor(color)
		if not silent then
			a:_emit(color)
		end
	end
	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		a.Rainbow = false
	end
	function a:SetRainbow(on)
		stop()
		self.Rainbow = on == true
		fg(w, rl, self.Rainbow and "accentText" or "sub")
		rl.Text = self.Rainbow and "Rainbow on" or "Rainbow"
		if self.Rainbow then
			local elapsed = 0
			if s < 0.01 or v < 0.01 then
				s, v = 0.8, 1
			end
			connection = Run.RenderStepped:Connect(function(dt)
				elapsed += dt
				if elapsed < 1 / 24 or a.dead then
					return
				end
				h = (h + elapsed * (o.RainbowSpeed or 0.12)) % 1
				elapsed = 0
				render(false)
			end)
		end
	end
	function a:Set(c, silent)
		if type(c) == "string" then
			c = parseHex(c)
		end
		if typeof(c) ~= "Color3" then
			return false
		end
		self:SetRainbow(false)
		h, s, v = c:ToHSV()
		render(silent)
		return true
	end
	a:_on(head, function()
		a:SetOpen(not a.unfolded)
	end)
	a:_on(rainbow, function()
		a:SetRainbow(not a.Rainbow)
	end)
	a:_track(sv, function(x, y)
		if a.Rainbow then
			a:SetRainbow(false)
		end
		s, v = x, 1 - y
		render(false)
	end)
	a:_track(hue, function(x)
		if a.Rainbow then
			a:SetRainbow(false)
		end
		h = x
		render(false)
	end)
	box.FocusLost:Connect(function()
		if not a:_canUse() or not a:Set(box.Text) then
			box.Text = hex(a.Color)
		end
	end)
	table.insert(a.cleanups, stop)
	a:SetOpen(false)
	a:Set(a.default, true)
	a:SetRainbow(o.Rainbow)
	colorCodec(a)
	return a
end

-- Modals use an independent interaction layer, including for the optional
-- client-side key prompt. Validate permissions on the server, not in this UI.
local function overlay(w, title, content)
	w:_interrupt()
	w.drawer = false
	w:_fit()
	local cover = frame(w, w.main, "Modal", px(0, 0), full, black, nil, 50)
	cover.BackgroundTransparency = 0.4
	cover.Active = true
	local card = new(
		"CanvasGroup",
		cover,
		{ Name = "Card", Position = pct(0.5, 0.5), Size = U(1, -32, 1, -28), BackgroundTransparency = 0 }
	)
	bg(w, card, "row")
	corner(card, 11)
	card.AnchorPoint = center
	outline(w, card)
	new("UISizeConstraint", card, { MaxSize = V(376, 242) })
	local body = scroller(w, card, "Message", px(18, 16), U(1, -36, 1, -84), 8)
	local heading = wrap(text(w, body, title, px(0, 0), U(1, -6, 0, 0), 18, "text", bold))
	local desc = wrap(text(w, body, content, px(0, 0), U(1, -6, 0, 0), 14, "sub"))
	heading.LayoutOrder, desc.LayoutOrder = 1, 2
	local buttons = frame(w, card, "Actions", U(0, 18, 1, -53), U(1, -36, 0, 36))
	return cover, card, body, buttons
end
function Window:Dialog(cfg)
	if self.dead or self.gated or self.loading then
		return nil
	end
	cfg = cfg or {}
	if self.modal then
		self.modal:Close()
	end
	if self.mini then
		self:Minimize(false)
	end
	local cover, card, body, buttons = overlay(self, cfg.Title or "Confirm", cfg.Content or "")
	local w, closed = self, false
	local api = {}
	self.modal = api
	local scale = new("UIScale", card)
	local function transition(v)
		scale.Scale = 0.93 + 0.07 * v
		card.GroupTransparency = math.clamp(1 - v, 0, 1)
		card.Position = U(0.5, 0, 0.5, 12 * (1 - v))
		cover.BackgroundTransparency = 1 - 0.6 * v
	end
	w:_ease(cover, 0, 1, 32, transition, nil, 0.82)
	function api:Close()
		if closed then
			return
		end
		closed = true
		w.modal = nil
		cover.Interactable = false
		cover.Active = false
		w:_ease(cover, 1, 0, 43, function(v, done)
			transition(v)
			if done then
				cover:Destroy()
			end
		end)
	end
	local box
	if cfg.Input then
		local spec = type(cfg.Input) == "table" and cfg.Input or {}
		body.Size = U(1, -36, 1, -130)
		box = field(self, card, spec.PlaceholderText or "Type here", U(0, 18, 1, -99), U(1, -36, 0, 34))
		box.Text = spec.CurrentValue or ""
		api.TextBox = box
	else
		card:FindFirstChildOfClass("UISizeConstraint").MaxSize = V(376, 186)
	end
	local defs = cfg.Buttons or { { Name = "Cancel" }, { Name = "OK", Primary = true, Callback = cfg.Callback } }
	if #defs == 0 then
		defs = { { Name = "Close" } }
	end
	actions(self, buttons, defs, function(d)
		if closed then
			return
		end
		local result = box and box.Text
		api:Close()
		play("Click")
		fire(d.Callback, result)
	end)
	return api
end
function Window:_start(o)
	local function splash()
		if not o.LoadingTitle or self.dead then
			return
		end
		self.loading = true
		local s = frame(self, self.main, "Loading", px(0, 0), full, "bg", nil, 55)
		s.Active = true
		text(self, s, o.LoadingTitle, U(0, 14, 0.5, -46), U(1, -28, 0, 30), 21, "text", bold, middle)
		text(
			self,
			s,
			o.LoadingSubtitle or "Loadingâ€¦",
			U(0, 14, 0.5, -10),
			U(1, -28, 0, 20),
			14,
			"sub",
			regular,
			middle
		)
		local track = frame(self, s, "Track", U(0.18, 0, 0.5, 30), U(0.64, 0, 0, 4), "track", 2)
		local fill = frame(self, track, "Progress", px(0, 0), pct(0, 1), "accent", 2)
		local duration = math.max(0, o.LoadingDuration or 0.9)
		anim(self, fill, { Size = full }, duration)
		task.delay(duration, function()
			if not self.dead then
				self.loading = false
				s:Destroy()
			end
		end)
	end
	if not o.KeySystem then
		splash()
		return
	end
	local cfg = o.KeySettings or {}
	self.gated = true
	local cover, card, body, buttons =
		overlay(self, cfg.Title or "Key required", cfg.Note or "Enter your key to continue.")
	cover.BackgroundTransparency = 0
	bg(self, cover, "bg")
	body.Size = U(1, -36, 1, -150)
	local box = field(self, card, "Key", U(0, 18, 1, -118), U(1, -36, 0, 32))
	local status = text(self, card, "", U(0, 18, 1, -84), U(1, -36, 0, 23), 13, "bad")
	local busy = false
	local function submit()
		if busy or not self.gated then
			return
		end
		busy = true
		local value = box.Text
		local keys = cfg.Keys or cfg.Key or {}
		local ok
		if cfg.Validator then
			local success, result = pcall(cfg.Validator, value)
			ok = success and result == true
		else
			ok = table.find(type(keys) == "table" and keys or { keys }, value) ~= nil
		end
		if self.dead then
			return
		end
		busy = false
		if ok then
			self.gated = false
			cover:Destroy()
			splash()
			fire(cfg.Callback, value)
		else
			status.Text = "That key wasn't accepted."
			fire(cfg.OnFail, value)
		end
	end
	actions(
		self,
		buttons,
		{ {
			Name = "Cancel",
			Callback = function()
				self:Destroy()
			end,
		}, {
			Name = "Unlock",
			Primary = true,
			Callback = submit,
		} },
		function(d)
			d.Callback()
		end
	)
	box.FocusLost:Connect(function(enter)
		if enter then
			submit()
		end
	end)
end

-- Notifications, floating buttons and watermarks may also be used standalone.
local function extras(w, gui)
	if w then
		w.extras[gui] = true
	end
	gui.Destroying:Connect(function()
		if w then
			w.extras[gui] = nil
		end
	end)
end
local notificationIndex = 0
function Panel:Notify(o)
	o = o or {}
	local p = parentOf(o.Parent)
	local w = o.Window or scope(self.CurrentAccent)
	local gui = p:FindFirstChild("Panel.Notifications")
	if not gui then
		gui = screen(p, "Panel.Notifications", o.DisplayOrder or 100)
		local holder = frame(w, gui, "Holder", U(1, -14, 1, -14), U(1, -28, 1, -28))
		holder.AnchorPoint = V(1, 1)
		new("UISizeConstraint", holder, { MaxSize = V(312, 10000) })
		local layout = stack(holder, 9)
		layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	end
	notificationIndex += 1
	local holder = gui:FindFirstChild("Holder")
	local card = frame(w, holder, "Toast", px(0, 0), U(1, 0, 0, 0), "row", 9)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.LayoutOrder = notificationIndex
	pad(card, 14, 12)
	outline(w, card)
	stack(card, 7)
	local header = frame(w, card, "Header", px(0, 0), U(1, 0, 0, 22))
	frame(w, header, "Status", px(0, 7), px(8, 8), o.Color or "accent", 4)
	text(
		w,
		header,
		(o.Icon and o.Icon .. "  " or "") .. (o.Title or "Notice"),
		px(17, 0),
		U(1, -44, 1, 0),
		15,
		"text",
		bold
	)
	local body = wrap(text(w, card, o.Content or "", px(0, 0), U(1, 0, 0, 0), 14, "sub"))
	body.LayoutOrder = 1
	body.Visible = body.Text ~= ""
	local closed = false
	local function dismiss()
		if closed then
			return
		end
		closed = true
		card:Destroy()
		if holder.Parent and #holder:GetChildren() <= 2 then
			gui:Destroy()
		end
	end
	tool(w, header, "close", U(1, -25, 0, -5), dismiss)
	if o.Actions and #o.Actions > 0 then
		local rowFrame = frame(w, card, "Actions", px(0, 0), U(1, 0, 0, 32))
		rowFrame.LayoutOrder = 2
		actions(w, rowFrame, o.Actions, function(d)
			if not closed then
				dismiss()
				fire(d.Callback)
			end
		end)
	end
	play("Notify")
	if (o.Duration or 4) > 0 then
		task.delay(o.Duration or 4, dismiss)
	end
	return { Dismiss = dismiss, Destroy = dismiss }
end
local function floating(o, watermark)
	o = o or {}
	local owner = o.Window
	local p = parentOf(o.Parent)
	local name = (watermark and "Panel.Watermark." or "Panel.Button.") .. (o.Name or "Default")
	local old = p:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local gui = screen(p, name, owner and owner.gui.DisplayOrder + 1 or 12)
	extras(owner, gui)
	local w = scope(owner and owner.accent or themes[o.Theme] or Panel.CurrentAccent)
	local layer = frame(w, gui, "Layer", px(0, 0), full)
	local size = o.Size or 46
	local object, label, base
	local conns = {}
	local function connect(sig, fn)
		table.insert(conns, sig:Connect(fn))
	end
	local stopFPS, unlisten
	if owner then
		unlisten = owner:onTheme(function(t)
			repaint(w, t)
		end)
	end
	base = o.Text or o.Icon or o.Name or (watermark and "Panel" or "UI")
	if watermark then
		object = frame(w, layer, "Watermark", o.Position or px(14, 14), px(0, 32), "row", 7)
		object.Active = true
		object.AutomaticSize = Enum.AutomaticSize.X
		outline(w, object)
		frame(w, object, "Indicator", px(11, 13), px(6, 6), "accent", 3)
		label = text(w, object, base, px(24, 0), U(0, 0, 1, 0), 13, "text", semibold)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.TextTruncate = Enum.TextTruncate.None
		pad(label, 0, 0, 12, 0)
		if o.ShowStats ~= false then
			stopFPS = trackFPS()
			local elapsed = 0
			connect(Run.RenderStepped, function(dt)
				elapsed += dt
				if elapsed >= 0.5 and object.Visible then
					elapsed = 0
					label.Text = string.format(
						"%s    %d FPS    %d ms    %s",
						base,
						Panel._fps,
						Panel.Util.GetPing(),
						Panel.Util.FormatTime()
					)
				end
			end)
		end
	else
		object, label =
			button(w, layer, base, o.Position or U(0, 16, 0.5, -size / 2), px(size, size), "accent", false)
		object:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.29, 0)
		label.TextSize = o.TextSize or 15
	end
	local dragging, start, origin, moved
	connect(object.InputBegan, function(input)
		if pressed(input) then
			dragging, start, origin, moved = input, point(input), object.Position, false
		end
	end)
	connect(Input.InputChanged, function(input)
		if dragging and matches(input, dragging) then
			local d = point(input) - start
			if d.Magnitude > 6 then
				moved = true
			end
			if moved then
				local v = layer.AbsoluteSize
				object.Position = px(
					math.clamp(
						origin.X.Scale * v.X + origin.X.Offset + d.X,
						0,
						math.max(0, v.X - object.AbsoluteSize.X)
					),
					math.clamp(
						origin.Y.Scale * v.Y + origin.Y.Offset + d.Y,
						0,
						math.max(0, v.Y - object.AbsoluteSize.Y)
					)
				)
			end
		end
	end)
	connect(Input.InputEnded, function(input)
		if dragging == input then
			dragging = nil
		end
	end)
	if not watermark then
		connect(object.Activated, function()
			if moved then
				return
			end
			if o.Callback then
				fire(o.Callback)
			elseif owner then
				owner:Toggle()
			end
		end)
	end
	gui.Destroying:Connect(function()
		for _, conn in ipairs(conns) do
			conn:Disconnect()
		end
		if stopFPS then
			stopFPS()
		end
		if unlisten then
			unlisten()
		end
	end)
	return {
		SetText = function(_, s)
			base = s
			label.Text = s
		end,
		SetVisible = function(_, v)
			object.Visible = v
		end,
		SetPosition = function(_, pos)
			object.Position = pos
		end,
		SetTheme = function(_, v)
			repaint(w, themes[v] or palette(tone(w.accent, v)))
		end,
		Destroy = function()
			gui:Destroy()
		end,
	}
end
function Panel:CreateFloatingButton(o)
	return floating(o, false)
end
function Panel:CreateWatermark(o)
	return floating(o, true)
end
local function owned(w, o)
	local copy = table.clone(o or {})
	copy.Window = w
	copy.Parent = w.gui.Parent
	copy.DisplayOrder = w.gui.DisplayOrder + 10
	return copy
end
function Window:Notify(o)
	return Panel:Notify(owned(self, o))
end
function Window:CreateWatermark(o)
	return Panel:CreateWatermark(owned(self, o))
end
function Window:CreateFloatingButton(o)
	return Panel:CreateFloatingButton(owned(self, o))
end

-- Optional settings builders. Only construct these if your project needs them.
function Tab:AddThemeControls()
	local w = self.window
	self:CreateSection("Appearance")
	local picker, tint, preset
	local function custom(color)
		if preset:Get() ~= "Custom" then
			preset:Set("Custom", true)
		end
		w:SetCustomTheme(color, tint:Get())
	end
	local presets = Panel:GetThemeNames()
	table.insert(presets, "Custom")
	preset = self:CreateDropdown({
		Name = "Theme",
		Options = presets,
		CurrentOption = w.themeName,
		Flag = "_PanelTheme",
		Callback = function(name)
			if name == "Custom" then
				custom(picker:Get())
			else
				w:SetTheme(name)
			end
		end,
	})
	tint = self:CreateToggle({
		Name = "Tint surfaces",
		CurrentValue = true,
		Flag = "_PanelTint",
		Callback = function(on)
			if w.themeName == "Custom" then
				w:SetCustomTheme(picker:Get(), on)
			end
		end,
	})
	picker = self:CreateColorPicker({
		Name = "Custom accent",
		Color = w.accent.accent,
		Flag = "_PanelColor",
		Callback = custom,
	})
	return { Theme = preset, TintBody = tint, Accent = picker }
end
function Tab:AddBlurControls()
	local w = self.window
	self:CreateSection("Motion")
	local enabled = self:CreateToggle({
		Name = "Window trail",
		CurrentValue = w.blurEnabled,
		Flag = "_PanelTrail",
		Callback = function(v)
			w:SetBlurEnabled(v)
		end,
	})
	local strength = self:CreateSlider({
		Name = "Trail strength",
		Range = { 0.4, 2.5 },
		Increment = 0.05,
		CurrentValue = w.blurStrength,
		Flag = "_PanelStrength",
		Callback = function(v)
			w:SetBlurStrength(v)
		end,
	})
	local samples = self:CreateSlider({
		Name = "Trail length",
		Range = { 1, 12 },
		CurrentValue = w.blurSamples,
		Flag = "_PanelLength",
		Callback = function(v)
			w:SetBlurSamples(v)
		end,
	})
	return { Enabled = enabled, Strength = strength, Samples = samples }
end
function Tab:AddWindowControls()
	local w = self.window
	self:CreateSection("Window")
	self:CreateToggle({
		Name = "Reduce motion",
		CurrentValue = w.reduced,
		Flag = "_PanelReduce",
		Callback = function(v)
			w:SetReducedMotion(v)
		end,
	})
	self:CreateSlider({
		Name = "Scale",
		Range = { 0.65, 1.6 },
		Increment = 0.05,
		CurrentValue = w.userScale,
		Suffix = "Ã—",
		Flag = "_PanelScale",
		Callback = function(v)
			w:SetUIScale(v)
		end,
	})
	self:CreateSlider({
		Name = "Opacity",
		Range = { 0.35, 1 },
		Increment = 0.05,
		CurrentValue = w.opacity,
		Flag = "_PanelOpacity",
		Callback = function(v)
			w:SetOpacity(v)
		end,
	})
	self:CreateKeybind({
		Name = "Window shortcut",
		CurrentKeybind = w.toggleKey,
		Flag = "_PanelKey",
		ChangedCallback = function(k)
			w:SetToggleKey(k)
		end,
	})
	self:CreateButtonRow({
		Buttons = {
			{
				Name = "Center",
				Callback = function()
					w:Center()
				end,
			},
			{
				Name = "Reset size",
				Callback = function()
					w:ResetSize()
				end,
			},
			{
				Name = "Unload",
				Color = "bad",
				Secondary = true,
				Callback = function()
					w:Dialog({
						Title = "Unload window?",
						Content = "The window will close until you run the script again.",
						Buttons = {
							{ Name = "Cancel" },
							{
								Name = "Unload",
								Color = "bad",
								Callback = function()
									w:Destroy()
								end,
							},
						},
					})
				end,
			},
		},
	})
end
function Tab:AddConfigControls()
	local w = self.window
	self:CreateSection("Session profiles")
	local name = self:CreateInput({
		Name = "New profile",
		PlaceholderText = "Profile name",
		MaxLength = 64,
		ClearButton = true,
	})
	local list = self:CreateDropdown({ Name = "Saved profiles", Options = Panel:ListConfigs() })
	local function status(ok, msg)
		w:Notify({
			Title = ok and "Profiles" or "Couldn't update profile",
			Content = msg,
			Color = ok and "accent" or "bad",
		})
	end
	self:CreateButtonRow({
		Buttons = {
			{
				Name = "Save",
				Primary = true,
				Callback = function()
					local n = trim(name:Get())
					if n == "" then
						n = list:Get() or "Default"
					end
					local ok, msg = Panel:SaveConfig(n)
					status(ok, msg)
					if ok then
						list:Refresh(Panel:ListConfigs(), true)
						list:Set(n, true)
						name:Set("", true)
					end
				end,
			},
			{
				Name = "Load",
				Callback = function()
					status(Panel:LoadConfig(list:Get()))
				end,
			},
			{
				Name = "Delete",
				Color = "bad",
				Secondary = true,
				Callback = function()
					local n = list:Get()
					if not n then
						status(false, "Choose a profile first.")
						return
					end
					w:Dialog({
						Title = "Delete profile?",
						Content = "Remove â€œ" .. n .. "â€ from this session?",
						Buttons = {
							{ Name = "Cancel" },
							{
								Name = "Delete",
								Color = "bad",
								Callback = function()
									status(Panel:DeleteConfig(n))
									list:Refresh(Panel:ListConfigs(), true)
								end,
							},
						},
					})
				end,
			},
		},
	})
	local json = self:CreateInput({
		Name = "Profile JSON",
		PlaceholderText = "Paste or export settings here",
		MultiLine = true,
		Height = 90,
	})
	self:CreateButtonRow({
		Buttons = {
			{
				Name = "Export",
				Callback = function()
					json:Set(Panel:ExportConfig(), true)
					local box = json.TextBox
					box:CaptureFocus()
					box.CursorPosition = #box.Text + 1
					box.SelectionStart = 1
				end,
			},
			{
				Name = "Import",
				Callback = function()
					local ok, err = Panel:ImportConfig(json:Get())
					status(ok, err or "Settings imported.")
				end,
			},
		},
	})
end
function Window:BuildSettingsTab(name, symbol)
	local tab = self:CreateTab(name or "Settings", symbol or "settings")
	tab:AddThemeControls()
	tab:AddWindowControls()
	tab:CreateCollapsible("Motion effects"):AddBlurControls()
	tab:CreateCollapsible("Profiles"):AddConfigControls()
	return tab
end

return Panel
