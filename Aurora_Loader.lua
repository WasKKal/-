local StarterGui = game:GetService("StarterGui")
local Players = game:GetService("Players")
local RAW_BASE = "https://raw.githubusercontent.com/WasKKal/-/main/"

if getgenv().Aurora_Loader_Done then
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Aurora公会", Text = "脚本已加载", Duration = 2 })
	end)
	return
end

local UI
local uiErr = nil
for _ = 1, 3 do
	local u = RAW_BASE .. "Ling_LoaderUI.lua?_=" .. tostring(os.time()) .. tostring(math.random(10000, 99999))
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
	warn("[Aurora公会] UI 模块加载失败: " .. tostring(uiErr or "未知原因"))
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Aurora公会", Text = "加载界面加载失败，请重试", Duration = 4 })
	end)
	return
end

local function fetchScript()
	local lastErr = nil
	for _ = 1, 3 do
		local u = RAW_BASE .. "Aurora.lua?_=" .. tostring(os.time()) .. tostring(math.random(10000, 99999))
		local ok, body = pcall(function()
			return game:HttpGet(u, true)
		end)
		if ok and type(body) == "string" and #body > 1000 then
			return body
		end
		lastErr = ok and "返回内容无效" or tostring(body)
		task.wait(0.4)
	end
	error("获取 Aurora.lua 失败: " .. tostring(lastErr or "未知原因"))
end

task.spawn(function()
	local okRun, errRun = pcall(function()
		local anim = UI.LoadingAnimation.new()
		anim:updateProgress(10, "正在准备...", "初始化完成", false)
		task.wait(0.2)
		anim:updateProgress(35, "正在获取脚本...", "Aurora公会", false)
		task.wait(0.25)
		local body = nil
		local okFetch, errFetch = pcall(function()
			body = fetchScript()
		end)
		if not okFetch or not body then
			anim:forceCleanupRainbow()
			anim:updateProgress(85, "获取失败", tostring(errFetch or "未知错误"), false)
			pcall(function()
				StarterGui:SetCore("SendNotification", { Title = "加载失败", Text = tostring(errFetch or "获取脚本失败"), Duration = 3 })
			end)
			task.wait(0.8)
			anim:fadeOutAndDestroy()
			return
		end
		anim:updateProgress(60, "加载脚本中...", "Aurora公会", false)
		task.wait(0.3)
		local ok, err = pcall(function()
			local fn = loadstring(body)
			if not fn then error("脚本语法错误或加载失败") end
			fn()
		end)
		if ok then
			getgenv().Aurora_Loader_Done = true
			anim:updateProgress(100, "加载完成！", "已注入：Aurora公会", false)
		else
			anim:forceCleanupRainbow()
			anim:updateProgress(85, "执行失败", tostring(err), false)
			pcall(function()
				StarterGui:SetCore("SendNotification", { Title = "加载失败", Text = tostring(err), Duration = 3 })
			end)
		end
		task.wait(0.5)
		anim:fadeOutAndDestroy()
	end)
	if not okRun then
		warn("[Aurora公会] loader 动画异常: " .. tostring(errRun))
		pcall(function()
			StarterGui:SetCore("SendNotification", { Title = "Aurora公会", Text = "loader 异常: " .. tostring(errRun), Duration = 6 })
		end)
	end
end)
