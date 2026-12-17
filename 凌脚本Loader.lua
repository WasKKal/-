local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local _G = getgenv()
local _LP = Players.LocalPlayer

local BRAND = "凌脚本"
local BUILD_TAG = "2026-12-12 caf43a1+haishang"
print("[" .. BRAND .. "] loader " .. BUILD_TAG)

local RAW_BASE = "https://raw.githubusercontent.com/WasKKal/-/main/"
local function buildUrls(file)
    return {
        RAW_BASE .. file,
    }
end

local function fetchScriptContent(identifier)
    local urls = buildUrls(identifier)
    for retry = 1, 3 do
        for _, url in ipairs(urls) do
            local finalUrl = url .. (url:find("?") and "&_=" or "?_=")
                .. tostring(os.time()) .. tostring(math.random(10000, 99999))
            local success, body = pcall(function() return game:HttpGet(finalUrl) end)
            if success and body and body ~= "" then return body end
            task.wait(0.5)
        end
        task.wait(1)
    end
    error("获取脚本失败，所有方法均无效，请检查网络或重试")
end

local function getScript(identifier)
    return fetchScriptContent(identifier)
end

local function loadScript(identifier)
    local content = getScript(identifier)
    if not content then error("获取脚本失败") end
    local func = loadstring(content)
    if not func then error("脚本语法错误或加载失败") end
    func()
end

local GameId = game.GameId
local LOADER_KEY = BRAND .. "_LOADER_" .. GameId
local SCRIPT_KEY = BRAND .. "_SCRIPT_" .. GameId

local GAME_SCRIPTS = {
    [9051406594]       = { "决斗场",         "Ling_02.lua" },
    [129195078205390]  = { "火球训练",         "Ling_03.lua" },
    [10772946647]      = { "不要停止",       "Ling_04.lua" },
    [10399136326]      = { "动漫竞技场",     "Ling_05.lua" },
    [7822444776]       = { "建造飞机",       "Ling_06.lua" },
    [1268927906]       = { "力量传奇",       "Ling_07.lua" },
    [3808081382]       = { "最强战场",       "Ling_09.lua" },
    [9167377564]       = { "海上100天",       "Ling_10.lua" },
    [70411440483149]   = { "海上100天",       "Ling_10.lua" },
    [6174994284]       = { "萨凡纳",         "Ling_11.lua" },
    [10769384180]      = { "伪造鸡蛋",       "Ling_01.lua" },
    [9191100702]       = { "火球训练",         "Ling_03.lua" },
    [120704669141193]  = { "BloxLoot 世界1",   "Ling_12.lua" },
    [116463652873308]  = { "BloxLoot 世界2",   "Ling_12.lua" },
    [121828342729495]  = { "BloxLoot 世界3",   "Ling_12.lua" },
    [9534705677]       = { "狙击竞技场",       "Ling_13.lua" },
    [122446657157717]  = { "狙击竞技场",       "Ling_13.lua" },
    [10766972131]      = { "给动物投喂食物",   "Ling_08.lua" },
    [120219252362013]  = { "给动物投喂食物",   "Ling_08.lua" },
}

local SKIP_ANIMATION = {
}





-- ===== 本地自包含 UI（加载动画/顶部提示/手动搜索），无远端依赖 =====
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

-- ======================= 炫酷加载动画 =======================
local LoadingAnimation = {}
LoadingAnimation.__index = LoadingAnimation

local RING_RADIUS = 44

function LoadingAnimation.new()
	destroyOld("凌脚本Loading")

	local self = setmetatable({}, LoadingAnimation)
	self.originalBrightness = Lighting.Brightness
	self.originalAmbient = Lighting.Ambient
	self.originalOutdoor = Lighting.OutdoorAmbient
	self.conns = {}
	self.orbits = {}
	self.stuckAt = nil
	self.isTimeout = false
	self.startTime = tick()

	self.gui = Instance.new("ScreenGui")
	self.gui.Name = "凌脚本Loading"
	self.gui.Parent = resolveParent()
	self.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	self.gui.DisplayOrder = 999999
	self.gui.ResetOnSpawn = false
	self.gui.IgnoreGuiInset = true

	self:_build()
	self:_darken()
	self:_heartbeat()
	return self
end

function LoadingAnimation:_build()
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundColor3 = Color3.fromRGB(5, 6, 10)
	bg.BackgroundTransparency = 0.35
	bg.BorderSizePixel = 0
	bg.ZIndex = 1
	bg.Parent = self.gui
	self.bg = bg

	-- 背景氛围光晕（两团柔光）
	local glowA = Instance.new("Frame")
	glowA.Size = UDim2.new(0, 320, 0, 320)
	glowA.Position = UDim2.new(0.5, -160, 0.5, -160)
	glowA.BackgroundColor3 = ACCENT
	glowA.BackgroundTransparency = 0.86
	glowA.BorderSizePixel = 0
	glowA.ZIndex = 1
	glowA.Parent = self.gui
	local ga = corner(glowA, 160)
	self.glowA = glowA

	local glowB = Instance.new("Frame")
	glowB.Size = UDim2.new(0, 220, 0, 220)
	glowB.Position = UDim2.new(0.5, -110, 0.5, -110)
	glowB.BackgroundColor3 = ACCENT_2
	glowB.BackgroundTransparency = 0.9
	glowB.BorderSizePixel = 0
	glowB.ZIndex = 1
	glowB.Parent = self.gui
	corner(glowB, 110)
	self.glowB = glowB

	-- 中心卡片
	local card = Instance.new("Frame")
	card.Size = UDim2.new(0, 460, 0, 300)
	card.Position = UDim2.new(0.5, -230, 0.5, -150)
	card.BackgroundTransparency = 1
	card.ZIndex = 3
	card.Parent = self.gui
	self.card = card

	-- 环形轨道
	local ring = Instance.new("Frame")
	ring.Size = UDim2.new(0, RING_RADIUS * 2, 0, RING_RADIUS * 2)
	ring.Position = UDim2.new(0.5, -RING_RADIUS, 0, 18)
	ring.BackgroundTransparency = 1
	ring.Parent = card

	local ringTrack = Instance.new("Frame")
	ringTrack.Size = UDim2.new(1, 0, 1, 0)
	ringTrack.BackgroundTransparency = 1
	ringTrack.Parent = ring
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Thickness = 2
	ringStroke.Color = Color3.fromRGB(60, 70, 90)
	ringStroke.Parent = ringTrack

	-- 轨道上的旋转光点（彗星 + 跟随残点）
	local comet = Instance.new("Frame")
	comet.Size = UDim2.new(0, 10, 0, 10)
	comet.BackgroundColor3 = ACCENT_2
	comet.BorderSizePixel = 0
	comet.ZIndex = 4
	comet.Parent = ring
	corner(comet, 5)
	self.comet = comet

	for i = 1, 5 do
		local trail = Instance.new("Frame")
		trail.Size = UDim2.new(0, 7, 0, 7)
		trail.BackgroundColor3 = ACCENT
		trail.BackgroundTransparency = 0.5
		trail.BorderSizePixel = 0
		trail.ZIndex = 3
		trail.Parent = ring
		corner(trail, 4)
		table.insert(self.orbits, trail)
	end

	-- 标题
	local title = Instance.new("TextButton")
	title.Size = UDim2.new(1, 0, 0, 52)
	title.Position = UDim2.new(0, 0, 0, 110)
	title.BackgroundTransparency = 1
	title.Text = "凌脚本"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 40
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextYAlignment = Enum.TextYAlignment.Center
	title.AutoButtonColor = false
	title.Parent = card
	self.title = title
	title.MouseButton1Click:Connect(function()
		if self.isTimeout then self:fadeOutAndDestroy() end
	end)

	local subtitle = Instance.new("TextLabel")
	subtitle.Size = UDim2.new(1, 0, 0, 18)
	subtitle.Position = UDim2.new(0, 0, 0, 162)
	subtitle.BackgroundTransparency = 1
	subtitle.Text = "L I N G   S C R I P T"
	subtitle.TextColor3 = Color3.fromRGB(160, 170, 190)
	subtitle.TextSize = 12
	subtitle.Font = Enum.Font.Gotham
	subtitle.TextXAlignment = Enum.TextXAlignment.Center
	subtitle.Parent = card

	-- 状态行 / 目标行
	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(1, 0, 0, 24)
	status.Position = UDim2.new(0, 0, 0, 196)
	status.BackgroundTransparency = 1
	status.Text = "初始化中..."
	status.TextColor3 = Color3.new(1, 1, 1)
	status.TextSize = 16
	status.Font = Enum.Font.Gotham
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.Parent = card
	self.status = status

	local target = Instance.new("TextLabel")
	target.Size = UDim2.new(1, 0, 0, 20)
	target.Position = UDim2.new(0, 0, 0, 222)
	target.BackgroundTransparency = 1
	target.Text = ""
	target.TextColor3 = ACCENT_2
	target.TextSize = 13
	target.Font = Enum.Font.Gotham
	target.TextXAlignment = Enum.TextXAlignment.Center
	target.Parent = card
	self.target = target

	-- 进度条
	local progressBg = Instance.new("Frame")
	progressBg.Size = UDim2.new(1, -40, 0, 18)
	progressBg.Position = UDim2.new(0, 20, 0, 256)
	progressBg.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
	progressBg.BorderSizePixel = 0
	progressBg.Parent = card
	corner(progressBg, 9)
	self.progressBg = progressBg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = ACCENT
	fill.BorderSizePixel = 0
	fill.Parent = progressBg
	corner(fill, 9)
	self.progressFill = fill

	-- 扫光
	local sheen = Instance.new("Frame")
	sheen.Size = UDim2.new(0, 40, 1, 0)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.7
	sheen.BorderSizePixel = 0
	sheen.ZIndex = 2
	sheen.Parent = fill
	self.sheen = sheen

	local percent = Instance.new("TextLabel")
	percent.Size = UDim2.new(0, 60, 0, 18)
	percent.Position = UDim2.new(0.5, -30, 0, 280)
	percent.BackgroundTransparency = 1
	percent.Text = "0%"
	percent.TextColor3 = Color3.new(1, 1, 1)
	percent.TextSize = 15
	percent.Font = Enum.Font.GothamBold
	percent.TextXAlignment = Enum.TextXAlignment.Center
	percent.Parent = card
	self.percent = percent
end

function LoadingAnimation:_darken()
	pcall(function()
		Lighting.Brightness = 0.4
		Lighting.Ambient = Color3.new(0.2, 0.2, 0.2)
		Lighting.OutdoorAmbient = Color3.new(0.2, 0.2, 0.2)
	end)
end

function LoadingAnimation:_heartbeat()
	local angle = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not self.gui or not self.gui.Parent then return end
		angle = angle + dt * 2.6
		local cx, cy = RING_RADIUS, RING_RADIUS
		local px = cx + math.cos(angle) * RING_RADIUS
		local py = cy + math.sin(angle) * RING_RADIUS
		self.comet.Position = UDim2.new(0, px - 5, 0, py - 5)
		for i, trail in ipairs(self.orbits) do
			local a = angle - i * 0.18
			trail.Position = UDim2.new(0, cx + math.cos(a) * RING_RADIUS - 3, 0, cy + math.sin(a) * RING_RADIUS - 3)
		end
		-- 光晕呼吸
		local pulse = 0.84 + math.sin(tick() * 2.2) * 0.06
		self.glowA.BackgroundTransparency = pulse
		self.glowB.BackgroundTransparency = pulse + 0.04
	end)
	table.insert(self.conns, conn)

	-- 扫光循环
	task.spawn(function()
		while self.gui and self.gui.Parent do
			local tw = TweenService:Create(self.sheen, TweenInfo.new(1.1, Enum.EasingStyle.Quad), {
				Position = UDim2.new(1, -40, 0, 0)
			})
			tw:Play()
			task.wait(1.1)
			self.sheen.Position = UDim2.new(0, -40, 0, 0)
			task.wait(0.2)
		end
	end)

	-- 卡死超时检测：60% 后停留 5 秒可点标题跳过
	task.spawn(function()
		while self.gui and self.gui.Parent do
			task.wait(0.2)
			if self.stuckAt and not self.isTimeout then
				if tick() - self.stuckAt >= 5 then
					self.isTimeout = true
					pcall(function()
						self.title.TextColor3 = Color3.fromRGB(255, 80, 80)
						task.wait(0.5)
						self.title.Text = "已超时，点此跳过动画"
					end)
					break
				end
			end
		end
	end)
end

function LoadingAnimation:updateProgress(percent, line1, line2, _flag)
	if not self.gui or not self.gui.Parent then return false end
	if tonumber(percent) and tonumber(percent) >= 60 and not self.stuckAt then
		self.stuckAt = tick()
	end
	if line1 then self.status.Text = tostring(line1) end
	if line2 then self.target.Text = tostring(line2) end
	if type(percent) == "number" then
		self.progressFill:TweenSize(UDim2.new(math.clamp(percent, 0, 100) / 100, 0, 1, 0),
			Enum.EasingDirection.Out, Enum.EasingStyle.Linear, 0.3, true)
		self.percent.Text = math.floor(percent) .. "%"
	end
	return true
end

function LoadingAnimation:forceCleanupRainbow()
	pcall(function()
		for _, c in ipairs(self.conns) do pcall(function() c:Disconnect() end) end
		self.conns = {}
	end)
end

function LoadingAnimation:_restoreLighting()
	pcall(function()
		Lighting.Brightness = self.originalBrightness
		Lighting.Ambient = self.originalAmbient
		Lighting.OutdoorAmbient = self.originalOutdoor
	end)
end

function LoadingAnimation:fadeOutAndDestroy()
	if not self.gui then return end
	self:forceCleanupRainbow()
	task.spawn(function()
		local parts = { self.title, self.status, self.target, self.percent }
		for i = 1, 20 do
			local a = i / 20
			for _, el in ipairs(parts) do
				if el then el.TextTransparency = a end
			end
			self.bg.BackgroundTransparency = 0.35 + a * 0.65
			self.progressBg.BackgroundTransparency = 0.1 + a * 0.9
			self.progressFill.BackgroundTransparency = a
			task.wait(0.012)
		end
		self:_restoreLighting()
		pcall(function() if self.gui then self.gui:Destroy() end end)
	end)
end

LoadingAnimation.destroy = LoadingAnimation.fadeOutAndDestroy
LocalUI.LoadingAnimation = LoadingAnimation


local UI = LocalUI

if getgenv()[LOADER_KEY] then
    pcall(function()
        for _, host in ipairs({ CoreGui, resolveParent() }) do
            local old = host:FindFirstChild(BRAND .. "_AlreadyLoadedUI")
            if old then old:Destroy() end
        end
    end)
    local gui = Instance.new("ScreenGui")
    gui.Name = BRAND .. "_AlreadyLoadedUI"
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
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -10, 0, 22)
    label.Position = UDim2.new(0, 5, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = BRAND .. "已加载"
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextSize = 14
    label.Font = Enum.Font.GothamBold
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = frame
    local tip = Instance.new("TextLabel")
    tip.Size = UDim2.new(1, -10, 0, 16)
    tip.Position = UDim2.new(0, 5, 0, 20)
    tip.BackgroundTransparency = 1
    tip.Text = "再次加载？(8)"
    tip.TextColor3 = Color3.new(0.8, 0.8, 0.8)
    tip.TextSize = 11
    tip.Font = Enum.Font.Gotham
    tip.TextXAlignment = Enum.TextXAlignment.Left
    tip.Parent = frame
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 70, 0, 22)
    btn.Position = UDim2.new(1, -75, 0, 9)
    btn.BackgroundColor3 = Color3.fromRGB(0, 160, 255)
    btn.Text = "重新加载"
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.TextSize = 12
    btn.Parent = frame
    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 4)
    btnCorner.Parent = btn
    btn.MouseButton1Click:Connect(function()
        pcall(function() if gui then gui:Destroy() end end)
        getgenv()[LOADER_KEY] = nil
        getgenv()[SCRIPT_KEY] = nil
        local ok, err = pcall(function() loadScript("Ling_Loader.lua") end)
        if not ok then
            StarterGui:SetCore("SendNotification", { Title = "重载失败", Text = tostring(err), Duration = 3 })
        end
    end)
    task.spawn(function()
        local remaining = 8
        while remaining > 0 and gui and gui.Parent do
            tip.Text = "再次加载？(" .. remaining .. ")"
            task.wait(1)
            remaining = remaining - 1
        end
        pcall(function() if gui then gui:Destroy() end end)
    end)
    return
end
getgenv()[LOADER_KEY] = true
if getgenv()[SCRIPT_KEY] then return end
getgenv()[SCRIPT_KEY] = true

local currentGame = GAME_SCRIPTS[GameId]
local currentGameName = currentGame and currentGame[1] or nil

if currentGameName and SKIP_ANIMATION[currentGameName] then
    local success, err = pcall(function() loadScript(currentGame[2]) end)
    if success then
        StarterGui:SetCore("SendNotification", { Title = BRAND, Text = currentGameName .. " 已加载", Duration = 2 })
        UI.createSimpleTopUI(GameId, GAME_SCRIPTS, function(file) loadScript(file) end)
    else
        StarterGui:SetCore("SendNotification", { Title = "加载失败", Text = tostring(err), Duration = 3 })
        UI.createManualSearchUI(GameId, GAME_SCRIPTS, function(file) loadScript(file) end)
    end
    return
end

task.spawn(function()
    local ok, err = pcall(function()
        local anim = UI.LoadingAnimation.new()
        anim:updateProgress(10, "正在准备...", "初始化完成", false)
        task.wait(0.2)
        anim:updateProgress(40, "检测游戏服务器...", "正在获取游戏信息", false)
        task.wait(0.3)
        if currentGame then
            anim:updateProgress(60, "加载脚本中...", currentGame[1], false)
            task.wait(0.3)
            local success, lerr = pcall(function() loadScript(currentGame[2]) end)
            if success then
                anim:updateProgress(100, "加载完成！", "已注入：" .. currentGame[1], false)
            else
                anim:forceCleanupRainbow()
                anim:updateProgress(85, "执行失败", tostring(lerr), false)
                StarterGui:SetCore("SendNotification", { Title = "加载失败", Text = tostring(lerr), Duration = 3 })
            end
            task.wait(0.5)
            anim:fadeOutAndDestroy()
            UI.createSimpleTopUI(GameId, GAME_SCRIPTS, function(file) loadScript(file) end)
        else
            anim:forceCleanupRainbow()
            anim:updateProgress(80, "未适配此游戏", "即将打开手动搜索", false)
            task.wait(0.5)
            anim:fadeOutAndDestroy()
            UI.createManualSearchUI(GameId, GAME_SCRIPTS, function(file) loadScript(file) end)
        end
    end)
    if not ok then
        warn("[凌脚本] loader 动画异常: " .. tostring(err))
        pcall(function()
            StarterGui:SetCore("SendNotification", { Title = "凌脚本", Text = "loader 异常: " .. tostring(err), Duration = 6 })
        end)
    end
end)
