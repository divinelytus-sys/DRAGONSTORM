-- Divinity Hub + Dragonstorm Core (Roblox Luau)
-- Paleta de colores refinada: Obsidiana Divina + Oro Real + Cian Tormenta + Auto Marines

if _G.DS_CORE then pcall(_G.DS_CORE.destroy) end

local Players = game:GetService("Players")
local RunSvc = game:GetService("RunService")
local Tween = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local plr = Players.LocalPlayer

-- ==========================================
-- RAW BASE (mismo repo que usa main.lua)
-- ==========================================
local BASE = "https://raw.githubusercontent.com/divinelytus-sys/DRAGONSTORM/refs/heads/main/"
local MAIN_URL = BASE .. "main.lua"

-- Mapa de módulos: el Hub sabe "cuál es cuál" para mostrar el paso actual.
-- Las claves son exactamente los estados que devuelve main.lua.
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
local PHASE_ORDER = {
	"comprar_breath", "fase1", "travel3", "fase_huesos", "comprar_talon", "fase2",
	"fase_scales", "fase3", "fase_dragon_hunter", "fase_magnet", "aprender_tether",
	"fase_prehistoric", "fase_dragonstorm", "done",
}

-- Controlador de la progresión Dragonstorm (delega en main.lua del repo)
local DS = { loading = false, loaded = false }

-- ==========================================
-- PALETA DE COLORES (DIVINITY THEME v2)
-- ==========================================
local Theme = {
	BgMain = Color3.fromRGB(9, 11, 19),
	BgMainTop = Color3.fromRGB(17, 22, 38),
	BgMainBot = Color3.fromRGB(8, 10, 17),

	BgCard = Color3.fromRGB(15, 19, 32),
	BgCardAlt = Color3.fromRGB(21, 27, 45),
	BgHeaderGrad1 = Color3.fromRGB(28, 34, 58),
	BgHeaderGrad2 = Color3.fromRGB(12, 15, 26),

	Gold = Color3.fromRGB(250, 188, 32),
	GoldSoft = Color3.fromRGB(254, 230, 110),
	GoldBorder = Color3.fromRGB(196, 142, 38),
	GoldGlow = Color3.fromRGB(251, 191, 36),

	StormCyan = Color3.fromRGB(56, 189, 248),
	StormCyanSoft = Color3.fromRGB(125, 211, 252),
	StormBlue = Color3.fromRGB(79, 92, 235),
	RoyalViolet = Color3.fromRGB(192, 132, 252),
	RoyalVioletSoft = Color3.fromRGB(216, 180, 254),

	Emerald = Color3.fromRGB(52, 211, 153),
	EmeraldBg = Color3.fromRGB(11, 41, 35),
	EmeraldBorder = Color3.fromRGB(16, 185, 129),

	Crimson = Color3.fromRGB(251, 113, 133),
	CrimsonBg = Color3.fromRGB(48, 17, 29),
	CrimsonBorder = Color3.fromRGB(219, 39, 119),

	TextPrimary = Color3.fromRGB(248, 250, 252),
	TextSecondary = Color3.fromRGB(203, 213, 225),
	TextMuted = Color3.fromRGB(140, 156, 182),
	BorderNeutral = Color3.fromRGB(45, 56, 84)
}

-- ==========================================
-- 1. DRAGONSTORM CORE (_G.DS_CORE)
-- ==========================================
local Core = {}
local noclipOn, stunOn, autoTeamOn = false, false, true
local conns = {}
local DEFAULT_SPEED = 220

Core.STUN_NAMES = { "Stun", "Stunned" }

-- Auto Elegir Bando: Marines
local teamBusy, teamLast = false, 0

function Core.isMarines()
	if plr.Team and string.lower(plr.Team.Name) == "marines" then
		return true
	end
	if plr.TeamColor and string.find(string.lower(plr.TeamColor.Name), "blue") then
		return true
	end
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

	if not ok then
		pcall(function()
			for _, obj in ipairs(RS:GetDescendants()) do
				if obj:IsA("RemoteEvent") and string.find(string.lower(obj.Name), "team") then
					obj:FireServer("Marines")
					ok = true
					break
				elseif obj:IsA("RemoteFunction") and string.find(string.lower(obj.Name), "team") then
					obj:InvokeServer("Marines")
					ok = true
					break
				end
			end
		end)
	end

	teamLast = os.clock()
	teamBusy = false
	return ok
end

function Core.autoTeam(on)
	autoTeamOn = on and true or false
	if autoTeamOn then
		task.spawn(function()
			Core.selectMarines(false)
		end)
	end
end

conns.characterAdded = plr.CharacterAdded:Connect(function()
	if autoTeamOn then
		task.wait(1)
		Core.selectMarines(false)
	end
end)

-- Noclip
local cache, cacheChar, cacheT = {}, nil, 0
local function parts(char)
	if char ~= cacheChar or os.clock() - cacheT > 2 then
		cache = {}
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then
				cache[#cache + 1] = p
			end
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
		if p.CanCollide then
			p.CanCollide = false
		end
	end
end)

-- Anti Stun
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

-- Hover
local holding, hoverPart, hoverH = false, nil, 8

conns.hover = RunSvc.Heartbeat:Connect(function()
	if not holding then return end
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	if hoverPart and hoverPart.Parent then
		local pos = hoverPart.Position + Vector3.new(0, hoverH, 0)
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
	if autoTeamOn then
		Core.selectMarines(false)
	end
	Core.noclip(true)
	Core.antiStun(true)
	Core.autoBuso(true)
end

function Core.disable()
	Core.noclip(false)
	Core.antiStun(false)
	Core.autoBuso(false)
	holding, hoverPart = false, nil
end

function Core.hover(part, height)
	hoverPart, hoverH, holding = part, height or 8, true
end

function Core.unhover()
	holding, hoverPart = false, nil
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

	local moveSpeed = tonumber(speed) or DEFAULT_SPEED
	local tw = Tween:Create(root, TweenInfo.new(dist / math.max(moveSpeed, 1), Enum.EasingStyle.Linear), { CFrame = dest })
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

-- Golpes (hitbox expandida)
Core.REACH = 60
local net = {}
task.spawn(function()
	pcall(function()
		local Net = RS:WaitForChild("Modules", 10):WaitForChild("Net", 10)
		net.attack = Net:WaitForChild("RE/RegisterAttack", 10)
		net.hit = Net:FindFirstChild("RE/RegisterHit") or Net:WaitForChild("RE/RegisterHit", 10)
	end)
	if not (net.attack and net.hit) then
		pcall(function()
			local Net = require(RS.Modules.Net)
			net.attack = net.attack or RS.Modules.Net:FindFirstChild("RE/RegisterAttack")
			net.hit = net.hit or Net:RemoteEvent("RegisterHit", true)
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
				if p then
					list[#list + 1] = { e, p }
					break
				end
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
		local list = collectHits(root)
		if not list then return true end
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

-- Bring mobs
local ignored = setmetatable({}, { __mode = "k" })
local brought = setmetatable({}, { __mode = "k" })

local function owns(part)
	local ok, r = pcall(function() return isnetworkowner(part) end)
	if ok and r ~= nil then return r end
	return part.ReceiveAge == 0
end

local function noCollide(mob)
	for _, p in ipairs(mob:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then
			p.CanCollide = false
		end
	end
end
Core.noCollide = noCollide

local simSet = false
function Core.bring(target, count, range)
	count, range = count or 5, range or 250
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local enemies = workspace:FindFirstChild("Enemies")
	local tr = target and target:FindFirstChild("HumanoidRootPart")
	if not (root and enemies and tr) then return end
	if (root.Position - tr.Position).Magnitude > 60 then return end

	if not simSet then
		simSet = true
		pcall(function() sethiddenproperty(plr, "SimulationRadius", math.huge) end)
	end

	noCollide(target)
	local n = 0
	for _, e in ipairs(enemies:GetChildren()) do
		if n >= count then break end
		if e ~= target and e.Name == target.Name and not ignored[e] then
			local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
			if h and r and h.Health > 0 and (r.Position - tr.Position).Magnitude <= range and owns(r) then
				local b = brought[e]
				if not b then
					brought[e] = { t = os.clock(), hp = h.Health }
					noCollide(e)
				elseif os.clock() - b.t > 2.5 then
					if h.Health >= b.hp then
						ignored[e] = true
					else
						b.t, b.hp = os.clock(), h.Health
					end
				end
				r.CFrame = tr.CFrame * CFrame.new(math.random(0, 2), math.random(0, 2), math.random(0, 2))
				n = n + 1
			end
		end
	end
end

-- Buso Haki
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
		pcall(function()
			RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("Buso")
		end)
		busoLast = os.clock()
		busoBusy = false
	end)
end

function Core.autoBuso(on) busoOn = on and true or false end

task.spawn(function()
	while alive do
		if busoOn then Core.buso() end
		if autoTeamOn and not Core.isMarines() then
			Core.selectMarines(false)
		end
		task.wait(2)
	end
end)

function Core.destroy()
	for _, c in pairs(conns) do
		if c and c.Disconnect then c:Disconnect() end
	end
	noclipOn, stunOn, holding, busoOn, autoTeamOn, alive = false, false, false, false, false, false
	_G.DS_CORE = nil
end

_G.DS_CORE = Core

-- ==========================================
-- 2. DIVINITY HUB (HUD COMPACTO EN TIEMPO REAL)
-- ==========================================
local CoreGui = game:GetService("CoreGui")
if CoreGui:FindFirstChild("DivinityHubGUI") then
	CoreGui.DivinityHubGUI:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "DivinityHubGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

local State = {
	Running = false,
	Mode = "Idle",
	Stage = "Standby / Ready",
	Target = "Ninguno",
	Action = "Waiting for trigger",
	Status = "Core loaded (Tween: 220)",
	NextObjective = "Start Dragonstorm Auto",
	ProgressPercent = 0,
	EssenceCurrent = 0,
	EssenceMax = 400,
	CrystalsCurrent = 0,
	CrystalsMax = 5,
	DojoScroll = "NO",
	Weapon = "Melee",
	TweenSpeed = DEFAULT_SPEED,
	AntiAFK = true,
	AutoMarines = true,
	CustomTargetName = nil,
	ReqLine = "",
	CurrentStep = nil
}

local function FormatNumber(n)
	local num = tonumber(n) or 0
	local formatted = tostring(math.floor(num))
	local k
	while true do
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return formatted
end

local function GetRealTimeStats()
	local level, beli, fragments = 0, 0, 0
	local masteryList = {}

	local dataFolder = plr:FindFirstChild("Data")
	local leaderstats = plr:FindFirstChild("leaderstats")

	if dataFolder then
		if dataFolder:FindFirstChild("Level") then level = dataFolder.Level.Value end
		if dataFolder:FindFirstChild("Beli") then beli = dataFolder.Beli.Value end
		if dataFolder:FindFirstChild("Fragments") then fragments = dataFolder.Fragments.Value end
	elseif leaderstats then
		local lvl = leaderstats:FindFirstChild("Level") or leaderstats:FindFirstChild("Lvl")
		local mny = leaderstats:FindFirstChild("Beli") or leaderstats:FindFirstChild("Money")
		if lvl then level = lvl.Value end
		if mny then beli = mny.Value end
	end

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
	ColorSequenceKeypoint.new(1, Theme.BgHeaderGrad2)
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
PillSummary.Text = "IDLE | Target: Ninguno"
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

-- Ventana principal compacta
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
	ColorSequenceKeypoint.new(1, Theme.BgMainBot)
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
			ColorSequenceKeypoint.new(1, gradBot)
		})
	end

	local s = Instance.new("UIStroke", f)
	s.Color = strokeColor or Theme.BorderNeutral
	s.Thickness = 1
	return f, s
end

-- Header + controles rápidos
local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(0, 145, 0, 18)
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
	ColorSequenceKeypoint.new(1, Theme.GoldBorder)
})

local SubTitleLabel = Instance.new("TextLabel")
SubTitleLabel.Size = UDim2.new(0, 160, 0, 12)
SubTitleLabel.Position = UDim2.new(0, 11, 0, 25)
SubTitleLabel.BackgroundTransparency = 1
SubTitleLabel.Text = "DRAGONSTORM + _G.DS_CORE"
SubTitleLabel.TextColor3 = Theme.StormCyanSoft
SubTitleLabel.Font = Enum.Font.GothamMedium
SubTitleLabel.TextSize = 8
SubTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
SubTitleLabel.Parent = MainFrame

local function MakeBtn(text, size, pos, bg, tc, sc)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bg
	b.Text = text
	b.TextColor3 = tc
	b.Font = Enum.Font.GothamBold
	b.TextSize = 9
	b.Parent = MainFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	local s = Instance.new("UIStroke", b)
	s.Color = sc or Theme.BorderNeutral
	s.Thickness = 1

	b.MouseEnter:Connect(function()
		Tween:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = b.BackgroundColor3:Lerp(Color3.new(1, 1, 1), 0.1) }):Play()
	end)
	b.MouseLeave:Connect(function()
		Tween:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = b.BackgroundColor3 }):Play()
	end)

	return b, s
end

local StartBtn, StartStroke = MakeBtn("AUTO: OFF", UDim2.new(0, 68, 0, 22), UDim2.new(0, 152, 0, 11), Theme.CrimsonBg, Theme.Crimson, Theme.CrimsonBorder)
local TeamBtn, TeamStroke = MakeBtn("MARINES: ON", UDim2.new(0, 76, 0, 22), UDim2.new(0, 224, 0, 11), Theme.EmeraldBg, Theme.Emerald, Theme.EmeraldBorder)
local SpeedBtn = MakeBtn("SPD: 220", UDim2.new(0, 62, 0, 22), UDim2.new(0, 304, 0, 11), Theme.BgCardAlt, Theme.StormCyan, Theme.StormBlue)
local CopyBtn = MakeBtn("COPY LOG", UDim2.new(0, 60, 0, 22), UDim2.new(1, -120, 0, 11), Theme.BgCardAlt, Theme.GoldSoft, Theme.GoldBorder)
local MinBtn = MakeBtn("–", UDim2.new(0, 25, 0, 22), UDim2.new(1, -55, 0, 11), Theme.BgCardAlt, Theme.TextPrimary, Theme.BorderNeutral)
local CloseBtn = MakeBtn("×", UDim2.new(0, 25, 0, 22), UDim2.new(1, -26, 0, 11), Theme.CrimsonBg, Theme.Crimson, Theme.CrimsonBorder)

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

-- Tarjeta Mission Control
local MissionCard = MakeCard(UDim2.new(0, 326, 0, 142), UDim2.new(0, 9, 0, 68), Theme.GoldBorder, Theme.BgCard, Color3.fromRGB(21, 26, 44), Color3.fromRGB(13, 17, 29))
local function MakeLine(y, col)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -16, 0, 20)
	l.Position = UDim2.new(0, 8, 0, y)
	l.BackgroundTransparency = 1
	l.TextColor3 = col
	l.Font = Enum.Font.GothamMedium
	l.TextSize = 10
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = MissionCard
	return l
end
local StageLine = MakeLine(10, Theme.GoldSoft)
local TargetLine = MakeLine(34, Theme.TextPrimary)
local ActionLine = MakeLine(58, Theme.StormCyan)
local StatusLine = MakeLine(82, Theme.TextSecondary)
local NextLine = MakeLine(106, Theme.TextMuted)

-- Tarjeta Dragonstorm Progress
local ProgCard = MakeCard(UDim2.new(0, 210, 0, 84), UDim2.new(0, 341, 0, 68), Theme.StormCyan, Theme.BgCard, Color3.fromRGB(18, 26, 44), Color3.fromRGB(12, 16, 28))
local ProgTitle = Instance.new("TextLabel")
ProgTitle.Size = UDim2.new(1, -14, 0, 16)
ProgTitle.Position = UDim2.new(0, 7, 0, 5)
ProgTitle.BackgroundTransparency = 1
ProgTitle.Text = "DRAGONSTORM PROGRESS (0%)"
ProgTitle.TextColor3 = Theme.StormCyanSoft
ProgTitle.Font = Enum.Font.GothamBold
ProgTitle.TextSize = 9
ProgTitle.TextXAlignment = Enum.TextXAlignment.Left
ProgTitle.Parent = ProgCard

local BarBg = Instance.new("Frame")
BarBg.Size = UDim2.new(1, -14, 0, 7)
BarBg.Position = UDim2.new(0, 7, 0, 24)
BarBg.BackgroundColor3 = Theme.BgMain
BarBg.BorderSizePixel = 0
BarBg.Parent = ProgCard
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
	ColorSequenceKeypoint.new(1, Theme.GoldSoft)
})

local ReqLabel = Instance.new("TextLabel")
ReqLabel.Size = UDim2.new(1, -14, 0, 42)
ReqLabel.Position = UDim2.new(0, 7, 0, 35)
ReqLabel.BackgroundTransparency = 1
ReqLabel.TextColor3 = Theme.TextSecondary
ReqLabel.Font = Enum.Font.Gotham
ReqLabel.TextSize = 8
ReqLabel.TextXAlignment = Enum.TextXAlignment.Left
ReqLabel.TextYAlignment = Enum.TextYAlignment.Top
ReqLabel.Parent = ProgCard

-- Tarjeta Engine Controller (_G.DS_CORE)
local CoreCard = MakeCard(UDim2.new(0, 210, 0, 52), UDim2.new(0, 341, 0, 158), Theme.EmeraldBorder, Theme.EmeraldBg, Color3.fromRGB(14, 52, 44), Color3.fromRGB(9, 31, 27))
local CoreLabel = Instance.new("TextLabel")
CoreLabel.Size = UDim2.new(1, -14, 1, -8)
CoreLabel.Position = UDim2.new(0, 7, 0, 4)
CoreLabel.BackgroundTransparency = 1
CoreLabel.TextColor3 = Theme.TextPrimary
CoreLabel.Font = Enum.Font.Gotham
CoreLabel.TextSize = 8
CoreLabel.TextXAlignment = Enum.TextXAlignment.Left
CoreLabel.TextYAlignment = Enum.TextYAlignment.Top
CoreLabel.Parent = CoreCard

-- Stats en tiempo real
local LvlCard = MakeCard(UDim2.new(0, 176, 0, 46), UDim2.new(0, 9, 0, 216), Theme.StormCyan, Theme.BgCard, Color3.fromRGB(16, 25, 42), Color3.fromRGB(12, 16, 28))
local BeliCard = MakeCard(UDim2.new(0, 178, 0, 46), UDim2.new(0, 191, 0, 216), Theme.GoldBorder, Theme.BgCard, Color3.fromRGB(25, 24, 34), Color3.fromRGB(14, 15, 24))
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

local LvlVal = MakeStat(LvlCard, "LEVEL (LIVE)", Theme.StormCyanSoft)
local BeliVal = MakeStat(BeliCard, "BELI (LIVE)", Theme.GoldSoft)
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
FooterLabel.Text = "Divinity Hub • Tween Speed: 220 • Auto Marines: ON"
FooterLabel.TextColor3 = Theme.TextMuted
FooterLabel.Font = Enum.Font.Gotham
FooterLabel.TextSize = 8
FooterLabel.Parent = MainFrame

-- API pública para conectar tu lógica externa de Dragonstorm
local HubAPI = {}
function HubAPI.SetState(tbl)
	if type(tbl) ~= "table" then return end
	for k, v in pairs(tbl) do
		State[k] = v
	end
end

function HubAPI.SetTarget(name)
	State.CustomTargetName = name
	if name and name ~= "" then
		State.Target = name
	end
end

_G.DIVINITY_HUB = HubAPI

local function RefreshHUD()
	StageLine.Text = "Stage: " .. tostring(State.Stage)
	TargetLine.Text = "Target: " .. tostring(State.Target)
	ActionLine.Text = "Action: " .. tostring(State.Action)
	StatusLine.Text = "Status: " .. tostring(State.Status)
	NextLine.Text = "Next: " .. tostring(State.NextObjective)

	local pct = math.clamp(tonumber(State.ProgressPercent) or 0, 0, 100)
	ProgTitle.Text = string.format("DRAGONSTORM PROGRESS (%d%%)", pct)
	Tween:Create(BarFill, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(pct / 100, 0, 1, 0)
	}):Play()

	if State.ReqLine and State.ReqLine ~= "" then
		ReqLabel.Text = State.ReqLine
	else
		ReqLabel.Text = string.format(
			"Dragon Essence: %d / %d\nStorm Crystals: %d / %d\nDojo Scroll: %s",
			tonumber(State.EssenceCurrent) or 0, tonumber(State.EssenceMax) or 400,
			tonumber(State.CrystalsCurrent) or 0, tonumber(State.CrystalsMax) or 5,
			tostring(State.DojoScroll)
		)
	end

	local teamName = (plr.Team and plr.Team.Name) or "Sin bando"
	CoreLabel.Text = string.format(
		"_G.DS_CORE: %s | Team: %s\nTween Speed: %d studs/s\nAuto Marines: %s | Buso: ON",
		_G.DS_CORE and "READY" or "MISSING",
		teamName,
		tonumber(State.TweenSpeed) or DEFAULT_SPEED,
		State.AutoMarines and "ON" or "OFF"
	)

	SpeedBtn.Text = string.format("SPD: %d", tonumber(State.TweenSpeed) or DEFAULT_SPEED)

	if State.AutoMarines then
		TeamBtn.Text = "MARINES: ON"
		TeamBtn.BackgroundColor3 = Theme.EmeraldBg
		TeamBtn.TextColor3 = Theme.Emerald
		TeamStroke.Color = Theme.EmeraldBorder
	else
		TeamBtn.Text = "MARINES: OFF"
		TeamBtn.BackgroundColor3 = Theme.BgCardAlt
		TeamBtn.TextColor3 = Theme.TextMuted
		TeamStroke.Color = Theme.BorderNeutral
	end

	local lvl, beli, frags, mast = GetRealTimeStats()
	LvlVal.Text = FormatNumber(lvl)
	BeliVal.Text = "$ " .. FormatNumber(beli)
	FragVal.Text = FormatNumber(frags)
	MastLabel.Text = "MASTERY: " .. mast

	PillSummary.Text = string.format("%s | %s | $%s", State.Running and (pct .. "%") or "IDLE", State.Target, FormatNumber(beli))
	PillDot.BackgroundColor3 = State.Running and Theme.Emerald or Theme.Crimson

	if State.Running then
		StartBtn.Text = "AUTO: ON"
		StartBtn.BackgroundColor3 = Theme.EmeraldBg
		StartBtn.TextColor3 = Theme.Emerald
		StartStroke.Color = Theme.EmeraldBorder
	else
		StartBtn.Text = "AUTO: OFF"
		StartBtn.BackgroundColor3 = Theme.CrimsonBg
		StartBtn.TextColor3 = Theme.Crimson
		StartStroke.Color = Theme.CrimsonBorder
	end
end

-- Bucle principal conectado a _G.DS_CORE
local function FindEnemy()
	local enemies = workspace:FindFirstChild("Enemies")
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (enemies and root) then return nil end

	local best, bestDist = nil, math.huge
	for _, mob in ipairs(enemies:GetChildren()) do
		if not State.CustomTargetName or mob.Name == State.CustomTargetName then
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local mRoot = mob:FindFirstChild("HumanoidRootPart")
			if hum and mRoot and hum.Health > 0 then
				local d = (root.Position - mRoot.Position).Magnitude
				if d < bestDist then
					best, bestDist = mob, d
				end
			end
		end
	end
	return best
end

-- Bucle principal: refleja main.lua y, si no está activo, permite el farm clásico.
local function mirrorMainState()
	local st = _G.DS_STATE
	if not st then return end
	local info = PHASES[st.step]
	State.CurrentStep = st.step
	State.Stage = st.label or (info and info.label) or tostring(st.step or State.Stage)
	State.Action = st.msg or State.Action
	State.Target = st.target or State.Target
	State.NextObjective = st.msg or State.NextObjective
	State.Status = st.status or State.Status
	State.ProgressPercent = st.progress or (info and info.pct) or State.ProgressPercent
	State.ReqLine = st.req or State.ReqLine
	State.EssenceCurrent = st.breath or State.EssenceCurrent
	State.EssenceMax = 400
	State.CrystalsCurrent = st.scales or State.CrystalsCurrent
	State.CrystalsMax = 5
	State.DojoScroll = st.belt or State.DojoScroll
end

task.spawn(function()
	while ScreenGui.Parent do
		if State.AutoMarines and _G.DS_CORE and _G.DS_CORE.isMarines and not _G.DS_CORE.isMarines() then
			_G.DS_CORE.selectMarines(false)
		end

		if _G.DS_MAIN or DS.loading then
			-- main.lua está al mando: solo reflejamos el paso actual en el HUD.
			mirrorMainState()
			State.Running = true
		elseif State.Mode == "dragonstorm" and State.Running then
			-- main.lua se detuvo (terminó, falló o alguien puso _G.DS_MAIN = false).
			State.Running = false
			State.Mode = "idle"
			local st = _G.DS_STATE
			if st and st.step == "done" then
				State.Stage = "Dragonstorm completado"
				State.ProgressPercent = 100
				State.Status = "¡Dragonstorm listo!"
			else
				State.Stage = "Standby"
				State.Action = "main se detuvo"
				State.Status = "Revisa la consola para el motivo"
			end
			if _G.DS_CORE and _G.DS_CORE.unhover then pcall(_G.DS_CORE.unhover) end
		elseif State.Running and State.Mode == "farm" and _G.DS_CORE then
			-- Farm clásico del Hub (opcional; el modo por defecto es Dragonstorm).
			local mob = FindEnemy()
			if mob then
				local mRoot = mob:FindFirstChild("HumanoidRootPart")
				local hum = mob:FindFirstChildOfClass("Humanoid")
				local char = plr.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")

				if mRoot and hum and root then
					State.Stage = "Dragonstorm Auto Farm"
					State.Target = mob.Name
					State.Action = "Flying & Attacking"
					State.Status = string.format("HP: %d/%d", math.floor(hum.Health), math.floor(hum.MaxHealth))

					local dist = (root.Position - mRoot.Position).Magnitude
					if dist > 16 then
						_G.DS_CORE.flyTo(mRoot.Position + Vector3.new(0, 8, 0), State.TweenSpeed, function()
							return not State.Running or not mob.Parent or hum.Health <= 0
						end)
					end

					if State.Running and mob.Parent and hum.Health > 0 then
						_G.DS_CORE.hover(mRoot, 8)
						_G.DS_CORE.bring(mob, 5, 250)
						_G.DS_CORE.punch()
					end
				end
			else
				_G.DS_CORE.unhover()
				State.Target = State.CustomTargetName or "Buscando objetivo..."
				State.Action = "Scanning Enemies"
				State.Status = "No target nearby"
			end
		else
			if _G.DS_CORE and _G.DS_CORE.unhover then
				pcall(_G.DS_CORE.unhover)
			end
		end
		task.wait(0.15)
	end
end)

-- Botones y minimizar/restaurar
local isOpen = true
local fullSize = MainFrame.Size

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
end

-- ───────── Controlador Dragonstorm (delega en main.lua del repo) ─────────
local function stopDragonstormFlags()
	_G.DS_MAIN = false
	_G.DS_RUN, _G.HU_RUN, _G.FE_RUN, _G.DJ_RUN = false, false, false, false
	_G.CB_RUN, _G.DS_SCALES_RUN, _G.DH_RUN, _G.MG_RUN = false, false, false, false
	_G.TT_RUN, _G.PH_RUN, _G.DS_CRAFT_RUN = false, false, false
end

local function StartDragonstorm()
	if _G.DS_MAIN then return end -- ya está corriendo
	DS.loading = true
	State.Mode = "dragonstorm"
	State.Stage = "Descargando main.lua..."
	State.Action = "HttpGet main.lua"
	State.Status = "Conectando con el repo..."
	RefreshHUD()

	local ok, src = pcall(function() return game:HttpGet(MAIN_URL) end)
	if not ok or type(src) ~= "string" or src:sub(1, 3) == "404" then
		DS.loading = false
		State.Running = false
		State.Stage = "Error"
		State.Status = "No pude descargar main.lua (¿ya está subido a GitHub?)"
		warn("[Hub] " .. State.Status)
		RefreshHUD()
		return
	end

	local fn, err = loadstring(src)
	if not fn then
		DS.loading = false
		State.Running = false
		State.Status = "main.lua con error: " .. tostring(err)
		warn("[Hub] " .. State.Status)
		RefreshHUD()
		return
	end

	DS.loaded = true
	task.spawn(function()
		local okr, errr = pcall(fn)
		DS.loading = false
		if not okr then
			State.Running = false
			State.Status = "main.lua falló: " .. tostring(errr)
			warn("[Hub] " .. State.Status)
		elseif not _G.DS_MAIN then
			State.Running = false
			State.Status = "main se detuvo (mira la consola)"
		else
			State.Status = "main.lua ejecutándose"
		end
		RefreshHUD()
	end)
end

local function StopDragonstorm()
	stopDragonstormFlags()
	State.Mode = "idle"
	State.Stage = "Standby"
	State.Target = "Ninguno"
	State.Action = "Paused"
	State.Status = "Detenido por el usuario"
	if _G.DS_CORE and _G.DS_CORE.disable then pcall(_G.DS_CORE.disable) end
end

StartBtn.MouseButton1Click:Connect(function()
	State.Running = not State.Running
	if State.Running then
		StartDragonstorm()
	else
		StopDragonstorm()
	end
	RefreshHUD()
end)

TeamBtn.MouseButton1Click:Connect(function()
	State.AutoMarines = not State.AutoMarines
	if _G.DS_CORE then
		_G.DS_CORE.autoTeam(State.AutoMarines)
		if State.AutoMarines then
			_G.DS_CORE.selectMarines(true)
			FooterLabel.Text = "Divinity Hub • Auto Marines activado"
		else
			FooterLabel.Text = "Divinity Hub • Auto Marines desactivado"
		end
	end
	RefreshHUD()
end)

SpeedBtn.MouseButton1Click:Connect(function()
	local speeds = { 180, 220, 260, 300 }
	local nextIdx = 2
	for i, s in ipairs(speeds) do
		if s == State.TweenSpeed then
			nextIdx = (i % #speeds) + 1
			break
		end
	end
	State.TweenSpeed = speeds[nextIdx]
	FooterLabel.Text = "Divinity Hub • Tween Speed: " .. tostring(State.TweenSpeed) .. " • Auto Marines: " .. (State.AutoMarines and "ON" or "OFF")
	RefreshHUD()
end)

MinBtn.MouseButton1Click:Connect(function() SetOpen(false) end)
PillToggleBtn.MouseButton1Click:Connect(function() SetOpen(not isOpen) end)
PillSummary.MouseButton1Click:Connect(function() SetOpen(not isOpen) end)

CloseBtn.MouseButton1Click:Connect(function()
	State.Running = false
	stopDragonstormFlags()
	if _G.DS_CORE then pcall(_G.DS_CORE.destroy) end
	ScreenGui:Destroy()
end)

CopyBtn.MouseButton1Click:Connect(function()
	local lvl, beli, frags = GetRealTimeStats()
	local txt = string.format(
		"[Divinity Hub]\nLevel: %s | Beli: $%s | Fragments: %s\nStage: %s | Target: %s | Tween: %d | Marines: %s",
		FormatNumber(lvl), FormatNumber(beli), FormatNumber(frags), State.Stage, State.Target, State.TweenSpeed, State.AutoMarines and "ON" or "OFF"
	)
	if setclipboard then
		setclipboard(txt)
		FooterLabel.Text = "Log copied to clipboard!"
	else
		print(txt)
		FooterLabel.Text = "Log printed to console"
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
				if input.UserInputState == Enum.UserInputState.End then dragging = false end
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
			"%s (@%s) | Session: %dd %dh %dm %ds | Ping: %dms | FPS: %d",
			plr.DisplayName, plr.Name, d, h, m, s, ping, fps
		)
		RefreshHUD()
	end
end)
