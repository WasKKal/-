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





local function resolveParent()
	local function canHost(c)
		if typeof(c) ~= "Instance" then return false end
		local probe = Instance.new("Folder")
		local okPut = pcall(function() probe.Parent = c end)
		local ok = okPut and probe.Parent == c
		probe:Destroy()
		return ok
	end
	local candidates = {}
	local okHui, hui = pcall(function() return type(gethui) == "function" and gethui() or nil end)
	if okHui and hui then table.insert(candidates, hui) end
	local g = getgenv and getgenv()
	local okGen, gen = pcall(function() return g and type(g.gethui) == "function" and g.gethui() or nil end)
	if okGen and gen then table.insert(candidates, gen) end
	table.insert(candidates, CoreGui)
	local lp = Players.LocalPlayer
	if lp then table.insert(candidates, lp:FindFirstChild("PlayerGui")) end
	for _, c in ipairs(candidates) do if canHost(c) then return c end end
	return CoreGui
end

-- ===== 远端加载 UI 模块（加载动画 / 顶部提示 / 手动搜索） =====
local UI
do
	local UI_URLS = {
		"https://raw.githubusercontent.com/WasKKal/-/main/Ling_LoaderUI.lua",
		"https://gh-proxy.com/https://raw.githubusercontent.com/WasKKal/-/main/Ling_LoaderUI.lua",
	}
	local uiErr = nil
	for _, u in ipairs(UI_URLS) do
		local ok, mod = pcall(function()
			local body = game:HttpGet(u, true)
			if type(body) ~= "string" or #body < 1000 then return nil end
			return loadstring(body)()
		end)
		if ok and type(mod) == "table" and type(mod.LoadingAnimation) == "table" then
			UI = mod
			break
		end
		uiErr = ok and "模块返回内容无效" or tostring(mod)
		task.wait(0.2)
	end
	if not UI then
		warn("[凌脚本] UI 模块加载失败: " .. tostring(uiErr or "未知原因"))
		StarterGui:SetCore("SendNotification", { Title = BRAND, Text = "界面库加载失败，请重试", Duration = 4 })
		return
	end
end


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
