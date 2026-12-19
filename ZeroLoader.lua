--[[
	ZeroLoader · 零脚本统一加载器
	----------------------------------------
	按当前游戏的 PlaceId / UniverseId 自动分发加载对应能力包。

	支持游戏：
	  [UPD] Mob Evolution      GameId 10778023138  PlaceId 79070535189448  -> MobEvolution.lua
	  [HOB] Backrooms Evolution GameId 10743588238  PlaceId 112568215342501 -> BackroomsEvolution.lua

	加载后通过 getgenv().AntKit / getgenv().MorphClientKit 调用 API。
]]

local RAW_BASE = "https://raw.githubusercontent.com/WasKKal/-/main/"

local ROUTES = {
	["79070535189448"]  = "MobEvolution.lua",       -- [UPD] Mob Evolution
	["10778023138"]     = "MobEvolution.lua",       -- UniverseId 兼容
	["112568215342501"] = "BackroomsEvolution.lua", -- [HOB] Backrooms Evolution
	["10743588238"]     = "BackroomsEvolution.lua", -- UniverseId 兼容
}

local function notify(title, text, duration)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = title,
			Text = tostring(text),
			Duration = duration or 4,
		})
	end)
end

local placeId = tostring(game.PlaceId)
local universeId = tostring(game.UniverseId or "")
local file = ROUTES[placeId] or ROUTES[universeId]

if not file then
	local msg = "当前游戏 (" .. placeId .. ") 不受支持"
	warn("[ZeroLoader] " .. msg)
	notify("ZeroLoader", msg, 5)
	return
end

local url = RAW_BASE .. file .. "?_=" .. tostring(os.time()) .. tostring(math.random(10000, 99999))
local ok, body = pcall(function()
	return game:HttpGet(url, true)
end)

if not ok or type(body) ~= "string" or #body < 500 then
	local msg = "获取 " .. file .. " 失败: " .. tostring(body)
	warn("[ZeroLoader] " .. msg)
	notify("ZeroLoader", "脚本获取失败，请重试", 5)
	return
end

local fn, compileErr = loadstring(body)
if not fn then
	local msg = "编译 " .. file .. " 失败: " .. tostring(compileErr)
	warn("[ZeroLoader] " .. msg)
	notify("ZeroLoader", "脚本编译失败", 5)
	return
end

local ran, runErr = pcall(fn)
if not ran then
	warn("[ZeroLoader] 运行 " .. file .. " 出错: " .. tostring(runErr))
	notify("ZeroLoader", "脚本运行出错: " .. tostring(runErr), 6)
	return
end

notify("ZeroLoader", "已加载 " .. file, 3)
print("[ZeroLoader] 已加载 " .. file)
