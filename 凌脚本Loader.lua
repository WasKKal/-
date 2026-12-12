local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local _G = getgenv()
local _LP = Players.LocalPlayer

local BRAND = "凌脚本"

local RAW_BASE = "https://raw.githubusercontent.com/WasKKal/-/main/"
local function buildUrls(file)
    return {
        RAW_BASE .. file,
    }
end

local function fetchScriptContent(identifier)
    local urls = buildUrls(identifier)
    local userAgents = {
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36",
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        "Roblox-Client/1.0",
    }
    for retry = 1, 3 do
        for _, url in ipairs(urls) do
            for _, ua in ipairs(userAgents) do
                local finalUrl = url .. (url:find("?") and "&_=" or "?_=")
                    .. tostring(os.time()) .. tostring(math.random(10000, 99999))
                local success, response = pcall(HttpService.RequestAsync, HttpService, {
                    Url = finalUrl, Method = "GET", Timeout = 12,
                    Headers = {
                        ["User-Agent"] = ua,
                        ["Accept"] = "text/plain, */*",
                        ["Accept-Encoding"] = "identity",
                        ["Cache-Control"] = "no-cache",
                    },
                })
                if success and response.StatusCode == 200 and response.Body and response.Body ~= "" then
                    return response.Body
                end
                task.wait(0.3)
            end
        end
        task.wait(1)
    end
    warn("[" .. BRAND .. "] RequestAsync 全部失败，回退到 game:HttpGet")
    for _, url in ipairs(urls) do
        local finalUrl = url .. (url:find("?") and "&_=" or "?_=")
            .. tostring(os.time()) .. tostring(math.random(10000, 99999))
        local success, body = pcall(function() return game:HttpGet(finalUrl) end)
        if success and body and body ~= "" then return body end
        task.wait(0.5)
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

local PlaceId = game.PlaceId
local UniverseId = game.GameId
local GameId = PlaceId
local LOADER_KEY = BRAND .. "_LOADER_" .. GameId
local SCRIPT_KEY = BRAND .. "_SCRIPT_" .. GameId

-- 键为 PlaceId（进服所在的那张图）
local GAME_PLACES = {
    [3808081382]       = { "最强战场",         "Ling_07.lua" },
    [1494262959]       = { "犯罪",             "Ling_08.lua" },
    [4588604953]       = { "犯罪率",           "Ling_11.lua" },
    [120704669141193]  = { "BloxLoot 世界1",   "Ling_10.lua" },
    [116463652873308]  = { "BloxLoot 世界2",   "Ling_10.lua" },
    [121828342729495]  = { "BloxLoot 世界3",   "Ling_10.lua" },
}

-- 键为 GameId / UniverseId（整个体验）
local GAME_UNIVERSES = {
    [10769384180]      = { "伪造鸡蛋",         "Ling_01.lua" },
    [9051406594]       = { "决斗场",           "Ling_02.lua" },
    [10772946647]      = { "不要停止",         "Ling_03.lua" },
    [10399136326]      = { "动漫竞技场",       "Ling_04.lua" },
    [7822444776]       = { "建造飞机",         "Ling_05.lua" },
    [1268927906]       = { "力量传奇",         "Ling_06.lua" },
    [1310649071]       = { "最强战场",         "Ling_07.lua" },
    [1494262959]       = { "犯罪",             "Ling_08.lua" },
    [6174994284]       = { "萨凡纳",           "Ling_09.lua" },
    [9933939850]       = { "BloxLoot",         "Ling_10.lua" },
}

-- 合并表，给 UI 用（PlaceId 优先）
local GAME_SCRIPTS = {}
for id, entry in pairs(GAME_UNIVERSES) do
    GAME_SCRIPTS[id] = entry
end
for id, entry in pairs(GAME_PLACES) do
    GAME_SCRIPTS[id] = entry
end

-- 解析当前服务器：先按 PlaceId，再按 UniverseId
local function resolveGame()
    if GAME_PLACES[PlaceId] then
        return GAME_PLACES[PlaceId], "PlaceId"
    end
    if GAME_UNIVERSES[UniverseId] then
        return GAME_UNIVERSES[UniverseId], "UniverseId"
    end
    if GAME_UNIVERSES[PlaceId] then
        return GAME_UNIVERSES[PlaceId], "PlaceId(universe表)"
    end
    return nil, "未命中"
end

local SKIP_ANIMATION = {
}


local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/WasKKal/OnlyJumpToOther/refs/heads/main/LoaderAni.lua"))()

if getgenv()[LOADER_KEY] then
    pcall(function()
        if CoreGui:FindFirstChild(BRAND .. "_AlreadyLoadedUI") then
            CoreGui[BRAND .. "_AlreadyLoadedUI"]:Destroy()
        end
    end)
    local gui = Instance.new("ScreenGui")
    gui.Name = BRAND .. "_AlreadyLoadedUI"
    gui.Parent = CoreGui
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

local currentGame, matchVia = resolveGame()
local currentGameName = currentGame and currentGame[1] or nil
print(string.format("[%s] PlaceId=%d GameId=%d 命中=%s(%s)", BRAND, PlaceId, UniverseId,
    currentGameName or "无", matchVia))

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
    local anim = UI.LoadingAnimation.new()
    anim:updateProgress(10, "正在准备...", "初始化完成", false)
    task.wait(0.2)
    anim:updateProgress(40, "检测游戏服务器...", "正在获取游戏信息", false)
    task.wait(0.3)
    if currentGame then
        anim:updateProgress(60, "加载脚本中...", currentGame[1], false)
        task.wait(0.3)
        local success, err = pcall(function() loadScript(currentGame[2]) end)
        if success then
            anim:updateProgress(100, "加载完成！", "已注入：" .. currentGame[1], false)
        else
            anim:forceCleanupRainbow()
            anim:updateProgress(85, "执行失败", tostring(err), false)
            StarterGui:SetCore("SendNotification", { Title = "加载失败", Text = tostring(err), Duration = 3 })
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
