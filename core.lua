-- Dragonstorm | core: vuelo, intangible (noclip) y anti stun
-- Lo carga main.lua primero; los demás módulos lo usan desde _G.DS_CORE
-- Para quitarlo: _G.DS_CORE.destroy()

if _G.DS_CORE then pcall(_G.DS_CORE.destroy) end

local Players = game:GetService("Players")
local RunSvc  = game:GetService("RunService")
local Tween   = game:GetService("TweenService")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer

local Core = {}
local noclipOn, stunOn = false, false
local conns = {}

-- nombres de valores que usa el juego para el stun (agrega más si hace falta)
Core.STUN_NAMES = {"Stun", "Stunned"}

-- ───────── noclip ─────────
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

-- ───────── anti stun ─────────
local function clearValue(v)
    if v:IsA("BoolValue") then
        if v.Value then v.Value = false end
    elseif v:IsA("NumberValue") or v:IsA("IntValue") then
        if v.Value ~= 0 then v.Value = 0 end
    end
end

local last = 0
conns.stun = RunSvc.Heartbeat:Connect(function()
    if not stunOn or os.clock() - last < 0.1 then return end
    last = os.clock()
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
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

-- ───────── hover (quedarse encima de un objetivo, suave) ─────────
local holding, hoverPart, hoverH = false, nil, 8

conns.hover = RunSvc.Heartbeat:Connect(function()
    if not holding then return end
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    if hoverPart and hoverPart.Parent then
        local pos = hoverPart.Position + Vector3.new(0, hoverH, 0)
        -- solo giro horizontal: el personaje se ve derecho, no mirando al piso
        local look = root.CFrame.LookVector
        look = Vector3.new(look.X, 0, look.Z)
        if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
        root.CFrame = CFrame.lookAt(pos, pos + look)
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
end)

-- ───────── API ─────────
function Core.noclip(on) noclipOn = on and true or false end
function Core.antiStun(on) stunOn = on and true or false end

function Core.enable()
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

-- se queda sobre "part" a "height" studs, actualizado cada frame
function Core.hover(part, height)
    hoverPart, hoverH, holding = part, height or 8, true
end

function Core.unhover()
    holding, hoverPart = false, nil
end

-- vuela en línea recta (atravesando todo) hasta pos (Vector3 o CFrame)
-- shouldStop: función opcional; si devuelve true se cancela el vuelo
function Core.flyTo(pos, speed, shouldStop)
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return false end

    local dest = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
    local dist = (root.Position - dest.Position).Magnitude
    if dist < 1 then return true end

    local prev = noclipOn
    noclipOn = true
    holding, hoverPart = false, nil -- no pelear con el vuelo

    local bv = Instance.new("BodyVelocity")
    bv.Velocity = Vector3.zero
    bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bv.Parent = root

    local tw = Tween:Create(root, TweenInfo.new(dist / (speed or 200), Enum.EasingStyle.Linear), {CFrame = dest})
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

-- ───────── golpes (hitbox expandida) ─────────
-- Igual que Banana: avisa al server con RegisterAttack y manda los enemigos
-- dentro de REACH con RegisterHit. Así el golpe ignora la hitbox normal.
-- Si los remotes no cargan, usa el controlador viejo como respaldo.
Core.REACH = 55
Core.ATTACK_SPEED = 1.5 -- velocidad de golpes: 1 = normal, 1.5 = 50% más rápido (más alto = más riesgo de kick)
Core.BASE_DELAY = 0.3   -- seg entre golpes a velocidad 1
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
    if net.attack and net.hit then print("[Core] hitbox expandida lista") end
end)

local HITPARTS = {"UpperTorso", "Head", "LowerTorso", "RightUpperArm", "LeftUpperArm"}
local function collectHits(root)
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    local list = {}
    for _, e in ipairs(enemies:GetChildren()) do
        local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if h and r and h.Health > 0 and (r.Position - root.Position).Magnitude <= Core.REACH then
            for _, n in ipairs(HITPARTS) do
                local p = e:FindFirstChild(n)
                if p then list[#list + 1] = {e, p} break end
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

    -- respaldo: controlador de combate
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

-- ───────── bring: junta mobs del mismo tipo bajo el objetivo ─────────
local ignored = setmetatable({}, {__mode = "k"})
local brought = setmetatable({}, {__mode = "k"})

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

-- mobs fijados: posición fija bajo el objetivo, sin moverse
local pinned, center, centerFor = {}, nil, nil

local simSet = false
function Core.bring(target, count, range)
    count, range = count or 5, range or 250
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local enemies = workspace:FindFirstChild("Enemies")
    local tr = target and target:FindFirstChild("HumanoidRootPart")
    if not (root and enemies and tr) then return end
    if (root.Position - tr.Position).Magnitude > 60 then return end -- solo cuando ya estás cerca

    if not simSet then
        simSet = true
        pcall(function() sethiddenproperty(plr, "SimulationRadius", math.huge) end)
    end

    noCollide(target)
    if centerFor ~= target then
        centerFor, center, pinned = target, tr.CFrame, {}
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
                    brought[e] = {t = os.clock(), hp = h.Health}
                    noCollide(e)
                elseif os.clock() - b.t > 2.5 then
                    -- si en 2.5 seg no le bajó la vida, lo deja en paz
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

-- Buso Haki: revisa que esté activo y lo reactiva si lo apagan.
-- El remote "Buso" alterna, así que solo se llama cuando de verdad está apagado
-- y con espera de 2 seg para no apagarlo por error mientras replica.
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
        task.wait(1)
    end
end)

-- ───────── Isla de Chocolate (para subir maestría de estilos) ─────────
Core.CHOCOLATE = {["Cocoa Warrior"] = true, ["Chocolate Bar Battler"] = true}
local THIRD_SEA = {[7449423635] = true, [100117331123089] = true}
local EXCLUDED = {BartiloQuest = true, Trainees = true, MarineQuest = true, CitizenQuest = true}

local function cleanName(n) return (tostring(n):gsub(" %p?Lv%.? %d+%p?", "")) end
Core.cleanName = cleanName
function Core.isChocMob(name) return Core.CHOCOLATE[cleanName(name)] == true end

local function findSpawn(mob)
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local spawns = origin and origin:FindFirstChild("EnemySpawns")
    if spawns then
        for _, p in ipairs(spawns:GetChildren()) do
            if p:IsA("BasePart") and cleanName(p.Name) == mob then return p.Position end
        end
    end
    if getnilinstances then
        for _, p in ipairs(getnilinstances()) do
            if p:IsA("BasePart") and cleanName(p.Name) == mob then return p.Position end
        end
    end
end

-- devuelve mob, posición de spawn del mob de misión más alto que tu nivel permite (filtrado por "only")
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
                        if count > 1 and (not only or only[mob]) then cands[#cands + 1] = {mob = mob, req = q.LevelReq} end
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

-- Isla de Chocolate: solo en el Third Sea y con nivel suficiente; si no, devuelve nil (farmeo normal)
local chocCache, chocT = nil, -10
function Core.chocolate()
    if not THIRD_SEA[game.PlaceId] then return end
    if os.clock() - chocT > 5 then
        chocT = os.clock()
        local mob, pos = Core.levelMob(Core.CHOCOLATE)
        chocCache = mob and {mob, pos} or false
        if mob then print("[Core] Isla de Chocolate: " .. mob) end
    end
    if chocCache then return chocCache[1], chocCache[2] end
end

function Core.destroy()
    for _, c in pairs(conns) do c:Disconnect() end
    noclipOn, stunOn, holding, busoOn, alive = false, false, false, false, false
    _G.DS_CORE = nil
end

_G.DS_CORE = Core
print("[Core] listo (vuelo + noclip + anti stun)")
