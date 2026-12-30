-- StudUI Library (all in one, Fredoka One + real CanvasGroup motion blur)
-- Pure UI library: creates NO UI until you call StudUI:CreateWindow / Notify / etc.
-- Put in ReplicatedStorage (or anywhere) as a ModuleScript, or execute via loadstring.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")

local rgb = Color3.fromRGB
local BLACK, WHITE = rgb(0, 0, 0), rgb(255, 255, 255)
local ROW, DARK = rgb(121, 85, 58), rgb(84, 58, 38) -- classic dirt body
local HEADER, TABBAR, SEARCH_H = 36, 40, 34
local BLUR_PAD = 6
local MAX_BLUR_SAMPLES = 12
local TAB_BLUR_SAMPLES = 5

local function makeTheme(top: Color3, bottom: Color3, lip: Color3, bg: Color3?, rowColor: Color3?)
	return {
		top = top,
		bottom = bottom,
		lip = lip,
		bg = bg or DARK,
		row = rowColor or ROW,
	}
end

local THEME = {
	Grass = makeTheme(rgb(140, 214, 64), rgb(80, 164, 38), rgb(46, 104, 22)),
	Dirt = makeTheme(rgb(164, 116, 78), rgb(122, 84, 54), rgb(76, 50, 30)),
	Wood = makeTheme(rgb(196, 148, 92), rgb(150, 106, 62), rgb(94, 64, 36)),
	Green = makeTheme(rgb(160, 236, 62), rgb(94, 192, 30), rgb(52, 120, 16)),
	Emerald = makeTheme(rgb(64, 222, 146), rgb(28, 162, 100), rgb(16, 98, 58), rgb(22, 42, 34), rgb(34, 64, 50)),
	Red = makeTheme(rgb(255, 106, 82), rgb(214, 44, 42), rgb(130, 20, 24)),
	Gold = makeTheme(rgb(255, 208, 68), rgb(240, 158, 30), rgb(156, 96, 14)),
	Copper = makeTheme(rgb(232, 152, 98), rgb(176, 98, 56), rgb(108, 56, 30), rgb(48, 32, 24), rgb(72, 48, 36)),
	Sunset = makeTheme(rgb(255, 158, 86), rgb(232, 78, 96), rgb(138, 34, 56), rgb(48, 28, 34), rgb(72, 42, 50)),
	Lava = makeTheme(rgb(255, 122, 52), rgb(214, 46, 28), rgb(124, 18, 16), rgb(46, 28, 26), rgb(68, 42, 38)),
	Ocean = makeTheme(rgb(76, 198, 255), rgb(34, 118, 214), rgb(18, 68, 134), rgb(26, 42, 68), rgb(40, 62, 98)),
	Cobalt = makeTheme(rgb(96, 148, 255), rgb(44, 82, 212), rgb(22, 44, 132), rgb(24, 30, 56), rgb(38, 48, 84)),
	Ice = makeTheme(rgb(190, 242, 255), rgb(108, 196, 236), rgb(54, 122, 164), rgb(34, 52, 68), rgb(50, 76, 98)),
	Amethyst = makeTheme(rgb(202, 124, 255), rgb(132, 58, 224), rgb(76, 26, 138), rgb(40, 28, 58), rgb(60, 42, 86)),
	Sakura = makeTheme(rgb(255, 162, 206), rgb(232, 88, 152), rgb(148, 38, 90), rgb(52, 30, 42), rgb(76, 44, 62)),
	Rose = makeTheme(rgb(255, 112, 148), rgb(206, 46, 86), rgb(122, 20, 48), rgb(46, 24, 32), rgb(68, 36, 48)),
	Toxic = makeTheme(rgb(186, 255, 62), rgb(112, 206, 22), rgb(58, 122, 8), rgb(24, 36, 20), rgb(38, 56, 30)),
	Stone = makeTheme(rgb(176, 182, 192), rgb(118, 124, 134), rgb(66, 70, 78), rgb(42, 44, 50), rgb(62, 66, 74)),
	Midnight = makeTheme(rgb(88, 108, 156), rgb(44, 56, 94), rgb(22, 28, 52), rgb(16, 18, 28), rgb(28, 32, 46)),
	Obsidian = makeTheme(rgb(132, 142, 158), rgb(72, 78, 92), rgb(34, 38, 46), rgb(24, 26, 32), rgb(40, 44, 52)),
}

local THEME_NAMES = {
	"Grass", "Dirt", "Wood", "Green", "Emerald", "Red", "Gold", "Copper", "Sunset", "Lava",
	"Ocean", "Cobalt", "Ice", "Amethyst", "Sakura", "Rose", "Toxic", "Stone", "Midnight", "Obsidian",
}

local SWATCH_COLORS = {
	rgb(255, 86, 86), rgb(255, 158, 62), rgb(255, 222, 74), rgb(122, 224, 72),
	rgb(68, 208, 255), rgb(96, 138, 255), rgb(196, 114, 255), rgb(255, 255, 255),
}

local StudUI = {
	Version = "2.0.0",
	Flags = {},
	StudImage = "", -- optional tileable stud asset id
	Font = Font.fromEnum(Enum.Font.FredokaOne),
	CurrentAccent = THEME.Grass,
	ConfigFolder = "StudUI_Configs",
	AutoSaveConfig = nil :: string?,
	OnFlagChanged = nil :: ((flag: string, value: any) -> ())?,
	Sounds = { Click = "", Toggle = "", Notify = "" }, -- optional user-supplied rbxassetid strings
	_memConfigs = {} :: { [string]: string },
	_fontListeners = {} :: { (Font) -> () },
	_windows = {} :: { any },
	_notifyCount = 0,
	_fps = 60,
	_fpsConn = nil :: RBXScriptConnection?,
}

---------------------------------------------------------------------
-- Core Helpers
---------------------------------------------------------------------
local function getEnvFn(name: string): any
	local ok, env = pcall(getfenv)
	if not ok or type(env) ~= "table" then return nil end
	local fn = rawget(env, name)
	if typeof(fn) == "function" then return fn end
	return nil
end

local function getGuiParent(override: Instance?): Instance
	if override then return override end
	local gethui = getEnvFn("gethui")
	if gethui then
		local ok, hui = pcall(gethui)
		if ok and hui then return hui end
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function colorToHex(c: Color3): string
	return "#" .. c:ToHex():upper()
end

local function parseHex(str: string): Color3?
	local ok, parsed = pcall(Color3.fromHex, str)
	return if ok then parsed else nil
end

local function themeFromColor(color: Color3, tintBody: boolean)
	local h, s, v = color:ToHSV()
	local top = Color3.fromHSV(h, math.clamp(s * 0.78, 0, 1), math.clamp(v * 1.12 + 0.08, 0, 1))
	local bottom = Color3.fromHSV(h, math.clamp(s * 0.95, 0, 1), math.clamp(v * 0.78, 0.08, 1))
	local lip = Color3.fromHSV(h, math.clamp(s, 0, 1), math.clamp(v * 0.42, 0.04, 1))
	local bg = if tintBody then Color3.fromHSV(h, math.clamp(s * 0.45, 0, 0.42), 0.16) else DARK
	local rowColor = if tintBody then Color3.fromHSV(h, math.clamp(s * 0.38, 0, 0.36), 0.25) else ROW
	return makeTheme(top, bottom, lip, bg, rowColor)
end

local function resolveColor(colorOrName: any, fallback: any)
	if typeof(colorOrName) == "Color3" then
		return themeFromColor(colorOrName, false)
	elseif type(colorOrName) == "string" and THEME[colorOrName] then
		return THEME[colorOrName]
	end
	return fallback or StudUI.CurrentAccent or THEME.Grass
end

local function rowBrick(t)
	return {
		top = t.row:Lerp(WHITE, 0.14),
		bottom = t.row,
		lip = t.bg:Lerp(BLACK, 0.35),
	}
end

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(class) :: any
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	for key, value in props do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

local function tween(inst: Instance, duration: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local t = TweenService:Create(inst, TweenInfo.new(duration, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	return make("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		LineJoinMode = Enum.LineJoinMode.Miter,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function gradient(parent: Instance, t)
	return make("UIGradient", { Color = ColorSequence.new(t.top, t.bottom), Rotation = 90 }, parent)
end

local function bindFont(inst: any)
	inst.FontFace = StudUI.Font
	table.insert(StudUI._fontListeners, function(font)
		if inst.Parent then
			inst.FontFace = font
		end
	end)
end

local function text(parent: Instance, str: string, size: number, props: { [string]: any }?)
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = StudUI.Font,
		Text = str,
		TextSize = size,
		TextColor3 = WHITE,
		ZIndex = 3,
	})
	for key, value in props or {} do
		label[key] = value
	end
	make("UIStroke", { Color = BLACK, Thickness = 1.6 }, label)
	label.Parent = parent
	bindFont(label)
	return label
end

local function playSound(kind: string)
	local id = StudUI.Sounds[kind]
	if not id or id == "" then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.4
	s.Parent = SoundService
	pcall(function()
		s:Play()
	end)
	task.delay(3, function()
		if s.Parent then s:Destroy() end
	end)
end

local function studs(parent: GuiObject, width: number, height: number)
	if StudUI.StudImage ~= "" then
		make("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = StudUI.StudImage,
			ImageTransparency = 0.5,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(14, 14),
		}, parent)
		return
	end
	local layer = make("Frame", {
		Name = "_studs",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	}, parent)
	local cols, rows = math.max(1, math.floor(width / 14)), math.max(1, math.floor(height / 14))
	local x0 = math.floor((width - cols * 14 + 7) / 2)
	local y0 = math.floor((height - rows * 14 + 7) / 2)
	local builtCols = cols
	local function addCol(c: number)
		for r = 0, rows - 1 do
			local stud = make("Frame", {
				Position = UDim2.fromOffset(x0 + c * 14, y0 + r * 14),
				Size = UDim2.fromOffset(7, 7),
				BackgroundColor3 = WHITE,
				BackgroundTransparency = 0.88,
			}, layer)
			make("Frame", { Name = "_s", Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = BLACK, BackgroundTransparency = 0.8 }, stud)
			make("Frame", {
				Name = "_s",
				Position = UDim2.new(0, 2, 1, -2),
				Size = UDim2.new(1, -2, 0, 2),
				BackgroundColor3 = BLACK,
				BackgroundTransparency = 0.8,
			}, stud)
		end
	end
	for c = 0, cols - 1 do
		addCol(c)
	end
	-- Extend columns smoothly only when parent grows wider during window resize
	local cam = Workspace.CurrentCamera
	layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local absW = layer.AbsoluteSize.X
		local scaleGuess = 1
		local anc = layer:FindFirstAncestorOfClass("CanvasGroup")
		if anc then
			local us = anc:FindFirstChildOfClass("UIScale")
			if us then scaleGuess = math.max(us.Scale, 0.2) end
		elseif cam then
			scaleGuess = 1
		end
		local needed = math.min(math.ceil((absW / scaleGuess) / 14) + 1, 48)
		if needed > builtCols then
			for c = builtCols, needed - 1 do
				addCol(c)
			end
			builtCols = needed
		end
	end)
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function disableInteract(inst: Instance)
	pcall(function()
		(inst :: any).Interactable = false
	end)
end

local function pruneClone(orig: Instance, cloned: Instance, invScale: number)
	if cloned:IsA("GuiObject") then
		cloned.Active = false
		cloned.Selectable = false
	end
	if cloned:IsA("GuiButton") then
		cloned.AutoButtonColor = false
	elseif cloned:IsA("TextBox") then
		cloned.TextEditable = false
		cloned.ClearTextOnFocus = false
	elseif cloned:IsA("ScrollingFrame") and orig:IsA("ScrollingFrame") then
		cloned.ScrollingEnabled = false
		cloned.ScrollBarThickness = 0
		cloned.CanvasPosition = orig.CanvasPosition
	end

	local origKids = orig:GetChildren()
	local clonedKids = cloned:GetChildren()
	local isScroller = orig:IsA("ScrollingFrame") and orig.AbsoluteSize.X > 0 and orig.AbsoluteSize.Y > 0
	local pPos = if isScroller then (orig :: ScrollingFrame).AbsolutePosition else Vector2.zero
	local pSize = if isScroller then (orig :: ScrollingFrame).AbsoluteSize else Vector2.zero

	for i = 1, #origKids do
		local oChild = origKids[i]
		local cChild = clonedKids[i]
		if not cChild then continue end

		if oChild.Name == "_s" or oChild.Name == "_noBlur" then
			cChild:Destroy()
			continue
		end

		if oChild:IsA("GuiObject") and cChild:IsA("GuiObject") then
			if not oChild.Visible then
				cChild:Destroy()
				continue
			end

			if isScroller then
				local cPos, cSize = oChild.AbsolutePosition, oChild.AbsoluteSize
				local offY = (cPos.Y + cSize.Y < pPos.Y - 8) or (cPos.Y > pPos.Y + pSize.Y + 8)
				local offX = (cPos.X + cSize.X < pPos.X - 8) or (cPos.X > pPos.X + pSize.X + 8)
				if offY or offX then
					cChild:ClearAllChildren()
					cChild.BackgroundTransparency = 1
					cChild.AutomaticSize = Enum.AutomaticSize.None
					cChild.Size = UDim2.fromOffset(cSize.X * invScale, cSize.Y * invScale)
					if cChild:IsA("TextLabel") or cChild:IsA("TextButton") or cChild:IsA("TextBox") then
						cChild.Text = ""
					end
					if cChild:IsA("ImageLabel") or cChild:IsA("ImageButton") then
						cChild.Image = ""
					end
					continue
				end
			end

			pruneClone(oChild, cChild, invScale)
		elseif #oChild:GetChildren() > 0 then
			pruneClone(oChild, cChild, invScale)
		end
	end
end

local function snapshotGui(src: GuiObject, curScale: number): GuiObject
	local copy = src:Clone()
	pruneClone(src, copy, 1 / math.max(curScale, 0.01))
	return copy
end

-- 3D studded button. Accepts numeric width or UDim2 size.
local function brick(parent: Instance, str: string, colors, widthOrSize: any, height: number?, textSize: number?)
	local isUDim = typeof(widthOrSize) == "UDim2"
	local btnSize = if isUDim then widthOrSize else UDim2.fromOffset(widthOrSize, height or 28)
	local estW = if isUDim then math.max(widthOrSize.X.Offset, 280) else widthOrSize
	local estH = if isUDim then math.max(widthOrSize.Y.Offset, height or 28) else (height or 28)

	local btn = make("TextButton", {
		Size = btnSize,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = colors.lip,
	}, parent)
	stroke(btn, BLACK, 2.5)
	local face = make("Frame", { Size = UDim2.new(1, 0, 1, -4), BackgroundColor3 = WHITE, ClipsDescendants = true }, btn)
	local grad = gradient(face, colors)
	studs(face, estW, estH - 4)
	local shine = make("Frame", {
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, face)
	stroke(shine, WHITE, 1.5, 0.55)
	local label = text(face, str, textSize or 12, {
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(1, -8, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local function push(down: boolean)
		tween(face, 0.12, { Position = UDim2.fromOffset(0, down and 3 or 0) })
	end
	btn.InputBegan:Connect(function(input)
		if isPress(input) and btn.Active then push(true) end
	end)
	btn.InputEnded:Connect(function(input)
		if isPress(input) then push(false) end
	end)
	btn.MouseLeave:Connect(function()
		push(false)
	end)

	local function paint(t)
		if not btn.Parent then return end
		tween(btn, 0.2, { BackgroundColor3 = t.lip })
		grad.Color = ColorSequence.new(t.top, t.bottom)
	end

	return btn, label, paint
end

local function layout(parent: Instance, gap: number, padTop: number?, padBottom: number?, padLeft: number?, padRight: number?)
	local list = make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap) }, parent)
	make("UIPadding", {
		PaddingTop = UDim.new(0, padTop or 0),
		PaddingBottom = UDim.new(0, padBottom or padTop or 0),
		PaddingLeft = UDim.new(0, padLeft or padTop or 0),
		PaddingRight = UDim.new(0, padRight or padLeft or padTop or 0),
	}, parent)
	return list
end

local function fire(callback: any, ...)
	if callback then
		task.spawn(callback, ...)
	end
end

local function track(window, area: GuiObject, scroller: ScrollingFrame?, onMove: (number, number) -> ())
	local active: InputObject? = nil
	local function update(pos: Vector3)
		local start, size = area.AbsolutePosition, area.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then return end
		onMove(math.clamp((pos.X - start.X) / size.X, 0, 1), math.clamp((pos.Y - start.Y) / size.Y, 0, 1))
	end
	area.InputBegan:Connect(function(input)
		if isPress(input) and area.Active then
			active = input
			if scroller then scroller.ScrollingEnabled = false end
			update(input.Position)
		end
	end)
	window:connect(UserInputService.InputChanged, function(input)
		if active and (input == active or input.UserInputType == Enum.UserInputType.MouseMovement) then
			update(input.Position)
		end
	end)
	window:connect(UserInputService.InputEnded, function(input)
		if active and (input == active or input.UserInputType == Enum.UserInputType.MouseButton1) then
			active = nil
			if scroller then scroller.ScrollingEnabled = true end
		end
	end)
end

---------------------------------------------------------------------
-- Library Public Utilities & Configs
---------------------------------------------------------------------
StudUI.Util = {
	Copy = function(str: string): boolean
		local clip = getEnvFn("setclipboard") or getEnvFn("toclipboard")
		if clip then
			local ok = pcall(clip, str)
			return ok
		end
		return false
	end,
	GetFPS = function(): number
		return StudUI._fps
	end,
	GetPing = function(): number
		local p = Players.LocalPlayer
		if not p then return 0 end
		local ok, sec = pcall(function()
			return p:GetNetworkPing()
		end)
		return if ok and sec then math.round(sec * 1000) else 0
	end,
	FormatTime = function(showSeconds: boolean?): string
		return os.date(if showSeconds then "%H:%M:%S" else "%H:%M")
	end,
	FindPlayer = function(partial: string): Player?
		local q = string.lower(partial)
		for _, p in Players:GetPlayers() do
			if string.find(string.lower(p.Name), q, 1, true) or string.find(string.lower(p.DisplayName), q, 1, true) then
				return p
			end
		end
		return nil
	end,
	RandomString = function(len: number?): string
		local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
		local out = {}
		for i = 1, (len or 12) do
			local idx = math.random(1, #chars)
			out[i] = string.sub(chars, idx, idx)
		end
		return table.concat(out)
	end,
}

function StudUI:SetFont(fontFace: Font)
	self.Font = fontFace
	for i = #self._fontListeners, 1, -1 do
		local ok = pcall(self._fontListeners[i], fontFace)
		if not ok then
			table.remove(self._fontListeners, i)
		end
	end
	for _, w in self._windows do
		w:markBlurDirty()
	end
end

function StudUI:GetThemeNames(): { string }
	return table.clone(THEME_NAMES)
end

function StudUI:RegisterTheme(name: string, top: Color3, bottom: Color3, lip: Color3, bg: Color3?, rowColor: Color3?)
	THEME[name] = makeTheme(top, bottom, lip, bg, rowColor)
	if not table.find(THEME_NAMES, name) then
		table.insert(THEME_NAMES, name)
	end
end

function StudUI:GetFlag(flag: string): any
	local api = self.Flags[flag]
	if not api then return nil end
	if api.Get then return api:Get() end
	return api.CurrentValue or api.CurrentOption or api.Color or api.CurrentKeybind
end

function StudUI:SetFlag(flag: string, value: any, silent: boolean?)
	local api = self.Flags[flag]
	if api and api.Set then
		api:Set(value, silent)
	end
end

function StudUI:ResetFlags()
	for _, api in self.Flags do
		if api.Reset then
			api:Reset()
		end
	end
end

function StudUI:SetConfigFolder(folder: string)
	self.ConfigFolder = folder
end

local function ensureConfigFolder(): boolean
	local isfolder, makefolder = getEnvFn("isfolder"), getEnvFn("makefolder")
	if not isfolder or not makefolder then return false end
	local ok, exists = pcall(isfolder, StudUI.ConfigFolder)
	if ok and not exists then
		pcall(makefolder, StudUI.ConfigFolder)
	end
	return true
end

function StudUI:ExportConfig(): string
	local data = {}
	for flag, api in self.Flags do
		if api.Serialize then
			data[flag] = api:Serialize()
		end
	end
	local ok, json = pcall(HttpService.JSONEncode, HttpService, data)
	return if ok then json else "{}"
end

function StudUI:ImportConfig(json: string): (boolean, string?)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(data) ~= "table" then
		return false, "Invalid JSON config"
	end
	for flag, raw in data do
		local api = self.Flags[flag]
		if api and api.Deserialize then
			pcall(api.Deserialize, api, raw)
		end
	end
	return true, nil
end

function StudUI:SaveConfig(name: string): (boolean, string)
	local clean = string.gsub(name or "", "[^%w_%- ]", "")
	if clean == "" then return false, "Enter a config name" end
	local json = self:ExportConfig()
	local writefile = getEnvFn("writefile")
	if writefile and ensureConfigFolder() then
		local ok = pcall(writefile, self.ConfigFolder .. "/" .. clean .. ".json", json)
		if ok then return true, "Saved to file: " .. clean end
	end
	self._memConfigs[clean] = json
	return true, "Saved in memory: " .. clean
end

function StudUI:LoadConfig(name: string): (boolean, string)
	local clean = string.gsub(name or "", "[^%w_%- ]", "")
	if clean == "" then return false, "Select a config" end
	local json: string? = nil
	local readfile, isfile = getEnvFn("readfile"), getEnvFn("isfile")
	if readfile and isfile then
		local path = self.ConfigFolder .. "/" .. clean .. ".json"
		local okExists, exists = pcall(isfile, path)
		if okExists and exists then
			local okRead, content = pcall(readfile, path)
			if okRead then json = content end
		end
	end
	if not json then
		json = self._memConfigs[clean]
	end
	if not json then return false, "Config not found: " .. clean end
	local ok, err = self:ImportConfig(json)
	return ok, if ok then "Loaded: " .. clean else (err or "Load error")
end

function StudUI:DeleteConfig(name: string): (boolean, string)
	local clean = string.gsub(name or "", "[^%w_%- ]", "")
	if clean == "" then return false, "Select a config" end
	local delfile, isfile = getEnvFn("delfile"), getEnvFn("isfile")
	local removed = false
	if delfile and isfile then
		local path = self.ConfigFolder .. "/" .. clean .. ".json"
		local okExists, exists = pcall(isfile, path)
		if okExists and exists then
			removed = pcall(delfile, path)
		end
	end
	if self._memConfigs[clean] then
		self._memConfigs[clean] = nil
		removed = true
	end
	return removed, if removed then "Deleted: " .. clean else "Not found: " .. clean
end

function StudUI:ListConfigs(): { string }
	local seen, out = {}, {}
	local listfiles = getEnvFn("listfiles")
	if listfiles and ensureConfigFolder() then
		local ok, files = pcall(listfiles, self.ConfigFolder)
		if ok and type(files) == "table" then
			for _, path in files do
				local name = string.match(tostring(path), "([^/\\]+)%.json$")
				if name and not seen[name] then
					seen[name] = true
					table.insert(out, name)
				end
			end
		end
	end
	for name in self._memConfigs do
		if not seen[name] then
			seen[name] = true
			table.insert(out, name)
		end
	end
	table.sort(out)
	return out
end

local function register(api, flag: string?)
	if flag and flag ~= "" then
		StudUI.Flags[flag] = api
		api.Flag = flag
	end
	return api
end

local function notifyFlag(flag: string?, value: any)
	if flag and StudUI.OnFlagChanged then
		fire(StudUI.OnFlagChanged, flag, value)
	end
end

local function ensureFpsTracker()
	if StudUI._fpsConn then return end
	local frames, elapsed = 0, 0
	StudUI._fpsConn = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		elapsed += dt
		if elapsed >= 0.4 then
			StudUI._fps = math.round(frames / elapsed)
			frames, elapsed = 0, 0
		end
	end)
end

---------------------------------------------------------------------
-- Notifications
---------------------------------------------------------------------
function StudUI:Notify(o)
	local playerGui = getGuiParent(o.Parent)
	local gui = playerGui:FindFirstChild("StudUI_Notifications")
	if not gui then
		gui = make("ScreenGui", { Name = "StudUI_Notifications", ResetOnSpawn = false, DisplayOrder = 15, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
		local holder = make("Frame", {
			Name = "Holder",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -14, 1, -14),
			Size = UDim2.new(0, 256, 1, -28),
			BackgroundTransparency = 1,
		}, gui)
		make("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 10),
		}, holder)
	end

	local t = resolveColor(o.Color, self.CurrentAccent)
	self._notifyCount += 1
	local wrapper = make("CanvasGroup", {
		Size = UDim2.fromOffset(256, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		LayoutOrder = self._notifyCount,
	}, gui:FindFirstChild("Holder"))

	local card = make("Frame", {
		Position = UDim2.fromOffset(40, 4),
		Size = UDim2.fromOffset(248, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = t.bg or DARK,
	}, wrapper)
	stroke(card, BLACK, 3)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)
	make("UIPadding", { PaddingBottom = UDim.new(0, 4) }, wrapper)

	local bar = make("Frame", { Size = UDim2.fromOffset(248, 26), BackgroundColor3 = WHITE, ClipsDescendants = true }, card)
	gradient(bar, t)
	studs(bar, 248, 26)
	local titleStr = (if o.Icon then o.Icon .. " " else "") .. (o.Title or "Notice")
	text(bar, titleStr, 14, { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })

	local body = text(card, o.Content or "", 12, {
		Size = UDim2.fromOffset(248, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
	})
	make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, body)

	local dismissed = false
	local function dismiss()
		if dismissed then return end
		dismissed = true
		if not wrapper.Parent then return end
		tween(card, 0.2, { Position = UDim2.fromOffset(40, 4) })
		tween(wrapper, 0.2, { GroupTransparency = 1 }).Completed:Wait()
		if wrapper.Parent then wrapper:Destroy() end
	end

	if o.Actions and #o.Actions > 0 then
		local actionBar = make("Frame", {
			Size = UDim2.fromOffset(248, 32),
			BackgroundTransparency = 1,
			LayoutOrder = 2,
		}, card)
		layout(actionBar, 6, 4, 6, 8, 8).FillDirection = Enum.FillDirection.Horizontal
		local count = math.min(#o.Actions, 3)
		for i = 1, count do
			local act = o.Actions[i]
			local actTheme = resolveColor(act.Color, t)
			local btn = brick(actionBar, act.Name or "OK", actTheme, UDim2.new(1 / count, -(6 * (count - 1) / count), 0, 24), nil, 11)
			btn.Activated:Connect(function()
				playSound("Click")
				fire(act.Callback)
				dismiss()
			end)
		end
	end

	local scale = make("UIScale", { Scale = 0.86 }, wrapper)
	tween(wrapper, 0.22, { GroupTransparency = 0 })
	tween(card, 0.24, { Position = UDim2.fromOffset(4, 4) })
	TweenService:Create(scale, TweenInfo.new(0.24, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	playSound("Notify")
	task.delay(o.Duration or 4, dismiss)

	return { Dismiss = dismiss }
end

---------------------------------------------------------------------
-- Standalone Floating Button & Watermark
---------------------------------------------------------------------
function StudUI:CreateFloatingButton(o)
	o = o or {}
	local playerGui = getGuiParent(o.Parent)
	local guiName = "StudUI_FloatBtn_" .. (o.Name or "Toggle")
	local old = playerGui:FindFirstChild(guiName)
	if old then old:Destroy() end

	local size = o.Size or 48
	local gui = make("ScreenGui", { Name = guiName, ResetOnSpawn = false, DisplayOrder = 12, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local accent = if o.Window then o.Window.accent else resolveColor(o.Theme, self.CurrentAccent)

	local btn, label, paint = brick(gui, o.Text or o.Icon or "UI", accent, size, size, o.TextSize or 15)
	btn.Position = o.Position or UDim2.new(0, 18, 0.5, -size / 2)

	local conns = {}
	if o.Window then
		o.Window:onTheme(paint)
	end

	local dragging, startInput, startPos, moved = nil, Vector3.zero, UDim2.new(), false
	table.insert(conns, btn.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging, startInput, startPos, moved = input, input.Position, btn.Position, false
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local delta = input.Position - startInput
			if delta.Magnitude > 7 then moved = true end
			btn.Position = startPos + UDim2.fromOffset(delta.X, delta.Y)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
			if not moved then
				playSound("Click")
				if o.Callback then
					fire(o.Callback)
				elseif o.Window then
					o.Window:Toggle()
				end
			end
		end
	end))
	gui.Destroying:Connect(function()
		for _, c in conns do c:Disconnect() end
	end)

	return {
		SetText = function(_, str: string) label.Text = str end,
		SetVisible = function(_, v: boolean) btn.Visible = v end,
		SetPosition = function(_, pos: UDim2) btn.Position = pos end,
		SetTheme = function(_, nameOrColor: any) paint(resolveColor(nameOrColor)) end,
		Destroy = function()
			if gui.Parent then gui:Destroy() end
		end,
	}
end

function StudUI:CreateWatermark(o)
	o = o or {}
	ensureFpsTracker()
	local playerGui = getGuiParent(o.Parent)
	local guiName = "StudUI_Watermark_" .. (o.Name or "Default")
	local old = playerGui:FindFirstChild(guiName)
	if old then old:Destroy() end

	local gui = make("ScreenGui", { Name = guiName, ResetOnSpawn = false, DisplayOrder = 12, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local accent = if o.Window then o.Window.accent else resolveColor(o.Theme, self.CurrentAccent)

	local frame = make("Frame", {
		Position = o.Position or UDim2.new(0, 14, 0, 14),
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = accent.bg,
		Active = true,
	}, gui)
	stroke(frame, BLACK, 2.5)
	local stripe = make("Frame", { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = WHITE }, frame)
	local stripeGrad = gradient(stripe, accent)
	local label = text(frame, o.Text or (o.Name or "StudUI"), 12, {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4) }, label)

	local conns = {}
	local customText = o.Text
	local showStats = o.ShowStats ~= false
	local function applyWmTheme(t)
		if not frame.Parent then return end
		tween(frame, 0.2, { BackgroundColor3 = t.bg })
		stripeGrad.Color = ColorSequence.new(t.top, t.bottom)
	end
	if o.Window then
		o.Window:onTheme(applyWmTheme)
	end

	local dragging, startInput, startPos = nil, Vector3.zero, UDim2.new()
	table.insert(conns, frame.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging, startInput, startPos = input, input.Position, frame.Position
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local delta = input.Position - startInput
			frame.Position = startPos + UDim2.fromOffset(delta.X, delta.Y)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end))

	local acc = 0
	if showStats then
		table.insert(conns, RunService.RenderStepped:Connect(function(dt)
			acc += dt
			if acc >= 0.5 then
				acc = 0
				local base = customText or o.Name or "StudUI"
				label.Text = string.format("%s  |  %d FPS  |  %d ms  |  %s", base, StudUI._fps, StudUI.Util.GetPing(), StudUI.Util.FormatTime())
			end
		end))
	end
	gui.Destroying:Connect(function()
		for _, c in conns do c:Disconnect() end
	end)

	return {
		SetText = function(_, str: string)
			customText = str
			if not showStats then label.Text = str end
		end,
		SetVisible = function(_, v: boolean) frame.Visible = v end,
		SetPosition = function(_, pos: UDim2) frame.Position = pos end,
		SetTheme = function(_, nameOrColor: any) applyWmTheme(resolveColor(nameOrColor)) end,
		Destroy = function()
			if gui.Parent then gui:Destroy() end
		end,
	}
end

---------------------------------------------------------------------
-- Elements (Tab & Collapsible Groups share the same methods)
---------------------------------------------------------------------
local Tab = {}
Tab.__index = Tab

local function registerElement(tab, frame: GuiObject, searchText: string?, isStatic: boolean?)
	local entry = {
		frame = frame,
		searchText = string.lower(searchText or ""),
		visibleState = true,
		isStatic = isStatic == true,
	}
	table.insert(tab.elements, entry)
	return entry
end

local function attachTooltip(window, target: GuiObject, tooltipText: string?)
	if not tooltipText or tooltipText == "" then return end
	target.MouseEnter:Connect(function()
		window:_showTooltip(tooltipText)
	end)
	target.MouseLeave:Connect(function()
		window:_hideTooltip()
	end)
end

local function attachBaseApi(api, tab, entry, lockOverlay: Frame?)
	function api:SetVisible(v: boolean)
		entry.visibleState = v == true
		entry.frame.Visible = entry.visibleState
		tab.window:markBlurDirty()
	end
	function api:SetEnabled(on: boolean)
		local enabled = on == true
		api.Enabled = enabled
		if lockOverlay then
			lockOverlay.Visible = not enabled
			lockOverlay.Active = not enabled
		end
		for _, d in entry.frame:GetDescendants() do
			if d:IsA("GuiButton") or d:IsA("TextBox") then
				d.Active = enabled
			end
		end
		tab.window:markBlurDirty()
	end
	function api:Lock()
		api:SetEnabled(false)
	end
	function api:Unlock()
		api:SetEnabled(true)
	end
	function api:Destroy()
		if api.Flag and StudUI.Flags[api.Flag] == api then
			StudUI.Flags[api.Flag] = nil
		end
		local idx = table.find(tab.elements, entry)
		if idx then table.remove(tab.elements, idx) end
		if entry.frame.Parent then entry.frame:Destroy() end
		tab.window:markBlurDirty()
	end
	api.Enabled = true
	return api
end

local function makeLockOverlay(frame: GuiObject)
	local ov = make("Frame", {
		Name = "_noBlur",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.55,
		Visible = false,
		ZIndex = 12,
		Active = false,
	}, frame)
	return ov
end

local function row(tab, height: number, name: string?, controlWidth: number?, tooltip: string?)
	tab.count += 1
	local accent = tab.window.accent
	local frame = make("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = accent.row,
		LayoutOrder = tab.count,
	}, tab.page)
	stroke(frame, BLACK, 2)
	tab.window:onTheme(function(t)
		if frame.Parent then
			tween(frame, 0.2, { BackgroundColor3 = t.row })
		end
	end)
	local label = text(frame, name or "", 13, {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -((controlWidth or 0) + 22), 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	attachTooltip(tab.window, frame, tooltip)
	local entry = registerElement(tab, frame, (name or "") .. " " .. (tooltip or ""))
	return frame, label, entry
end

function Tab:CreateSection(name: string)
	self.count += 1
	local window = self.window
	local label = text(self.page, name, 13, {
		Size = UDim2.new(1, 0, 0, 20),
		TextColor3 = window.accent.top:Lerp(WHITE, 0.3),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = self.count,
	})
	window:onTheme(function(t)
		if label.Parent then
			tween(label, 0.2, { TextColor3 = t.top:Lerp(WHITE, 0.3) })
		end
	end)
	local entry = registerElement(self, label, name, true)
	return {
		Type = "Section",
		Set = function(_, new: string)
			label.Text = new
			entry.searchText = string.lower(new)
			window:markBlurDirty()
		end,
		SetVisible = function(_, v: boolean)
			entry.visibleState = v
			label.Visible = v
		end,
		Destroy = function()
			label:Destroy()
		end,
	}
end

function Tab:CreateDivider(labelStr: string?)
	self.count += 1
	local window = self.window
	local wrap = make("Frame", {
		Size = UDim2.new(1, 0, 0, if labelStr and labelStr ~= "" then 18 else 8),
		BackgroundTransparency = 1,
		LayoutOrder = self.count,
	}, self.page)
	local line = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = window.accent.lip,
	}, wrap)
	stroke(line, BLACK, 1)
	if labelStr and labelStr ~= "" then
		local chip = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(0, 16),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = window.accent.bg,
			ZIndex = 2,
		}, wrap)
		local lbl = text(chip, labelStr, 10, { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X })
		make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, lbl)
		window:onTheme(function(t)
			if chip.Parent then chip.BackgroundColor3 = t.bg end
		end)
	end
	window:onTheme(function(t)
		if line.Parent then line.BackgroundColor3 = t.lip end
	end)
	local entry = registerElement(self, wrap, labelStr or "", true)
	return {
		Type = "Divider",
		SetVisible = function(_, v: boolean)
			entry.visibleState = v
			wrap.Visible = v
		end,
		Destroy = function() wrap:Destroy() end,
	}
end

function Tab:CreateLabel(str: string, color: any?)
	local frame, label, entry = row(self, 34, str)
	if color then
		label.TextColor3 = if typeof(color) == "Color3" then color else resolveColor(color).top
	end
	local window = self.window
	local api = {
		Type = "Label",
		Set = function(_, new: string, newColor: any?)
			if label.Text ~= new then
				label.Text = new
				entry.searchText = string.lower(new)
				window:markBlurDirty()
			end
			if newColor then
				label.TextColor3 = if typeof(newColor) == "Color3" then newColor else resolveColor(newColor).top
			end
		end,
		Get = function(): string
			return label.Text
		end,
	}
	return attachBaseApi(api, self, entry, nil)
end

function Tab:CreateStat(o)
	local frame, _, entry = row(self, 34, o.Name, 118, o.Tooltip)
	local pill = make("Frame", {
		Position = UDim2.new(1, -120, 0, 5),
		Size = UDim2.fromOffset(112, 24),
		BackgroundColor3 = self.window.accent.bg,
	}, frame)
	stroke(pill, BLACK, 2)
	self.window:onTheme(function(t)
		if pill.Parent then tween(pill, 0.2, { BackgroundColor3 = t.bg }) end
	end)
	local valLabel = text(pill, tostring(o.Value or "--"), 12, {
		Size = UDim2.new(1, -8, 1, 0),
		Position = UDim2.fromOffset(4, 0),
		TextColor3 = if typeof(o.Color) == "Color3" then o.Color else (if o.Color then resolveColor(o.Color).top else WHITE),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local window = self.window
	local api = {
		Type = "Stat",
		Set = function(_, val: any, newColor: any?)
			local s = tostring(val)
			if valLabel.Text ~= s then
				valLabel.Text = s
				window:markBlurDirty()
			end
			if newColor then
				valLabel.TextColor3 = if typeof(newColor) == "Color3" then newColor else resolveColor(newColor).top
			end
		end,
		Get = function()
			return valLabel.Text
		end,
	}
	return attachBaseApi(api, self, entry, nil)
end

function Tab:CreateParagraph(o)
	self.count += 1
	local window = self.window
	local frame = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = window.accent.row,
		LayoutOrder = self.count,
	}, self.page)
	stroke(frame, BLACK, 2)
	window:onTheme(function(t)
		if frame.Parent then tween(frame, 0.2, { BackgroundColor3 = t.row }) end
	end)
	layout(frame, 4, 8)
	local function line(str: string, size: number, order: number)
		return text(frame, str, size, {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = order,
		})
	end
	local title = line(o.Title or "", 14, 1)
	local content = line(o.Content or "", 12, 2)
	local entry = registerElement(self, frame, (o.Title or "") .. " " .. (o.Content or ""))
	local api = {
		Type = "Paragraph",
		Set = function(_, new)
			title.Text = new.Title or title.Text
			content.Text = new.Content or content.Text
			entry.searchText = string.lower(title.Text .. " " .. content.Text)
			window:markBlurDirty()
		end,
	}
	return attachBaseApi(api, self, entry, nil)
end

function Tab:CreateImage(o)
	self.count += 1
	local window = self.window
	local h = o.Height or 110
	local frame = make("Frame", {
		Size = UDim2.new(1, 0, 0, h + (if o.Caption then 22 else 8)),
		BackgroundColor3 = window.accent.row,
		LayoutOrder = self.count,
	}, self.page)
	stroke(frame, BLACK, 2)
	window:onTheme(function(t)
		if frame.Parent then tween(frame, 0.2, { BackgroundColor3 = t.row }) end
	end)
	local img = make("ImageLabel", {
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 0, h),
		BackgroundColor3 = window.accent.bg,
		Image = o.Image or "",
		ScaleType = o.ScaleType or Enum.ScaleType.Fit,
	}, frame)
	stroke(img, BLACK, 1.5)
	local cap = if o.Caption then text(frame, o.Caption, 11, { Position = UDim2.fromOffset(6, h + 4), Size = UDim2.new(1, -12, 0, 18) }) else nil
	local entry = registerElement(self, frame, o.Caption or "image")
	local api = {
		Type = "Image",
		Set = function(_, imageId: string, caption: string?)
			img.Image = imageId
			if cap and caption then cap.Text = caption end
			window:markBlurDirty()
		end,
	}
	return attachBaseApi(api, self, entry, nil)
end

function Tab:CreateProgressBar(o)
	local window = self.window
	local min, max = if o.Range then o.Range[1] else 0, if o.Range then o.Range[2] else 100
	local frame, _, entry = row(self, 52, o.Name, 90, o.Tooltip)
	local valLabel = text(frame, "", 12, {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local bar = make("Frame", {
		Position = UDim2.fromOffset(10, 31),
		Size = UDim2.new(1, -20, 0, 14),
		BackgroundColor3 = window.accent.bg,
		ClipsDescendants = true,
	}, frame)
	stroke(bar, BLACK, 2)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, ClipsDescendants = true }, bar)
	local isAccent = not o.Color or o.Color == "Accent"
	local grad = gradient(fill, if isAccent then window.accent else resolveColor(o.Color))
	window:onTheme(function(t)
		if bar.Parent then tween(bar, 0.2, { BackgroundColor3 = t.bg }) end
		if isAccent and grad.Parent then grad.Color = ColorSequence.new(t.top, t.bottom) end
	end)

	local api = { Type = "ProgressBar", CurrentValue = min }
	function api:Set(val: number, customText: string?)
		local clamped = math.clamp(val, min, max)
		api.CurrentValue = clamped
		local frac = if max > min then (clamped - min) / (max - min) else 0
		tween(fill, 0.22, { Size = UDim2.fromScale(frac, 1) })
		valLabel.Text = customText or (math.round(frac * 100) .. "%")
		window:markBlurDirty()
	end
	function api:Get(): number
		return api.CurrentValue
	end
	api:Set(o.CurrentValue or min, o.Text)
	return attachBaseApi(register(api, o.Flag), self, entry, nil)
end

function Tab:CreateCopyBox(o)
	local window = self.window
	local frame, _, entry = row(self, 36, o.Name, 174, o.Tooltip)
	local box = make("TextBox", {
		Position = UDim2.new(1, -178, 0, 5),
		Size = UDim2.fromOffset(118, 26),
		BackgroundColor3 = window.accent.bg,
		FontFace = StudUI.Font,
		TextSize = 11,
		TextColor3 = WHITE,
		Text = tostring(o.Text or ""),
		TextEditable = false,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
	}, frame)
	stroke(box, BLACK, 2)
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, box)
	bindFont(box)
	window:onTheme(function(t)
		if box.Parent then tween(box, 0.2, { BackgroundColor3 = t.bg }) end
	end)

	local copyBtn, copyLabel, paint = brick(frame, "Copy", window.accent, 52, 26, 11)
	copyBtn.Position = UDim2.new(1, -56, 0, 5)
	window:onTheme(paint)
	local lockOv = makeLockOverlay(frame)

	copyBtn.Activated:Connect(function()
		playSound("Click")
		local copied = StudUI.Util.Copy(box.Text)
		copyLabel.Text = if copied then "Done" else "Log"
		if not copied then print("[StudUI Copy]", box.Text) end
		fire(o.Callback, box.Text, copied)
		task.delay(1.2, function()
			if copyLabel.Parent then copyLabel.Text = "Copy" end
		end)
	end)

	local api = {
		Type = "CopyBox",
		Set = function(_, newText: string)
			box.Text = tostring(newText)
			window:markBlurDirty()
		end,
		Get = function(): string
			return box.Text
		end,
	}
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateButton(o)
	self.count += 1
	local window = self.window
	local isAccent = o.Color == nil or o.Color == "Accent"
	local colors = if isAccent then window.accent else resolveColor(o.Color)
	local btn, label, paint = brick(self.page, o.Name or "Button", colors, UDim2.new(1, 0, 0, 32), nil, 13)
	btn.LayoutOrder = self.count
	if isAccent then window:onTheme(paint) end
	attachTooltip(window, btn, o.Tooltip)
	local lockOv = makeLockOverlay(btn)
	local entry = registerElement(self, btn, (o.Name or "") .. " " .. (o.Tooltip or ""))

	btn.Activated:Connect(function()
		if not lockOv.Visible then
			playSound("Click")
			fire(o.Callback)
		end
	end)
	local api = {
		Type = "Button",
		Set = function(_, new: string)
			label.Text = new
			entry.searchText = string.lower(new)
			window:markBlurDirty()
		end,
		SetColor = function(_, colorOrName: any)
			paint(resolveColor(colorOrName, window.accent))
		end,
	}
	return attachBaseApi(api, self, entry, lockOv)
end

function Tab:CreateButtonRow(o)
	self.count += 1
	local window = self.window
	local btns = o.Buttons or {}
	local n = math.max(1, #btns)
	local container = make("Frame", {
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		LayoutOrder = self.count,
	}, self.page)
	layout(container, 6, 0).FillDirection = Enum.FillDirection.Horizontal

	local searchParts = {}
	for i = 1, n do
		local def = btns[i]
		local isAccent = def.Color == nil or def.Color == "Accent"
		local colors = if isAccent then window.accent else resolveColor(def.Color)
		local btn, _, paint = brick(container, def.Name or ("Btn " .. i), colors, UDim2.new(1 / n, -(6 * (n - 1) / n), 0, 32), nil, 12)
		btn.LayoutOrder = i
		if isAccent then window:onTheme(paint) end
		attachTooltip(window, btn, def.Tooltip)
		table.insert(searchParts, def.Name or "")
		btn.Activated:Connect(function()
			playSound("Click")
			fire(def.Callback)
		end)
	end
	local entry = registerElement(self, container, table.concat(searchParts, " "))
	return attachBaseApi({ Type = "ButtonRow" }, self, entry, nil)
end

function Tab:CreateToggle(o)
	local window = self.window
	local frame, _, entry = row(self, 34, o.Name, 60, o.Tooltip)
	local btn, label, paint = brick(frame, "OFF", THEME.Red, 56, 26, 12)
	btn.Position = UDim2.new(1, -62, 0, 4)
	local lockOv = makeLockOverlay(frame)
	local defaultVal = o.CurrentValue == true
	local api = { Type = "Toggle", CurrentValue = defaultVal }
	local function show()
		label.Text = if api.CurrentValue then "ON" else "OFF"
		paint(if api.CurrentValue then THEME.Green else THEME.Red)
		window:markBlurDirty()
	end
	function api:Set(value: boolean, silent: boolean?)
		api.CurrentValue = value == true
		show()
		if not silent then
			fire(o.Callback, api.CurrentValue)
			notifyFlag(api.Flag, api.CurrentValue)
		end
	end
	function api:Get(): boolean
		return api.CurrentValue
	end
	function api:Reset()
		api:Set(defaultVal)
	end
	function api:Serialize(): boolean
		return api.CurrentValue
	end
	function api:Deserialize(v)
		api:Set(v == true)
	end
	btn.Activated:Connect(function()
		if not lockOv.Visible then
			playSound("Toggle")
			api:Set(not api.CurrentValue)
		end
	end)
	show()
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateCheckbox(o)
	local window = self.window
	local frame, _, entry = row(self, 34, o.Name, 36, o.Tooltip)
	local box, mark, paint = brick(frame, "", rowBrick(window.accent), 26, 26, 16)
	box.Position = UDim2.new(1, -32, 0, 4)
	local lockOv = makeLockOverlay(frame)
	local defaultVal = o.CurrentValue == true
	local api = { Type = "Checkbox", CurrentValue = defaultVal }
	local function show(t)
		mark.Text = if api.CurrentValue then "✓" else ""
		paint(if api.CurrentValue then (t or window.accent) else rowBrick(t or window.accent))
		window:markBlurDirty()
	end
	window:onTheme(function(t)
		if box.Parent then show(t) end
	end)
	function api:Set(value: boolean, silent: boolean?)
		api.CurrentValue = value == true
		show(window.accent)
		if not silent then
			fire(o.Callback, api.CurrentValue)
			notifyFlag(api.Flag, api.CurrentValue)
		end
	end
	function api:Get(): boolean
		return api.CurrentValue
	end
	function api:Reset()
		api:Set(defaultVal)
	end
	function api:Serialize(): boolean
		return api.CurrentValue
	end
	function api:Deserialize(v)
		api:Set(v == true)
	end
	box.Activated:Connect(function()
		if not lockOv.Visible then
			playSound("Toggle")
			api:Set(not api.CurrentValue)
		end
	end)
	show(window.accent)
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateSlider(o)
	local window = self.window
	local min, max, step = o.Range[1], o.Range[2], o.Increment or 1
	local defaultVal = o.CurrentValue or min
	local frame, _, entry = row(self, 54, o.Name, 92, o.Tooltip)
	local suffix = if o.Suffix then " " .. o.Suffix else ""

	local valBox = make("TextBox", {
		Position = UDim2.new(1, -86, 0, 5),
		Size = UDim2.fromOffset(76, 22),
		BackgroundColor3 = window.accent.bg,
		FontFace = StudUI.Font,
		TextSize = 11,
		TextColor3 = WHITE,
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, frame)
	stroke(valBox, BLACK, 1.8)
	bindFont(valBox)

	local hit = make("Frame", {
		Position = UDim2.fromOffset(10, 30),
		Size = UDim2.new(1, -20, 0, 20),
		BackgroundTransparency = 1,
		Active = true,
	}, frame)
	local bar = make("Frame", { Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = window.accent.bg }, hit)
	stroke(bar, BLACK, 2)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE }, bar)
	local fillGrad = gradient(fill, window.accent)
	window:onTheme(function(t)
		if bar.Parent then
			tween(bar, 0.2, { BackgroundColor3 = t.bg })
			tween(valBox, 0.2, { BackgroundColor3 = t.bg })
			fillGrad.Color = ColorSequence.new(t.top, t.bottom)
		end
	end)
	local lockOv = makeLockOverlay(frame)

	local api = { Type = "Slider" }
	local function set(value: number, silent: boolean?)
		value = math.clamp(min + math.floor((value - min) / step + 0.5) * step, min, max)
		if value == api.CurrentValue then
			valBox.Text = string.format("%g", value) .. suffix
			return
		end
		api.CurrentValue = value
		tween(fill, 0.14, { Size = UDim2.fromScale(if max > min then (value - min) / (max - min) else 0, 1) })
		valBox.Text = string.format("%g", value) .. suffix
		window:markBlurDirty()
		if not silent then
			fire(o.Callback, value)
			notifyFlag(api.Flag, value)
		end
	end
	function api:Set(value: number, silent: boolean?)
		set(value, silent)
	end
	function api:Get(): number
		return api.CurrentValue
	end
	function api:Reset()
		set(defaultVal)
	end
	function api:Serialize(): number
		return api.CurrentValue
	end
	function api:Deserialize(v)
		if type(v) == "number" then set(v) end
	end
	valBox.FocusLost:Connect(function()
		local num = tonumber(string.match(valBox.Text, "%-?%d+%.?%d*"))
		if num then
			set(num)
		else
			valBox.Text = string.format("%g", api.CurrentValue) .. suffix
		end
	end)
	track(window, hit, self.page, function(x)
		if not lockOv.Visible then
			set(min + (max - min) * x)
		end
	end)
	set(defaultVal, true)
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateStepper(o)
	local window = self.window
	local min, max, step = if o.Range then o.Range[1] else 0, if o.Range then o.Range[2] else 100, o.Increment or 1
	local defaultVal = o.CurrentValue or min
	local frame, _, entry = row(self, 34, o.Name, 118, o.Tooltip)

	local minusBtn = brick(frame, "–", THEME.Red, 28, 26, 15)
	minusBtn.Position = UDim2.new(1, -114, 0, 4)
	local valBox = make("Frame", {
		Position = UDim2.new(1, -82, 0, 4),
		Size = UDim2.fromOffset(48, 26),
		BackgroundColor3 = window.accent.bg,
	}, frame)
	stroke(valBox, BLACK, 2)
	window:onTheme(function(t)
		if valBox.Parent then tween(valBox, 0.2, { BackgroundColor3 = t.bg }) end
	end)
	local valLabel = text(valBox, "", 12)
	local plusBtn = brick(frame, "+", THEME.Green, 28, 26, 15)
	plusBtn.Position = UDim2.new(1, -30, 0, 4)
	local lockOv = makeLockOverlay(frame)

	local api = { Type = "Stepper", CurrentValue = defaultVal }
	local function set(val: number, silent: boolean?)
		val = math.clamp(min + math.floor((val - min) / step + 0.5) * step, min, max)
		api.CurrentValue = val
		valLabel.Text = string.format("%g", val) .. (o.Suffix or "")
		window:markBlurDirty()
		if not silent then
			fire(o.Callback, val)
			notifyFlag(api.Flag, val)
		end
	end
	function api:Set(val: number, silent: boolean?) set(val, silent) end
	function api:Get(): number return api.CurrentValue end
	function api:Reset() set(defaultVal) end
	function api:Serialize(): number return api.CurrentValue end
	function api:Deserialize(v) if type(v) == "number" then set(v) end end

	minusBtn.Activated:Connect(function()
		if not lockOv.Visible then playSound("Click"); set(api.CurrentValue - step) end
	end)
	plusBtn.Activated:Connect(function()
		if not lockOv.Visible then playSound("Click"); set(api.CurrentValue + step) end
	end)
	set(defaultVal, true)
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateDropdown(o)
	local window = self.window
	local multi = o.MultipleOptions == true
	local options = table.clone(o.Options or {})
	local searchable = if o.Searchable ~= nil then o.Searchable else (#options > 6)
	local frame, _, entry = row(self, 34, o.Name, 144, o.Tooltip)
	frame.ClipsDescendants = true
	local head, headLabel, headPaint = brick(frame, "", window.accent, 140, 26, 12)
	head.Position = UDim2.new(1, -146, 0, 4)
	window:onTheme(headPaint)

	local searchOffset = if searchable then 32 else 0
	local filterBox: TextBox? = nil
	if searchable then
		filterBox = make("TextBox", {
			Position = UDim2.fromOffset(10, 40),
			Size = UDim2.new(1, -20, 0, 26),
			BackgroundColor3 = window.accent.bg,
			FontFace = StudUI.Font,
			TextSize = 11,
			TextColor3 = WHITE,
			PlaceholderText = "Filter options...",
			Text = "",
			ClearTextOnFocus = false,
			Visible = false,
		}, frame)
		stroke(filterBox, BLACK, 2)
		make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, filterBox)
		bindFont(filterBox)
		window:onTheme(function(t)
			if filterBox and filterBox.Parent then tween(filterBox, 0.2, { BackgroundColor3 = t.bg }) end
		end)
	end

	local list = make("ScrollingFrame", {
		Position = UDim2.fromOffset(10, 40 + searchOffset),
		Size = UDim2.new(1, -20, 0, 0),
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = BLACK,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	}, frame)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, list)
	local lockOv = makeLockOverlay(frame)

	local api = { Type = "Dropdown" }
	local open, items, toggleSeq = false, {}, 0
	local function clean(value)
		if multi then
			return if type(value) == "table" then table.clone(value) else (if value ~= nil then { value } else {})
		end
		return value
	end
	local defaultOpt = if multi then clean(o.CurrentOption or {}) else o.CurrentOption

	local function visibleCount(): number
		local c = 0
		for _, item in items do
			if item.button.Visible then c += 1 end
		end
		return c
	end
	local function paintItems(t)
		local current = api.CurrentOption
		local offBrick = rowBrick(t)
		for value, item in items do
			local on = if multi then table.find(current, value) ~= nil else current == value
			item.paint(if on then t else offBrick)
		end
	end
	window:onTheme(function(t)
		if frame.Parent then paintItems(t) end
	end)

	local function show()
		toggleSeq += 1
		local seq = toggleSeq
		local current = api.CurrentOption
		local shown = if multi then table.concat(current, ", ") else tostring(current or "")
		headLabel.Text = (if shown ~= "" then shown else "Select") .. (if open then "  ▲" else "  ▼")
		paintItems(window.accent)

		local vc = visibleCount()
		local lh = math.min(math.max(0, vc * 30 - 6), 150)
		list.Size = UDim2.new(1, -20, 0, lh)
		if open then
			list.Visible = true
			if filterBox then filterBox.Visible = true end
		end
		local targetH = if open then (40 + searchOffset + lh + (if vc > 0 then 8 else 2)) else 34
		tween(frame, 0.25, { Size = UDim2.new(1, 0, 0, targetH) })
		window:markBlurDirty()
		task.delay(0.25, function()
			if seq == toggleSeq then
				list.Visible = open
				if filterBox then filterBox.Visible = open end
				window:markBlurDirty()
			end
		end)
	end

	local function applyFilter()
		if not filterBox then return end
		local q = string.lower(filterBox.Text)
		for value, item in items do
			item.button.Visible = q == "" or string.find(string.lower(tostring(value)), q, 1, true) ~= nil
		end
		if open then show() end
	end
	if filterBox then
		filterBox:GetPropertyChangedSignal("Text"):Connect(applyFilter)
	end

	function api:Set(value: any, silent: boolean?)
		api.CurrentOption = clean(value)
		show()
		if not silent then
			fire(o.Callback, api.CurrentOption)
			notifyFlag(api.Flag, api.CurrentOption)
		end
	end
	function api:Get(): any
		return api.CurrentOption
	end
	function api:Reset()
		api:Set(defaultOpt)
	end
	function api:Serialize(): any
		return api.CurrentOption
	end
	function api:Deserialize(v)
		api:Set(v)
	end
	function api:Refresh(newOptions: { string }, keepSelection: boolean?)
		options = table.clone(newOptions)
		if not keepSelection and not multi and api.CurrentOption and not table.find(options, api.CurrentOption) then
			api.CurrentOption = options[1]
		end
		for _, item in items do
			item.button:Destroy()
		end
		items = {}
		local offBrick = rowBrick(window.accent)
		for index, value in options do
			local button, _, paint = brick(list, tostring(value), offBrick, UDim2.new(1, -8, 0, 24), nil, 12)
			button.LayoutOrder = index
			items[value] = { button = button, paint = paint }
			button.Activated:Connect(function()
				if lockOv.Visible then return end
				playSound("Click")
				if multi then
					local picked = table.clone(api.CurrentOption)
					local found = table.find(picked, value)
					if found then table.remove(picked, found) else table.insert(picked, value) end
					api:Set(picked)
				else
					open = false
					api:Set(value)
				end
			end)
		end
		applyFilter()
		show()
	end
	function api:AddOption(opt: string)
		if not table.find(options, opt) then
			table.insert(options, opt)
			api:Refresh(options, true)
		end
	end
	function api:RemoveOption(opt: string)
		local idx = table.find(options, opt)
		if idx then
			table.remove(options, idx)
			api:Refresh(options, true)
		end
	end
	function api:Clear()
		options = {}
		api.CurrentOption = if multi then {} else nil
		api:Refresh({}, false)
	end
	head.Activated:Connect(function()
		if not lockOv.Visible then
			playSound("Click")
			open = not open
			show()
		end
	end)
	api.CurrentOption = defaultOpt
	api:Refresh(options, true)
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateInput(o)
	local window = self.window
	local multiLine = o.MultiLine == true
	local boxH = if multiLine then (o.Height or 68) else 26
	local clearable = o.ClearButton == true and not multiLine
	local frame, _, entry = row(self, if multiLine then (boxH + 40) else 34, o.Name, if multiLine then 10 else 154, o.Tooltip)

	local box = make("TextBox", {
		Position = if multiLine then UDim2.fromOffset(10, 32) else UDim2.new(1, -156, 0, 4),
		Size = if multiLine then UDim2.new(1, -20, 0, boxH) else UDim2.fromOffset(if clearable then 124 else 150, 26),
		BackgroundColor3 = window.accent.bg,
		FontFace = StudUI.Font,
		TextSize = 12,
		TextColor3 = WHITE,
		PlaceholderText = o.PlaceholderText or "Type here",
		Text = o.CurrentValue or "",
		MultiLine = multiLine,
		TextWrapped = multiLine,
		TextYAlignment = if multiLine then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center,
		TextXAlignment = if multiLine then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
	}, frame)
	stroke(box, BLACK, 2)
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, if multiLine then 5 else 0) }, box)
	bindFont(box)
	window:onTheme(function(t)
		if box.Parent then tween(box, 0.2, { BackgroundColor3 = t.bg }) end
	end)
	local lockOv = makeLockOverlay(frame)

	if clearable then
		local clr = brick(frame, "X", THEME.Red, 22, 26, 11)
		clr.Position = UDim2.new(1, -28, 0, 4)
		clr.Activated:Connect(function()
			if not lockOv.Visible then
				box.Text = ""
				fire(o.Callback, "", false)
			end
		end)
	end

	if o.Numeric then
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local cleaned = string.gsub(box.Text, "[^%d%.%-]", "")
			if cleaned ~= box.Text then box.Text = cleaned end
		end)
	end

	local defaultVal = o.CurrentValue or ""
	local api = { Type = "Input", CurrentValue = box.Text }
	function api:Set(value: string, silent: boolean?)
		box.Text = tostring(value)
		api.CurrentValue = box.Text
		window:markBlurDirty()
		if not silent then
			fire(o.Callback, box.Text, false)
			notifyFlag(api.Flag, box.Text)
		end
	end
	function api:Get(): string return api.CurrentValue end
	function api:Reset() api:Set(defaultVal) end
	function api:Serialize(): string return api.CurrentValue end
	function api:Deserialize(v) api:Set(tostring(v)) end

	box.FocusLost:Connect(function(enterPressed)
		api.CurrentValue = box.Text
		fire(o.Callback, box.Text, enterPressed)
		notifyFlag(api.Flag, box.Text)
		if o.RemoveTextAfterFocusLost then box.Text = "" end
		window:markBlurDirty()
	end)
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateKeybind(o)
	local window = self.window
	local frame, _, entry = row(self, 34, o.Name, 96, o.Tooltip)
	local defaultKey: Enum.KeyCode? = o.CurrentKeybind
	local keyLabel = if defaultKey then defaultKey.Name else "None"
	local btn, label = brick(frame, keyLabel, THEME.Wood, 92, 26, 11)
	btn.Position = UDim2.new(1, -98, 0, 4)
	local lockOv = makeLockOverlay(frame)

	local api = {
		Type = "Keybind",
		CurrentKeybind = defaultKey,
		Mode = o.Mode or "Press", -- "Press" | "Toggle" | "Hold"
		Active = false,
	}
	local listening = false

	function api:Set(newKey: Enum.KeyCode?, silent: boolean?)
		api.CurrentKeybind = newKey
		label.Text = if newKey then newKey.Name else "None"
		window:markBlurDirty()
		if not silent then
			task.defer(fire, o.ChangedCallback, newKey)
			notifyFlag(api.Flag, if newKey then newKey.Name else "None")
		end
	end
	function api:Get(): Enum.KeyCode? return api.CurrentKeybind end
	function api:SetMode(mode: string) api.Mode = mode end
	function api:Reset() api:Set(defaultKey) end
	function api:Serialize(): string return if api.CurrentKeybind then api.CurrentKeybind.Name else "None" end
	function api:Deserialize(v)
		if v == "None" or v == nil then
			api:Set(nil)
		elseif type(v) == "string" then
			local ok, kc = pcall(function() return Enum.KeyCode[v] end)
			if ok and kc then api:Set(kc) end
		end
	end

	btn.Activated:Connect(function()
		if lockOv.Visible then return end
		playSound("Click")
		listening, window.binding = true, true
		label.Text = "..."
		window:markBlurDirty()
	end)
	window:connect(UserInputService.InputBegan, function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if listening then
			listening = false
			if input.KeyCode == Enum.KeyCode.Escape then
				label.Text = if api.CurrentKeybind then api.CurrentKeybind.Name else "None"
				window:markBlurDirty()
			elseif input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
				api:Set(nil)
			else
				api:Set(input.KeyCode)
			end
			task.defer(function() window.binding = false end)
		elseif not processed and api.CurrentKeybind and input.KeyCode == api.CurrentKeybind and not lockOv.Visible then
			if api.Mode == "Toggle" then
				api.Active = not api.Active
				fire(o.Callback, api.Active)
			elseif api.Mode == "Hold" then
				api.Active = true
				fire(o.Callback, true)
			else
				fire(o.Callback, true)
			end
		end
	end)
	window:connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.Keyboard and api.Mode == "Hold" and api.Active and api.CurrentKeybind and input.KeyCode == api.CurrentKeybind then
			api.Active = false
			fire(o.Callback, false)
		end
	end)
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateColorPicker(o)
	local window = self.window
	local frame, _, entry = row(self, 34, o.Name, 60, o.Tooltip)
	frame.ClipsDescendants = true
	local swatch = make("TextButton", { Position = UDim2.new(1, -62, 0, 4), Size = UDim2.fromOffset(56, 26), Text = "", AutoButtonColor = false }, frame)
	stroke(swatch, BLACK, 2.5)

	local square = make("Frame", { Position = UDim2.fromOffset(10, 40), Size = UDim2.new(1, -20, 0, 90), Active = true, Visible = false }, frame)
	stroke(square, BLACK, 2)
	local white = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE }, square)
	make("UIGradient", { Transparency = NumberSequence.new(0, 1) }, white)
	local black = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, ZIndex = 2 }, square)
	make("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90 }, black)
	local cursor = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, ZIndex = 3 }, square)
	stroke(cursor, WHITE, 2)

	local hue = make("Frame", { Position = UDim2.fromOffset(10, 138), Size = UDim2.new(1, -20, 0, 18), BackgroundColor3 = WHITE, Active = true, Visible = false }, frame)
	stroke(hue, BLACK, 2)
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1)))
	end
	make("UIGradient", { Color = ColorSequence.new(keys) }, hue)
	local mark = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 6, 1, 4), BackgroundColor3 = WHITE }, hue)
	stroke(mark, BLACK, 2)

	local hexLabel = text(frame, "HEX", 11, {
		Position = UDim2.fromOffset(10, 164),
		Size = UDim2.fromOffset(32, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
	})
	local hexBox = make("TextBox", {
		Position = UDim2.fromOffset(44, 164),
		Size = UDim2.new(1, -98, 0, 24),
		BackgroundColor3 = window.accent.bg,
		FontFace = StudUI.Font,
		TextSize = 11,
		TextColor3 = WHITE,
		PlaceholderText = "#RRGGBB",
		ClearTextOnFocus = false,
		Visible = false,
	}, frame)
	stroke(hexBox, BLACK, 2)
	bindFont(hexBox)
	window:onTheme(function(t)
		if hexBox.Parent then tween(hexBox, 0.2, { BackgroundColor3 = t.bg }) end
	end)

	local rbBtn, _, rbPaint = brick(frame, "RB", rowBrick(window.accent), 38, 24, 10)
	rbBtn.Position = UDim2.new(1, -48, 0, 164)
	rbBtn.Visible = false

	local swatchRow = make("Frame", {
		Position = UDim2.fromOffset(10, 196),
		Size = UDim2.new(1, -20, 0, 20),
		BackgroundTransparency = 1,
		Visible = false,
	}, frame)
	layout(swatchRow, 4, 0).FillDirection = Enum.FillDirection.Horizontal

	local defaultColor = o.Color or WHITE
	local h, s, v = defaultColor:ToHSV()
	local hexFocused, rainbow = false, o.Rainbow == true
	local lockOv = makeLockOverlay(frame)
	local api = { Type = "ColorPicker", Rainbow = rainbow }

	local function paintRb()
		rbPaint(if rainbow then THEME.Green else rowBrick(window.accent))
	end
	window:onTheme(function()
		if rbBtn.Parent then paintRb() end
	end)

	local function apply(silent: boolean?, skipBlurMark: boolean?)
		api.Color = Color3.fromHSV(h, s, v)
		swatch.BackgroundColor3 = api.Color
		square.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		cursor.Position = UDim2.fromScale(s, 1 - v)
		mark.Position = UDim2.fromScale(h, 0.5)
		if not hexFocused then
			hexBox.Text = colorToHex(api.Color)
		end
		if not skipBlurMark then window:markBlurDirty() end
		if not silent then
			fire(o.Callback, api.Color)
			notifyFlag(api.Flag, api.Color)
		end
	end

	for i = 1, #SWATCH_COLORS do
		local c = SWATCH_COLORS[i]
		local b = make("TextButton", {
			Size = UDim2.new(1 / #SWATCH_COLORS, -(4 * (#SWATCH_COLORS - 1) / #SWATCH_COLORS), 1, 0),
			BackgroundColor3 = c,
			Text = "",
			AutoButtonColor = false,
		}, swatchRow)
		stroke(b, BLACK, 1.8)
		b.Activated:Connect(function()
			if not lockOv.Visible then
				rainbow = false
				api.Rainbow = false
				paintRb()
				h, s, v = c:ToHSV()
				apply()
			end
		end)
	end

	function api:Set(color: Color3, silent: boolean?)
		h, s, v = color:ToHSV()
		apply(silent)
	end
	function api:Get(): Color3 return api.Color end
	function api:SetRainbow(on: boolean)
		rainbow = on == true
		api.Rainbow = rainbow
		paintRb()
	end
	function api:Reset()
		rainbow = false
		api.Rainbow = false
		paintRb()
		api:Set(defaultColor)
	end
	function api:Serialize()
		return { hex = colorToHex(api.Color), rainbow = rainbow }
	end
	function api:Deserialize(val)
		if type(val) == "string" then
			local c = parseHex(val)
			if c then api:Set(c) end
		elseif type(val) == "table" then
			if val.hex then
				local c = parseHex(val.hex)
				if c then api:Set(c) end
			end
			if val.rainbow ~= nil then api:SetRainbow(val.rainbow) end
		end
	end

	local rbEntry = {
		step = function(dt: number, doBlurMark: boolean)
			if rainbow and frame.Parent then
				h = (h + dt * 0.22) % 1
				apply(false, not doBlurMark)
			end
		end,
	}
	table.insert(window.rainbows, rbEntry)

	rbBtn.Activated:Connect(function()
		if not lockOv.Visible then
			playSound("Click")
			api:SetRainbow(not rainbow)
		end
	end)
	hexBox.Focused:Connect(function() hexFocused = true end)
	hexBox.FocusLost:Connect(function()
		hexFocused = false
		local parsed = parseHex(hexBox.Text)
		if parsed then
			rainbow = false
			api.Rainbow = false
			paintRb()
			api:Set(parsed)
		else
			hexBox.Text = colorToHex(api.Color)
		end
	end)
	track(window, square, self.page, function(x, y)
		if not lockOv.Visible then
			rainbow = false; api.Rainbow = false; paintRb()
			s, v = x, 1 - y
			apply()
		end
	end)
	track(window, hue, self.page, function(x)
		if not lockOv.Visible then
			rainbow = false; api.Rainbow = false; paintRb()
			h = x
			apply()
		end
	end)

	local open, toggleSeq = false, 0
	local function setVis(vState: boolean)
		square.Visible, hue.Visible, hexLabel.Visible, hexBox.Visible, rbBtn.Visible, swatchRow.Visible =
			vState, vState, vState, vState, vState, vState
	end
	swatch.Activated:Connect(function()
		if lockOv.Visible then return end
		playSound("Click")
		open = not open
		toggleSeq += 1
		local seq = toggleSeq
		if open then setVis(true) end
		tween(frame, 0.25, { Size = UDim2.new(1, 0, 0, if open then 224 else 34) })
		window:markBlurDirty()
		task.delay(0.25, function()
			if seq == toggleSeq then
				setVis(open)
				window:markBlurDirty()
			end
		end)
	end)
	paintRb()
	apply(true)
	return attachBaseApi(register(api, o.Flag), self, entry, lockOv)
end

function Tab:CreateCollapsible(name: string, defaultOpen: boolean?)
	self.count += 1
	local window = self.window
	local open = defaultOpen == true
	local frame = make("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = window.accent.bg:Lerp(WHITE, 0.05),
		ClipsDescendants = true,
		LayoutOrder = self.count,
	}, self.page)
	stroke(frame, BLACK, 2)
	window:onTheme(function(t)
		if frame.Parent then tween(frame, 0.2, { BackgroundColor3 = t.bg:Lerp(WHITE, 0.05) }) end
	end)

	local head, headLabel, headPaint = brick(frame, (if open then "▼  " else "▶  ") .. name, rowBrick(window.accent), UDim2.new(1, 0, 0, 32), nil, 12)
	window:onTheme(function(t)
		if head.Parent then headPaint(rowBrick(t)) end
	end)

	local inner = make("Frame", {
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		Visible = open,
	}, frame)
	local innerList = layout(inner, 6, 6, 8, 6, 6)
	local group = setmetatable({ page = inner, window = window, elements = {}, count = 0 }, Tab)
	local toggleSeq = 0

	local function fullH(): number
		return 34 + innerList.AbsoluteContentSize.Y + 14
	end
	innerList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		if open and frame.Parent then
			frame.Size = UDim2.new(1, 0, 0, fullH())
			inner.Size = UDim2.new(1, 0, 0, innerList.AbsoluteContentSize.Y + 14)
			window:markBlurDirty()
		end
	end)

	local function applyOpen(state: boolean)
		open = state
		toggleSeq += 1
		local seq = toggleSeq
		headLabel.Text = (if open then "▼  " else "▶  ") .. name
		if open then
			inner.Visible = true
			inner.Size = UDim2.new(1, 0, 0, innerList.AbsoluteContentSize.Y + 14)
			tween(frame, 0.24, { Size = UDim2.new(1, 0, 0, fullH()) })
		else
			tween(frame, 0.22, { Size = UDim2.new(1, 0, 0, 34) })
			task.delay(0.22, function()
				if seq == toggleSeq then
					inner.Visible = false
					window:markBlurDirty()
				end
			end)
		end
		window:markBlurDirty()
	end

	head.Activated:Connect(function()
		playSound("Click")
		applyOpen(not open)
	end)
	if open then
		task.defer(function()
			if open and frame.Parent then
				frame.Size = UDim2.new(1, 0, 0, fullH())
				inner.Size = UDim2.new(1, 0, 0, innerList.AbsoluteContentSize.Y + 14)
			end
		end)
	end

	local entry = registerElement(self, frame, name, true)
	group.SetOpen = function(_, v: boolean) applyOpen(v == true) end
	group.SetVisible = function(_, v: boolean)
		entry.visibleState = v
		frame.Visible = v
	end
	group.Destroy = function()
		frame:Destroy()
	end
	return group
end

---------------------------------------------------------------------
-- Built-in Convenience Builders (no UI created unless called!)
---------------------------------------------------------------------
function Tab:AddThemeControls()
	local window = self.window
	self:CreateSection("Theme")
	local customAccent
	local tintBody

	local themeDrop = self:CreateDropdown({
		Name = "Preset",
		Options = THEME_NAMES,
		CurrentOption = window.themeName,
		Flag = "_StudUI_Theme",
		Callback = function(choice)
			window:SetTheme(choice)
			if customAccent and THEME[choice] then
				customAccent:Set(THEME[choice].top, true)
			end
		end,
	})
	tintBody = self:CreateToggle({
		Name = "Tint menu body",
		CurrentValue = true,
		Flag = "_StudUI_TintBody",
		Callback = function(on)
			if window.themeName == "Custom" and customAccent then
				window:SetCustomTheme(customAccent.Color, on)
			end
		end,
	})
	customAccent = self:CreateColorPicker({
		Name = "Custom accent",
		Color = window.accent.top,
		Flag = "_StudUI_CustomAccent",
		Callback = function(color)
			window:SetCustomTheme(color, tintBody.CurrentValue)
		end,
	})
	return { Theme = themeDrop, TintBody = tintBody, Accent = customAccent }
end

function Tab:AddBlurControls()
	local window = self.window
	self:CreateSection("Motion Blur")
	local toggle = self:CreateToggle({
		Name = "Motion blur",
		CurrentValue = window.blurEnabled,
		Flag = "_StudUI_BlurEnabled",
		Callback = function(on) window:SetBlurEnabled(on) end,
	})
	local strength = self:CreateSlider({
		Name = "Blur strength",
		Range = { 0.4, 2.5 },
		Increment = 0.05,
		Suffix = "x",
		CurrentValue = window.blurStrength,
		Flag = "_StudUI_BlurStrength",
		Callback = function(v) window:SetBlurStrength(v) end,
	})
	local samples = self:CreateSlider({
		Name = "Blur samples",
		Range = { 4, MAX_BLUR_SAMPLES },
		Increment = 1,
		CurrentValue = window.blurSamples,
		Flag = "_StudUI_BlurSamples",
		Callback = function(v) window:SetBlurSamples(v) end,
	})
	return { Enabled = toggle, Strength = strength, Samples = samples }
end

function Tab:AddWindowControls()
	local window = self.window
	self:CreateSection("Window")
	self:CreateSlider({
		Name = "UI scale",
		Range = { 0.65, 1.35 },
		Increment = 0.05,
		Suffix = "x",
		CurrentValue = 1,
		Flag = "_StudUI_Scale",
		Callback = function(v) window:SetUIScale(v) end,
	})
	self:CreateSlider({
		Name = "Window opacity",
		Range = { 0.35, 1 },
		Increment = 0.05,
		CurrentValue = window.opacity,
		Flag = "_StudUI_Opacity",
		Callback = function(v) window:SetOpacity(v) end,
	})
	self:CreateKeybind({
		Name = "Toggle menu key",
		CurrentKeybind = window.toggleKey,
		Flag = "_StudUI_ToggleKey",
		ChangedCallback = function(k) window:SetToggleKey(k) end,
	})
	self:CreateButtonRow({
		Buttons = {
			{ Name = "Center", Callback = function() window:Center() end },
			{ Name = "Reset size", Color = "Wood", Callback = function() window:ResetSize() end },
			{ Name = "Unload", Color = "Red", Callback = function() window:Destroy() end },
		},
	})
end

function Tab:AddConfigControls()
	local window = self.window
	self:CreateSection("Configs")
	local nameInput = self:CreateInput({ Name = "Config name", PlaceholderText = "default" })
	local configDrop = self:CreateDropdown({ Name = "Saved", Options = StudUI:ListConfigs(), Searchable = false })
	self:CreateButtonRow({
		Buttons = {
			{
				Name = "Save",
				Color = "Green",
				Callback = function()
					local n = if nameInput:Get() ~= "" then nameInput:Get() else (configDrop:Get() or "default")
					local ok, msg = StudUI:SaveConfig(n)
					configDrop:Refresh(StudUI:ListConfigs(), true)
					window:Notify({ Title = if ok then "Saved" else "Error", Content = msg, Color = if ok then "Green" else "Red" })
				end,
			},
			{
				Name = "Load",
				Callback = function()
					local n = if configDrop:Get() and configDrop:Get() ~= "" then configDrop:Get() else nameInput:Get()
					local ok, msg = StudUI:LoadConfig(n)
					window:Notify({ Title = if ok then "Loaded" else "Error", Content = msg, Color = if ok then "Green" else "Red" })
				end,
			},
			{
				Name = "Delete",
				Color = "Red",
				Callback = function()
					local n = if configDrop:Get() and configDrop:Get() ~= "" then configDrop:Get() else nameInput:Get()
					local ok, msg = StudUI:DeleteConfig(n)
					configDrop:Refresh(StudUI:ListConfigs(), false)
					window:Notify({ Title = if ok then "Deleted" else "Error", Content = msg })
				end,
			},
		},
	})
	self:CreateInput({
		Name = "Import JSON",
		PlaceholderText = "Paste JSON & enter",
		RemoveTextAfterFocusLost = true,
		Callback = function(txt)
			if txt == "" then return end
			local ok, err = StudUI:ImportConfig(txt)
			window:Notify({ Title = if ok then "Imported" else "Error", Content = if ok then "Config imported." else (err or "Bad JSON") })
		end,
	})
	self:CreateButton({
		Name = "Export JSON to clipboard",
		Color = "Gold",
		Callback = function()
			local json = StudUI:ExportConfig()
			local ok = StudUI.Util.Copy(json)
			if not ok then print("[StudUI Config JSON]", json) end
			window:Notify({ Title = if ok then "Exported" else "Printed JSON", Content = if ok then "Copied config JSON." else "Check output console." })
		end,
	})
end

---------------------------------------------------------------------
-- Window
---------------------------------------------------------------------
function StudUI:CreateWindow(o)
	o = o or {}
	ensureFpsTracker()
	local playerGui = getGuiParent(o.Parent)
	local guiName = "StudUI_" .. (o.Name or "Window")
	local old = playerGui:FindFirstChild(guiName)
	if old then old:Destroy() end

	local initSize = o.Size or Vector2.new(320, 340)
	local initW, initH = initSize.X, initSize.Y
	local minSize = o.MinSize or Vector2.new(260, 220)
	local maxSize = o.MaxSize or Vector2.new(660, 560)
	local resizable = o.Resizable ~= false
	local hasSearch = o.SearchButton ~= false

	local gui = make("ScreenGui", { Name = guiName, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = o.DisplayOrder or 10 }, playerGui)
	local initialName = o.Theme or "Grass"
	local accent = THEME[initialName] or THEME.Grass
	StudUI.CurrentAccent = accent

	local window = {
		tabs = {},
		connections = {},
		themeListeners = {},
		rainbows = {},
		binding = false,
		toggleKey = o.ToggleKey or Enum.KeyCode.RightShift,
		accent = accent,
		themeName = if THEME[initialName] then initialName else "Grass",
		activeTab = nil,
		blurEnabled = o.MotionBlur ~= false,
		blurStrength = o.BlurStrength or 1.35,
		blurSamples = o.BlurSamples or 10,
		opacity = o.Opacity or 1,
		_onDestroy = o.OnDestroy,
	}
	table.insert(StudUI._windows, window)

	function window:connect(signal, fn)
		local conn = signal:Connect(fn)
		table.insert(self.connections, conn)
		return conn
	end
	function window:onTheme(fn)
		table.insert(self.themeListeners, fn)
	end

	local snapshotDirty = true
	local blurTemplate: GuiObject? = nil
	local tabBlurTemplate: GuiObject? = nil
	local snapW, snapH = initW, initH
	local blurSlots = {}
	local tabBlurSlots = {}
	local destroying = false

	function window:markBlurDirty()
		snapshotDirty = true
	end

	gui.Destroying:Connect(function()
		for _, connection in window.connections do
			connection:Disconnect()
		end
		if blurTemplate then blurTemplate:Destroy(); blurTemplate = nil end
		if tabBlurTemplate then tabBlurTemplate:Destroy(); tabBlurTemplate = nil end
		local idx = table.find(StudUI._windows, window)
		if idx then table.remove(StudUI._windows, idx) end
		if window._onDestroy then fire(window._onDestroy) end
	end)

	-- Tooltip floating layer (outside clipped ScrollingFrames)
	local tooltipFrame = make("Frame", {
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = accent.bg,
		Visible = false,
		ZIndex = 60,
	}, gui)
	stroke(tooltipFrame, BLACK, 2)
	local tooltipLabel = text(tooltipFrame, "", 11, {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
	})
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, tooltipLabel)
	window:onTheme(function(t)
		if tooltipFrame.Parent then tooltipFrame.BackgroundColor3 = t.bg end
	end)
	local tooltipShown = false
	function window:_showTooltip(str: string)
		tooltipLabel.Text = str
		tooltipShown = true
		tooltipFrame.Visible = true
	end
	function window:_hideTooltip()
		tooltipShown = false
		tooltipFrame.Visible = false
	end

	-- Main padded CanvasGroup wrapper for real GroupTransparency motion blur
	local mainGroup = make("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, -initH / 2 - BLUR_PAD),
		Size = UDim2.fromOffset(initW + BLUR_PAD * 2, initH + BLUR_PAD * 2),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Visible = false,
		ZIndex = 20,
	}, gui)
	local scale = make("UIScale", {}, mainGroup)

	local main = make("Frame", {
		Position = UDim2.fromOffset(BLUR_PAD, BLUR_PAD),
		Size = UDim2.fromOffset(initW, initH),
		BackgroundColor3 = accent.bg,
		ClipsDescendants = true,
		ZIndex = 1,
	}, mainGroup)
	stroke(main, BLACK, 3)

	-- Pre-allocate pooled motion blur CanvasGroup slots behind mainGroup
	for i = 1, MAX_BLUR_SAMPLES do
		local cg = make("CanvasGroup", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = mainGroup.Position,
			Size = mainGroup.Size,
			BackgroundTransparency = 1,
			GroupTransparency = 1,
			Visible = false,
			ZIndex = 20 - i,
		}, gui)
		disableInteract(cg)
		local gScale = make("UIScale", {}, cg)
		blurSlots[i] = { cg = cg, scale = gScale, content = nil }
	end

	local camera = Workspace.CurrentCamera
	local base, userScale = 1, 1
	local keyUnlocked = not o.KeySystem
	local shown, openAlpha, openScaleMult, lagScaleMult = keyUnlocked, 0, 0.72, 0.72
	local currW, targetW = initW, initW
	local currH, targetH, lagH = initH, initH, initH
	local minimized = false

	local function baseTargetScale()
		return math.clamp(base * userScale, 0.45, 1.5)
	end
	local function currentScale()
		return baseTargetScale() * openScaleMult
	end
	local function fit()
		local view = camera.ViewportSize
		base = math.min(1, (view.X - 20) / math.max(currW, 200), (view.Y - 80) / math.max(currH, 200))
		scale.Scale = currentScale()
	end
	fit()
	window:connect(camera:GetPropertyChangedSignal("ViewportSize"), fit)

	-- Header
	local header = make("Frame", { Size = UDim2.new(1, 0, 0, HEADER), BackgroundColor3 = WHITE, Active = true, ZIndex = 4 }, main)
	local headerGrad = gradient(header, accent)
	studs(header, initW, HEADER - 4)
	local headerLip = make("Frame", { Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = accent.lip }, header)
	make("Frame", { Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = BLACK }, header)

	local rightBtnsW = 72 + (if hasSearch then 34 else 0)
	local titleLabel = text(header, o.Name or "Stud UI", 17, {
		Position = UDim2.fromOffset(12, -2),
		Size = UDim2.new(1, -(rightBtnsW + 16), 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local body = make("Frame", { Position = UDim2.fromOffset(0, HEADER + 3), Size = UDim2.new(1, 0, 1, -(HEADER + 3)), BackgroundTransparency = 1, ClipsDescendants = true }, main)
	local function scroller(y: number, h: number, bar: number, direction: string, parent: Instance?)
		return make("ScrollingFrame", {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, h),
			BackgroundTransparency = 1,
			ScrollBarThickness = bar,
			ScrollBarImageColor3 = BLACK,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = if direction == "X" then Enum.AutomaticSize.X else Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection[direction],
		}, parent or body)
	end

	local tabBar = scroller(0, TABBAR, 0, "X")
	layout(tabBar, 6, 5).FillDirection = Enum.FillDirection.Horizontal
	make("Frame", { Position = UDim2.fromOffset(0, TABBAR), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = BLACK }, body)

	-- Optional slide-down search bar
	local searchOpen = false
	local searchCurH = 0
	local searchWrap = make("Frame", {
		Position = UDim2.fromOffset(0, TABBAR + 3),
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundColor3 = accent.bg,
		ClipsDescendants = true,
		Visible = false,
		ZIndex = 3,
	}, body)
	window:onTheme(function(t)
		if searchWrap.Parent then tween(searchWrap, 0.2, { BackgroundColor3 = t.bg }) end
	end)
	local searchInput = make("TextBox", {
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 0, 26),
		BackgroundColor3 = accent.row,
		FontFace = StudUI.Font,
		TextSize = 12,
		TextColor3 = WHITE,
		PlaceholderText = "Search active tab...",
		Text = "",
		ClearTextOnFocus = false,
	}, searchWrap)
	stroke(searchInput, BLACK, 2)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, searchInput)
	bindFont(searchInput)
	window:onTheme(function(t)
		if searchInput.Parent then tween(searchInput, 0.2, { BackgroundColor3 = t.row }) end
	end)
	make("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = BLACK }, searchWrap)

	-- Pre-allocate tab horizontal motion blur pool inside body
	for i = 1, TAB_BLUR_SAMPLES do
		local cg = make("CanvasGroup", {
			Position = UDim2.fromOffset(0, TABBAR + 3),
			Size = UDim2.new(1, 0, 1, -(TABBAR + 3)),
			BackgroundTransparency = 1,
			GroupTransparency = 1,
			Visible = false,
			ZIndex = 1,
		}, body)
		disableInteract(cg)
		tabBlurSlots[i] = { cg = cg, content = nil }
	end

	-- Lock overlay over body
	local lockOverlay = make("Frame", {
		Name = "_noBlur",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.45,
		Visible = false,
		Active = false,
		ZIndex = 30,
	}, body)
	local lockText = text(lockOverlay, "Locked", 15, {
		Size = UDim2.new(1, -24, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		TextWrapped = true,
	})

	-- Resize grip (bottom-right)
	local resizeGrip: Frame? = nil
	if resizable then
		resizeGrip = make("Frame", {
			Name = "_noBlur",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.fromOffset(16, 16),
			BackgroundTransparency = 1,
			Active = true,
			ZIndex = 35,
		}, main)
		for i = 0, 2 do
			make("Frame", {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -(2 + i * 4), 1, -2),
				Size = UDim2.fromOffset(2, 4 + i * 4),
				BackgroundColor3 = accent.top,
			}, resizeGrip)
		end
		window:onTheme(function(t)
			if not resizeGrip or not resizeGrip.Parent then return end
			for _, bar in resizeGrip:GetChildren() do
				if bar:IsA("Frame") then bar.BackgroundColor3 = t.top end
			end
		end)
	end

	-- Spring positions
	local currPos = Vector2.new(0, -initH / 2 - BLUR_PAD)
	local targetPos = currPos
	local midLag = currPos
	local farLag = currPos
	local tabSlideX, tabLagX = 0, 0

	local function rebuildWindowBlur(forceAll: boolean?)
		if not window.blurEnabled or not mainGroup.Visible then return end
		if blurTemplate then blurTemplate:Destroy() end
		snapW, snapH = currW, currH
		blurTemplate = snapshotGui(main, math.max(currentScale(), 0.01))
		snapshotDirty = false
		local count = if forceAll then MAX_BLUR_SAMPLES else math.clamp(math.floor(window.blurSamples + 0.5), 4, MAX_BLUR_SAMPLES)
		for i = 1, count do
			local slot = blurSlots[i]
			if slot.content then slot.content:Destroy(); slot.content = nil end
			local copy = blurTemplate:Clone()
			copy.Position = UDim2.fromOffset(BLUR_PAD, BLUR_PAD)
			copy.Size = UDim2.fromOffset(snapW, snapH)
			copy.Visible = true
			copy.Parent = slot.cg
			slot.content = copy
		end
		for i = count + 1, MAX_BLUR_SAMPLES do
			local slot = blurSlots[i]
			slot.cg.Visible = false
			if slot.content then slot.content:Destroy(); slot.content = nil end
		end
	end

	local function rebuildTabBlur(page: ScrollingFrame)
		if not window.blurEnabled then return end
		if tabBlurTemplate then tabBlurTemplate:Destroy() end
		tabBlurTemplate = snapshotGui(page, math.max(currentScale(), 0.01))
		for i = 1, TAB_BLUR_SAMPLES do
			local slot = tabBlurSlots[i]
			if slot.content then slot.content:Destroy(); slot.content = nil end
			local copy = tabBlurTemplate:Clone()
			copy.Position = UDim2.fromScale(0, 0)
			copy.Size = UDim2.fromScale(1, 1)
			copy.Visible = true
			copy.Parent = slot.cg
			slot.content = copy
		end
	end

	local function hideAllBlur()
		for i = 1, MAX_BLUR_SAMPLES do blurSlots[i].cg.Visible = false end
	end
	local function hideTabBlur()
		for i = 1, TAB_BLUR_SAMPLES do tabBlurSlots[i].cg.Visible = false end
	end

	local function setShown(value: boolean)
		shown = value
		if value then
			mainGroup.Visible = true
			snapshotDirty = true
		else
			window:_hideTooltip()
			if window.blurEnabled and mainGroup.Visible then
				rebuildWindowBlur()
			end
		end
	end

	local function close()
		if destroying then return end
		destroying = true
		setShown(false)
		task.delay(0.45, function()
			if gui.Parent then gui:Destroy() end
		end)
	end

	-- Header buttons
	if hasSearch then
		local searchBtn = brick(header, "", THEME.Wood, 28, 24, 12)
		searchBtn.Position = UDim2.new(1, -102, 0, 5)
		local lens = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, -2, 0.5, -4),
			Size = UDim2.fromOffset(9, 9),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, searchBtn)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, lens)
		make("UIStroke", { Color = WHITE, Thickness = 2 }, lens)
		make("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0.5, 2, 0.5, 1),
			Size = UDim2.fromOffset(6, 2),
			Rotation = 45,
			BackgroundColor3 = WHITE,
			ZIndex = 4,
		}, searchBtn)
		searchBtn.Activated:Connect(function()
			playSound("Click")
			window:ToggleSearch()
		end)
	end

	local minBtn, minLabel = brick(header, "–", THEME.Gold, 28, 24, 16)
	minBtn.Position = UDim2.new(1, -68, 0, 5)
	local closeBtn = brick(header, "X", THEME.Red, 28, 24, 13)
	closeBtn.Position = UDim2.new(1, -34, 0, 5)

	minBtn.Activated:Connect(function()
		playSound("Click")
		window:Minimize(not minimized)
	end)
	closeBtn.Activated:Connect(function()
		playSound("Click")
		close()
	end)

	-- Live search filtering
	local function applySearch()
		local q = string.lower(searchInput.Text)
		if not window.activeTab then return end
		for _, elem in window.activeTab.elements do
			if q == "" then
				elem.frame.Visible = elem.visibleState
			elseif elem.isStatic then
				elem.frame.Visible = false
			else
				elem.frame.Visible = elem.visibleState and (string.find(elem.searchText, q, 1, true) ~= nil)
			end
		end
		window:markBlurDirty()
	end
	searchInput:GetPropertyChangedSignal("Text"):Connect(applySearch)

	-- Theme repaint API
	local function applyTheme(t)
		window.accent = t
		StudUI.CurrentAccent = t
		headerGrad.Color = ColorSequence.new(t.top, t.bottom)
		tween(headerLip, 0.2, { BackgroundColor3 = t.lip })
		tween(main, 0.2, { BackgroundColor3 = t.bg })
		for _, fn in window.themeListeners do
			pcall(fn, t)
		end
		window:markBlurDirty()
		task.delay(0.22, function() window:markBlurDirty() end)
	end

	function window:SetTheme(name: string)
		local t = THEME[name]
		if not t then return end
		self.themeName = name
		applyTheme(t)
	end
	function window:SetCustomTheme(color: Color3, tintBody: boolean?)
		self.themeName = "Custom"
		applyTheme(themeFromColor(color, tintBody ~= false))
	end
	function window:SetTitle(str: string)
		titleLabel.Text = str
		self:markBlurDirty()
	end
	function window:SetUIScale(mult: number)
		userScale = mult
		self:markBlurDirty()
	end
	function window:SetOpacity(alpha: number)
		self.opacity = math.clamp(alpha, 0.2, 1)
	end
	function window:SetBlurEnabled(on: boolean)
		self.blurEnabled = on == true
		if not self.blurEnabled then
			hideAllBlur()
			hideTabBlur()
			mainGroup.GroupTransparency = math.clamp(1 - openAlpha * self.opacity, 0, 1)
		else
			self:markBlurDirty()
		end
	end
	function window:SetBlurStrength(v: number)
		self.blurStrength = math.clamp(v, 0.4, 2.5)
	end
	function window:SetBlurSamples(v: number)
		self.blurSamples = math.clamp(math.floor(v + 0.5), 4, MAX_BLUR_SAMPLES)
		self:markBlurDirty()
	end
	function window:SetSearch(query: string)
		searchInput.Text = query
		applySearch()
	end
	function window:ToggleSearch(forceState: boolean?)
		searchOpen = if forceState ~= nil then forceState else not searchOpen
		if searchOpen then
			searchWrap.Visible = true
		else
			searchInput.Text = ""
			applySearch()
		end
		self:markBlurDirty()
	end
	function window:Center()
		if self.blurEnabled and snapshotDirty then rebuildWindowBlur() end
		targetPos = Vector2.new(0, -targetH / 2 - BLUR_PAD)
	end
	function window:SetSize(w: number, h: number)
		targetW = math.clamp(w, minSize.X, maxSize.X)
		targetH = if minimized then HEADER else math.clamp(h, minSize.Y, maxSize.Y)
		self:markBlurDirty()
	end
	function window:ResetSize()
		targetW = initW
		if not minimized then targetH = initH end
		self:Center()
		self:markBlurDirty()
	end
	function window:Minimize(state: boolean)
		minimized = state == true
		minLabel.Text = if minimized then "+" else "–"
		if self.blurEnabled then rebuildWindowBlur() end
		targetH = if minimized then HEADER else math.clamp(initH, minSize.Y, maxSize.Y)
		if not minimized and targetH < minSize.Y then targetH = initH end
		self:markBlurDirty()
	end
	function window:IsMinimized(): boolean return minimized end
	function window:IsVisible(): boolean return shown end
	function window:Show()
		if keyUnlocked then setShown(true) end
	end
	function window:Hide() setShown(false) end
	function window:Toggle()
		if keyUnlocked then setShown(not shown) end
	end
	function window:Lock(reason: string?)
		lockText.Text = reason or "Locked"
		lockOverlay.Visible = true
		lockOverlay.Active = true
	end
	function window:Unlock()
		lockOverlay.Visible = false
		lockOverlay.Active = false
	end
	function window:SetToggleKey(key: Enum.KeyCode?)
		self.toggleKey = key
	end
	function window:Notify(options)
		local copy = table.clone(options or {})
		copy.Parent = o.Parent
		return StudUI:Notify(copy)
	end
	function window:CreateWatermark(options)
		local copy = table.clone(options or {})
		copy.Window = self
		copy.Parent = o.Parent
		return StudUI:CreateWatermark(copy)
	end
	function window:CreateFloatingButton(options)
		local copy = table.clone(options or {})
		copy.Window = self
		copy.Parent = o.Parent
		return StudUI:CreateFloatingButton(copy)
	end
	function window:Destroy()
		close()
	end

	-- Modal Dialog inside window
	function window:Dialog(cfg)
		cfg = cfg or {}
		local backdrop = make("CanvasGroup", {
			Name = "_noBlur",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = BLACK,
			BackgroundTransparency = 0.45,
			GroupTransparency = 1,
			Active = true,
			ZIndex = 45,
		}, main)
		local card = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.86, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = self.accent.bg,
			ZIndex = 46,
		}, backdrop)
		stroke(card, BLACK, 3)
		local cScale = make("UIScale", { Scale = 0.8 }, card)
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)

		local dBar = make("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = WHITE, ClipsDescendants = true }, card)
		gradient(dBar, self.accent)
		studs(dBar, 260, 28)
		text(dBar, cfg.Title or "Confirm", 14)

		local dBody = text(card, cfg.Content or "", 12, {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			LayoutOrder = 1,
		})
		make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, dBody)

		local dBtns = cfg.Buttons or {
			{ Name = "OK", Color = "Green" },
			{ Name = "Cancel", Color = "Red" },
		}
		local btnBar = make("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, LayoutOrder = 2 }, card)
		layout(btnBar, 6, 4, 8, 8, 8).FillDirection = Enum.FillDirection.Horizontal

		local closed = false
		local function closeDialog()
			if closed then return end
			closed = true
			tween(cScale, 0.16, { Scale = 0.82 })
			tween(backdrop, 0.16, { GroupTransparency = 1 }).Completed:Wait()
			if backdrop.Parent then backdrop:Destroy() end
		end
		local n = math.min(#dBtns, 3)
		for i = 1, n do
			local bDef = dBtns[i]
			local b = brick(btnBar, bDef.Name or "OK", resolveColor(bDef.Color, self.accent), UDim2.new(1 / n, -(6 * (n - 1) / n), 0, 26), nil, 12)
			b.Activated:Connect(function()
				playSound("Click")
				closeDialog()
				fire(bDef.Callback)
			end)
		end

		tween(backdrop, 0.2, { GroupTransparency = 0 })
		TweenService:Create(cScale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		return { Close = closeDialog }
	end

	-- Dragging by header
	local dragging, dragStart, startOffset = nil, Vector3.zero, Vector2.zero
	header.InputBegan:Connect(function(input)
		if isPress(input) then
			local relX = input.Position.X - header.AbsolutePosition.X
			if relX > header.AbsoluteSize.X - rightBtnsW * currentScale() then return end
			dragging, dragStart, startOffset = input, input.Position, currPos
			if window.blurEnabled and (snapshotDirty or not blurTemplate) then
				rebuildWindowBlur()
			end
		end
	end)

	-- Resizing by bottom-right corner grip (pins top-left edge)
	local resizing, resizeStart, startW, startH, resizeBasePos = nil, Vector3.zero, initW, initH, Vector2.zero
	if resizeGrip then
		resizeGrip.InputBegan:Connect(function(input)
			if isPress(input) and not minimized then
				resizing, resizeStart = input, input.Position
				startW, startH, resizeBasePos = targetW, targetH, targetPos
			end
		end)
	end

	window:connect(UserInputService.InputChanged, function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local delta = input.Position - dragStart
			targetPos = startOffset + Vector2.new(delta.X, delta.Y)
		elseif resizing and (input == resizing or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local sc = math.max(currentScale(), 0.2)
			local delta = (input.Position - resizeStart) / sc
			local newW = math.clamp(startW + delta.X, minSize.X, maxSize.X)
			local newH = math.clamp(startH + delta.Y, minSize.Y, maxSize.Y)
			local dw = newW - startW
			targetW, targetH = newW, newH
			initH = newH
			targetPos = Vector2.new(resizeBasePos.X + dw * 0.5, resizeBasePos.Y)
			snapshotDirty = true
		end
	end)
	window:connect(UserInputService.InputEnded, function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
		if resizing and (input == resizing or input.UserInputType == Enum.UserInputType.MouseButton1) then
			resizing = nil
			window:markBlurDirty()
		end
	end)

	-- Main RenderStepped loop (motion blur + rainbows + tooltip tracking)
	local rbTimer = 0
	window:connect(RunService.RenderStepped, function(rawDt)
		local dt = math.clamp(rawDt, 1 / 240, 0.05)

		-- Rainbow color pickers
		if #window.rainbows > 0 then
			rbTimer += dt
			local doMark = rbTimer >= 0.16
			if doMark then rbTimer = 0 end
			for i = 1, #window.rainbows do
				window.rainbows[i].step(dt, doMark)
			end
		end

		-- Hover tooltip tracking
		if tooltipShown then
			local m = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			local view = camera.ViewportSize
			local tw = tooltipFrame.AbsoluteSize.X
			tooltipFrame.Position = UDim2.fromOffset(math.clamp(m.X + 12, 4, math.max(4, view.X - tw - 6)), math.clamp(m.Y + 14, 4, math.max(4, view.Y - 30)))
		end

		local strength = math.clamp(window.blurStrength, 0.4, 2.5)
		local activeSamples = math.clamp(math.floor(window.blurSamples + 0.5), 4, MAX_BLUR_SAMPLES)

		-- Open / close spring
		local targetAlpha = if shown then 1 else 0
		local targetOpenScale = if shown then 1 else 0.72
		openAlpha += (targetAlpha - openAlpha) * (1 - math.exp(-16 * dt))
		openScaleMult += (targetOpenScale - openScaleMult) * (1 - math.exp(-15 * dt))
		lagScaleMult += (openScaleMult - lagScaleMult) * (1 - math.exp(-(1 / (0.045 * strength)) * dt))
		if not shown and openAlpha < 0.015 then
			openAlpha = 0
			mainGroup.Visible = false
			hideAllBlur()
			if destroying and gui.Parent then gui:Destroy() end
			return
		end

		-- Position & curved Bézier shutter lag
		currPos = currPos:Lerp(targetPos, 1 - math.exp(-20 * dt))
		local lagRate = 2 / (0.058 * strength)
		local lagFactor = 1 - math.exp(-lagRate * dt)
		midLag = midLag:Lerp(currPos, lagFactor)
		farLag = farLag:Lerp(midLag, lagFactor)

		local maxStreak = 115 * strength
		local farVec = farLag - currPos
		if farVec.Magnitude > maxStreak then
			local ratio = maxStreak / farVec.Magnitude
			midLag = currPos + (midLag - currPos) * ratio
			farLag = currPos + farVec.Unit * maxStreak
		end

		-- Width, height, & search bar springs
		currW += (targetW - currW) * (1 - math.exp(-20 * dt))
		if math.abs(targetW - currW) < 0.35 then currW = targetW end
		currH += (targetH - currH) * (1 - math.exp(-18 * dt))
		if math.abs(targetH - currH) < 0.35 then currH = targetH end
		lagH += (currH - lagH) * (1 - math.exp(-lagRate * dt))

		local targetSearchH = if searchOpen then SEARCH_H else 0
		searchCurH += (targetSearchH - searchCurH) * (1 - math.exp(-20 * dt))
		if math.abs(targetSearchH - searchCurH) < 0.4 then
			searchCurH = targetSearchH
			if not searchOpen then searchWrap.Visible = false end
		end
		searchWrap.Size = UDim2.new(1, 0, 0, searchCurH)

		local contentTop = TABBAR + 3 + searchCurH
		local contentH = math.max(0, currH - HEADER - 3 - contentTop)
		local curS = currentScale()
		local baseS = baseTargetScale()
		local baseGroupAlpha = math.clamp(1 - openAlpha * window.opacity, 0, 1)

		mainGroup.Position = UDim2.new(0.5, currPos.X, 0.5, currPos.Y)
		mainGroup.Size = UDim2.fromOffset(currW + BLUR_PAD * 2, currH + BLUR_PAD * 2)
		main.Size = UDim2.fromOffset(currW, currH)
		scale.Scale = curS

		-- Multi-sample real CanvasGroup motion blur
		local posDist = (farLag - currPos).Magnitude
		local hDiff = math.abs(lagH - currH)
		local sDiff = math.abs(lagScaleMult - openScaleMult)

		if not window.blurEnabled then
			mainGroup.GroupTransparency = baseGroupAlpha
			hideAllBlur()
		elseif posDist > 0.75 then
			if snapshotDirty or not blurTemplate then rebuildWindowBlur() end
			local blurAmt = math.clamp((posDist - 0.75) / 24, 0, 1)
			local frontOpacity = openAlpha * window.opacity * (1 - 0.52 * blurAmt)
			mainGroup.GroupTransparency = math.clamp(1 - frontOpacity, 0, 1)

			local densityNorm = math.clamp(10 / activeSamples, 0.72, 1.35)
			for i = 1, activeSamples do
				local slot = blurSlots[i]
				if not slot.content then slot.cg.Visible = false; continue end
				local t = (i / (activeSamples + 0.2)) ^ 1.15
				local u = 1 - t
				local p = (u * u) * currPos + (2 * u * t) * midLag + (t * t) * farLag
				local h = currH + (lagH - currH) * t
				local gs = curS + (baseS * lagScaleMult - curS) * t
				local alpha = openAlpha * window.opacity * blurAmt * (0.48 * ((1 - t) ^ 1.3) + 0.06) * densityNorm
				slot.cg.Position = UDim2.new(0.5, p.X, 0.5, p.Y)
				slot.cg.Size = UDim2.fromOffset(currW + BLUR_PAD * 2, h + BLUR_PAD * 2)
				slot.scale.Scale = gs
				slot.cg.GroupTransparency = math.clamp(1 - math.min(alpha, 0.68), 0, 1)
				slot.cg.Visible = true
			end
			for i = activeSamples + 1, MAX_BLUR_SAMPLES do blurSlots[i].cg.Visible = false end
		elseif hDiff > 0.75 or sDiff > 0.008 then
			if snapshotDirty and not blurTemplate then rebuildWindowBlur() end
			local modeAmt = math.clamp(math.max(hDiff / 36, sDiff / 0.08), 0, 1)
			local subSamples = math.min(activeSamples, 6)
			local frontOpacity = openAlpha * window.opacity * (1 - 0.35 * modeAmt)
			mainGroup.GroupTransparency = math.clamp(1 - frontOpacity, 0, 1)

			for i = 1, subSamples do
				local slot = blurSlots[i]
				if not slot.content then slot.cg.Visible = false; continue end
				local t = i / subSamples
				local h = currH + (lagH - currH) * t
				local gs = curS + (baseS * lagScaleMult - curS) * t
				local alpha = openAlpha * window.opacity * modeAmt * (0.36 * (1 - t * 0.85))
				slot.cg.Position = UDim2.new(0.5, currPos.X, 0.5, currPos.Y)
				slot.cg.Size = UDim2.fromOffset(currW + BLUR_PAD * 2, h + BLUR_PAD * 2)
				slot.scale.Scale = gs
				slot.cg.GroupTransparency = math.clamp(1 - alpha, 0, 1)
				slot.cg.Visible = true
			end
			for i = subSamples + 1, MAX_BLUR_SAMPLES do blurSlots[i].cg.Visible = false end
		else
			mainGroup.GroupTransparency = baseGroupAlpha
			hideAllBlur()
		end

		-- Active tab position & horizontal slide blur
		if window.activeTab then
			local pageWrap = window.activeTab.wrap
			pageWrap.Size = UDim2.new(1, 0, 0, contentH)
			tabSlideX += (0 - tabSlideX) * (1 - math.exp(-20 * dt))
			tabLagX += (tabSlideX - tabLagX) * (1 - math.exp(-(10 / math.max(strength, 0.6)) * dt))
			local tabDist = math.abs(tabLagX - tabSlideX)

			if math.abs(tabSlideX) < 0.25 and tabDist < 0.35 then
				tabSlideX, tabLagX = 0, 0
				pageWrap.Position = UDim2.fromOffset(0, contentTop)
				pageWrap.GroupTransparency = 0
				hideTabBlur()
			else
				pageWrap.Position = UDim2.fromOffset(tabSlideX, contentTop)
				if window.blurEnabled then
					local tAmt = math.clamp(tabDist / 16, 0, 1)
					pageWrap.GroupTransparency = 0.42 * tAmt
					for i = 1, TAB_BLUR_SAMPLES do
						local slot = tabBlurSlots[i]
						if not slot.content then slot.cg.Visible = false; continue end
						local t = (i / (TAB_BLUR_SAMPLES + 0.2)) ^ 1.1
						local gx = tabSlideX + (tabLagX - tabSlideX) * t
						local alpha = tAmt * (0.44 * ((1 - t) ^ 1.2) + 0.06)
						slot.cg.Position = UDim2.fromOffset(gx, contentTop)
						slot.cg.Size = UDim2.new(1, 0, 0, contentH)
						slot.cg.GroupTransparency = math.clamp(1 - alpha, 0, 1)
						slot.cg.Visible = true
					end
				else
					pageWrap.GroupTransparency = 0
					hideTabBlur()
				end
			end
		end
	end)

	window:connect(UserInputService.InputBegan, function(input, processed)
		if not processed and not window.binding and window.toggleKey and input.KeyCode == window.toggleKey then
			window:Toggle()
		end
	end)

	local function paintTabs(t)
		local off = rowBrick(t)
		for _, other in window.tabs do
			other.paint(if other == window.activeTab then t else off)
		end
	end
	window:onTheme(paintTabs)

	function window:SelectTab(tabOrName: any)
		local targetTab = nil
		if type(tabOrName) == "string" then
			for _, t in self.tabs do
				if t.name == tabOrName then targetTab = t; break end
			end
		elseif type(tabOrName) == "number" then
			targetTab = self.tabs[tabOrName]
		else
			targetTab = tabOrName
		end
		if not targetTab then return end
		local first = self.activeTab == nil
		local changed = self.activeTab ~= targetTab
		self.activeTab = targetTab
		for _, other in self.tabs do
			other.wrap.Visible = other == targetTab
		end
		paintTabs(self.accent)
		if searchInput.Text ~= "" then applySearch() end
		if not first and changed then
			tabSlideX, tabLagX = 72, 72
			targetTab.wrap.Position = UDim2.fromOffset(tabSlideX, TABBAR + 3 + searchCurH)
			rebuildTabBlur(targetTab.page)
		else
			tabSlideX, tabLagX = 0, 0
			targetTab.wrap.Position = UDim2.fromOffset(0, TABBAR + 3 + searchCurH)
			hideTabBlur()
		end
		self:markBlurDirty()
	end

	function window:RemoveTab(tab)
		local idx = table.find(self.tabs, tab)
		if not idx then return end
		table.remove(self.tabs, idx)
		if tab.wrap.Parent then tab.wrap:Destroy() end
		if tab.button.Parent then tab.button:Destroy() end
		if self.activeTab == tab then
			self.activeTab = nil
			if self.tabs[1] then self:SelectTab(self.tabs[1]) end
		end
		self:markBlurDirty()
	end

	function window:CreateTab(name: string, icon: string?)
		local wrap = make("CanvasGroup", {
			Position = UDim2.fromOffset(0, TABBAR + 3),
			Size = UDim2.new(1, 0, 1, -(TABBAR + 3)),
			BackgroundTransparency = 1,
			GroupTransparency = 0,
			Visible = false,
			ZIndex = 2,
		}, body)
		local page = scroller(0, 100, 6, "Y", wrap)
		page.Size = UDim2.fromScale(1, 1)
		layout(page, 8, 8, 10, 8, 14)
		window:connect(page:GetPropertyChangedSignal("CanvasPosition"), function()
			window:markBlurDirty()
		end)

		local disp = (if icon then icon .. " " else "") .. name
		local tabW = math.clamp(#disp * 7.5 + 22, 82, 160)
		local btn, _, paint = brick(tabBar, disp, rowBrick(self.accent), tabW, 30, 12)
		btn.LayoutOrder = #self.tabs
		local tab = setmetatable({
			name = name,
			page = page,
			wrap = wrap,
			button = btn,
			window = self,
			paint = paint,
			elements = {},
			count = 0,
		}, Tab)

		function tab:Clear()
			for _, elem in self.elements do
				if elem.frame.Parent then elem.frame:Destroy() end
			end
			self.elements = {}
			self.count = 0
			window:markBlurDirty()
		end
		function tab:GetElements()
			return table.clone(self.elements)
		end
		function tab:Destroy()
			window:RemoveTab(self)
		end

		btn.Activated:Connect(function()
			playSound("Click")
			window:SelectTab(tab)
		end)
		table.insert(self.tabs, tab)
		if #self.tabs == 1 then self:SelectTab(tab) end
		return tab
	end

	function window:BuildSettingsTab(name: string?, icon: string?)
		local tab = self:CreateTab(name or "Settings", icon or "⚙️")
		tab:AddThemeControls()
		tab:AddBlurControls()
		tab:AddWindowControls()
		tab:AddConfigControls()
		return tab
	end

	-- Optional loading splash screen inside the window
	local function playLoadingIfNeeded()
		if not o.LoadingTitle then return end
		local splash = make("CanvasGroup", {
			Name = "_noBlur",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = accent.bg,
			ZIndex = 50,
		}, main)
		local sTitle = text(splash, o.LoadingTitle, 20, { Position = UDim2.new(0, 16, 0.5, -36), Size = UDim2.new(1, -32, 0, 26) })
		local sSub = text(splash, o.LoadingSubtitle or "Loading...", 12, { Position = UDim2.new(0, 16, 0.5, -8), Size = UDim2.new(1, -32, 0, 20), TextColor3 = accent.top:Lerp(WHITE, 0.3) })
		local bar = make("Frame", { Position = UDim2.new(0.12, 0, 0.5, 22), Size = UDim2.new(0.76, 0, 0, 14), BackgroundColor3 = DARK }, splash)
		stroke(bar, BLACK, 2)
		local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE }, bar)
		gradient(fill, accent)
		local dur = o.LoadingDuration or 1.0
		tween(fill, dur, { Size = UDim2.fromScale(1, 1) })
		task.delay(dur + 0.1, function()
			if not splash.Parent then return end
			tween(splash, 0.25, { GroupTransparency = 1 }).Completed:Wait()
			if splash.Parent then splash:Destroy() end
			window:markBlurDirty()
		end)
		let_keep = { sTitle, sSub }
	end

	-- Optional Key System gate
	if o.KeySystem then
		local ks = o.KeySettings or {}
		local validKeys = if type(ks.Keys) == "table" then ks.Keys elseif type(ks.Key) == "string" then { ks.Key } elseif type(ks.Key) == "table" then ks.Key else {}
		local keyCard = make("CanvasGroup", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(290, 178),
			BackgroundColor3 = accent.bg,
			ZIndex = 60,
		}, gui)
		stroke(keyCard, BLACK, 3)
		local kBar = make("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = WHITE, ClipsDescendants = true }, keyCard)
		gradient(kBar, accent)
		studs(kBar, 290, 32)
		text(kBar, ks.Title or "Key Required", 15)

		text(keyCard, ks.Note or "Enter your key to unlock.", 12, {
			Position = UDim2.fromOffset(12, 40),
			Size = UDim2.new(1, -24, 0, 34),
			TextWrapped = true,
		})
		local kInput = make("TextBox", {
			Position = UDim2.fromOffset(14, 84),
			Size = UDim2.new(1, -28, 0, 30),
			BackgroundColor3 = accent.row,
			FontFace = StudUI.Font,
			TextSize = 12,
			TextColor3 = WHITE,
			PlaceholderText = "Enter key...",
			Text = "",
			ClearTextOnFocus = false,
		}, keyCard)
		stroke(kInput, BLACK, 2)
		bindFont(kInput)
		local kStatus = text(keyCard, "", 11, { Position = UDim2.fromOffset(14, 116), Size = UDim2.new(1, -28, 0, 16), TextColor3 = THEME.Red.top })

		local unlockBtn = brick(keyCard, "Unlock", accent, 126, 28, 12)
		unlockBtn.Position = UDim2.fromOffset(14, 138)
		local cancelBtn = brick(keyCard, "Cancel", THEME.Red, 126, 28, 12)
		cancelBtn.Position = UDim2.fromOffset(150, 138)

		local function checkKey()
			local typed = kInput.Text
			local ok = false
			if typeof(ks.Validator) == "function" then
				local succ, res = pcall(ks.Validator, typed)
				ok = succ and res == true
			else
				ok = table.find(validKeys, typed) ~= nil
			end
			if ok then
				keyUnlocked = true
				tween(keyCard, 0.2, { GroupTransparency = 1 }).Completed:Wait()
				if keyCard.Parent then keyCard:Destroy() end
				setShown(true)
				playLoadingIfNeeded()
				fire(ks.Callback, typed)
			else
				kStatus.Text = "Invalid key."
				fire(ks.OnFail, typed)
			end
		end
		unlockBtn.Activated:Connect(checkKey)
		cancelBtn.Activated:Connect(function()
			close()
			if keyCard.Parent then keyCard:Destroy() end
		end)
	else
		setShown(true)
		playLoadingIfNeeded()
	end

	return window
end

return StudUI
