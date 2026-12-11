-- Divinity Hub + Dragonstorm Core Unificado (Roblox Luau)
-- Paleta: Obsidiana Divina + Oro Real + Cian Tormenta + Auto Marines

if _G.DS_CORE then pcall(_G.DS_CORE.destroy) end

local Players          = game:GetService("Players")
local RunSvc           = game:GetService("RunService")
local Tween            = game:GetService("TweenService")
local RS               = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Stats            = game:GetService("Stats")
local HttpSvc          = game:GetService("HttpService")
local CoreGui          = game:GetService("CoreGui")
local plr              = Players.LocalPlayer

-- ==========================================
-- REPO BASE (mismo repo que usa main.lua)
-- ==========================================
local BASE     = "https://raw.githubusercontent.com/divinelytus-sys/DRAGONSTORM/refs/heads/main/"
local MAIN_URL = BASE .. "main.lua"

local PHASES = {
	core_missing       = { pct = 0,   label = "Cargando core" },
	need_level700      = { pct = 3,   label = "Necesitas nivel 700" },
	travel2            = { pct = 4,   label = "Viajando al Second Sea" },
	comprar_breath     = { pct = 5,   label = "Dragon Breath (Sabi)" },
	fase1              = { pct = 8,   label = "Maestría Dragon Breath 400" },
	need_level1500     = { pct = 12,  label = "Necesitas nivel 1500" },
	travel3            = { pct = 13,  label = "Viajando al Third Sea" },
	fase_huesos        = { pct = 16,  label = "Bones / Fire Essence" },
	comprar_talon      = { pct = 20,  label = "Dragon Talon (Uzoth)" },
	fase2              = { pct = 24,  label = "Maestría Dragon Talon 500" },
	fase_scales        = { pct = 28,  label = "Dragon Scales" },
	fase3              = { pct = 35,  label = "Dojo belts" },
	claim              = { pct = 36,  label = "Reclamando cinturón" },
	manual_belt        = { pct = 38,  label = "Cinturón manual (Orange/Blue)" },
	dojo_check         = { pct = 40,  label = "Revisando Dojo" },
	dojo_wait          = { pct = 40,  label = "Dojo en cooldown" },
	fase_dragon_hunter = { pct = 48,  label = "Blaze Embers" },
	fase_magnet        = { pct = 55,  label = "Volcanic Magnet" },
	aprender_tether    = { pct = 62,  label = "Dragon Tether" },
	tether_manual      = { pct = 62,  label = "Dragon Tether (manual)" },
	fase_prehistoric   = { pct = 78,  label = "Prehistoric (evento)" },
	fase_dragonstorm   = { pct = 92,  label = "Craft Dragonstorm" },
	craft_manual       = { pct = 92,  label = "Craft manual" },
	done               = { pct = 100, label = "¡Dragonstorm listo!" },
}

local SEA_NAMES = {
	[2753915549]      = "1st Sea",
	[85211729168715]  = "1st Sea",
	[4442272183]      = "2nd Sea",
	[79091703265657]  = "2nd Sea",
	[7449423635]      = "3rd Sea",
	[100117331123089] = "3rd Sea",
}

local DS = { loading = false, loaded = false }

-- ==========================================
-- PALETA DE COLORES (DIVINITY THEME v2)
-- ==========================================
local Theme = {
	BgMain          = Color3.fromRGB(9, 11, 19),
	BgMainTop       = Color3.fromRGB(17, 22, 38),
	BgMainBot       = Color3.fromRGB(8, 10, 17),
	BgCard          = Color3.fromRGB(15, 19, 32),
	BgCardAlt       = Color3.fromRGB(21, 27, 45),
	BgHeaderGrad1   = Color3.fromRGB(28, 34, 58),
	BgHeaderGrad2   = Color3.fromRGB(12, 15, 26),
	Gold            = Color3.fromRGB(250, 188, 32),
	GoldSoft        = Color3.fromRGB(254, 230, 110),
	GoldBorder      = Color3.fromRGB(196, 142, 38),
	StormCyan       = Color3.fromRGB(56, 189, 248),
	StormCyanSoft   = Color3.fromRGB(125, 211, 252),
	StormBlue       = Color3.fromRGB(79, 92, 235),
	RoyalViolet     = Color3.fromRGB(192, 132, 252),
	RoyalVioletSoft = Color3.fromRGB(216, 180, 254),
	Emerald         = Color3.fromRGB(52, 211, 153),
	EmeraldBg       = Color3.fromRGB(11, 41, 35),
	EmeraldBorder   = Color3.fromRGB(16, 185, 129),
	Crimson         = Color3.fromRGB(251, 113, 133),
	CrimsonBg       = Color3.fromRGB(48, 17, 29),
	CrimsonBorder   = Color3.fromRGB(219, 39, 119),
	TextPrimary     = Color3.fromRGB(248, 250, 252),
	TextSecondary   = Color3.fromRGB(203, 213, 225),
	TextMuted       = Color3.fromRGB(140, 156, 182),
	BorderNeutral   = Color3.fromRGB(45, 56, 84),
}

-- ==========================================
-- 1. DRAGONSTORM CORE UNIFICADO (_G.DS_CORE)
-- ==========================================
local Core = {}
local noclipOn, stunOn, autoTeamOn = false, false, true
local conns = {}
local DEFAULT_SPEED = 220
_G.DS_SPEED = _G.DS_SPEED or DEFAULT_SPEED

Core.STUN_NAMES = { "Stun", "Stunned" }

-- ───────── Auto Marines ─────────
local teamBusy, teamLast = false, 0

function Core.isMarines()
	if plr.Team and string.lower(plr.Team.Name) == "marines" then return true end
	if plr.TeamColor and string.find(string.lower(plr.TeamColor.Name), "blue") then return true end
	return false
end

function Core.selectMarines(force)
	if not force and Core.isMarines() then return true end
	if teamBusy or os.clock() - teamLast < 3 then return false end
	teamBusy, teamLast = true, os.clock()
	local ok = false
	pcall(function()
		local remotes = RS:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF and commF:IsA("RemoteFunction") then
			commF:InvokeServer("SetTeam", "Marines")
			ok = true
		end
	end)
	teamLast = os.clock()
	teamBusy = false
	return ok
end

function Core.autoTeam(on)
	autoTeamOn = on and true or false
	_G.DS_AUTOTEAM = autoTeamOn
	if autoTeamOn then
		task.spawn(function() Core.selectMarines(false) end)
	end
end

conns.characterAdded = plr.CharacterAdded:Connect(function()
	if autoTeamOn then
		task.wait(1)
		Core.selectMarines(false)
	end
end)

-- ───────── Noclip ─────────
local cache, cacheChar, cacheT = {}, nil, 0
local function parts(char)
	if char ~= cacheChar or os.clock() - cacheT > 2 then
		cache = {}
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then cache[#cache + 1] = p end
		end
		cacheChar, cacheT = char, os.clock()
	end
	return cache
end

conns.noclip = RunSvc.Stepped:Connect(function()
	if not noclipOn then return end
	local char = plr.Character
	if not char then return end
	for _, p in ipairs(parts(char)) do
		if p.CanCollide then p.CanCollide = false end
	end
end)

-- ───────── Anti Stun ─────────
local function clearValue(v)
	if v:IsA("BoolValue") then
		if v.Value then v.Value = false end
	elseif v:IsA("NumberValue") or v:IsA("IntValue") then
		if v.Value ~= 0 then v.Value = 0 end
	end
end

local lastStunCheck = 0
conns.stun = RunSvc.Heartbeat:Connect(function()
	if not stunOn or os.clock() - lastStunCheck < 0.1 then return end
	lastStunCheck = os.clock()
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	for _, name in ipairs(Core.STUN_NAMES) do
		local v = char:FindFirstChild(name)
		if v then clearValue(v) end
	end
	if hum.PlatformStand then hum.PlatformStand = false end
	local st = hum:GetState()
	if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
		hum:ChangeState(Enum.HumanoidStateType.Running)
	end
end)

-- ───────── Hover ─────────
local holding, hoverPart, hoverPos, hoverH = false, nil, nil, 8

conns.hover = RunSvc.Heartbeat:Connect(function()
	if not holding then return end
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local base
	if hoverPos then
		base = hoverPos
	elseif hoverPart and hoverPart.Parent then
		base = hoverPart.Position
	end
	if base then
		local pos = base + Vector3.new(0, hoverH, 0)
		local look = root.CFrame.LookVector
		look = Vector3.new(look.X, 0, look.Z)
		if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
		root.CFrame = CFrame.lookAt(pos, pos + look)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end)

function Core.noclip(on) noclipOn = on and true or false end
function Core.antiStun(on) stunOn = on and true or false end

function Core.enable()
	if autoTeamOn then Core.selectMarines(false) end
	Core.noclip(true)
	Core.antiStun(true)
	Core.autoBuso(true)
end

function Core.disable()
	Core.noclip(false)
	Core.antiStun(false)
	Core.autoBuso(false)
	holding, hoverPart, hoverPos = false, nil, nil
	if Core.clearAnchor then Core.clearAnchor() end
end

function Core.hover(part, height)
	if typeof(part) == "Vector3" then
		hoverPart, hoverPos = nil, part
	elseif typeof(part) == "CFrame" then
		hoverPart, hoverPos = nil, part.Position
	else
		hoverPart, hoverPos = part, nil
	end
	hoverH = height or 8
	holding = true
end

function Core.unhover()
	holding, hoverPart, hoverPos = false, nil, nil
end

function Core.flyTo(pos, speed, shouldStop)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end

	local dest = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
	local dist = (root.Position - dest.Position).Magnitude
	if dist < 1 then return true end

	local prev = noclipOn
	noclipOn = true
	holding, hoverPart = false, nil

	local bv = Instance.new("BodyVelocity")
	bv.Velocity = Vector3.zero
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Parent = root

	local spd = tonumber(speed) or tonumber(_G.DS_SPEED) or DEFAULT_SPEED
	local tw = Tween:Create(root, TweenInfo.new(dist / math.max(spd, 1), Enum.EasingStyle.Linear), { CFrame = dest })
	local done = false
	tw.Completed:Connect(function() done = true end)
	tw:Play()

	while not done do
		if not root.Parent or (shouldStop and shouldStop()) then
			tw:Cancel()
			break
		end
		task.wait(0.1)
	end

	bv:Destroy()
	noclipOn = prev
	return done
end

-- ───────── Golpes (hitbox expandida) ─────────
Core.REACH = 55
Core.ATTACK_SPEED = 1.5
Core.BASE_DELAY = 0.3
local lastHit = 0
local net = {}
task.spawn(function()
	pcall(function()
		local Net = RS:WaitForChild("Modules", 10):WaitForChild("Net", 10)
		net.attack = Net:WaitForChild("RE/RegisterAttack", 10)
		net.hit    = Net:FindFirstChild("RE/RegisterHit") or Net:WaitForChild("RE/RegisterHit", 10)
	end)
	if not (net.attack and net.hit) then
		pcall(function()
			local Net = require(RS.Modules.Net)
			net.attack = net.attack or RS.Modules.Net:FindFirstChild("RE/RegisterAttack")
			net.hit    = net.hit or Net:RemoteEvent("RegisterHit", true)
		end)
	end
end)

local HITPARTS = { "UpperTorso", "Head", "LowerTorso", "RightUpperArm", "LeftUpperArm" }
local function collectHits(root)
	local enemies = workspace:FindFirstChild("Enemies")
	if not enemies then return nil end
	local list = {}
	for _, e in ipairs(enemies:GetChildren()) do
		local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and (r.Position - root.Position).Magnitude <= Core.REACH then
			for _, n in ipairs(HITPARTS) do
				local p = e:FindFirstChild(n)
				if p then list[#list + 1] = { e, p } break end
			end
		end
	end
	return #list > 0 and list or nil
end

local combat = nil
local function getController()
	if not combat then
		pcall(function()
			local old = require(plr:WaitForChild("PlayerScripts"):WaitForChild("CombatFramework"))
			local getups = (getgenv and getgenv().getupvalues) or (debug and debug.getupvalues)
			if type(getups) == "function" then
				local ups = getups(old)
				combat = ups and ups[2]
			end
		end)
	end
	return combat and combat.activeController
end

function Core.punch()
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end

	if net.attack and net.hit then
		local stun = char:FindFirstChild("Stun")
		if stun and stun.Value ~= 0 then return true end
		if os.clock() - lastHit < Core.BASE_DELAY / Core.ATTACK_SPEED then return true end
		local list = collectHits(root)
		if not list then return true end
		lastHit = os.clock()
		local ok = pcall(function()
			net.attack:FireServer(0)
			local first = table.remove(list, 1)
			net.hit:FireServer(first[2], list)
		end)
		if ok then return true end
	end

	local c = getController()
	if not c then return false end
	return (pcall(function()
		c.hitboxMagnitude = Core.REACH
		c.timeToNextAttack = 0
		c.attacking = false
		c.increment = 3
		c.blocking = false
		c.timeToNextBlock = 0
		if c.attack then c:attack() end
	end))
end

function Core.hitPart(part)
	if not part then return false end
	if net.attack and net.hit then
		local ok = pcall(function()
			net.attack:FireServer(0)
			net.hit:FireServer(part, {})
		end)
		if ok then return true end
	end
	return false
end

-- ───────── Bring & Anchor ─────────
local ignored = setmetatable({}, { __mode = "k" })
local brought = setmetatable({}, { __mode = "k" })

local function owns(part)
	local ok, r = pcall(function() return isnetworkowner(part) end)
	if ok and r ~= nil then return r end
	return part.ReceiveAge == 0
end

local function noCollide(mob)
	for _, p in ipairs(mob:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
	end
end
Core.noCollide = noCollide

local ncStamp = setmetatable({}, { __mode = "k" })
local function noCollideOnce(mob)
	local t = ncStamp[mob]
	if t and os.clock() - t < 3 then return end
	ncStamp[mob] = os.clock()
	noCollide(mob)
end

local pinned, center, centerFor = {}, nil, nil
local simSet = false

function Core.bring(target, count, range)
	count = math.min(count or 4, 5)
	range = math.min(range or 150, 150)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local enemies = workspace:FindFirstChild("Enemies")
	local tr = target and target:FindFirstChild("HumanoidRootPart")
	if not (root and enemies and tr) then return end
	if (root.Position - tr.Position).Magnitude > 60 then return end

	if not simSet then
		simSet = true
		pcall(function() sethiddenproperty(plr, "SimulationRadius", 5000) end)
	end

	noCollideOnce(target)
	if centerFor ~= target then
		centerFor, center, pinned = target, tr.CFrame, {}
		ignored = setmetatable({}, { __mode = "k" })
	end
	pinned[target] = Vector3.zero
	local n = 0
	for _, e in ipairs(enemies:GetChildren()) do
		if n >= count then break end
		if e ~= target and (e.Name == target.Name or (Core.isChocMob and Core.isChocMob(e.Name) and Core.isChocMob(target.Name))) and not ignored[e] then
			local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
			if h and r and h.Health > 0 and (r.Position - tr.Position).Magnitude <= range and owns(r) then
				local b = brought[e]
				if not b then
					brought[e] = { t = os.clock(), hp = h.Health }
					noCollideOnce(e)
				elseif os.clock() - b.t > 2.5 then
					if h.Health >= b.hp then ignored[e] = true else b.t, b.hp = os.clock(), h.Health end
				end
				if not pinned[e] then
					pinned[e] = Vector3.new(math.random(-20, 20) / 10, math.random(0, 10) / 10, math.random(-20, 20) / 10)
				end
				n = n + 1
			end
		end
	end
end

conns.pin = RunSvc.Heartbeat:Connect(function()
	if not holding or not center then return end
	for e, off in pairs(pinned) do
		local h, r = e.Parent and e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 then
			r.CFrame = center * CFrame.new(off)
			r.AssemblyLinearVelocity = Vector3.zero
			r.AssemblyAngularVelocity = Vector3.zero
			if h.WalkSpeed ~= 0 then h.WalkSpeed = 0 end
		else
			pinned[e] = nil
		end
	end
end)

local anchorPos = nil
local function releasePinned()
	for e in pairs(pinned) do
		local h = e.Parent and e:FindFirstChildOfClass("Humanoid")
		if h and h.WalkSpeed == 0 then h.WalkSpeed = 16 end
	end
	pinned = {}
end

function Core.clearAnchor()
	releasePinned()
	anchorPos, center, centerFor = nil, nil, nil
	hoverPos, hoverPart, holding = nil, nil, false
end

function Core.anchor(pos, height)
	local p = typeof(pos) == "Vector3" and pos
		or (typeof(pos) == "CFrame" and pos.Position)
		or (pos and pos.Position)
	if not p then return nil end
	if not anchorPos or (p - anchorPos).Magnitude > 0.5 then
		releasePinned()
		anchorPos, center, centerFor = p, CFrame.new(p), "anchor"
	end
	hoverPart, hoverPos, hoverH = nil, p, height or hoverH or 20
	holding = true
	return p
end

function Core.pull(count, range, filter)
	local p = anchorPos
	if not p then return 0 end
	local enemies = workspace:FindFirstChild("Enemies")
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (enemies and root) then return 0 end
	if not simSet then
		simSet = true
		pcall(function() sethiddenproperty(plr, "SimulationRadius", 5000) end)
	end
	holding = true
	local n = 0
	for _, e in ipairs(enemies:GetChildren()) do
		if n >= (count or 50) then break end
		local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
		if h and r and h.Health > 0 and (r.Position - p).Magnitude <= (range or 900) then
			if (not filter or filter(e)) and (pinned[e] or owns(r)) then
				if not pinned[e] then
					noCollide(e)
					pinned[e] = Vector3.new(math.random(-18, 18) / 10, math.random(0, 8) / 10, math.random(-18, 18) / 10)
				end
				n = n + 1
			end
		end
	end
	return n
end

-- ───────── Buso Haki ─────────
local busoOn, busoBusy, busoLast, alive = false, false, 0, true

local function busoActive(char)
	if char:FindFirstChild("HasBuso") then return true end
	for _, c in ipairs(char:GetChildren()) do
		if string.match(c.Name, "_BusoLayer1") then return true end
	end
	return false
end

function Core.buso()
	if busoBusy or os.clock() - busoLast < 2 then return end
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or busoActive(char) then return end
	busoBusy, busoLast = true, os.clock()
	task.spawn(function()
		pcall(function() RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("Buso") end)
		busoLast = os.clock()
		busoBusy = false
	end)
end

function Core.autoBuso(on) busoOn = on and true or false end

task.spawn(function()
	while alive do
		if busoOn then Core.buso() end
		if autoTeamOn and not Core.isMarines() then Core.selectMarines(false) end
		task.wait(1.5)
	end
end)

-- ───────── Isla de Chocolate (Quest 1 y Quest 2) ─────────
Core.CHOCOLATE = {
	["Cocoa Warrior"]         = true,
	["Chocolate Bar Battler"] = true,
	["Sweet Thief"]           = true,
	["Candy Rebel"]           = true,
}
Core.CHOCOLATE_ORDER = {
	"Cocoa Warrior",
	"Chocolate Bar Battler",
	"Sweet Thief",
	"Candy Rebel",
}
local THIRD_SEA = { [7449423635] = true, [100117331123089] = true }
local EXCLUDED  = { BartiloQuest = true, Trainees = true, MarineQuest = true, CitizenQuest = true }

local function cleanName(n) return (tostring(n):gsub(" %p?Lv%.? %d+%p?", "")) end
Core.cleanName = cleanName
function Core.isChocMob(name) return Core.CHOCOLATE[cleanName(name)] == true end

local function addUniquePos(list, pos, minDist)
	for _, p in ipairs(list) do
		if (p - pos).Magnitude < (minDist or 40) then return end
	end
	list[#list + 1] = pos
end

local spawnCache = {}
function Core.findSpawns(mob)
	local cached = spawnCache[mob]
	if cached and (#cached.list > 0 or os.clock() - cached.t < 30) then return cached.list end
	local list = {}
	local origin = workspace:FindFirstChild("_WorldOrigin")
	local spawns = origin and origin:FindFirstChild("EnemySpawns")
	if spawns then
		for _, p in ipairs(spawns:GetChildren()) do
			if p:IsA("BasePart") and cleanName(p.Name) == mob then addUniquePos(list, p.Position, 40) end
		end
	end
	if getnilinstances then
		for _, p in ipairs(getnilinstances()) do
			if p:IsA("BasePart") and cleanName(p.Name) == mob then addUniquePos(list, p.Position, 40) end
		end
	end
	spawnCache[mob] = { list = list, t = os.clock() }
	return list
end

local function findSpawn(mob)
	local list = Core.findSpawns(mob)
	return list[1]
end

function Core.chocolateSpawns()
	local list = {}
	for _, mob in ipairs(Core.CHOCOLATE_ORDER) do
		for _, p in ipairs(Core.findSpawns(mob)) do addUniquePos(list, p, 40) end
	end
	return list
end

function Core.levelMob(only)
	local okL, level = pcall(function() return plr:WaitForChild("Data", 10):WaitForChild("Level", 10).Value end)
	if not okL then return end
	local okQ, Quests = pcall(function() return require(RS:WaitForChild("Quests")) end)
	if not okQ then return end
	local cands = {}
	for qname, group in pairs(Quests) do
		if not EXCLUDED[qname] then
			for _, q in pairs(group) do
				if type(q) == "table" and q.LevelReq and q.LevelReq <= level and q.Task then
					for mob, count in pairs(q.Task) do
						if count > 1 and (not only or only[mob]) then
							cands[#cands + 1] = { mob = mob, req = q.LevelReq }
						end
					end
				end
			end
		end
	end
	table.sort(cands, function(a, b) return a.req > b.req end)
	for _, c in ipairs(cands) do
		local pos = findSpawn(c.mob)
		if pos then return c.mob, pos end
	end
end

local chocCache, chocT = nil, -10
function Core.chocolate()
	if not THIRD_SEA[game.PlaceId] then return end
	if os.clock() - chocT > 30 then
		chocT = os.clock()
		local mob, pos = Core.levelMob(Core.CHOCOLATE)
		local spawns = mob and Core.chocolateSpawns() or nil
		chocCache = mob and { mob, pos, spawns } or false
	end
	if chocCache then return chocCache[1], chocCache[2], chocCache[3] end
end

-- ───────── Inventario / Datos / Dojo / Remotos / Barco ─────────
function Core.thirdSea() return THIRD_SEA[game.PlaceId] == true end
function Core.placeId() return game.PlaceId end

local ItemRS, ItemCfg
task.spawn(function()
	pcall(function()
		ItemRS  = require(RS:WaitForChild("ItemReplicationService", 20))
		ItemCfg = require(RS:WaitForChild("ItemConfig", 20))
	end)
end)

local invCache, invT = {}, -10
local function scanInventory()
	local out = {}
	if ItemRS and ItemCfg then
		local ok = pcall(function()
			local keys = ItemRS.KEYS
			for _, it in ipairs(ItemRS:GetItems(keys.QUANTITY)) do
				if it.Value and it.Value > 0 then
					local ok2, def = pcall(function() return ItemCfg.match(it.ItemId):unwrap() end)
					if ok2 and def and def.Display then
						local name = def.Display.Name or (def.Index and def.Index.StorageKey)
						if name then out[name] = (out[name] or 0) + it.Value end
					end
				end
			end
		end)
		if ok and next(out) then return out end
	end
	local ok, inv = pcall(function()
		return RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("getInventory")
	end)
	if ok and type(inv) == "table" then
		for _, it in ipairs(inv) do
			if type(it) == "table" and it.Name then
				local n = tonumber(it.Count or it.Amount or it.Quantity) or 1
				out[it.Name] = (out[it.Name] or 0) + n
			end
		end
	end
	return out
end

function Core.inventory(force)
	if force or os.clock() - invT > 1.5 then
		invT = os.clock()
		invCache = scanInventory()
	end
	return invCache or {}
end

function Core.itemCount(name)
	local inv, low = Core.inventory(), tostring(name):lower()
	if inv[name] then return inv[name] end
	for k, v in pairs(inv) do
		if tostring(k):lower() == low then return v end
	end
	return 0
end

function Core.hasItem(name, n) return Core.itemCount(name) >= (n or 1) end

function Core.findItem(pattern)
	local low = tostring(pattern):lower()
	for k, v in pairs(Core.inventory()) do
		if v > 0 and tostring(k):lower():find(low, 1, true) then return k, v end
	end
end

local function dataValue(key)
	local d = plr:FindFirstChild("Data")
	if not d then return nil end
	local v = d:FindFirstChild(key)
	if not v then return nil end
	return tonumber(v.Value) or v.Value
end
Core.dataValue = dataValue
function Core.beli() return tonumber(dataValue("Beli")) or tonumber(dataValue("Money")) or 0 end
function Core.frags() return tonumber(dataValue("Fragments")) or tonumber(dataValue("Fragment")) or 0 end
function Core.level() return tonumber(dataValue("Level")) or 0 end

local BELT_ORDER = { "White", "Yellow", "Orange", "Green", "Blue", "Purple", "Red", "Black" }
local BELT_PREV = {
	White = nil, Yellow = "White", Orange = "Yellow", Green = "Orange",
	Blue = "Green", Purple = "Blue", Red = "Purple", Black = "Red",
}
Core.BELT_ORDER = BELT_ORDER
Core.BELT_PREV  = BELT_PREV

function Core.beltRank(name)
	for i, n in ipairs(BELT_ORDER) do if n == name then return i end end
	return 0
end

function Core.belt()
	local inv = Core.inventory()
	for i = #BELT_ORDER, 1, -1 do
		local color = BELT_ORDER[i]
		for k, v in pairs(inv) do
			local low = tostring(k):lower()
			if v > 0 and low:find("belt", 1, true) and low:find(color:lower(), 1, true) then
				return color
			end
		end
	end
end

local questCacheT, questCacheV = -10, nil
function Core.dojoQuest(force)
	if not force and questCacheV and os.clock() - questCacheT < 2 then return questCacheV end
	local res = Core.dojo("RequestQuest")
	questCacheT = os.clock()
	local q = type(res) == "table" and res.Quest or nil
	if q then
		local target = tostring(q.BeltName)
		questCacheV = {
			target   = target,
			progress = tonumber(q.Progress) or 0,
			goal     = tonumber(q.Goal) or 0,
			owned    = BELT_PREV[target],
		}
	else
		questCacheV = { target = nil, owned = _G.DS_BELT_OWNED, raw = res }
	end
	return questCacheV
end

function Core.claimDojo()
	local res = Core.dojo("RequestQuest")
	local q = type(res) == "table" and res.Quest or nil
	if not q then return false end
	if (tonumber(q.Progress) or 0) >= (tonumber(q.Goal) or 1) then
		Core.dojo("ClaimQuest")
		_G.DS_BELT_OWNED = tostring(q.BeltName)
		questCacheT, questCacheV = -10, nil
		return true
	end
	return false
end

function Core.ownedBelt()
	local q = Core.dojoQuest()
	if _G.DS_BELT_OWNED then return _G.DS_BELT_OWNED end
	if q and q.owned then return q.owned end
	return Core.belt()
end

function Core.hasBlackBelt() return Core.ownedBelt() == "Black" end

function Core.hasTether()
	if _G.DS_TETHER then return true end
	local d = plr:FindFirstChild("Data")
	if d then
		for _, k in ipairs({ "DragonTether", "Tether", "HasTether" }) do
			local v = d:FindFirstChild(k)
			if v and (v.Value == true or v.Value == 1) then return true end
		end
	end
	return Core.findItem("tether") ~= nil
end

function Core.npc(name)
	local folders = { workspace:FindFirstChild("NPCs"), RS:FindFirstChild("NPCs") }
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	local best, bestD
	for _, folder in ipairs(folders) do
		if folder then
			for _, m in ipairs(folder:GetChildren()) do
				if m.Name == name then
					local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
					if hrp then
						local d = root and (root.Position - hrp.Position).Magnitude or 0
						if not bestD or d < bestD then best, bestD = m, d end
					end
				end
			end
		end
	end
	if not best then
		pcall(function()
			local mgr = require(RS:WaitForChild("NPCManager", 10))
			local list = mgr.getNPCsByName(name)
			local e = list and list[1]
			best = e and e._modelState and e._modelState._instance
		end)
	end
	return best
end

function Core.goNPC(name, dist, stopFn)
	local m = Core.npc(name)
	if not m then return nil end
	local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not (hrp and root) then return m end
	dist = dist or 6
	if (root.Position - hrp.Position).Magnitude > dist then
		Core.flyTo(hrp.CFrame * CFrame.new(0, 3, dist * 0.5), 180, stopFn)
	end
	return m
end

function Core.net(name)
	local ok, n = pcall(function()
		return RS:WaitForChild("Modules", 10):WaitForChild("Net", 10):WaitForChild(name, 10)
	end)
	return ok and n or nil
end

function Core.craft(item, count)
	local rf = Core.net("RF/Craft")
	if not rf then return false, "sin RF/Craft" end
	local ok, res = pcall(function() return rf:InvokeServer("Craft", item, count or 1, {}) end)
	return ok, res
end

function Core.dojo(cmd)
	local rf = Core.net("RF/InteractDragonQuest")
	if not rf then return nil end
	local ok, res = pcall(function() return rf:InvokeServer({ NPC = "Dojo Trainer", Command = cmd }) end)
	return ok and res or nil
end

function Core.wizard(cmd, extra)
	local rf = Core.net("RF/InteractDragonQuest")
	if not rf then return nil end
	local args = { NPC = "Dragon Wizard", Command = cmd }
	if type(extra) == "table" then for k, v in pairs(extra) do args[k] = v end end
	local ok, res = pcall(function() return rf:InvokeServer(args) end)
	return ok and res or nil
end

function Core.dragonHunter(context)
	local rf = Core.net("RF/DragonHunter")
	if not rf then return nil end
	local ok, res = pcall(function() return rf:InvokeServer({ Context = context }) end)
	return ok and res or nil
end

function Core.prompt(prox)
	if not prox then return false end
	local ok = pcall(function() fireproximityprompt(prox, 1) end)
	if not ok and fireproximityprompt then pcall(function() fireproximityprompt(prox) end) end
	return ok
end

function Core.waitFor(fn, secs)
	local t0 = os.clock()
	while os.clock() - t0 < (secs or 5) do
		local ok, r = pcall(fn)
		if ok and r then return r end
		task.wait(0.2)
	end
end

Core.PORT = CFrame.new(-16204.0810546875, 9.0863618850708, 479.2259521484375)

function Core.boat()
	local boats = workspace:FindFirstChild("Boats")
	if not boats then return nil end
	for _, b in ipairs(boats:GetChildren()) do
		local owner = b:FindFirstChild("Owner")
		local hum = b:FindFirstChild("Humanoid")
		if owner and tostring(owner.Value) == plr.Name and (not hum or hum.Value > 0) then return b end
	end
end

function Core.noclipModel(model)
	if not model then return end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
	end
end

function Core.buyBoat(kind)
	local ok = pcall(function()
		RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("BuyBoat", kind or "PirateBrigade")
	end)
	return ok
end

function Core.sitBoat(boat)
	boat = boat or Core.boat()
	if not boat then return false end
	local seat = boat:FindFirstChild("VehicleSeat") or boat:FindFirstChildWhichIsA("VehicleSeat", true)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (seat and hum) then return false end
	if hum.Sit then return true end
	Core.unhover()
	Core.flyTo(seat.CFrame * CFrame.new(0, 2, 0), 180)
	return Core.waitFor(function() return hum.Sit end, 8) ~= nil
end

function Core.prepareBoat(stopFn)
	local boat = Core.boat()
	if not boat then
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - Core.PORT.Position).Magnitude > 12 then
			Core.flyTo(Core.PORT, 180, stopFn)
			return nil
		end
		Core.buyBoat()
		boat = Core.waitFor(function() return Core.boat() end, 12)
		if not boat then return nil end
	end
	if not Core.sitBoat(boat) then return nil end
	return boat
end

function Core.sailForward(boat, speed, maxSecs, shouldStop)
	boat = boat or Core.boat()
	local seat = boat and boat:FindFirstChild("VehicleSeat")
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if not (seat and hum) then return false end
	Core.noclipModel(boat)
	speed = speed or 220
	local t0 = os.clock()
	while seat.Parent and not shouldStop() do
		if os.clock() - t0 > (maxSecs or 300) then break end
		if hum.SeatPart ~= seat then break end
		local dt = task.wait(0.1) or 0.1
		seat.CFrame = seat.CFrame * CFrame.new(0, 0, speed * dt)
		seat.AssemblyLinearVelocity = Vector3.zero
		seat.AssemblyAngularVelocity = Vector3.zero
	end
	return shouldStop()
end

function Core.moveBoatTo(boat, dest, speed, stopFn, tol)
	boat = boat or Core.boat()
	local seat = boat and boat:FindFirstChild("VehicleSeat")
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if not (seat and hum) then return false end
	Core.noclipModel(boat)
	speed, tol = speed or 300, tol or 40
	while seat.Parent and (seat.Position - dest).Magnitude > tol do
		if stopFn and stopFn() then return false end
		if hum.SeatPart ~= seat then return false end
		local dt = task.wait(0.1) or 0.1
		local dir = (dest - seat.Position)
		if dir.Magnitude < 1 then break end
		seat.CFrame = seat.CFrame + dir.Unit * (speed * dt)
		seat.AssemblyLinearVelocity = Vector3.zero
		seat.AssemblyAngularVelocity = Vector3.zero
	end
	return (seat.Position - dest).Magnitude <= tol
end

local function hudVisible(name)
	local ok, gui = pcall(function() return plr.PlayerGui:WaitForChild("Main", 5) end)
	local th = ok and gui and gui:FindFirstChild("TopHUDList")
	local t = th and th:FindFirstChild(name)
	return (t and t.Visible) or false
end
function Core.raidActive() return hudVisible("PrehistoricRaidTimer") or hudVisible("RaidTimer") end
function Core.prehistoricSpawned()
	local map = workspace:FindFirstChild("Map")
	return map and map:FindFirstChild("PrehistoricIsland") ~= nil
end

function Core.destroy()
	for _, c in pairs(conns) do
		if c and c.Disconnect then c:Disconnect() end
	end
	noclipOn, stunOn, holding, busoOn, autoTeamOn, alive = false, false, false, false, false, false
	_G.DS_CORE = nil
end

_G.DS_CORE = Core

-- ==========================================
-- 2. DIVINITY HUB (UI LIMPIA Y CONECTADA)
-- ==========================================
if CoreGui:FindFirstChild("DivinityHubGUI") then
	CoreGui.DivinityHubGUI:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "DivinityHubGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

local State = {
	Running         = false,
	Stage           = "Standby",
	Action          = "Presiona AUTO: ON para iniciar",
	Status          = "Core unificado listo",
	ProgressPercent = 0,
	TweenSpeed      = DEFAULT_SPEED,
	AntiAFK         = true,
	AutoMarines     = true,
}

local function FormatNumber(n)
	local formatted = tostring(math.floor(tonumber(n) or 0))
	local k
	while true do
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return formatted
end

local function ToolMastery(name)
	for _, c in ipairs({ plr.Character, plr:FindFirstChild("Backpack") }) do
		local t = c and c:FindFirstChild(name)
		local lv = t and t:FindFirstChild("Level")
		if lv then return tonumber(lv.Value) or 0 end
	end
	return 0
end

local function CountAny(names)
	local best = 0
	for _, n in ipairs(names) do
		local v = Core.itemCount(n)
		if v > best then best = v end
	end
	return best
end

local function GetRealTimeStats()
	local level, beli, fragments = Core.level(), Core.beli(), Core.frags()
	local masteryList = {}
	for _, container in ipairs({ plr.Character, plr:FindFirstChild("Backpack") }) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") then
					local lvlVal = tool:FindFirstChild("Level")
					if lvlVal and (lvlVal:IsA("IntValue") or lvlVal:IsA("NumberValue")) then
						masteryList[#masteryList + 1] = string.format("%s: %d", tool.Name, lvlVal.Value)
					end
				end
			end
		end
	end
	return level, beli, fragments, (#masteryList > 0 and table.concat(masteryList, "  |  ") or "Sin herramientas con maestría")
end

-- Píldora superior
local TopPill = Instance.new("Frame")
TopPill.Size = UDim2.new(0, 340, 0, 30)
TopPill.Position = UDim2.new(0.5, -170, 0, 8)
TopPill.BackgroundColor3 = Theme.BgCard
TopPill.BorderSizePixel = 0
TopPill.Parent = ScreenGui
Instance.new("UICorner", TopPill).CornerRadius = UDim.new(1, 0)

local PillGrad = Instance.new("UIGradient", TopPill)
PillGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.BgHeaderGrad1),
	ColorSequenceKeypoint.new(1, Theme.BgHeaderGrad2),
})

local PillStroke = Instance.new("UIStroke", TopPill)
PillStroke.Color = Theme.GoldBorder
PillStroke.Thickness = 1.1

local PillDot = Instance.new("Frame")
PillDot.Size = UDim2.new(0, 8, 0, 8)
PillDot.Position = UDim2.new(0, 12, 0.5, -4)
PillDot.BackgroundColor3 = Theme.Crimson
PillDot.BorderSizePixel = 0
PillDot.Parent = TopPill
Instance.new("UICorner", PillDot).CornerRadius = UDim.new(1, 0)

local PillBrand = Instance.new("TextLabel")
PillBrand.Size = UDim2.new(0, 96, 1, 0)
PillBrand.Position = UDim2.new(0, 25, 0, 0)
PillBrand.BackgroundTransparency = 1
PillBrand.Text = "DIVINITY HUB"
PillBrand.TextColor3 = Theme.GoldSoft
PillBrand.Font = Enum.Font.GothamBlack
PillBrand.TextSize = 10
PillBrand.TextXAlignment = Enum.TextXAlignment.Left
PillBrand.Parent = TopPill

local PillSummary = Instance.new("TextButton")
PillSummary.Size = UDim2.new(1, -162, 1, 0)
PillSummary.Position = UDim2.new(0, 122, 0, 0)
PillSummary.BackgroundTransparency = 1
PillSummary.Text = "IDLE | Standby"
PillSummary.TextColor3 = Theme.TextPrimary
PillSummary.Font = Enum.Font.GothamMedium
PillSummary.TextSize = 10
PillSummary.TextTruncate = Enum.TextTruncate.AtEnd
PillSummary.TextXAlignment = Enum.TextXAlignment.Left
PillSummary.Parent = TopPill

local PillToggleBtn = Instance.new("TextButton")
PillToggleBtn.Size = UDim2.new(0, 26, 0, 20)
PillToggleBtn.Position = UDim2.new(1, -31, 0.5, -10)
PillToggleBtn.BackgroundColor3 = Theme.BgCardAlt
PillToggleBtn.Text = "–"
PillToggleBtn.TextColor3 = Theme.GoldSoft
PillToggleBtn.Font = Enum.Font.GothamBold
PillToggleBtn.TextSize = 13
PillToggleBtn.Parent = TopPill
Instance.new("UICorner", PillToggleBtn).CornerRadius = UDim.new(1, 0)
local PillToggleStroke = Instance.new("UIStroke", PillToggleBtn)
PillToggleStroke.Color = Theme.GoldBorder

-- Ventana principal
local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 560, 0, 336)
MainFrame.Position = UDim2.new(0.5, -280, 0.5, -162)
MainFrame.BackgroundColor3 = Theme.BgMain
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 12)

local MainGrad = Instance.new("UIGradient", MainFrame)
MainGrad.Rotation = 90
MainGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.BgMainTop),
	ColorSequenceKeypoint.new(1, Theme.BgMainBot),
})

local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Color = Theme.GoldBorder
MainStroke.Thickness = 1.35

local function MakeCard(size, pos, strokeColor, bgColor, gradTop, gradBot)
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = bgColor or Theme.BgCard
	f.BorderSizePixel = 0
	f.Parent = MainFrame
	Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
	if gradTop and gradBot then
		local g = Instance.new("UIGradient", f)
		g.Rotation = 90
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, gradTop),
			ColorSequenceKeypoint.new(1, gradBot),
		})
	end
	local s = Instance.new("UIStroke", f)
	s.Color = strokeColor or Theme.BorderNeutral
	s.Thickness = 1
	return f, s
end

-- Header
local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(0, 130, 0, 18)
TitleLabel.Position = UDim2.new(0, 11, 0, 8)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "DIVINITY HUB"
TitleLabel.TextColor3 = Theme.Gold
TitleLabel.Font = Enum.Font.GothamBlack
TitleLabel.TextSize = 14
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = MainFrame

local TitleGrad = Instance.new("UIGradient", TitleLabel)
TitleGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.GoldSoft),
	ColorSequenceKeypoint.new(0.6, Theme.Gold),
	ColorSequenceKeypoint.new(1, Theme.GoldBorder),
})

local SubTitleLabel = Instance.new("TextLabel")
SubTitleLabel.Size = UDim2.new(0, 130, 0, 12)
SubTitleLabel.Position = UDim2.new(0, 11, 0, 25)
SubTitleLabel.BackgroundTransparency = 1
SubTitleLabel.Text = "DRAGONSTORM AUTO"
SubTitleLabel.TextColor3 = Theme.StormCyanSoft
SubTitleLabel.Font = Enum.Font.GothamMedium
SubTitleLabel.TextSize = 8
SubTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
SubTitleLabel.Parent = MainFrame

local btnBaseColors = {}
local function MakeBtn(text, size, pos, bg, tc, sc, parent)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bg
	b.Text = text
	b.TextColor3 = tc
	b.Font = Enum.Font.GothamBold
	b.TextSize = 9
	b.AutoButtonColor = false
	b.Parent = parent or MainFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	local s = Instance.new("UIStroke", b)
	s.Color = sc or Theme.BorderNeutral
	s.Thickness = 1
	btnBaseColors[b] = bg
	b.MouseEnter:Connect(function()
		local base = btnBaseColors[b] or b.BackgroundColor3
		Tween:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.12) }):Play()
	end)
	b.MouseLeave:Connect(function()
		local base = btnBaseColors[b] or b.BackgroundColor3
		Tween:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = base }):Play()
	end)
	return b, s
end

local function SetBtnColor(b, bg, tc, s, sc)
	btnBaseColors[b] = bg
	b.BackgroundColor3 = bg
	b.TextColor3 = tc
	if s and sc then s.Color = sc end
end

local StartBtn, StartStroke = MakeBtn("AUTO: OFF",   UDim2.new(0, 66, 0, 22), UDim2.new(0, 144, 0, 11), Theme.CrimsonBg, Theme.Crimson, Theme.CrimsonBorder)
local TeamBtn,  TeamStroke  = MakeBtn("MARINES: ON", UDim2.new(0, 74, 0, 22), UDim2.new(0, 214, 0, 11), Theme.EmeraldBg, Theme.Emerald, Theme.EmeraldBorder)
local SpeedBtn              = MakeBtn("SPD: 220",    UDim2.new(0, 58, 0, 22), UDim2.new(0, 292, 0, 11), Theme.BgCardAlt, Theme.StormCyan, Theme.StormBlue)
local AfkBtn,   AfkStroke   = MakeBtn("AFK: ON",     UDim2.new(0, 52, 0, 22), UDim2.new(0, 354, 0, 11), Theme.EmeraldBg, Theme.Emerald, Theme.EmeraldBorder)
local CopyBtn               = MakeBtn("COPY",        UDim2.new(0, 42, 0, 22), UDim2.new(1, -102, 0, 11), Theme.BgCardAlt, Theme.GoldSoft, Theme.GoldBorder)
local MinBtn                = MakeBtn("–",           UDim2.new(0, 25, 0, 22), UDim2.new(1, -55, 0, 11), Theme.BgCardAlt, Theme.TextPrimary, Theme.BorderNeutral)
local CloseBtn              = MakeBtn("×",           UDim2.new(0, 25, 0, 22), UDim2.new(1, -26, 0, 11), Theme.CrimsonBg, Theme.Crimson, Theme.CrimsonBorder)

-- Barra sesión en vivo
local Strip = MakeCard(UDim2.new(1, -18, 0, 22), UDim2.new(0, 9, 0, 40), Theme.BorderNeutral, Theme.BgCardAlt, Color3.fromRGB(24, 31, 52), Color3.fromRGB(16, 20, 34))
local SessionLabel = Instance.new("TextLabel")
SessionLabel.Size = UDim2.new(1, -12, 1, 0)
SessionLabel.Position = UDim2.new(0, 8, 0, 0)
SessionLabel.BackgroundTransparency = 1
SessionLabel.TextColor3 = Theme.TextSecondary
SessionLabel.Font = Enum.Font.GothamMedium
SessionLabel.TextSize = 9
SessionLabel.TextXAlignment = Enum.TextXAlignment.Left
SessionLabel.Parent = Strip

-- Tarjeta Izquierda: Progreso Dragonstorm & Materiales en Tiempo Real
local MissionCard = MakeCard(UDim2.new(0, 326, 0, 142), UDim2.new(0, 9, 0, 68), Theme.GoldBorder, Theme.BgCard, Color3.fromRGB(21, 26, 44), Color3.fromRGB(13, 17, 29))

local function MakeLine(parent, y, col, bold)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -16, 0, 18)
	l.Position = UDim2.new(0, 8, 0, y)
	l.BackgroundTransparency = 1
	l.TextColor3 = col
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
	l.TextSize = 10
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

local StageLine  = MakeLine(MissionCard, 6,  Theme.GoldSoft, true)
local ActionLine = MakeLine(MissionCard, 24, Theme.StormCyan, false)
local StatusLine = MakeLine(MissionCard, 42, Theme.TextSecondary, false)

local BarBg = Instance.new("Frame")
BarBg.Size = UDim2.new(1, -16, 0, 7)
BarBg.Position = UDim2.new(0, 8, 0, 63)
BarBg.BackgroundColor3 = Theme.BgMain
BarBg.BorderSizePixel = 0
BarBg.Parent = MissionCard
Instance.new("UICorner", BarBg).CornerRadius = UDim.new(1, 0)
local BarBgStroke = Instance.new("UIStroke", BarBg)
BarBgStroke.Color = Theme.BorderNeutral
BarBgStroke.Thickness = 0.8

local BarFill = Instance.new("Frame")
BarFill.Size = UDim2.new(0, 0, 1, 0)
BarFill.BackgroundColor3 = Theme.StormCyan
BarFill.BorderSizePixel = 0
BarFill.Parent = BarBg
Instance.new("UICorner", BarFill).CornerRadius = UDim.new(1, 0)

local BarGrad = Instance.new("UIGradient", BarFill)
BarGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.StormBlue),
	ColorSequenceKeypoint.new(0.55, Theme.StormCyan),
	ColorSequenceKeypoint.new(1, Theme.GoldSoft),
})

local ReqLabel = Instance.new("TextLabel")
ReqLabel.Size = UDim2.new(1, -16, 0, 62)
ReqLabel.Position = UDim2.new(0, 8, 0, 75)
ReqLabel.BackgroundTransparency = 1
ReqLabel.TextColor3 = Theme.TextPrimary
ReqLabel.Font = Enum.Font.GothamMedium
ReqLabel.TextSize = 9
ReqLabel.TextXAlignment = Enum.TextXAlignment.Left
ReqLabel.TextYAlignment = Enum.TextYAlignment.Top
ReqLabel.Parent = MissionCard

-- Tarjeta Derecha: Estado Dojo + Acciones Rápidas
local RightCard = MakeCard(UDim2.new(0, 210, 0, 142), UDim2.new(0, 341, 0, 68), Theme.StormCyan, Theme.BgCard, Color3.fromRGB(18, 26, 44), Color3.fromRGB(12, 16, 28))
local RightTitle = MakeLine(RightCard, 6, Theme.StormCyanSoft, true)
RightTitle.Text = "DOJO & SISTEMA"

local DojoLine = Instance.new("TextLabel")
DojoLine.Size = UDim2.new(1, -14, 0, 66)
DojoLine.Position = UDim2.new(0, 7, 0, 26)
DojoLine.BackgroundTransparency = 1
DojoLine.TextColor3 = Theme.TextSecondary
DojoLine.Font = Enum.Font.Gotham
DojoLine.TextSize = 9
DojoLine.TextXAlignment = Enum.TextXAlignment.Left
DojoLine.TextYAlignment = Enum.TextYAlignment.Top
DojoLine.Parent = RightCard

local RefreshBtn = MakeBtn("REFRESCAR DATOS", UDim2.new(1, -14, 0, 22), UDim2.new(0, 7, 0, 92),  Theme.BgCardAlt, Theme.GoldSoft, Theme.GoldBorder, RightCard)
local PairBtn = MakeBtn("MODO PAREJA", UDim2.new(1, -14, 0, 20), UDim2.new(0, 7, 0, 117), Theme.BgCardAlt, Theme.StormCyan, Theme.StormBlue, RightCard)
PairBtn.TextTruncate = Enum.TextTruncate.AtEnd

-- Stats en tiempo real
local LvlCard  = MakeCard(UDim2.new(0, 176, 0, 46), UDim2.new(0, 9, 0, 216),   Theme.StormCyan,   Theme.BgCard, Color3.fromRGB(16, 25, 42), Color3.fromRGB(12, 16, 28))
local BeliCard = MakeCard(UDim2.new(0, 178, 0, 46), UDim2.new(0, 191, 0, 216), Theme.GoldBorder,  Theme.BgCard, Color3.fromRGB(25, 24, 34), Color3.fromRGB(14, 15, 24))
local FragCard = MakeCard(UDim2.new(0, 176, 0, 46), UDim2.new(0, 375, 0, 216), Theme.RoyalViolet, Theme.BgCard, Color3.fromRGB(22, 19, 40), Color3.fromRGB(13, 14, 26))

local function MakeStat(card, head, col)
	local h = Instance.new("TextLabel")
	h.Size = UDim2.new(1, -10, 0, 12)
	h.Position = UDim2.new(0, 6, 0, 4)
	h.BackgroundTransparency = 1
	h.Text = head
	h.TextColor3 = col
	h.Font = Enum.Font.GothamBold
	h.TextSize = 8
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.Parent = card

	local v = Instance.new("TextLabel")
	v.Size = UDim2.new(1, -10, 0, 22)
	v.Position = UDim2.new(0, 6, 0, 18)
	v.BackgroundTransparency = 1
	v.Text = "0"
	v.TextColor3 = Theme.TextPrimary
	v.Font = Enum.Font.GothamBlack
	v.TextSize = 13
	v.TextXAlignment = Enum.TextXAlignment.Left
	v.Parent = card
	return v
end

local LvlVal  = MakeStat(LvlCard,  "LEVEL (LIVE)",     Theme.StormCyanSoft)
local BeliVal = MakeStat(BeliCard, "BELI (LIVE)",      Theme.GoldSoft)
local FragVal = MakeStat(FragCard, "FRAGMENTS (LIVE)", Theme.RoyalVioletSoft)

-- Maestría en tiempo real
local MastCard = MakeCard(UDim2.new(1, -18, 0, 34), UDim2.new(0, 9, 0, 268), Theme.RoyalViolet, Theme.BgCardAlt, Color3.fromRGB(25, 22, 44), Color3.fromRGB(16, 17, 31))
local MastLabel = Instance.new("TextLabel")
MastLabel.Size = UDim2.new(1, -14, 1, 0)
MastLabel.Position = UDim2.new(0, 7, 0, 0)
MastLabel.BackgroundTransparency = 1
MastLabel.Text = "MASTERY: Cargando..."
MastLabel.TextColor3 = Theme.TextPrimary
MastLabel.Font = Enum.Font.GothamBold
MastLabel.TextSize = 9
MastLabel.TextXAlignment = Enum.TextXAlignment.Left
MastLabel.TextTruncate = Enum.TextTruncate.AtEnd
MastLabel.Parent = MastCard

local FooterLabel = Instance.new("TextLabel")
FooterLabel.Size = UDim2.new(1, -18, 0, 16)
FooterLabel.Position = UDim2.new(0, 9, 0, 310)
FooterLabel.BackgroundTransparency = 1
FooterLabel.Text = "Divinity Hub • Core Unificado • Speed: 220"
FooterLabel.TextColor3 = Theme.TextMuted
FooterLabel.Font = Enum.Font.Gotham
FooterLabel.TextSize = 8
FooterLabel.Parent = MainFrame

-- API pública
local HubAPI = {}
function HubAPI.SetState(tbl)
	if type(tbl) ~= "table" then return end
	for k, v in pairs(tbl) do State[k] = v end
end
_G.DIVINITY_HUB = HubAPI

local Cached = {
	scales = 0, embers = 0, eggs = 0, bones = 0, scrap = 0,
	magnet = false, tether = false, belt = "Ninguno",
	dojoTarget = nil, dojoProg = 0, dojoGoal = 0,
	hasDragonstorm = false,
}

-- ───────── memoria de la quest del Dojo ─────────
-- Lejos del trainer el servidor responde "sin quest". Se guarda la última lectura real
-- (en _G y en un archivo, por si hay teleport / reinicio) y se sigue usando hasta que:
--   * se reclama el cinturón, o
--   * cerca del trainer el servidor dice "sin quest" 3 veces seguidas.
local MEM_FILE = "DS_dojo_mem_" .. plr.Name .. ".json"
local function memLoad()
    if _G.DS_QUEST_MEM ~= nil then return _G.DS_QUEST_MEM or nil end
    local ok, res = pcall(function()
        if type(isfile) == "function" and isfile(MEM_FILE) then
            return HttpSvc:JSONDecode(readfile(MEM_FILE))
        end
    end)
    local m = (ok and type(res) == "table" and res.belt) and res or nil
    _G.DS_QUEST_MEM = m or false
    return m
end
local function memSave(m)
    _G.DS_QUEST_MEM = m or false
    pcall(function()
        if type(writefile) ~= "function" then return end
        if m then
            writefile(MEM_FILE, HttpSvc:JSONEncode(m))
        elseif type(isfile) == "function" and isfile(MEM_FILE) and type(delfile) == "function" then
            delfile(MEM_FILE)
        end
    end)
end

local DOJO_TRAINER_POS = Vector3.new(5868.45, 1207.78, 870.82)
local hubNoneReads = 0
local function hubNearTrainer()
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - DOJO_TRAINER_POS).Magnitude < 60
end

local function UpdateCachedData(force)
	if force then
		pcall(function() Core.inventory(true) end)
		pcall(function() Core.dojoQuest(true) end)
	end
	pcall(function()
		Cached.scales = CountAny({ "Dragon Scale", "Dragon Scales" })
		Cached.embers = CountAny({ "Blaze Ember", "Blaze Embers" })
		Cached.eggs   = CountAny({ "Dragon Egg", "DragonEgg" })
		Cached.bones  = CountAny({ "Dinosaur Bone", "Dino Bone", "DinoBone", "Bone" })
		Cached.scrap  = CountAny({ "Scrap Metal" })
		Cached.magnet = Core.findItem("Volcanic Magnet") ~= nil
		Cached.tether = Core.hasTether()
		Cached.belt   = Core.ownedBelt() or "Ninguno"
		Cached.hasDragonstorm = (plr.Character and (plr.Character:FindFirstChild("Dragonstorm") or plr.Character:FindFirstChild("Dragon Storm")) ~= nil)
			or (plr:FindFirstChild("Backpack") and (plr.Backpack:FindFirstChild("Dragonstorm") or plr.Backpack:FindFirstChild("Dragon Storm")) ~= nil)
			or (Core.findItem("dragonstorm") ~= nil or Core.findItem("dragon storm") ~= nil)
		local dq = Core.dojoQuest()
		local mem = memLoad()
		if mem and Cached.belt and Core.beltRank(Cached.belt) >= Core.beltRank(mem.belt) then
			memSave(nil) mem = nil   -- ya tienes ese cinturón: quest terminada
		end
		Cached.dojoFar = false
		if dq and dq.target then
			Cached.dojoTarget = dq.target
			Cached.dojoProg   = dq.progress or 0
			Cached.dojoGoal   = dq.goal or 0
			hubNoneReads = 0
			if not mem or mem.belt ~= dq.target or mem.progress ~= Cached.dojoProg or mem.goal ~= Cached.dojoGoal then
				memSave({belt = dq.target, goal = Cached.dojoGoal, progress = Cached.dojoProg, t = os.time()})
			end
		elseif mem then
			-- lejos del trainer el servidor no responde: se muestra la quest recordada
			if hubNearTrainer() then
				hubNoneReads = hubNoneReads + 1
				if hubNoneReads >= 3 then memSave(nil) mem = nil end
			end
			if mem then
				Cached.dojoTarget = mem.belt
				Cached.dojoProg   = mem.progress or 0
				Cached.dojoGoal   = mem.goal or 0
				Cached.dojoFar    = not hubNearTrainer()
			else
				Cached.dojoTarget = nil
			end
		else
			Cached.dojoTarget = nil
		end
	end)
end

local function RefreshHUD()
	local pct = math.clamp(tonumber(State.ProgressPercent) or 0, 0, 100)
	local stageTxt  = tostring(State.Stage)
	local actionTxt = tostring(State.Action)
	local statusTxt = tostring(State.Status)

	if Cached.hasDragonstorm and not State.Running then
		pct       = 100
		stageTxt  = "¡Dragonstorm listo!"
		actionTxt = "Ya tienes Dragonstorm en tu cuenta"
		statusTxt = "Arma detectada en inventario/mochila"
	end

	StageLine.Text  = string.format("Paso (%d%%): %s", pct, stageTxt)
	ActionLine.Text = "Acción: " .. actionTxt
	StatusLine.Text = "Estado: " .. statusTxt

	Tween:Create(BarFill, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(pct / 100, 0, 1, 0),
	}):Play()

	local breath = ToolMastery("Dragon Claw")
	local talon  = ToolMastery("Dragon Talon")

	ReqLabel.Text = string.format(
		"Breath: %d/400  |  Talon: %d/500\nScales: %d/10    |  Embers: %d/30\nEggs: %d/2       |  Bones: %d/10  |  Scrap: %d/15\nBelt: %s  |  Magnet: %s  |  Tether: %s",
		breath, talon, Cached.scales, Cached.embers, Cached.eggs, Cached.bones, Cached.scrap,
		Cached.belt, Cached.magnet and "Sí" or "No", Cached.tether and "Sí" or "No"
	)

	local questTxt = "Sin quest / Cooldown"
	if Cached.dojoTarget then
		questTxt = string.format("%s (%d/%d)", Cached.dojoTarget, Cached.dojoProg, Cached.dojoGoal)
		if Cached.dojoFar then
			local k = tonumber(_G.DS_QUEST_KILLS) or 0
			questTxt = questTxt .. " · lejos" .. (k > 0 and string.format(" ~%d est.", math.min(Cached.dojoGoal, Cached.dojoProg + k)) or "")
		end
	end
	local teamName = (plr.Team and plr.Team.Name) or "Sin bando"
	DojoLine.Text = string.format(
		"Mar: %s\nBando: %s\nQuest Dojo: %s\nVelocidad: %d studs/s",
		SEA_NAMES[game.PlaceId] or tostring(game.PlaceId),
		teamName,
		questTxt,
		tonumber(State.TweenSpeed) or DEFAULT_SPEED
	)

	SpeedBtn.Text = string.format("SPD: %d", tonumber(State.TweenSpeed) or DEFAULT_SPEED)

	if State.AutoMarines then
		TeamBtn.Text = "MARINES: ON"
		SetBtnColor(TeamBtn, Theme.EmeraldBg, Theme.Emerald, TeamStroke, Theme.EmeraldBorder)
	else
		TeamBtn.Text = "MARINES: OFF"
		SetBtnColor(TeamBtn, Theme.BgCardAlt, Theme.TextMuted, TeamStroke, Theme.BorderNeutral)
	end

	if State.AntiAFK then
		AfkBtn.Text = "AFK: ON"
		SetBtnColor(AfkBtn, Theme.EmeraldBg, Theme.Emerald, AfkStroke, Theme.EmeraldBorder)
	else
		AfkBtn.Text = "AFK: OFF"
		SetBtnColor(AfkBtn, Theme.BgCardAlt, Theme.TextMuted, AfkStroke, Theme.BorderNeutral)
	end

	if State.Running then
		StartBtn.Text = "AUTO: ON"
		SetBtnColor(StartBtn, Theme.EmeraldBg, Theme.Emerald, StartStroke, Theme.EmeraldBorder)
	else
		StartBtn.Text = "AUTO: OFF"
		SetBtnColor(StartBtn, Theme.CrimsonBg, Theme.Crimson, StartStroke, Theme.CrimsonBorder)
	end

	local lvl, beli, frags, mast = GetRealTimeStats()
	LvlVal.Text  = FormatNumber(lvl)
	BeliVal.Text = "$ " .. FormatNumber(beli)
	FragVal.Text = FormatNumber(frags)
	MastLabel.Text = "MASTERY: " .. mast

	PillSummary.Text = string.format("%s | %s | $%s", State.Running and (pct .. "%") or "IDLE", stageTxt, FormatNumber(beli))
	PillDot.BackgroundColor3 = State.Running and Theme.Emerald or Theme.Crimson
end

local function mirrorMainState()
	local st = _G.DS_STATE
	if not st then return end
	local info = PHASES[st.step]
	State.Stage           = st.label or (info and info.label) or tostring(st.step or State.Stage)
	State.Action          = st.msg or State.Action
	State.Status          = st.status and st.status:gsub("\n", " · ") or State.Status
	State.ProgressPercent = st.progress or (info and info.pct) or State.ProgressPercent
end

task.spawn(function()
	while ScreenGui.Parent do
		if State.AutoMarines and not Core.isMarines() then
			Core.selectMarines(false)
		end

		if _G.DS_MAIN or DS.loading then
			mirrorMainState()
			State.Running = true
		elseif State.Running then
			State.Running = false
			local st = _G.DS_STATE
			if st and st.step == "done" then
				State.Stage = "¡Dragonstorm listo!"
				State.ProgressPercent = 100
				State.Action = "Completado"
			else
				State.Stage = "Standby"
				State.Action = "main se detuvo"
				State.Status = "Revisa la consola para ver el motivo"
			end
			Core.unhover()
		end
		task.wait(0.2)
	end
end)

-- Persistencia
local isOpen = true
local fullSize = MainFrame.Size
local SAVE_FILE = "DivinityHub_Settings.json"
local wantAuto = false         -- lo que dejaste en AUTO (ON/OFF), aunque main se detenga solo
local loadingSettings = true   -- no guardar mientras se cargan los ajustes

local function saveSettings()
	if not writefile or loadingSettings then return end
	local p = MainFrame.Position
	local data = {
		running     = wantAuto and true or false,
		tweenSpeed  = tonumber(State.TweenSpeed) or DEFAULT_SPEED,
		autoMarines = State.AutoMarines and true or false,
		antiAFK     = State.AntiAFK and true or false,
		open        = isOpen and true or false,
		pos         = { p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset },
	}
	pcall(function() writefile(SAVE_FILE, HttpSvc:JSONEncode(data)) end)
end

local function SetOpen(v)
	if isOpen == v then return end
	isOpen = v
	if v then
		MainFrame.Visible = true
		MainFrame.Size = UDim2.new(0, fullSize.X.Offset, 0, 0)
		Tween:Create(MainFrame, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = fullSize }):Play()
		PillToggleBtn.Text = "–"
		RefreshHUD()
	else
		local tw = Tween:Create(MainFrame, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.new(0, fullSize.X.Offset, 0, 0) })
		tw:Play()
		tw.Completed:Connect(function()
			if not isOpen then MainFrame.Visible = false end
		end)
		PillToggleBtn.Text = "+"
	end
	saveSettings()
end

local autoResume = false
local function loadSettings()
	if not (isfile and readfile and isfile(SAVE_FILE)) then return end
	local ok, txt = pcall(readfile, SAVE_FILE)
	if not ok or type(txt) ~= "string" or txt == "" then return end
	local okD, data = pcall(function() return HttpSvc:JSONDecode(txt) end)
	if not okD or type(data) ~= "table" then return end
	if tonumber(data.tweenSpeed) then
		State.TweenSpeed = tonumber(data.tweenSpeed)
		_G.DS_SPEED = State.TweenSpeed
	end
	if type(data.autoMarines) == "boolean" then State.AutoMarines = data.autoMarines end
	if type(data.antiAFK) == "boolean" then State.AntiAFK = data.antiAFK end
	if type(data.running) == "boolean" then autoResume = data.running wantAuto = data.running end
	if type(data.pos) == "table" and #data.pos == 4 then
		pcall(function()
			MainFrame.Position = UDim2.new(data.pos[1], data.pos[2], data.pos[3], data.pos[4])
		end)
	end
	if data.open == false then pcall(SetOpen, false) end
end

loadSettings()
loadingSettings = false
if not writefile then warn("[Divinity Hub] Tu ejecutor no tiene writefile: los ajustes no se pueden guardar") end
saveSettings()
Core.autoTeam(State.AutoMarines)
RefreshHUD()

task.spawn(function()
	while ScreenGui.Parent do
		UpdateCachedData(false)
		task.wait(2)
	end
end)

-- Controlador Dragonstorm
local function stopDragonstormFlags()
	_G.DS_MAIN = false
	_G.DS_RUN, _G.HU_RUN, _G.FE_RUN, _G.DJ_RUN = false, false, false, false
	_G.CB_RUN, _G.CT_RUN, _G.DS_SCALES_RUN, _G.DH_RUN, _G.MG_RUN = false, false, false, false, false
	_G.TT_RUN, _G.PH_RUN, _G.DS_CRAFT_RUN = false, false, false
end

local function StartDragonstorm()
	if _G.DS_MAIN or DS.loading then return end
	DS.loading = true
	State.Running = true
	State.Stage   = "Descargando main.lua..."
	State.Action  = "HttpGet main.lua"
	State.Status  = "Conectando con GitHub..."

	task.spawn(function()
		local ok, src = pcall(function() return game:HttpGet(MAIN_URL) end)
		if not ok or type(src) ~= "string" or src:sub(1, 3) == "404" then
			DS.loading = false
			State.Running = false
			State.Stage  = "Error"
			State.Action = "Falló descarga de main.lua"
			State.Status = tostring(ok and "HTTP 404" or src)
			warn("[Hub] No pude descargar main.lua: " .. State.Status)
			saveSettings()
			return
		end

		local fn, err = loadstring(src)
		if not fn then
			DS.loading = false
			State.Running = false
			State.Stage  = "Error"
			State.Action = "Error de sintaxis en main.lua"
			State.Status = tostring(err)
			warn("[Hub] main.lua con error: " .. State.Status)
			saveSettings()
			return
		end

		DS.loaded = true
		local okr, errr = pcall(fn)
		DS.loading = false
		if not okr then
			State.Running = false
			State.Stage  = "Error"
			State.Action = "main.lua falló al iniciar"
			State.Status = tostring(errr)
			warn("[Hub] " .. State.Status)
		elseif not _G.DS_MAIN then
			State.Running = false
			local st = _G.DS_STATE
			if st and st.step == "done" then
				State.Stage = "¡Dragonstorm listo!"
				State.ProgressPercent = 100
				State.Action = "Ya tienes Dragonstorm"
				State.Status = "Completado"
			else
				State.Status = "main se detuvo (mira la consola)"
			end
		else
			State.Status = "main.lua ejecutándose"
		end
	end)
end

if autoResume then
	task.defer(StartDragonstorm)
end

local function StopDragonstorm()
	stopDragonstormFlags()
	State.Stage  = "Standby"
	State.Action = "Pausado"
	State.Status = "Detenido por el usuario"
	Core.disable()
end

StartBtn.MouseButton1Click:Connect(function()
	State.Running = not State.Running
	wantAuto = State.Running
	if State.Running then StartDragonstorm() else StopDragonstorm() end
	RefreshHUD()
	saveSettings()
end)

TeamBtn.MouseButton1Click:Connect(function()
	State.AutoMarines = not State.AutoMarines
	Core.autoTeam(State.AutoMarines)
	if State.AutoMarines then Core.selectMarines(true) end
	FooterLabel.Text = "Divinity Hub • Auto Marines: " .. (State.AutoMarines and "ON" or "OFF")
	RefreshHUD()
	saveSettings()
end)

SpeedBtn.MouseButton1Click:Connect(function()
	local speeds = { 180, 220, 260, 300 }
	local nextIdx = 2
	for i, s in ipairs(speeds) do
		if s == State.TweenSpeed then nextIdx = (i % #speeds) + 1 break end
	end
	State.TweenSpeed = speeds[nextIdx]
	_G.DS_SPEED = State.TweenSpeed
	FooterLabel.Text = "Divinity Hub • Velocidad: " .. tostring(State.TweenSpeed) .. " studs/s"
	RefreshHUD()
	saveSettings()
end)

AfkBtn.MouseButton1Click:Connect(function()
	State.AntiAFK = not State.AntiAFK
	FooterLabel.Text = "Divinity Hub • Anti-AFK: " .. (State.AntiAFK and "ON" or "OFF")
	RefreshHUD()
	saveSettings()
end)

RefreshBtn.MouseButton1Click:Connect(function()
	task.spawn(function()
		UpdateCachedData(true)
		RefreshHUD()
		FooterLabel.Text = "Divinity Hub • Inventario y Dojo actualizados"
	end)
end)

-- ───────── Pareja (cuenta principal / ayudante) ─────────
local function PairLoad()
	if _G.DS_PAIR then return _G.DS_PAIR end
	local ok, src = pcall(function() return game:HttpGet(BASE .. "pareja.lua?t=" .. tostring(os.time())) end)
	if ok and type(src) == "string" and src:sub(1, 3) ~= "404" then
		local fn = loadstring(src)
		if fn then pcall(fn) end
	end
	return _G.DS_PAIR
end

local function PairRefresh()
	local P = _G.DS_PAIR
	local s = P and P.settings()
	if s and s.role and s.partner then
		PairBtn.Text = (s.role == "main" and "PRINCIPAL" or "AYUDANTE") .. " ▸ " .. s.partner
	elseif s and s.role then
		PairBtn.Text = (s.role == "main" and "PRINCIPAL" or "AYUDANTE") .. " ▸ elige pareja"
	else
		PairBtn.Text = "MODO PAREJA"
	end
end

-- Panel de selección (overlay dentro de MainFrame; ZIndex alto para tapar las tarjetas de abajo)
local PairPanel = Instance.new("Frame")
PairPanel.Name = "PairPanel"
PairPanel.Size = UDim2.new(1, -18, 1, -48)
PairPanel.Position = UDim2.new(0, 9, 0, 40)
PairPanel.BackgroundColor3 = Theme.BgMain
PairPanel.BorderSizePixel = 0
PairPanel.Active = true
PairPanel.Visible = false
PairPanel.ZIndex = 50
PairPanel.Parent = MainFrame
Instance.new("UICorner", PairPanel).CornerRadius = UDim.new(0, 10)
local PairPanelStroke = Instance.new("UIStroke", PairPanel)
PairPanelStroke.Color = Theme.StormCyan
PairPanelStroke.Thickness = 1.2

local function PLabel(text, x, y, w, h, col, size, bold, parent)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.new(0, x, 0, y)
	l.Size = UDim2.new(0, w, 0, h)
	l.Text = text
	l.TextColor3 = col or Theme.TextSecondary
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
	l.TextSize = size or 9
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextWrapped = true
	l.Parent = parent or PairPanel
	return l
end

local function PBox(placeholder, x, y, w, h, parent)
	local t = Instance.new("TextBox")
	t.Position = UDim2.new(0, x, 0, y)
	t.Size = UDim2.new(0, w, 0, h)
	t.BackgroundColor3 = Theme.BgCardAlt
	t.TextColor3 = Theme.TextPrimary
	t.PlaceholderText = placeholder
	t.PlaceholderColor3 = Theme.TextMuted
	t.Text = ""
	t.ClearTextOnFocus = false
	t.Font = Enum.Font.Gotham
	t.TextSize = 9
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Parent = parent or PairPanel
	Instance.new("UICorner", t).CornerRadius = UDim.new(0, 5)
	local s = Instance.new("UIStroke", t)
	s.Color = Theme.BorderNeutral
	local pad = Instance.new("UIPadding", t)
	pad.PaddingLeft = UDim.new(0, 6)
	return t
end

PLabel("MODO PAREJA  ·  Orange / Blue", 10, 7, 300, 14, Theme.StormCyanSoft, 10, true)
local PCloseBtn = MakeBtn("CERRAR ×", UDim2.new(0, 70, 0, 20), UDim2.new(1, -80, 0, 5), Theme.CrimsonBg, Theme.Crimson, Theme.CrimsonBorder, PairPanel)

-- Columna izquierda: rol + pareja
PLabel("1 · ESTA CUENTA ES", 10, 30, 250, 12, Theme.GoldSoft, 9, true)
local RoleMain = MakeBtn("PRINCIPAL", UDim2.new(0, 124, 0, 22), UDim2.new(0, 10, 0, 44), Theme.BgCardAlt, Theme.TextMuted, Theme.BorderNeutral, PairPanel)
local RoleHelp = MakeBtn("AYUDANTE", UDim2.new(0, 124, 0, 22), UDim2.new(0, 140, 0, 44), Theme.BgCardAlt, Theme.TextMuted, Theme.BorderNeutral, PairPanel)

PLabel("2 · SU PAREJA (jugadores en este servidor)", 10, 72, 260, 12, Theme.GoldSoft, 9, true)
local ListFrame = Instance.new("ScrollingFrame")
ListFrame.Position = UDim2.new(0, 10, 0, 86)
ListFrame.Size = UDim2.new(0, 254, 0, 84)
ListFrame.BackgroundColor3 = Theme.BgCard
ListFrame.BorderSizePixel = 0
ListFrame.ScrollBarThickness = 3
ListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ListFrame.Parent = PairPanel
Instance.new("UICorner", ListFrame).CornerRadius = UDim.new(0, 6)
local ListStroke = Instance.new("UIStroke", ListFrame)
ListStroke.Color = Theme.BorderNeutral
local ListLayout = Instance.new("UIListLayout", ListFrame)
ListLayout.Padding = UDim.new(0, 2)
local ListPad = Instance.new("UIPadding", ListFrame)
ListPad.PaddingTop, ListPad.PaddingLeft, ListPad.PaddingRight = UDim.new(0, 3), UDim.new(0, 3), UDim.new(0, 6)

PLabel("o escribe el nombre exacto (si aún no entra al servidor):", 10, 174, 254, 12, Theme.TextMuted, 8, false)
local NameBox = PBox("Nombre de usuario de la otra cuenta", 10, 187, 196, 22)
local NameOk = MakeBtn("USAR", UDim2.new(0, 52, 0, 22), UDim2.new(0, 212, 0, 187), Theme.BgCardAlt, Theme.GoldSoft, Theme.GoldBorder, PairPanel)

-- Columna derecha: conexión
local RX = 280
PLabel("3 · CONEXIÓN ENTRE LAS CUENTAS", RX, 30, 250, 12, Theme.GoldSoft, 9, true)
local ModeLocal = MakeBtn("MISMA PC", UDim2.new(0, 124, 0, 22), UDim2.new(0, RX, 0, 44), Theme.BgCardAlt, Theme.TextMuted, Theme.BorderNeutral, PairPanel)
local ModeRelay = MakeBtn("OTRA PC (internet)", UDim2.new(0, 130, 0, 22), UDim2.new(0, RX + 130, 0, 44), Theme.BgCardAlt, Theme.TextMuted, Theme.BorderNeutral, PairPanel)

local RelayHolder = Instance.new("Frame")
RelayHolder.BackgroundTransparency = 1
RelayHolder.Position = UDim2.new(0, RX, 0, 72)
RelayHolder.Size = UDim2.new(0, 260, 0, 100)
RelayHolder.Parent = PairPanel

PLabel("URL de la base (Firebase Realtime DB u otra REST):", 0, 0, 260, 12, Theme.TextMuted, 8, false, RelayHolder)
local UrlBox = PBox("https://TU-PROYECTO-default-rtdb.firebaseio.com", 0, 13, 260, 22, RelayHolder)
PLabel("Código de sala (el MISMO en las dos cuentas):", 0, 40, 260, 12, Theme.TextMuted, 8, false, RelayHolder)
local RoomBox = PBox("ej. dragon4821", 0, 53, 150, 22, RelayHolder)
local RoomGen = MakeBtn("GENERAR", UDim2.new(0, 52, 0, 22), UDim2.new(0, 154, 0, 53), Theme.BgCardAlt, Theme.GoldSoft, Theme.GoldBorder, RelayHolder)
local RelayTest = MakeBtn("PROBAR", UDim2.new(0, 50, 0, 22), UDim2.new(0, 210, 0, 53), Theme.BgCardAlt, Theme.StormCyan, Theme.StormBlue, RelayHolder)
local RelayHint = PLabel("Usa un código largo y difícil de adivinar: quien lo sepa puede mandar comandos.", 0, 80, 260, 22, Theme.TextMuted, 8, false, RelayHolder)

local LocalHint = PLabel("Las dos cuentas comparten archivos en la carpeta DragonstormPair. Solo funciona con el mismo executor en la misma PC.", RX, 76, 260, 40, Theme.TextMuted, 8, false)

-- Estado
local StatusBox = Instance.new("Frame")
StatusBox.Position = UDim2.new(0, 10, 0, 216)
StatusBox.Size = UDim2.new(1, -20, 0, 60)
StatusBox.BackgroundColor3 = Theme.BgCard
StatusBox.BorderSizePixel = 0
StatusBox.Parent = PairPanel
Instance.new("UICorner", StatusBox).CornerRadius = UDim.new(0, 6)
local StatusStroke = Instance.new("UIStroke", StatusBox)
StatusStroke.Color = Theme.BorderNeutral
local StatusText = PLabel("", 8, 5, 510, 52, Theme.TextSecondary, 9, false, StatusBox)

local TestBtn = MakeBtn("PROBAR ASIENTOS", UDim2.new(0, 126, 0, 22), UDim2.new(0, RX, 0, 186), Theme.BgCardAlt, Theme.Gold, Theme.GoldBorder, PairPanel)
local SaveBtn = MakeBtn("GUARDAR MESA AQUÍ", UDim2.new(0, 130, 0, 22), UDim2.new(0, RX + 130, 0, 186), Theme.BgCardAlt, Theme.StormCyan, Theme.StormBlue, PairPanel)
TestBtn.MouseButton1Click:Connect(function()
	task.spawn(function()
		local P = PairLoad()
		if not P then return end
		TestBtn.Text = "PROBANDO..."
		local ok, msg = P.testTrade()
		TestBtn.Text = "PROBAR ASIENTOS"
		FooterLabel.Text = "Divinity Hub • Prueba asientos: " .. tostring(msg)
	end)
end)
SaveBtn.MouseButton1Click:Connect(function()
	local P = PairLoad()
	if not P then return end
	local ok = P.saveTradePos()
	FooterLabel.Text = ok and "Divinity Hub • Zona de mesas guardada (las cuentas volarán aquí)" or "Divinity Hub • Sin personaje"
	renderPair()
end)

local RecBtn = MakeBtn("GRABAR TRADE: OFF", UDim2.new(0, 116, 0, 20), UDim2.new(1, -204, 0, 5), Theme.BgCardAlt, Theme.RoyalVioletSoft, Theme.RoyalViolet, PairPanel)
RecBtn.MouseButton1Click:Connect(function()
	task.spawn(function()
		local R = _G.DS_REC
		if R and R.running then
			R.stop()
			RecBtn.Text = "GRABAR TRADE: OFF"
			FooterLabel.Text = "Divinity Hub • Grabación detenida. _G.DS_REC.dump() copia el log"
			return
		end
		PairLoad()
		local ok, src = pcall(function() return game:HttpGet(BASE .. "recorder.lua?t=" .. tostring(os.time())) end)
		local fn = ok and type(src) == "string" and src:sub(1, 3) ~= "404" and loadstring(src)
		if fn then pcall(fn) else FooterLabel.Text = "Divinity Hub • No pude cargar recorder.lua (súbelo al repo)" return end
		RecBtn.Text = "GRABANDO ●"
		FooterLabel.Text = "Divinity Hub • Grabando: siéntate en la mesa y haz el trade a mano"
	end)
end)

local pickedName = nil
local lastListKey = ""

local function paintToggle(btn, on, col, colBg, colBorder)
	if on then SetBtnColor(btn, colBg, col, nil, nil) else SetBtnColor(btn, Theme.BgCardAlt, Theme.TextMuted, nil, nil) end
end

local function rebuildList(force)
	local P = _G.DS_PAIR
	if not P then return end
	local s = P.settings()
	local names = P.others()
	local key = table.concat(names, ",") .. "|" .. tostring(s.partner)
	if key == lastListKey and not force then return end
	lastListKey = key
	for _, c in ipairs(ListFrame:GetChildren()) do
		if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
	end
	if #names == 0 then
		local e = Instance.new("TextLabel")
		e.Size = UDim2.new(1, -4, 0, 20)
		e.BackgroundTransparency = 1
		e.Text = "No hay más jugadores en el servidor"
		e.TextColor3 = Theme.TextMuted
		e.Font = Enum.Font.Gotham
		e.TextSize = 9
		e.Parent = ListFrame
	end
	for _, n in ipairs(names) do
		local sel = (s.partner == n)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 22)
		b.BackgroundColor3 = sel and Theme.EmeraldBg or Theme.BgCardAlt
		b.TextColor3 = sel and Theme.Emerald or Theme.TextPrimary
		b.Text = (sel and "✔  " or "     ") .. n
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 9
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.AutoButtonColor = true
		b.Parent = ListFrame
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
		b.MouseButton1Click:Connect(function()
			local PP = _G.DS_PAIR
			if PP then PP.configure({partner = n}) end
			PairRefresh()
			lastListKey = ""
		end)
	end
end

local function renderPair()
	local P = _G.DS_PAIR
	if not P then
		StatusText.Text = "Cargando pareja.lua..."
		return
	end
	local s = P.settings()
	paintToggle(RoleMain, s.role == "main", Theme.Gold, Theme.BgCardAlt)
	if s.role == "main" then SetBtnColor(RoleMain, Color3.fromRGB(46, 36, 12), Theme.Gold, nil, nil) end
	if s.role == "helper" then SetBtnColor(RoleHelp, Color3.fromRGB(10, 36, 52), Theme.StormCyan, nil, nil) else SetBtnColor(RoleHelp, Theme.BgCardAlt, Theme.TextMuted, nil, nil) end
	if s.role ~= "main" then SetBtnColor(RoleMain, Theme.BgCardAlt, Theme.TextMuted, nil, nil) end

	local relay = (s.mode == "relay")
	if relay then SetBtnColor(ModeRelay, Theme.EmeraldBg, Theme.Emerald, nil, nil) else SetBtnColor(ModeRelay, Theme.BgCardAlt, Theme.TextMuted, nil, nil) end
	if not relay then SetBtnColor(ModeLocal, Theme.EmeraldBg, Theme.Emerald, nil, nil) else SetBtnColor(ModeLocal, Theme.BgCardAlt, Theme.TextMuted, nil, nil) end
	RelayHolder.Visible = relay
	LocalHint.Visible = not relay

	rebuildList(false)

	local st = P.status()
	local lines = {}
	lines[#lines + 1] = string.format("Esta cuenta (%s): %s   |   Pareja: %s",
		plr.Name, s.role == "main" and "PRINCIPAL" or (s.role == "helper" and "AYUDANTE" or "sin rol"), s.partner or "sin elegir")
	if relay then
		if not st.hasHttp then
			lines[#lines + 1] = "Conexión: ✘ tu executor no tiene request/http_request, usa MISMA PC."
		elseif not st.relayActive then
			lines[#lines + 1] = "Conexión: falta la URL o el código de sala."
		else
			lines[#lines + 1] = "Conexión: internet (sala " .. tostring(s.room) .. ")" .. (st.err and ("  ✘ " .. tostring(st.err)) or "  ✔")
		end
	else
		lines[#lines + 1] = st.hasFs and "Conexión: archivos locales ✔" or "Conexión: ✘ tu executor no tiene writefile/readfile, usa OTRA PC (internet)."
	end
	if s.partner then
		lines[#lines + 1] = string.format("Pareja: %s   |   Mismo servidor: %s",
			st.online and "✔ conectada" or "✘ sin señal (¿corre el Hub en esa cuenta?)", st.sameServer and "sí" or "no")
	else
		lines[#lines + 1] = "Elige a tu pareja en la lista o escribe su nombre."
	end
	if s.role then lines[#lines + 1] = "Zona de mesas: " .. (st.tradePos and "guardada ✔" or "sin guardar (párate junto a una mesa y pulsa GUARDAR MESA AQUÍ)") end
	if P.logLines and #P.logLines > 0 then lines[#lines + 1] = "Último: " .. P.logLines[#P.logLines] end
	StatusText.Text = table.concat(lines, "\n")
end

local function pairSet(t)
	local P = PairLoad()
	if not P then FooterLabel.Text = "Divinity Hub • No pude cargar pareja.lua" return end
	P.configure(t)
	PairRefresh()
	lastListKey = ""
	renderPair()
end

RoleMain.MouseButton1Click:Connect(function() pairSet({role = "main"}) end)
RoleHelp.MouseButton1Click:Connect(function() pairSet({role = "helper"}) end)
ModeLocal.MouseButton1Click:Connect(function() pairSet({mode = "local"}) end)
ModeRelay.MouseButton1Click:Connect(function() pairSet({mode = "relay"}) end)
NameOk.MouseButton1Click:Connect(function()
	local n = NameBox.Text:gsub("%s", "")
	if n ~= "" then pairSet({partner = n}) end
end)
UrlBox.FocusLost:Connect(function() pairSet({relay = UrlBox.Text:gsub("%s", "")}) end)
RoomBox.FocusLost:Connect(function() pairSet({room = RoomBox.Text:gsub("[^%w_%-]", "")}) end)
RoomGen.MouseButton1Click:Connect(function()
	local chars, out = "abcdefghjkmnpqrstuvwxyz23456789", "dragon"
	for _ = 1, 10 do local i = math.random(1, #chars) out = out .. chars:sub(i, i) end
	RoomBox.Text = out
	pairSet({room = out})
end)
RelayTest.MouseButton1Click:Connect(function()
	task.spawn(function()
		local P = PairLoad()
		if not P then return end
		pairSet({relay = UrlBox.Text:gsub("%s", ""), room = RoomBox.Text:gsub("[^%w_%-]", "")})
		RelayHint.Text = "Probando..."
		local ok, msg = P.testRelay()
		RelayHint.Text = (ok and "✔ " or "✘ ") .. tostring(msg)
		RelayHint.TextColor3 = ok and Theme.Emerald or Theme.Crimson
	end)
end)

local function setPairPanel(v)
	if v then
		local P = PairLoad()
		if P then
			local s = P.settings()
			UrlBox.Text, RoomBox.Text = s.relay or "", s.room or ""
		end
		PairPanel.Visible = true
		lastListKey = ""
		renderPair()
	else
		PairPanel.Visible = false
	end
end

PairBtn.MouseButton1Click:Connect(function() setPairPanel(not PairPanel.Visible) end)
PCloseBtn.MouseButton1Click:Connect(function() setPairPanel(false) end)

task.spawn(function()
	while ScreenGui.Parent do
		if PairPanel.Visible then pcall(renderPair) end
		task.wait(1.5)
	end
end)

-- carga pareja.lua y, si ESTA cuenta es el ayudante, arranca ayudante.lua sola
task.spawn(function()
	PairLoad()
	-- FIX: antes, si role() fallaba un instante, se marcaba helperStarted=false y en la siguiente
	-- vuelta se descargaba y arrancaba OTRA copia de ayudante.lua. Ahora solo se arranca si no hay
	-- ninguna copia viva (_G.AY_ALIVE) y como mucho una vez cada 20 s.
	local lastStart = -100
	while ScreenGui.Parent do
		local P = _G.DS_PAIR
		if P then
			pcall(PairRefresh)
			local okR, role = pcall(P.role)
			if okR and role == "helper" and not _G.AY_ALIVE and _G.DS_CORE and os.clock() - lastStart > 20 then
				lastStart = os.clock()
				local okG, src = pcall(function() return game:HttpGet(BASE .. "ayudante.lua?t=" .. tostring(os.time())) end)
				local fn = okG and type(src) == "string" and src:sub(1, 3) ~= "404" and loadstring(src)
				if fn then pcall(fn) else warn("[Hub] no pude cargar ayudante.lua") end
			end
		end
		task.wait(5)
	end
end)

MinBtn.MouseButton1Click:Connect(function() SetOpen(false) end)
PillToggleBtn.MouseButton1Click:Connect(function() SetOpen(not isOpen) end)
PillSummary.MouseButton1Click:Connect(function() SetOpen(not isOpen) end)

CloseBtn.MouseButton1Click:Connect(function()
	State.Running = false
	saveSettings()
	stopDragonstormFlags()
	_G.AY_RUN = false
	pcall(function() if _G.DS_PAIR and _G.DS_PAIR.destroy then _G.DS_PAIR.destroy() end end)
	pcall(Core.destroy)
	ScreenGui:Destroy()
end)

CopyBtn.MouseButton1Click:Connect(function()
	local lvl, beli, frags = GetRealTimeStats()
	local txt = string.format(
		"[Divinity Hub]\nLevel: %s | Beli: $%s | Frags: %s\nPaso: %s (%d%%) | Acción: %s\nSpeed: %d | Marines: %s",
		FormatNumber(lvl), FormatNumber(beli), FormatNumber(frags),
		State.Stage, State.ProgressPercent, State.Action,
		State.TweenSpeed, State.AutoMarines and "ON" or "OFF"
	)
	if setclipboard then
		setclipboard(txt)
		FooterLabel.Text = "Log copiado al portapapeles"
	else
		print(txt)
		FooterLabel.Text = "Log impreso en consola"
	end
end)

-- Arrastre
local function Dragify(frame)
	local dragging, dragInput, dragStart, startPos
	frame.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if frame == MainFrame then saveSettings() end
				end
			end)
		end
	end)
	frame.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
end

Dragify(MainFrame)
Dragify(TopPill)

-- Anti-AFK
plr.Idled:Connect(function()
	if State.AntiAFK then
		pcall(function()
			local vu = game:GetService("VirtualUser")
			vu:CaptureController()
			vu:ClickButton2(Vector2.new())
		end)
	end
end)

-- Loop en tiempo real
local startClock = os.time()
local frames, lastT, fps = 0, tick(), 60
RefreshHUD()

RunSvc.RenderStepped:Connect(function()
	frames = frames + 1
	if tick() - lastT >= 1 then
		fps = frames
		frames = 0
		lastT = tick()

		local diff = os.time() - startClock
		local d = math.floor(diff / 86400)
		local h = math.floor((diff % 86400) / 3600)
		local m = math.floor((diff % 3600) / 60)
		local s = diff % 60

		local ping = 0
		pcall(function()
			ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
		end)

		SessionLabel.Text = string.format(
			"%s (@%s) | %s | %dd %dh %dm %ds | Ping: %dms | FPS: %d",
			plr.DisplayName, plr.Name, SEA_NAMES[game.PlaceId] or "Sea ?", d, h, m, s, ping, fps
		)
		RefreshHUD()
	end
end)
