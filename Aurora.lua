local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = workspace
local localPlayer = Players.LocalPlayer

local function loadWindUI()
	local urls = {
		"https://gh-proxy.com/https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
		"https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
		"https://raw.githubusercontent.com/Footagesus/WindUI/main/main.lua",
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

local function notify(text)
	pcall(function()
		WindUI:Notify({ Title = "Aurora公会", Content = tostring(text), Duration = 3 })
	end)
end

local BG_URL = "https://raw.githubusercontent.com/WasKKal/-/main/Aurora_BG.jpg?v=1"

local Window = WindUI:CreateWindow({
	Title = "Aurora公会",
	Folder = "Aurora公会",
	Theme = "Dark",
	NewElements = true,
	OpenButton = { Enabled = true },
	Topbar = { Height = 52, ButtonsType = "Mac" },
	Background = BG_URL,
	BackgroundImageTransparency = 0,
})

local tab = Window:Tab({ Title = "主功能", Icon = "shield" })

tab:Paragraph({ Title = "Aurora公会", Desc = "反僵直 · 自动防反 · 重击自动闪避" })

tab:Toggle({
	Title = "反僵直",
	Desc = "清除 Stunned / CantAnything / GuardBroken 并解除 PlatformStand",
	Value = false,
	Callback = function(state)
		S.noStun = state
	end,
})

tab:Toggle({
	Title = "自动防反",
	Desc = "GaKuran 服务端信号预判格挡（12 studs 内）",
	Value = false,
	Callback = function(state)
		S.parryOn = state
		if not state then
			pcall(function() combatApi.release() end)
		end
		notify(state and "自动防反 已开启" or "自动防反 已关闭")
	end,
})

tab:Toggle({
	Title = "重击自动闪避",
	Desc = "检测 M2 / 抓取信号并提前 Evasive 闪避",
	Value = false,
	Callback = function(state)
		S.dodgeOn = state
		notify(state and "重击自动闪避 已开启" or "重击自动闪避 已关闭")
	end,
})

tab:Toggle({
	Title = "演戏模式",
	Desc = "自动防反概率降为 60%，只做普通格挡不触发完美格挡（重击闪避不受影响）",
	Value = false,
	Callback = function(state)
		S.acting = state
		notify(state and "演戏模式 已开启" or "演戏模式 已关闭")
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

	local RANGE = 12
	local RELEASE_LEAD = 0.16
	local PRESS_LEAD = 0.085
	local EARLY = 0.04
	local DODGE_LEAD = 0.15
	local PRESS_RETRY = 0.028
	local ACT_PRESS_BASE = 0.20
	local ACT_RATE = 0.6

	local parryReadyAt = 0
	local shieldUntil = 0
	local holding = false
	local repressToken = 0
	local pendingParry = nil
	local pendingDodge = nil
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
		pendingParry = nil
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

	local function scheduleParry(impact, char, tag)
		if not S.parryOn then
			return
		end
		if os.clock() < parryReadyAt then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local ahead = impact - now
		if ahead < -0.15 or ahead > 1.5 then
			return
		end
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
		end
		pendingParry = {
			impact = impact,
			char = char,
			tag = tag or "M1Windup",
			released = false,
			ok = false,
			lastTry = nil,
			ahead0 = ahead,
			pressLead = pressLead,
			releaseLead = releaseLead,
		}
		log("%s 命中点 %.3fs 后 · 按键", tag or "M1Windup", ahead)
	end

	local function holdWindow(seconds, char)
		if not S.parryOn then
			return
		end
		pendingParry = nil
		local now = Workspace:GetServerTimeNow()
		if now + seconds > shieldUntil then
			shieldUntil = now + seconds
		end
		snapFace(char)
		releaseNow()
		pressNow()
		repressToken += 1
		local token = repressToken
		task.delay(seconds, function()
			if repressToken ~= token then
				return
			end
			releaseNow()
			releaseFacing()
		end)
	end

	local function styleOf(char)
		if not AnimUtils then
			return nil
		end
		local ok, key = pcall(function()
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

	local function m2DelayOf(char)
		local key = styleOf(char)
		if Config and key then
			local ok, value = pcall(function()
				local raw = Config.GetStyleM2HitboxDelay(key, char:GetAttribute("HakariM2DoubleWindow") == true, char:GetAttribute("M2VariantId"))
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
				local delay = raw
				if Config.GetScaledHitboxDelay then
					local okScale, scaled = pcall(Config.GetScaledHitboxDelay, raw, speed)
					if okScale and typeof(scaled) == "number" and scaled > 0 and scaled < 4 then
						delay = scaled
					end
				elseif speed > 0.05 then
					delay = raw / speed
				end
				delay = delay - netLatency()
				if delay < 0.08 then
					delay = 0.08
				end
				return delay
			end)
			if ok and typeof(value) == "number" and value > 0 and value < 4 then
				return value
			end
		end
		return 0.42
	end

	local function dodgeNow()
		if Evasive and Evasive.Evasive then
			local ok = pcall(Evasive.Evasive)
			if ok then
				local started = true
				if Evasive.IsDashActive then
					local okCheck, active = pcall(Evasive.IsDashActive)
					if okCheck and active == false then
						started = false
					end
				end
				if started then
					return true
				end
			end
		end
		if not server then
			return false
		end
		return pcall(function()
			server:FireServer({ Type = "Combat", Action = "Evasive", Func = "Evasive" })
		end)
	end

	local dodgeToken = 0
	local dodgeAt = 0

	local function scheduleDodge(impact, char, tag)
		if not S.dodgeOn then
			return
		end
		if os.clock() < dodgeAt then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local ahead = impact - now
		if ahead < -0.15 or ahead > 2.2 then
			return
		end
		dodgeAt = os.clock() + 0.35
		dodgeToken += 1
		local triggerAt = impact - DODGE_LEAD
		if triggerAt < now then
			triggerAt = now
		end
		pendingDodge = {
			triggerAt = triggerAt,
			ahead0 = ahead,
			tag = tag or "M2",
			token = dodgeToken,
		}
	end

	RunService.Heartbeat:Connect(function()
		local nowServer = Workspace:GetServerTimeNow()
		if pendingDodge then
			local d = pendingDodge
			if not S.dodgeOn then
				pendingDodge = nil
			elseif nowServer >= d.triggerAt then
				pendingDodge = nil
				pendingParry = nil
				releaseNow()
				if dodgeNow() then
					log("%s 重击闪避 (提前 %.2fs)", d.tag, math.max(d.ahead0, 0))
				end
			end
		end
		if pendingParry then
			local p = pendingParry
			if not S.parryOn then
				pendingParry = nil
			else
				local ahead = p.impact - nowServer
				local releaseLead = p.releaseLead or RELEASE_LEAD
				local pressLead = p.pressLead or PRESS_LEAD
				if not p.released and ahead <= releaseLead then
					p.released = true
					if holding then
						releaseNow()
					end
				end
				if p.released and not p.ok and ahead <= pressLead and ahead >= -0.015 then
					if p.lastTry == nil or os.clock() - p.lastTry >= PRESS_RETRY then
						p.lastTry = os.clock()
						snapFace(p.char)
						if pressNow() then
							p.ok = true
						end
					end
				end
				if ahead <= -0.04 then
					if p.ok then
						releaseNow()
					end
					pendingParry = nil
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
		if not S.dodgeOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		scheduleDodge(Workspace:GetServerTimeNow() + m2DelayOf(char), char, "StyleCritWindup")
	end

	handled["WingChunCounterStartup"] = function(charName)
		if not S.dodgeOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		scheduleDodge(Workspace:GetServerTimeNow() + m2DelayOf(char), char, "WingChunCounterStartup")
	end

	handled["CapoeiraM2WindStart"] = function(charName)
		if not S.dodgeOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		scheduleDodge(Workspace:GetServerTimeNow() + m2DelayOf(char), char, "CapoeiraM2WindStart")
	end

	handled["StyleM2Shuffle"] = function(charName)
		if not S.dodgeOn then return end
		local char = resolveByName(charName)
		if not qualify(char) then
			return
		end
		scheduleDodge(Workspace:GetServerTimeNow() + m2DelayOf(char), char, "StyleM2Shuffle")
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
				parryReadyAt = os.clock() + 0.3
				stats.perfect += 1
				log("本机 PerfectBlocking=true #%d", stats.perfect)
			end
		end)
		char:GetAttributeChangedSignal("Parried"):Connect(function()
			if char:GetAttribute("Parried") == true then
				parryReadyAt = os.clock() + 0.3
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
		parryReadyAt = 0
		task.wait(0.5)
		watchOwn(char)
	end)

	local watchedOther = setmetatable({}, { __mode = "k" })
	local otherAttrs = { "CombatAttacking", "Blocking", "PerfectBlocking", "GuardBroken", "Stunned", "Downed", "Parried", "M2", "PendingM2", "CritBusyUntil", "M2CooldownEndsAt" }

	local function onOtherM2(char, attr)
		if not S.dodgeOn then
			return
		end
		if not qualify(char) then
			return
		end
		scheduleDodge(Workspace:GetServerTimeNow() + m2DelayOf(char), char, "attr:" .. attr)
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

	local function animSlot(track)
		local anim = track.Animation
		if not anim then
			return nil
		end
		local own = string.lower(tostring(anim.Name or track.Name or ""))
		if own == "m2" or own == "m2success" or own == "momentumm2" or own == "m2right" then
			return "M2"
		end
		if own == "attacker" or own == "dirtyattacker" then
			return "GRAB"
		end
		local node = anim.Parent
		for _ = 1, 4 do
			if not node then
				break
			end
			if node.Name == "M2" or node.Name == "M2Success" then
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
			if not S.dodgeOn then
				return
			end
			local slot = animSlot(track)
			if not slot then
				return
			end
			if not qualify(char) then
				return
			end
			if slot == "M2" then
				scheduleDodge(Workspace:GetServerTimeNow() + m2DelayOf(char), char, "anim:M2")
			elseif slot == "GRAB" then
				scheduleDodge(Workspace:GetServerTimeNow() + 0.28, char, "anim:GRAB")
			end
		end
		animator.AnimationPlayed:Connect(onTrack)
		pcall(function()
			for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
				onTrack(track)
			end
		end)
	end

	task.spawn(function()
		while true do
			task.wait(1)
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