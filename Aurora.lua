--[[
	Aurora.lua — Aurora公会 主脚本
	UI 基于官方 WindUI (github.com/Footagesus/WindUI) 构建
	全部资源走 GitHub 原链接，无 CDN / 代理
]]

local cloneref = cloneref or clonereference or function(inst) return inst end
local Players = cloneref(game:GetService("Players"))
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local RunService = cloneref(game:GetService("RunService"))
local Workspace = cloneref(game:GetService("Workspace"))
local localPlayer = Players.LocalPlayer

--[[ 官方推荐加载：releases/latest；dist/main.lua 作为备用（均为 GitHub 原链接） ]]
local function loadWindUI()
	local urls = {
		"https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
		"https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
	}
	for _, u in ipairs(urls) do
		local ok, mod = pcall(function()
			local src = game:HttpGet(u .. "?_=" .. tostring(os.time()) .. tostring(math.random(10000, 99999)), true)
			if type(src) ~= "string" or #src < 1000 then return nil end
			local fn = loadstring(src)
			if not fn then return nil end
			return fn()
		end)
		if ok and type(mod) == "table" and type(mod.CreateWindow) == "function" then
			return mod
		end
	end
	return nil
end

local WindUI = loadWindUI()
if not WindUI then
	warn("[Aurora公会] WindUI 库加载失败")
	return
end

local S = {
	noStun = false,
	parryOn = false,
	dodgeOn = false,
	acting = false,
}
local combatApi = {
	release = function() end,
}

local function notify(text, icon)
	pcall(function()
		WindUI:Notify({
			Title = "Aurora公会",
			Content = tostring(text),
			Duration = 3,
			Icon = icon or "info",
		})
	end)
end

local BG_URL = "https://raw.githubusercontent.com/WasKKal/-/main/Aurora_BG_v2.jpg?v=1"

local Window = WindUI:CreateWindow({
	Title = "Aurora公会",
	Icon = "shield",
	Author = "Aurora公会",
	Folder = "Aurora公会",
	Size = UDim2.fromOffset(520, 420),
	Theme = "Dark",
	Transparent = true,
	Resizable = true,
	SideBarWidth = 190,
	Background = BG_URL,
	BackgroundImageTransparency = 0,
	HideSearchBar = true,
	ScrollBarEnabled = false,
})

local tab = Window:Tab({ Title = "主功能", Icon = "swords" })

tab:Paragraph({
	Title = "Aurora公会",
	Desc = "反僵直 · 自动防反 · 重击自动闪避",
})

tab:Toggle({
	Title = "反僵直",
	Desc = "清除 Stunned / CantAnything / GuardBroken 并解除 PlatformStand",
	Icon = "shield-off",
	Value = false,
	Flag = "NoStun",
	Callback = function(state)
		S.noStun = state
	end,
})

tab:Toggle({
	Title = "自动防反",
	Desc = "M1 / M2 服务端信号预判格挡（12 studs 内）",
	Icon = "swords",
	Value = false,
	Flag = "AutoParry",
	Callback = function(state)
		S.parryOn = state
		if not state then
			pcall(function() combatApi.release() end)
		end
		notify(state and "自动防反 已开启" or "自动防反 已关闭", "swords")
	end,
})

tab:Toggle({
	Title = "重击自动闪避",
	Desc = "检测 M2 / 抓取信号并提前 Evasive 闪避",
	Icon = "footprints",
	Value = false,
	Flag = "AutoDodge",
	Callback = function(state)
		S.dodgeOn = state
		notify(state and "重击自动闪避 已开启" or "重击自动闪避 已关闭", "wind")
	end,
})

tab:Toggle({
	Title = "演戏模式",
	Desc = "自动防反概率降为 60%，只做普通格挡不触发完美格挡（重击闪避不受影响）",
	Icon = "drama",
	Value = false,
	Flag = "ActingMode",
	Callback = function(state)
		S.acting = state
		notify(state and "演戏模式 已开启" or "演戏模式 已关闭", "masks-theater")
	end,
})

RunService.Heartbeat:Connect(function()
	if not S.noStun then return end
	local char = localPlayer.Character
	if not char then return end
	pcall(function()
		for _, v in ipairs({ "Stunned", "CantAnything", "GuardBroken" }) do
			char:SetAttribute(v, nil)
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.PlatformStand then
			hum.PlatformStand = false
		end
	end)
end)

local function initCombat()
	local network = ReplicatedStorage:FindFirstChild("Shared")
	network = network and network:WaitForChild("Network", 8)
	if not network then return end
	local broadcastURE = network:WaitForChild("CombatBroadcastURE", 8)
	if not broadcastURE then return end

	local server
	local okS, remotes = pcall(function()
		return ReplicatedStorage:WaitForChild("Remotes", 8)
	end)
	if okS and remotes then
		server = remotes:WaitForChild("Server", 5)
	end

	local Block
	local Evasive
	local Config
	local AnimUtils
	pcall(function()
		local Base = ReplicatedStorage:WaitForChild("CombatSystemClient", 8):WaitForChild("Combat", 5):WaitForChild("Base", 5)
		Block = require(Base:WaitForChild("Block", 5))
		Evasive = require(Base:WaitForChild("Evasive", 5))
	end)
	pcall(function()
		Config = require(ReplicatedStorage:WaitForChild("Shared", 5):WaitForChild("Config", 5):WaitForChild("CombatConfig", 5))
	end)
	pcall(function()
		AnimUtils = require(ReplicatedStorage:WaitForChild("Shared", 5):WaitForChild("Utils", 5):WaitForChild("CombatAnimationUtils", 5))
	end)
	local CombatUtils
	pcall(function()
		CombatUtils = require(ReplicatedStorage:WaitForChild("Packages", 5):WaitForChild("CombatUtils", 5))
	end)
	local AwakenedUtils
	pcall(function()
		AwakenedUtils = require(ReplicatedStorage:WaitForChild("Shared", 5):WaitForChild("Utils", 5):WaitForChild("CombatAwakenedUtils", 5))
	end)

	local RANGE = 12
	local RELEASE_LEAD = 0.145
	local PRESS_LEAD = 0.082
	local PRESS_LEAD_EXTRA = 0.026
	local HOLD_AFTER = 0.12
	local EARLY = 0.04
	local DODGE_LEAD = 0.12
	local PRESS_RETRY = 0.022
	local ACT_PRESS_BASE = 0.20
	local ACT_RATE = 0.6

	local shieldUntil = 0
	local holding = false
	local repressToken = 0
	local parryQueue = {}
	local activeParry = nil
	local seenParry = setmetatable({}, { __mode = "k" })
	local pendingDodge = nil
	local dodgeToken = 0
	local dodgeReadyAt = 0
	local savedRotation = nil
	local lastLog = 0
	local stats = { windup = 0, press = 0, perfect = 0, blocked = 0 }

	local function log(fmt, ...)
		local now = os.clock()
		if now - lastLog < 0.05 then
			return
		end
		lastLog = now
		print("[Aurora] " .. string.format(fmt, ...))
	end

	local function character()
		return localPlayer.Character
	end

	local function myRoot()
		local c = character()
		return c and c:FindFirstChild("HumanoidRootPart")
	end

	local function flatDistance(char)
		local a = myRoot()
		local b = char and char:FindFirstChild("HumanoidRootPart")
		if not (a and b) then
			return math.huge
		end
		local d = b.Position - a.Position
		return Vector3.new(d.X, 0, d.Z).Magnitude
	end

	local function snapFace(char)
		local c = character()
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local t = char and char:FindFirstChild("HumanoidRootPart")
		if not (hrp and hum and t) then
			return
		end
		local d = t.Position - hrp.Position
		d = Vector3.new(d.X, 0, d.Z)
		if d.Magnitude < 0.05 then
			return
		end
		local facing = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
		if facing.Magnitude < 0.05 then
			facing = Vector3.new(0, 0, -1)
		end
		if facing.Unit:Dot(d.Unit) > 0.97 then
			return
		end
		if not savedRotation then
			savedRotation = hrp.CFrame.Rotation
		end
		hum.AutoRotate = false
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + d.Unit)
	end

	local function releaseFacing()
		if not savedRotation then
			return
		end
		local rot = savedRotation
		savedRotation = nil
		local c = character()
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.AutoRotate = true
		end
		if hrp and hum and hum.MoveDirection.Magnitude <= 0.05 then
			hrp.CFrame = CFrame.new(hrp.Position) * rot
		end
	end

	local function rawPress()
		if not server then return end
		local st = Workspace:GetServerTimeNow()
		pcall(function()
			server:FireServer({ Type = "Combat", Action = "Block", Func = "Activated" }, st, st)
		end)
	end

	local function rawRelease()
		if not server then return end
		pcall(function()
			server:FireServer({ Type = "Combat", Action = "Block", Func = "Deactivated" })
		end)
	end

	local function pressNow()
		local c = character()
		if holding then
			if not c or c:GetAttribute("Blocking") == true then
				return true
			end
			holding = false
		end
		if Block and Block.Block then
			pcall(Block.Block)
			holding = c ~= nil and c:GetAttribute("Blocking") == true
		else
			rawPress()
			holding = true
		end
		if holding then
			stats.press += 1
		end
		return holding
	end

	local function releaseNow()
		local c = character()
		if not holding and not (c and c:GetAttribute("Blocking") == true) then
			return
		end
		holding = false
		if Block and Block.Unblock then
			pcall(Block.Unblock)
		else
			rawRelease()
		end
	end

	combatApi.release = function()
		repressToken += 1
		parryQueue = {}
		activeParry = nil
		pendingDodge = nil
		releaseNow()
		releaseFacing()
	end

	local function qualify(char)
		if typeof(char) ~= "Instance" or char == character() then
			return false
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return false
		end
		if flatDistance(char) > RANGE then
			return false
		end
		local myHum = character() and character():FindFirstChildOfClass("Humanoid")
		if myHum and myHum.Health <= 0 then
			return false
		end
		return true
	end

	local function netLatency()
		local ok, value = pcall(function()
			return localPlayer:GetNetworkPing()
		end)
		if ok and typeof(value) == "number" and value > 0 then
			return math.min(value, 0.12)
		end
		return 0
	end

	local function scheduleParry(impact, char, tag, heavy)
		if not S.parryOn then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local ahead = impact - now
		if ahead < -0.2 or ahead > 1.6 then
			return
		end
		if now < shieldUntil then
			return
		end
		if not qualify(char) then
			return
		end
		local clock = os.clock()
		local rec = seenParry[char]
		if rec and clock - rec.at < 0.8 and math.abs(rec.impact - impact) <= 0.12 then
			return
		end
		seenParry[char] = { impact = impact, at = clock }
		local pressLead = PRESS_LEAD
		local releaseLead = RELEASE_LEAD
		if S.acting then
			if math.random() >= ACT_RATE then
				log("演戏模式 · 放弃本次防反 (%s)", tag or "M1Windup")
				return
			end
			local latency = netLatency()
			pressLead = ACT_PRESS_BASE + latency
			if ahead < 0.125 + latency + 0.02 then
				log("演戏模式 · 信号过晚放弃普通格挡 (%s)", tag or "M1Windup")
				return
			end
			releaseLead = pressLead + 0.06
		else
			pressLead = PRESS_LEAD + math.min(netLatency() * 0.25, PRESS_LEAD_EXTRA)
		end
		if heavy then
			releaseLead = pressLead + 0.025
		end
		local ev = {
			impact = impact,
			char = char,
			tag = tag or "M1Windup",
			heavy = heavy == true,
			holdAfter = heavy and 0.42 or HOLD_AFTER,
			released = false,
			ok = false,
			lastTry = nil,
			lastPreTry = nil,
			ahead0 = ahead,
			pressLead = pressLead,
			releaseLead = releaseLead,
		}
		table.insert(parryQueue, ev)
		table.sort(parryQueue, function(a, b)
			return a.impact < b.impact
		end)
		while #parryQueue > 6 do
			table.remove(parryQueue)
		end
		log("%s 命中点 %.3fs 后 · 加入防反队列", tag or "M1Windup", ahead)
	end

	local function holdWindow(seconds, char)
		if not S.parryOn then
			return
		end
		parryQueue = {}
		activeParry = nil
		local now = Workspace:GetServerTimeNow()
		if now + seconds > shieldUntil then
			shieldUntil = now + seconds
		end
		snapFace(char)
		releaseNow()
		pressNow()
		repressToken += 1
		local token = repressToken
		task.spawn(function()
			local deadline = os.clock() + seconds
			while os.clock() < deadline do
				if repressToken ~= token or not S.parryOn then
					return
				end
				local c = character()
				if c and c:GetAttribute("Blocking") ~= true then
					pressNow()
				end
				snapFace(char)
				task.wait(0.03)
			end
			if repressToken == token then
				releaseNow()
				releaseFacing()
			end
		end)
	end

	local function styleOf(char)
		if not AnimUtils then
			return nil
		end
		local ok, key = pcall(function()
			if AnimUtils.GetCombatStyleForCharacter then
				return AnimUtils.GetCombatStyleForCharacter(char)
			end
			local plr = Players:GetPlayerFromCharacter(char)
			if not plr then
				return nil
			end
			return AnimUtils.GetPlayerCombatStyle(plr)
		end)
		if ok and typeof(key) == "string" and key ~= "" then
			return string.lower(key)
		end
		return nil
	end

	local function configKeyOf(char, key)
		local base = key or styleOf(char)
		if not base then
			return nil
		end
		if AwakenedUtils and AwakenedUtils.ConfigKey then
			local ok, cfg = pcall(AwakenedUtils.ConfigKey, char, base)
			if ok and typeof(cfg) == "string" and cfg ~= "" then
				return cfg
			end
		end
		return base
	end

	local function m2ClipDelayOf(char, variantOverride)
		local key = configKeyOf(char)
		if Config and key then
			local ok, value = pcall(function()
				local variant = variantOverride
				if typeof(variant) ~= "string" or variant == "" then
					variant = char:GetAttribute("M2VariantId")
				end
				local raw = Config.GetStyleM2HitboxDelay(key, char:GetAttribute("HakariM2DoubleWindow") == true, variant)
				if typeof(raw) ~= "number" or raw <= 0 or raw > 4 then
					return nil
				end
				local extra = Config.Shared and Config.Shared.HitboxWindupExtra
				if typeof(extra) ~= "number" then
					extra = 0.012
				end
				return raw + extra
			end)
			if ok and typeof(value) == "number" and value > 0.05 and value < 4 then
				return value
			end
		end
		return nil
	end

	local function m2RawDelayOf(char, variantOverride)
		local key = configKeyOf(char)
		if Config and key then
			local ok, value = pcall(function()
				local variant = variantOverride
				if typeof(variant) ~= "string" or variant == "" then
					variant = char:GetAttribute("M2VariantId")
				end
				local raw = Config.GetStyleM2HitboxDelay(key, char:GetAttribute("HakariM2DoubleWindow") == true, variant)
				if typeof(raw) ~= "number" or raw <= 0 or raw > 4 then
					return nil
				end
				local speed = 1
				if CombatUtils and CombatUtils.GetCharacterAttackSpeedMultiplier then
					local mul = CombatUtils.GetCharacterAttackSpeedMultiplier(char)
					if typeof(mul) == "number" and mul > 0 then
						speed = mul
					end
				end
				if Config.CapStyleM2HeightSpeed then
					local okCap, capped = pcall(Config.CapStyleM2HeightSpeed, key, speed)
					if okCap and typeof(capped) == "number" and capped > 0 then
						speed = capped
					end
				end
				if Config.GetStyleNumber then
					local okNum, swing = pcall(Config.GetStyleNumber, key, "M2SwingSpeed", 1)
					if okNum and typeof(swing) == "number" and swing > 0 then
						speed = speed * swing
					end
				end
				if Config.GetScaledHitboxDelay then
					local okScale, scaled = pcall(Config.GetScaledHitboxDelay, raw, speed)
					if okScale and typeof(scaled) == "number" and scaled > 0 and scaled < 4 then
						return scaled
					end
				elseif speed > 0.05 then
					return raw / speed
				end
				return raw
			end)
			if ok and typeof(value) == "number" and value > 0 and value < 4 then
				return value
			end
		end
		return nil
	end

	local function m2DelayOf(char, variantOverride, oneWayOnly)
		local delay = m2RawDelayOf(char, variantOverride)
		local lag = netLatency()
		if oneWayOnly then
			lag *= 0.5
		end
		if delay then
			delay = delay - lag
			if delay < 0.08 then
				delay = 0.08
			end
			return delay
		end
		return math.max(0.12, 0.42 - lag)
	end

	local function m2AnimImpactOf(char, track, oneWayOnly)
		local now = Workspace:GetServerTimeNow()
		local clipDelay = m2ClipDelayOf(char)
		if clipDelay then
			local okTp, tp = pcall(function()
				return track.TimePosition
			end)
			local okSp, sp = pcall(function()
				return track.Speed
			end)
			if okTp and okSp and typeof(tp) == "number" and typeof(sp) == "number" and sp > 0.05 then
				local remain = (clipDelay - tp) / sp
				if remain > 0.03 and remain < 1.5 then
					local lag = netLatency()
					if oneWayOnly then
						lag *= 0.5
					end
					return now + math.max(0.03, remain - lag)
				end
			end
		end
		return now + m2DelayOf(char, nil, oneWayOnly)
	end

	local function m1DelayOf(char, combo)
		local key = configKeyOf(char)
		if Config and Config.GetScaledStyleM1HitboxDelay and key then
			local ok, value = pcall(function()
				local speed = 1
				if CombatUtils and CombatUtils.GetCharacterAttackSpeedMultiplier then
					local mul = CombatUtils.GetCharacterAttackSpeedMultiplier(char)
					if typeof(mul) == "number" and mul > 0 then
						speed = mul
					end
				end
				return Config.GetScaledStyleM1HitboxDelay(key, combo, speed)
			end)
			if ok and typeof(value) == "number" and value > 0.04 and value < 2 then
				return value
			end
		end
		return Config and Config.M1 and Config.M1.DefaultHitboxDelay or 0.32
	end

	local function aimDodge(char)
		local c = character()
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local t = char and char:FindFirstChild("HumanoidRootPart")
		if not (hrp and t) then
			return
		end
		local d = t.Position - hrp.Position
		d = Vector3.new(d.X, 0, d.Z)
		if d.Magnitude < 0.05 then
			return
		end
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + d.Unit)
	end

	local function dodgeNow()
		if Evasive and Evasive.Evasive then
			local ok = pcall(Evasive.Evasive)
			if ok then
				local started = true
				if Evasive.IsDashActive then
					local okCheck, active = pcall(Evasive.IsDashActive)
					if okCheck and active ~= true then
						started = false
					end
				end
				if started then
					return true
				end
				return false
			end
		end
		if not server then
			return false
		end
		return pcall(function()
			server:FireServer({ Type = "Combat", Action = "Evasive", Func = "Evasive" })
		end)
	end

	local function scheduleDodge(impact, char, tag)
		if not S.dodgeOn then
			return
		end
		if not qualify(char) then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local ahead = impact - now
		if ahead < -0.15 or ahead > 2.2 then
			return
		end
		if Evasive and Evasive.IsDashActive then
			local okActive, active = pcall(Evasive.IsDashActive)
			if okActive and active == true then
				return
			end
		end
		if os.clock() < dodgeReadyAt then
			return
		end
		local c = character()
		if c then
			if c:GetAttribute("CounterLocked") == true or c:GetAttribute("SpecTimeSlowed") == true or c:GetAttribute("Ragdoll") == true then
				return
			end
			local rem = c:GetAttribute("EvasiveCooldownRemaining")
			if c:GetAttribute("IFRAMECD") == true and typeof(rem) ~= "number" then
				return
			end
			if typeof(rem) == "number" and rem > ahead + 0.03 then
				return
			end
		end
		local triggerAt = impact - DODGE_LEAD
		if triggerAt < now then
			triggerAt = now
		end
		if pendingDodge then
			if pendingDodge.char == char and math.abs(pendingDodge.impact - impact) <= 0.22 then
				return
			end
			if pendingDodge.triggerAt <= now then
				return
			end
		end
		dodgeToken += 1
		pendingDodge = {
			triggerAt = triggerAt,
			impact = impact,
			ahead0 = ahead,
			tag = tag or "M2",
			token = dodgeToken,
			char = char,
			lastTry = nil,
		}
	end

	local function onHeavyThreat(char, tag, variant)
		local now = Workspace:GetServerTimeNow()
		if S.parryOn then
			scheduleParry(now + m2DelayOf(char, variant, true), char, "M2:" .. (tag or "M2"), true)
		end
		if S.dodgeOn then
			scheduleDodge(now + m2DelayOf(char, variant, false), char, tag or "M2")
		end
	end

	local function hasParryFor(impact)
		for _, p in ipairs(parryQueue) do
			if math.abs(p.impact - impact) <= 0.18 then
				return true
			end
		end
		return false
	end

	RunService.Heartbeat:Connect(function()
		local nowServer = Workspace:GetServerTimeNow()
		while #parryQueue > 0 do
			local first = parryQueue[1]
			local firstHold = first.holdAfter or HOLD_AFTER
			local finished = nowServer >= first.impact + firstHold
			local preempt = false
			if #parryQueue >= 2 and nowServer >= first.impact then
				local second = parryQueue[2]
				local secondPrep = second.impact - (second.releaseLead or RELEASE_LEAD)
				if nowServer >= secondPrep and secondPrep <= first.impact + firstHold then
					preempt = true
				end
			end
			if finished or preempt then
				table.remove(parryQueue, 1)
			else
				break
			end
		end
		if #parryQueue == 0 then
			if activeParry then
				activeParry = nil
				releaseNow()
				releaseFacing()
			end
		elseif S.parryOn then
			local p = parryQueue[1]
			if activeParry ~= p then
				activeParry = p
				p.released = false
				p.ok = false
				p.lastTry = nil
				p.lastPreTry = nil
				if holding or (character() and character():GetAttribute("Blocking") == true) then
					releaseNow()
				end
				snapFace(p.char)
			end
			local ahead = p.impact - nowServer
			local releaseLead = p.releaseLead or RELEASE_LEAD
			local pressLead = p.pressLead or PRESS_LEAD
			if p.heavy and not p.ok and ahead > pressLead + 0.035 then
				local c = character()
				if not holding or not c or c:GetAttribute("Blocking") ~= true then
					if p.lastPreTry == nil or os.clock() - p.lastPreTry >= 0.03 then
						p.lastPreTry = os.clock()
						snapFace(p.char)
						pressNow()
					end
				end
			end
			if (p.heavy or ahead <= releaseLead + 0.06) and ahead >= -0.06 then
				snapFace(p.char)
			end
			if not p.released and ahead <= releaseLead then
				p.released = true
				if holding then
					releaseNow()
				end
			end
			if p.released and not p.ok and ahead <= pressLead and ahead >= -0.06 then
				if p.lastTry == nil or os.clock() - p.lastTry >= PRESS_RETRY then
					p.lastTry = os.clock()
					snapFace(p.char)
					if pressNow() then
						p.ok = true
						log("%s 防反按下 (提前 %.3fs)", p.tag, math.max(ahead, 0))
					end
				end
			end
			if p.ok then
				local c = character()
				if ahead > -0.02 and (not c or c:GetAttribute("Blocking") ~= true) then
					p.ok = false
					holding = false
				end
			end
		elseif activeParry then
			activeParry = nil
			releaseNow()
			releaseFacing()
		end
		if pendingDodge then
			local d = pendingDodge
			if not S.dodgeOn then
				pendingDodge = nil
			elseif nowServer > d.impact + 0.08 then
				pendingDodge = nil
			elseif nowServer >= d.triggerAt then
				if d.lastTry == nil or os.clock() - d.lastTry >= 0.022 then
					d.lastTry = os.clock()
					releaseNow()
					releaseFacing()
					aimDodge(d.char)
					if dodgeNow() then
						pendingDodge = nil
						dodgeReadyAt = os.clock() + 0.22
						parryQueue = {}
						activeParry = nil
						log("%s 重击闪避 (提前 %.2fs)", d.tag, math.max(d.ahead0, 0))
					elseif hasParryFor(d.impact) then
						pendingDodge = nil
					end
				end
			end
		end
	end)

	local function resolveByName(name)
		if typeof(name) ~= "string" then
			return nil
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character and plr.Character.Name == name then
				return plr.Character
			end
		end
		for _, model in ipairs(Workspace:GetChildren()) do
			if model:IsA("Model") and model.Name == name and model:FindFirstChildOfClass("Humanoid") then
				return model
			end
		end
		return nil
	end

	local function isMine(name)
		local c = character()
		return c ~= nil and name == c.Name
	end

	local handled = {}

	handled["M1Windup"] = function(char, animId, startAt, endAt, hitDelay, speed)
		stats.windup += 1
		if not S.parryOn then
			return
		end
		if not qualify(char) then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local impact
		if typeof(endAt) == "number" and endAt - now > -0.12 and endAt - now < 1.2 then
			impact = endAt - EARLY
		elseif typeof(startAt) == "number" and typeof(hitDelay) == "number" then
			local sp = (typeof(speed) == "number" and speed > 0.05) and speed or 1
			impact = startAt + hitDelay / sp
		else
			return
		end
		scheduleParry(impact, char, "M1Windup")
	end

	handled["StyleCritWindup"] = function(charName, p2, p3, p4)
		if not S.dodgeOn and not S.parryOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		onHeavyThreat(char, "StyleCritWindup")
	end

	handled["WingChunCounterStartup"] = function(charName)
		if not S.dodgeOn and not S.parryOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		onHeavyThreat(char, "WingChunCounterStartup")
	end

	handled["CapoeiraM2WindStart"] = function(charName)
		if not S.dodgeOn and not S.parryOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		onHeavyThreat(char, "CapoeiraM2WindStart")
	end

	handled["StyleM2Shuffle"] = function(charName, p2, p3)
		if not S.dodgeOn and not S.parryOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		local variant = (typeof(p3) == "string" and p3 ~= "") and p3 or nil
		onHeavyThreat(char, "StyleM2Shuffle", variant)
	end

	handled["StyleCounterStance"] = function(charName, duration)
		if not S.parryOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		local span = (typeof(duration) == "number" and duration > 0 and duration < 2) and duration or 0.4
		holdWindow(span, char)
		log("StyleCounterStance %s %.2fs", tostring(charName), span)
	end

	handled["M1PerfectBlocked"] = function(a, b, c2, x, y, z)
		if isMine(a) or isMine(b) then
			stats.perfect += 1
			log("M1PerfectBlocked 确认 #%d", stats.perfect)
		end
	end

	handled["M1Blocked"] = function(a, b)
		if isMine(a) or isMine(b) then
			stats.blocked += 1
			log("M1Blocked 确认 #%d", stats.blocked)
		end
	end

	handled["M2PerfectBlocked"] = function(a, b, c2, x, y, z)
		if isMine(a) or isMine(b) then
			stats.perfect += 1
			log("M2PerfectBlocked 确认 #%d", stats.perfect)
		end
	end

	handled["M2Blocked"] = function(a, b)
		if isMine(a) or isMine(b) then
			stats.blocked += 1
			log("M2Blocked 确认 #%d", stats.blocked)
		end
	end

	broadcastURE.OnClientEvent:Connect(function(name, ...)
		if typeof(name) ~= "string" then
			return
		end
		local fn = handled[name]
		if fn then
			local ok, err = pcall(fn, ...)
			if not ok then
				log("处理 %s 出错: %s", name, tostring(err))
			end
		end
	end)

	local watchedChar = nil

	local function watchOwn(char)
		if not char or watchedChar == char then
			return
		end
		watchedChar = char
		char:GetAttributeChangedSignal("PerfectBlocking"):Connect(function()
			if char:GetAttribute("PerfectBlocking") == true then
				stats.perfect += 1
				log("本机 PerfectBlocking=true #%d", stats.perfect)
			end
		end)
		char:GetAttributeChangedSignal("Parried"):Connect(function()
			if char:GetAttribute("Parried") == true then
				log("本机 Parried=true")
			end
		end)
		char:GetAttributeChangedSignal("GuardBroken"):Connect(function()
			if char:GetAttribute("GuardBroken") == true then
				log("本机 GuardBroken=true")
			end
		end)
		char:GetAttributeChangedSignal("Blocking"):Connect(function()
			if char:GetAttribute("Blocking") == true then
				log("本机 Blocking=true")
			end
		end)
	end

	watchOwn(character())
	localPlayer.CharacterAdded:Connect(function(char)
		savedRotation = nil
		holding = false
		parryQueue = {}
		activeParry = nil
		pendingDodge = nil
		task.wait(0.5)
		watchOwn(char)
	end)

	local watchedOther = setmetatable({}, { __mode = "k" })
	local otherAttrs = { "CombatAttacking", "Blocking", "PerfectBlocking", "GuardBroken", "Stunned", "Downed", "Parried", "M2", "PendingM2", "CritBusyUntil", "M2CooldownEndsAt" }

	local function onOtherM2(char, attr)
		if not S.dodgeOn and not S.parryOn then
			return
		end
		if not qualify(char) then
			return
		end
		onHeavyThreat(char, "attr:" .. attr)
	end

	local function watchOther(char)
		if watchedOther[char] or char == character() then
			return
		end
		watchedOther[char] = true
		for _, attr in ipairs(otherAttrs) do
			char:GetAttributeChangedSignal(attr):Connect(function()
				local v = char:GetAttribute(attr)
				if v == true or (typeof(v) == "number" and attr == "M2CooldownEndsAt") then
					if attr == "M2CooldownEndsAt" then
						local nowS = Workspace:GetServerTimeNow()
						if typeof(v) ~= "number" or v <= nowS or v > nowS + 12 then
							return
						end
					end
					if attr == "M2" or attr == "PendingM2" or attr == "M2CooldownEndsAt" then
						log("他人状态 %s.%s=%s", char.Name, attr, tostring(v))
						onOtherM2(char, attr)
					else
						log("他人状态 %s.%s=true", char.Name, attr)
					end
				end
			end)
		end
	end

	local watchedAnim = setmetatable({}, { __mode = "k" })

	local m1AnimCombos = { ["1stm1"] = 1, ["2ndm1"] = 2, ["3rdm1"] = 3, ["4thm1"] = 4 }

	local function animSlot(track)
		local anim = track.Animation
		if not anim then
			return nil
		end
		local own = string.lower(tostring(anim.Name or track.Name or ""))
		if own == "m2" or own == "momentumm2" or own == "m2right" then
			return "M2"
		end
		if own == "attacker" or own == "dirtyattacker" then
			return "GRAB"
		end
		local combo = m1AnimCombos[own]
		if combo then
			return "M1", combo
		end
		if own == "m2success" or own == "m2miss" or own == "m2victim" or own == "m2ehit" then
			return nil
		end
		local node = anim.Parent
		for _ = 1, 4 do
			if not node then
				break
			end
			if node.Name == "M2" then
				return "M2"
			end
			if node.Name == "Attacker" or node.Name == "DirtyAttacker" then
				return "GRAB"
			end
			node = node.Parent
		end
		return nil
	end

	local function watchAnim(char)
		if watchedAnim[char] or char == character() then
			return
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end
		watchedAnim[char] = true
		local function onTrack(track)
			if not S.dodgeOn and not S.parryOn then
				return
			end
			local slot, combo = animSlot(track)
			if not slot then
				return
			end
			if not qualify(char) then
				return
			end
			local now = Workspace:GetServerTimeNow()
			if slot == "M2" then
				if S.parryOn then
					scheduleParry(m2AnimImpactOf(char, track, true), char, "M2:anim", true)
				end
				if S.dodgeOn then
					scheduleDodge(m2AnimImpactOf(char, track, false), char, "anim:M2")
				end
			elseif slot == "GRAB" then
				if S.dodgeOn then
					scheduleDodge(now + 0.28, char, "anim:GRAB")
				end
			elseif slot == "M1" then
				if S.parryOn then
					local remain = m1DelayOf(char, combo) - EARLY - netLatency() * 0.5
					local okTp, tp = pcall(function()
						return track.TimePosition
					end)
					local okSp, sp = pcall(function()
						return track.Speed
					end)
					if okTp and okSp and typeof(tp) == "number" and typeof(sp) == "number" and sp > 0.05 and tp > 0 then
						remain -= tp / sp
					end
					if remain < 0.03 then
						remain = 0.03
					end
					scheduleParry(now + remain, char, "anim:M1")
				end
			end
		end
		animator.AnimationPlayed:Connect(onTrack)
		pcall(function()
			for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
				if track.TimePosition <= 0.08 then
					onTrack(track)
				end
			end
		end)
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer then
			plr.CharacterAdded:Connect(function(c)
				task.defer(function()
					watchOther(c)
					watchAnim(c)
				end)
			end)
		end
	end
	Players.PlayerAdded:Connect(function(plr)
		if plr ~= localPlayer then
			plr.CharacterAdded:Connect(function(c)
				task.defer(function()
					watchOther(c)
					watchAnim(c)
				end)
			end)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.3)
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= localPlayer and plr.Character then
					watchOther(plr.Character)
					watchAnim(plr.Character)
				end
			end
			for _, obj in ipairs(Workspace:GetChildren()) do
				if obj:IsA("Model") and obj ~= character() and obj:FindFirstChildOfClass("Humanoid") then
					watchOther(obj)
					watchAnim(obj)
				end
			end
			watchOwn(character())
		end
	end)

	print("[Aurora公会] 战斗模块已就绪")
end

task.spawn(function()
	local ok, err = pcall(initCombat)
	if not ok then
		warn("[Aurora公会] 战斗模块初始化失败: " .. tostring(err))
	end
end)

print("[Aurora公会] 已加载")
