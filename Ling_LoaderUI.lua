-- 凌脚本 · 本地自包含 UI（加载动画 + 顶部提示 + 手动搜索），不依赖任何远端动画库
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

-- 探测候选容器是否真的能挂上实例（不抛错且 Parent 回挂成功）
local function canHost(candidate)
	if typeof(candidate) ~= "Instance" then return false end
	local probe = Instance.new("Folder")
	local okPut = pcall(function() probe.Parent = candidate end)
	local ok = okPut and probe.Parent == candidate
	probe:Destroy()
	return ok
end

-- 依次尝试 gethui → getgenv().gethui → CoreGui → PlayerGui；解决部分执行器父容器不可写导致 UI 不显示
local function resolveParent()
	local candidates = {}
	local okHui, hui = pcall(function() return type(gethui) == "function" and gethui() or nil end)
	if okHui and hui then table.insert(candidates, hui) end
	local okGen, gen = pcall(function()
		local g = getgenv and getgenv()
		return g and type(g.gethui) == "function" and g.gethui() or nil
	end)
	if okGen and gen then table.insert(candidates, gen) end
	table.insert(candidates, CoreGui)
	local lp = Players.LocalPlayer
	if lp then table.insert(candidates, lp:FindFirstChild("PlayerGui")) end
	for _, c in ipairs(candidates) do
		if canHost(c) then return c end
	end
	return CoreGui
end

local function destroyOld(name)
	pcall(function()
		local hui = nil
		local okh, h = pcall(function()
			if type(gethui) == "function" then return gethui() end
			return nil
		end)
		if okh then hui = h end
		for _, host in ipairs({ CoreGui, hui }) do
			if host then
				local old = host:FindFirstChild(name)
				if old then old:Destroy() end
			end
		end
	end)
end

local LocalUI = {}

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

local ACCENT = Color3.fromHex("#0091FF")
local ACCENT_2 = Color3.fromHex("#37E6FF")

-- ======================= 顶部已加载提示 =======================
function LocalUI.createSimpleTopUI(gameId, scripts, onPick)
	destroyOld("Ling_SimpleTopUI")

	local gui = Instance.new("ScreenGui")
	gui.Name = "Ling_SimpleTopUI"
	gui.Parent = resolveParent()
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 99999
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 200, 0, 40)
	frame.Position = UDim2.new(1, -210, 0, 5)
	frame.BackgroundTransparency = 0.1
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.Parent = gui
	corner(frame, 6)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -10, 0, 22)
	title.Position = UDim2.new(0, 5, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "脚本已加载"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextSize = 14
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = frame

	local tip = Instance.new("TextLabel")
	tip.Size = UDim2.new(1, -10, 0, 16)
	tip.Position = UDim2.new(0, 5, 0, 20)
	tip.BackgroundTransparency = 1
	tip.Text = "重新加载? (8)"
	tip.TextColor3 = Color3.new(0.8, 0.8, 0.8)
	tip.TextSize = 11
	tip.Font = Enum.Font.Gotham
	tip.TextXAlignment = Enum.TextXAlignment.Left
	tip.Parent = frame

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 70, 0, 22)
	btn.Position = UDim2.new(1, -75, 0, 9)
	btn.BackgroundColor3 = ACCENT
	btn.Text = "重新加载"
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.TextSize = 12
	btn.AutoButtonColor = false
	btn.Parent = frame
	corner(btn, 4)

	btn.MouseButton1Click:Connect(function()
		pcall(function() if gui then gui:Destroy() end end)
		local entry = scripts[gameId]
		if entry then
			local ok, err = pcall(onPick, entry[2])
			if not ok then
				StarterGui:SetCore("SendNotification", { Title = "错误", Text = "加载失败: " .. tostring(err), Duration = 3 })
			end
		else
			StarterGui:SetCore("SendNotification", { Title = "凌脚本", Text = "游戏未适配", Duration = 2 })
		end
	end)

	task.spawn(function()
		local remaining = 8
		while remaining > 0 and gui and gui.Parent do
			tip.Text = "重新加载? (" .. remaining .. ")"
			task.wait(1)
			remaining = remaining - 1
		end
		pcall(function() if gui then gui:Destroy() end end)
	end)
end

-- ======================= 手动搜索窗 =======================
function LocalUI.createManualSearchUI(gameId, scripts, onPick)
	destroyOld("Ling_ManualSearchUI")

	local gui = Instance.new("ScreenGui")
	gui.Name = "Ling_ManualSearchUI"
	gui.Parent = resolveParent()
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 99999
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false

	local win = Instance.new("Frame")
	win.Size = UDim2.new(0, 420, 0, 340)
	win.Position = UDim2.new(0.5, -210, 0.5, -170)
	win.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
	win.BackgroundTransparency = 0.08
	win.BorderSizePixel = 0
	win.Parent = gui
	corner(win, 12)

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 36)
	header.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
	header.BackgroundTransparency = 0.2
	header.BorderSizePixel = 0
	header.Parent = win
	corner(header, 12)

	local headTitle = Instance.new("TextLabel")
	headTitle.Size = UDim2.new(1, -40, 1, 0)
	headTitle.Position = UDim2.new(0, 10, 0, 0)
	headTitle.BackgroundTransparency = 1
	headTitle.Text = "手动脚本搜索"
	headTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	headTitle.TextSize = 16
	headTitle.Font = Enum.Font.GothamBold
	headTitle.TextXAlignment = Enum.TextXAlignment.Left
	headTitle.Parent = header

	local close = Instance.new("TextButton")
	close.Size = UDim2.new(0, 28, 0, 28)
	close.Position = UDim2.new(1, -34, 0, 4)
	close.BackgroundTransparency = 1
	close.Text = "X"
	close.TextColor3 = Color3.fromRGB(255, 255, 255)
	close.TextSize = 18
	close.Font = Enum.Font.GothamBold
	close.Parent = header
	close.MouseButton1Click:Connect(function()
		local tw = TweenService:Create(win, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = UDim2.new(0, 0, 0, 0), Position = UDim2.new(0.5, 0, 0.5, 0)
		})
		tw:Play()
		task.wait(0.3)
		gui:Destroy()
	end)

	-- 拖拽
	local dragging, dragStart, winStart = false, nil, nil
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			winStart = win.Position
		end
	end)
	header.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart
			win.Position = UDim2.new(winStart.X.Scale, winStart.X.Offset + delta.X, winStart.Y.Scale, winStart.Y.Offset + delta.Y)
		end
	end)

	local searchLabel = Instance.new("TextLabel")
	searchLabel.Size = UDim2.new(1, -20, 0, 24)
	searchLabel.Position = UDim2.new(0, 10, 0, 44)
	searchLabel.BackgroundTransparency = 1
	searchLabel.Text = "输入游戏名称："
	searchLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	searchLabel.TextSize = 12
	searchLabel.Font = Enum.Font.Gotham
	searchLabel.TextXAlignment = Enum.TextXAlignment.Left
	searchLabel.Parent = win

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -70, 0, 30)
	box.Position = UDim2.new(0, 10, 0, 72)
	box.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	box.Text = ""
	box.PlaceholderText = "例如: BloxFruits / SniperArena"
	box.TextColor3 = Color3.fromRGB(255, 255, 255)
	box.TextSize = 12
	box.Font = Enum.Font.Gotham
	box.ClearTextOnFocus = false
	box.Parent = win
	corner(box, 6)

	local refresh = Instance.new("TextButton")
	refresh.Size = UDim2.new(0, 50, 0, 30)
	refresh.Position = UDim2.new(1, -60, 0, 72)
	refresh.BackgroundColor3 = ACCENT
	refresh.Text = "刷新"
	refresh.TextColor3 = Color3.fromRGB(255, 255, 255)
	refresh.TextSize = 12
	refresh.Font = Enum.Font.GothamBold
	refresh.AutoButtonColor = false
	refresh.Parent = win
	corner(refresh, 6)

	local listBox = Instance.new("Frame")
	listBox.Size = UDim2.new(1, -20, 0, 170)
	listBox.Position = UDim2.new(0, 10, 0, 115)
	listBox.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	listBox.BackgroundTransparency = 0.5
	listBox.BorderSizePixel = 0
	listBox.Parent = win
	corner(listBox, 8)

	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -10, 1, -10)
	list.Position = UDim2.new(0, 5, 0, 5)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.new(0, 0, 0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = listBox

	local layout = Instance.new("UIListLayout")
	layout.Parent = list
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)

	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(1, -20, 0, 20)
	status.Position = UDim2.new(0, 10, 0, 295)
	status.BackgroundTransparency = 1
	status.Text = ""
	status.TextColor3 = Color3.fromRGB(255, 100, 100)
	status.TextSize = 11
	status.Font = Enum.Font.Gotham
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.Parent = win

	local function clearResults()
		local children = list:GetChildren()
		for i = #children, 1, -1 do
			local child = children[i]
			if child:IsA("Frame") and child.Name == "ResultItem" then child:Destroy() end
		end
		list.CanvasPosition = Vector2.new(0, 0)
	end

	local function launch(entry, row)
		status.Text = "正在加载 " .. entry[1] .. " ..."
		status.TextColor3 = Color3.fromRGB(255, 200, 100)
		local ok, err = pcall(onPick, entry[2])
		if ok then
			status.Text = "加载成功!"
			status.TextColor3 = Color3.fromRGB(100, 255, 100)
			pcall(function()
				StarterGui:SetCore("SendNotification", { Title = "凌脚本 手动加载", Text = entry[1] .. " 已执行", Duration = 3 })
			end)
			task.wait(0.5)
			if row then row:Destroy() end
			LocalUI.createSimpleTopUI(gameId, scripts, onPick)
		else
			status.Text = "失败: " .. tostring(err):sub(1, 60)
			status.TextColor3 = Color3.fromRGB(255, 100, 100)
		end
	end

	local function rebuild()
		clearResults()
		local q = string.lower(box.Text or "")
		for _, entry in pairs(scripts) do
			local name = entry[1]
			if q == "" or string.lower(name):find(q, 1, true) then
				local row = Instance.new("Frame")
				row.Name = "ResultItem"
				row.Size = UDim2.new(1, -10, 0, 34)
				row.BackgroundColor3 = Color3.fromRGB(35, 35, 46)
				row.BorderSizePixel = 0
				row.Parent = list
				corner(row, 6)

				local label = Instance.new("TextLabel")
				label.Size = UDim2.new(1, -20, 1, 0)
				label.Position = UDim2.new(0, 10, 0, 0)
				label.BackgroundTransparency = 1
				label.Text = name
				label.TextColor3 = Color3.fromRGB(255, 255, 255)
				label.TextSize = 13
				label.Font = Enum.Font.Gotham
				label.TextXAlignment = Enum.TextXAlignment.Left
				label.Parent = row

				local go = Instance.new("TextButton")
				go.Size = UDim2.new(0, 60, 0, 24)
				go.Position = UDim2.new(1, -68, 0, 5)
				go.BackgroundColor3 = ACCENT
				go.Text = "打开"
				go.TextColor3 = Color3.new(1, 1, 1)
				go.TextSize = 12
				go.Font = Enum.Font.GothamBold
				go.AutoButtonColor = false
				go.Parent = row
				corner(go, 5)
				go.MouseButton1Click:Connect(function() launch(entry, row) end)
			end
		end
	end

	refresh.MouseButton1Click:Connect(rebuild)
	box.FocusLost:Connect(function() rebuild() end)
	rebuild()
end

-- ======================= 加载窗口（居中 + 背景图 + 雪花 + 进度条） =======================
local LoadingAnimation = {}
LoadingAnimation.__index = LoadingAnimation

local BG_IMAGE_URLS = {
	"https://raw.githubusercontent.com/WasKKal/-/main/Ling_LoadingBG.jpg",
	"https://aka.doubaocdn.com/s/rxW3C4W5ij",
}
local BRAND_TITLE = "凌脚本 HUB"
local BRAND_SUB = "Remote Loader | v1.5"
local BRAND_FOOTER = "凌脚本 · Loading System"

local WIN_W, WIN_H = 646, 378
local BAR_X, BAR_Y, BAR_W, BAR_H = 22, 226, 588, 14

local STEP_TIME = 0.75
local STEP_HOLD = 0.65
local FINAL_HOLD = 1.4
local FADE_TIME = 0.45

local C_PURPLE_A = Color3.fromRGB(98, 74, 250)
local C_PURPLE_B = Color3.fromRGB(146, 92, 255)
local C_WHITE = Color3.fromRGB(255, 255, 255)

local function getEnv()
	local ok, g = pcall(function()
		if type(getgenv) == "function" then return getgenv() end
		return nil
	end)
	if ok and type(g) == "table" then return g end
	return _G
end

local function loadBgAsset()
	local getasset = getcustomasset or getsynasset
	if type(getasset) ~= "function" or type(writefile) ~= "function" then return nil end
	local req = (syn and syn.request) or (http and http.request) or http_request or request
	for _, url in ipairs(BG_IMAGE_URLS) do
		local ok, res = pcall(function()
			local imgData
			if type(req) == "function" then
				local r = req({ Url = url, Method = "GET" })
				imgData = r and r.Body
			end
			if type(imgData) ~= "string" or #imgData < 1000 then
				imgData = game:HttpGet(url, true)
			end
			if type(imgData) ~= "string" or #imgData < 1000 then return nil end
			local fileName = "Ling_LoadingBG_" .. tostring(math.random(1000, 9999)) .. ".jpg"
			writefile(fileName, imgData)
			return getasset(fileName)
		end)
		if ok and type(res) == "string" and #res > 0 then return res end
	end
	local okd, resd = pcall(function()
		if type(getcustomasset) == "function" then return getcustomasset(BG_IMAGE_URLS[1]) end
	end)
	if okd and type(resd) == "string" and #resd > 0 then return resd end
	return nil
end

local function fadeSwap(lbl, text, base)
	if type(text) ~= "string" or lbl.Text == text then return end
	base = base or 0
	lbl.Text = text
	lbl.TextTransparency = 0.65
	task.spawn(function()
		for i = 1, 10 do
			if lbl.Parent == nil then break end
			lbl.TextTransparency = base + (0.65 - base) * (1 - i / 10)
			task.wait(0.02)
		end
	end)
end

function LoadingAnimation.new()
	destroyOld("凌脚本Loading")

	local self = setmetatable({}, LoadingAnimation)
	self.conns = {}
	self.queue = {}
	self.snow = {}
	self.shown = 0
	self.closing = false
	self.skipped = false
	self.dead = false
	self.startTime = tick()

	self.gui = Instance.new("ScreenGui")
	self.gui.Name = "凌脚本Loading"
	self.gui.Parent = resolveParent()
	self.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	self.gui.DisplayOrder = 999999
	self.gui.ResetOnSpawn = false
	self.gui.IgnoreGuiInset = true

	self:_build()
	self:_buildSnow()
	self:_startWorker()
	return self
end

function LoadingAnimation:_build()
	local gui = self.gui

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(0, WIN_W, 0, WIN_H)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.new(0.5, 0, 0.5, 0)
	holder.ZIndex = 1
	holder.Parent = gui
	self.holder = holder

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = holder
	self.uiScale = uiScale
	self.baseScale = 1

	local function fitScale()
		local cam = workspace.CurrentCamera
		local vw, vh = 1280, 720
		if cam then vw, vh = cam.ViewportSize.X, cam.ViewportSize.Y end
		local s = math.min(1, vw * 0.92 / WIN_W, vh * 0.92 / WIN_H)
		if s <= 0 then s = 1 end
		self.baseScale = s
		if not self.introBusy then uiScale.Scale = s end
	end
	fitScale()
	local cam = workspace.CurrentCamera
	if cam then
		local okc, conn = pcall(function()
			return cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitScale)
		end)
		if okc and conn then table.insert(self.conns, conn) end
	end

	local shadow = Instance.new("Frame")
	shadow.Size = UDim2.new(1, 0, 1, 0)
	shadow.Position = UDim2.new(0, 0, 0, 7)
	shadow.BackgroundColor3 = Color3.new(0, 0, 0)
	shadow.BackgroundTransparency = 0.55
	shadow.BorderSizePixel = 0
	shadow.ZIndex = 1
	shadow.Parent = holder
	corner(shadow, 12)

	local win = Instance.new("Frame")
	win.Name = "Window"
	win.Size = UDim2.new(1, 0, 1, 0)
	win.BackgroundColor3 = Color3.fromRGB(16, 18, 30)
	win.BorderSizePixel = 0
	win.ClipsDescendants = true
	win.ZIndex = 2
	win.Parent = holder
	corner(win, 10)
	self.win = win

	local bg = Instance.new("ImageLabel")
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundTransparency = 1
	bg.BorderSizePixel = 0
	bg.ScaleType = Enum.ScaleType.Crop
	bg.ZIndex = 2
	bg.Image = ""
	bg.Parent = win
	corner(bg, 10)
	self.bg = bg
	local bgAsset = loadBgAsset()
	if bgAsset then
		bg.Image = bgAsset
		bg.ImageTransparency = 1
		task.spawn(function()
			for i = 1, 16 do
				if self.dead or bg.Parent == nil then break end
				bg.ImageTransparency = 1 - i / 16
				task.wait(0.025)
			end
		end)
	end

	local shade = Instance.new("Frame")
	shade.Size = UDim2.new(1, 0, 1, 0)
	shade.BackgroundColor3 = Color3.fromRGB(8, 10, 20)
	shade.BackgroundTransparency = 0.55
	shade.BorderSizePixel = 0
	shade.ZIndex = 3
	shade.Parent = win
	local sg = Instance.new("UIGradient")
	sg.Rotation = 0
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12),
		NumberSequenceKeypoint.new(0.55, 0.5),
		NumberSequenceKeypoint.new(1, 0.85),
	})
	sg.Parent = shade
	self.shade = shade

	local bottom = Instance.new("Frame")
	bottom.Size = UDim2.new(1, 0, 0, 150)
	bottom.Position = UDim2.new(0, 0, 1, -150)
	bottom.BackgroundColor3 = Color3.fromRGB(6, 8, 18)
	bottom.BackgroundTransparency = 0.5
	bottom.BorderSizePixel = 0
	bottom.ZIndex = 3
	bottom.Parent = win
	local bg2 = Instance.new("UIGradient")
	bg2.Rotation = 90
	bg2.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	bg2.Parent = bottom
	self.bottomShade = bottom

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0, 400, 0, 40)
	title.Position = UDim2.new(0, 26, 0, 22)
	title.BackgroundTransparency = 1
	title.Text = BRAND_TITLE
	title.TextColor3 = C_WHITE
	title.TextStrokeColor3 = Color3.new(0, 0, 0)
	title.TextStrokeTransparency = 0.7
	title.TextSize = 30
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextYAlignment = Enum.TextYAlignment.Center
	title.ZIndex = 6
	title.Parent = win
	self.title = title

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(0, 320, 0, 20)
	sub.Position = UDim2.new(0, 28, 0, 80)
	sub.BackgroundTransparency = 1
	sub.Text = BRAND_SUB
	sub.TextColor3 = C_WHITE
	sub.TextTransparency = 0.4
	sub.TextSize = 13
	sub.Font = Enum.Font.Gotham
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextYAlignment = Enum.TextYAlignment.Center
	sub.ZIndex = 6
	sub.Parent = win
	self.subtitle = sub

	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(0, 470, 0, 24)
	status.Position = UDim2.new(0, 28, 0, 180)
	status.BackgroundTransparency = 1
	status.Text = "准备中..."
	status.TextColor3 = C_WHITE
	status.TextStrokeColor3 = Color3.new(0, 0, 0)
	status.TextStrokeTransparency = 0.75
	status.TextSize = 16
	status.Font = Enum.Font.GothamMedium
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.TextYAlignment = Enum.TextYAlignment.Center
	status.ZIndex = 6
	status.Parent = win
	self.status = status

	local percent = Instance.new("TextLabel")
	percent.Size = UDim2.new(0, 90, 0, 24)
	percent.Position = UDim2.new(0, BAR_X + BAR_W - 90, 0, 180)
	percent.BackgroundTransparency = 1
	percent.Text = "0%"
	percent.TextColor3 = C_WHITE
	percent.TextStrokeColor3 = Color3.new(0, 0, 0)
	percent.TextStrokeTransparency = 0.75
	percent.TextSize = 15
	percent.Font = Enum.Font.GothamBold
	percent.TextXAlignment = Enum.TextXAlignment.Right
	percent.TextYAlignment = Enum.TextYAlignment.Center
	percent.ZIndex = 6
	percent.Parent = win
	self.percent = percent

	local track = Instance.new("Frame")
	track.Size = UDim2.new(0, BAR_W, 0, BAR_H)
	track.Position = UDim2.new(0, BAR_X, 0, BAR_Y)
	track.BackgroundColor3 = Color3.fromRGB(54, 52, 66)
	track.BackgroundTransparency = 0.12
	track.BorderSizePixel = 0
	track.ZIndex = 5
	track.ClipsDescendants = true
	track.Parent = win
	corner(track, 7)
	self.track = track

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = C_PURPLE_B
	fill.BorderSizePixel = 0
	fill.ZIndex = 6
	fill.ClipsDescendants = true
	fill.Parent = track
	corner(fill, 7)
	self.fill = fill

	local fgrad = Instance.new("UIGradient")
	fgrad.Color = ColorSequence.new(C_PURPLE_A, C_PURPLE_B)
	fgrad.Parent = fill
	self.fillGrad = fgrad

	local sheen = Instance.new("Frame")
	sheen.Size = UDim2.new(0, 64, 1, 0)
	sheen.Position = UDim2.new(0, -64, 0, 0)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.84
	sheen.BorderSizePixel = 0
	sheen.ZIndex = 7
	sheen.Parent = fill
	self.sheen = sheen

	local sub2 = Instance.new("TextLabel")
	sub2.Size = UDim2.new(0, 480, 0, 20)
	sub2.Position = UDim2.new(0, 28, 0, 257)
	sub2.BackgroundTransparency = 1
	sub2.Text = ""
	sub2.TextColor3 = C_WHITE
	sub2.TextTransparency = 0.15
	sub2.TextStrokeColor3 = Color3.new(0, 0, 0)
	sub2.TextStrokeTransparency = 0.8
	sub2.TextSize = 13
	sub2.Font = Enum.Font.Gotham
	sub2.TextXAlignment = Enum.TextXAlignment.Left
	sub2.TextYAlignment = Enum.TextYAlignment.Center
	sub2.ZIndex = 6
	sub2.Parent = win
	self.target = sub2

	local footer = Instance.new("TextLabel")
	footer.Size = UDim2.new(0, 360, 0, 18)
	footer.Position = UDim2.new(0, 28, 0, 324)
	footer.BackgroundTransparency = 1
	footer.Text = BRAND_FOOTER
	footer.TextColor3 = C_WHITE
	footer.TextTransparency = 0.45
	footer.TextSize = 12
	footer.Font = Enum.Font.Gotham
	footer.TextXAlignment = Enum.TextXAlignment.Left
	footer.TextYAlignment = Enum.TextYAlignment.Center
	footer.ZIndex = 6
	footer.Parent = win
	self.footer = footer

	local skip = Instance.new("TextButton")
	skip.Size = UDim2.new(1, 0, 1, 0)
	skip.BackgroundTransparency = 1
	skip.Text = ""
	skip.AutoButtonColor = false
	skip.ZIndex = 30
	skip.Parent = gui
	skip.MouseButton1Click:Connect(function()
		self:_skip()
	end)
	self.skip = skip

	task.spawn(function()
		local born = os.clock()
		while not self.dead and self.gui do
			local w = self.fill.Size.X.Scale * BAR_W
			if w > 1 then
				local x = ((os.clock() - born) % 1.1) / 1.1
				self.sheen.Position = UDim2.new(0, -64 + x * (w + 64), 0, 0)
			end
			RunService.Heartbeat:Wait()
		end
	end)

	self.introBusy = true
	local target = self.baseScale
	uiScale.Scale = target * 0.92
	task.spawn(function()
		local dur = 0.35
		local t0 = os.clock()
		while not self.dead and self.gui do
			local e = math.min(1, (os.clock() - t0) / dur)
			local s = 1 - (1 - e) * (1 - e)
			uiScale.Scale = target * (0.92 + 0.08 * s)
			if e >= 1 then break end
			RunService.Heartbeat:Wait()
		end
		if not self.dead then uiScale.Scale = target end
		self.introBusy = false
	end)
end

function LoadingAnimation:_buildSnow()
	local layer = Instance.new("Frame")
	layer.Size = UDim2.new(1, 0, 1, 0)
	layer.BackgroundTransparency = 1
	layer.ZIndex = 4
	layer.Parent = self.win
	self.snowLayer = layer

	for i = 1, 30 do
		local f = Instance.new("Frame")
		local base = math.random(2, 4)
		if math.random() < 0.2 then base = base + math.random(2, 4) end
		local size = base
		f.Size = UDim2.new(0, size, 0, size)
		f.BackgroundColor3 = C_WHITE
		f.BackgroundTransparency = 0.1 + math.random() * 0.55
		f.BorderSizePixel = 0
		f.ZIndex = 4
		f.Parent = layer
		corner(f, math.floor(size / 2) + 1)
		local x = math.random() * WIN_W
		local y = math.random() * WIN_H
		f.Position = UDim2.new(0, x, 0, y)
		self.snow[i] = {
			f = f,
			x = x,
			y = y,
			speed = 22 + math.random() * 48,
			drift = -8 - math.random() * 12,
			phase = math.random() * math.pi * 2,
			sway = 4 + math.random() * 8,
			swaySpeed = 0.6 + math.random() * 1.5,
		}
	end

	local hb = RunService.Heartbeat:Connect(function(dt)
		if self.dead or not self.gui then return end
		for i = 1, #self.snow do
			local s = self.snow[i]
			s.phase = s.phase + dt * s.swaySpeed
			s.y = s.y + s.speed * dt
			s.x = s.x + (s.drift + math.sin(s.phase) * s.sway) * dt
			if s.y > WIN_H + 12 then
				s.y = -12
				s.x = math.random() * WIN_W
			end
			if s.x < -12 then s.x = WIN_W + 12 end
			if s.x > WIN_W + 12 then s.x = -12 end
			s.f.Position = UDim2.new(0, s.x, 0, s.y)
		end
	end)
	table.insert(self.conns, hb)
end

function LoadingAnimation:_setBar(p)
	p = math.clamp(p, 0, 100)
	self.fill.Size = UDim2.new(p / 100, 0, 1, 0)
	self.percent.Text = tostring(math.floor(p + 0.5)) .. "%"
end

function LoadingAnimation:_playItem(item)
	local pct = item.pct or self.shown
	if item.l1 then fadeSwap(self.status, tostring(item.l1), 0) end
	if item.l2 then fadeSwap(self.target, tostring(item.l2), 0.15) end

	local from = self.shown
	local delta = math.abs(pct - from)
	if delta < 0.01 then
		self:_setBar(pct)
		self.shown = pct
		return
	end

	local dur = STEP_TIME + delta / 100 * 0.6
	local t0 = os.clock()
	while true do
		local e = math.min(1, (os.clock() - t0) / dur)
		local s = 1 - (1 - e) * (1 - e)
		self:_setBar(from + (pct - from) * s)
		if e >= 1 or self.skipped or self.dead then break end
		RunService.Heartbeat:Wait()
	end
	if not self.skipped and not self.dead then
		self:_setBar(pct)
		self.shown = pct
	end
end

function LoadingAnimation:_snapTo(item)
	if not item then return end
	if item.l1 then self.status.Text = tostring(item.l1); self.status.TextTransparency = 0 end
	if item.l2 then self.target.Text = tostring(item.l2); self.target.TextTransparency = 0.15 end
	self:_setBar(item.pct or 0)
	self.shown = item.pct or 0
end

function LoadingAnimation:_skip()
	if self.skipped or self.dead then return end
	self.skipped = true
	local last = self.queue[#self.queue]
	self.queue = {}
	if last then self:_snapTo(last) end
end

function LoadingAnimation:updateProgress(percent, line1, line2, _flag)
	if not self.gui or self.dead then return false end
	local p = tonumber(percent)
	if p then
		p = math.clamp(p, 0, 100)
		local item = { pct = p, l1 = line1, l2 = line2 }
		if #self.queue >= 6 then
			self.queue[#self.queue] = item
		else
			table.insert(self.queue, item)
		end
	elseif type(line1) == "string" or type(line2) == "string" then
		table.insert(self.queue, { pct = self.shown, l1 = line1, l2 = line2 })
	end
	return true
end

function LoadingAnimation:_startWorker()
	task.spawn(function()
		while not self.dead and not self.skipped do
			if self.closing and #self.queue == 0 then break end
			local item = table.remove(self.queue, 1)
			if item then
				self:_playItem(item)
				if self.dead or self.skipped then break end
				local hold = (item.pct >= 100) and FINAL_HOLD or STEP_HOLD
				local t0 = os.clock()
				while os.clock() - t0 < hold and not self.dead and not self.skipped do
					RunService.Heartbeat:Wait()
				end
			else
				RunService.Heartbeat:Wait()
			end
		end
		if self.dead then return end
		self:_doFade()
	end)
end

function LoadingAnimation:forceCleanupRainbow()
	pcall(function()
		for _, c in ipairs(self.conns) do pcall(function() c:Disconnect() end) end
		self.conns = {}
	end)
end

function LoadingAnimation:_doFade()
	if self.dead then return end
	self.dead = true
	self:forceCleanupRainbow()
	local gui = self.gui
	if not gui then return end
	self.gui = nil
	local els = {}
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			table.insert(els, { d, "TextTransparency", d.TextTransparency })
		elseif d:IsA("Frame") then
			table.insert(els, { d, "BackgroundTransparency", d.BackgroundTransparency })
		elseif d:IsA("ImageLabel") then
			table.insert(els, { d, "ImageTransparency", d.ImageTransparency })
		end
	end
	local uiScale = self.uiScale
	local base = self.baseScale
	task.spawn(function()
		local n = 14
		local dt = FADE_TIME / n
		for i = 1, n do
			local a = i / n
			for _, e in ipairs(els) do
				pcall(function()
					e[1][e[2]] = math.min(1, e[3] + a * (1 - e[3]))
				end)
			end
			if uiScale then
				pcall(function() uiScale.Scale = base * (1 - a * 0.04) end)
			end
			task.wait(dt)
		end
		pcall(function() gui:Destroy() end)
	end)
end

function LoadingAnimation:fadeOutAndDestroy()
	if self.dead or self.closing then return end
	self.closing = true
end

LoadingAnimation.destroy = LoadingAnimation.fadeOutAndDestroy
LocalUI.LoadingAnimation = LoadingAnimation

return LocalUI
