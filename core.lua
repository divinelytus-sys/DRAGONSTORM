-- Dragonstorm | core: vuelo e intangible (noclip)
-- Lo carga main.lua primero; los demás módulos lo usan desde _G.DS_CORE
-- Para quitarlo: _G.DS_CORE.destroy()

if _G.DS_CORE then pcall(_G.DS_CORE.destroy) end

local Players = game:GetService("Players")
local RunSvc  = game:GetService("RunService")
local Tween   = game:GetService("TweenService")
local plr     = Players.LocalPlayer

local Core = {}
local noclipOn = false
local conns = {}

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

-- sin gravedad ni empujones mientras el módulo está activo (evita caer o trabarse)
conns.hold = RunSvc.Heartbeat:Connect(function()
    if not noclipOn then return end
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
end)

-- ───────── optimización gráfica (la pantalla se sigue viendo) ─────────
Core.OPT = {
    ENABLED   = true,
    QUALITY   = true,   -- calidad gráfica al mínimo
    SHADOWS   = true,   -- sin sombras ni niebla
    POSTFX    = true,   -- apaga blur, bloom, rayos de sol, etc.
    PARTICLES = true,   -- apaga partículas, humo, fuego, trails, beams
    MATERIALS = true,   -- materiales planos y sin reflejos
    WATER     = true,   -- agua sin olas ni reflejos
    FPS_CAP   = 30,     -- 0 = no tocar
}

local Lighting = game:GetService("Lighting")
local restore = {}

local PARTICLE = {ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true}
local POSTFX   = {BlurEffect = true, BloomEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true, ColorCorrectionEffect = true, Atmosphere = true}

local function lighten(o)
    local O = Core.OPT
    if O.PARTICLES and PARTICLE[o.ClassName] then
        o.Enabled = false
    elseif O.POSTFX and POSTFX[o.ClassName] then
        o.Enabled = false
    elseif O.MATERIALS and o:IsA("BasePart") and not o:IsA("Terrain") then
        o.CastShadow = false
        o.Reflectance = 0
        if o.Material ~= Enum.Material.ForceField then o.Material = Enum.Material.SmoothPlastic end
    end
end

function Core.optimize()
    local O = Core.OPT
    if not O.ENABLED then return end

    if O.QUALITY then
        pcall(function()
            restore.quality = settings().Rendering.QualityLevel
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
    end
    if O.SHADOWS then
        pcall(function()
            restore.shadows = Lighting.GlobalShadows
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 9e9
        end)
    end
    if O.WATER then
        pcall(function()
            local t = workspace.Terrain
            t.WaterWaveSize, t.WaterWaveSpeed, t.WaterReflectance = 0, 0, 0
        end)
    end
    if O.FPS_CAP and O.FPS_CAP > 0 then pcall(function() setfpscap(O.FPS_CAP) end) end

    -- recorrido por tandas para no congelar el juego
    task.spawn(function()
        for _, root in ipairs({Lighting, workspace}) do
            local n = 0
            for _, o in ipairs(root:GetDescendants()) do
                pcall(lighten, o)
                n += 1
                if n % 400 == 0 then task.wait() end
            end
        end
        print("[Core] optimización gráfica aplicada")
    end)

    -- lo que aparezca después (efectos de skills, mobs nuevos)
    conns.opt = workspace.DescendantAdded:Connect(function(o) pcall(lighten, o) end)
    conns.optL = Lighting.DescendantAdded:Connect(function(o) pcall(lighten, o) end)
end

-- ───────── mobs: hitbox ampliada y preparación (como el BringMob original) ─────────
Core.HITBOX = 60
local prepped = setmetatable({}, {__mode = "k"})

-- agranda la hitbox (HumanoidRootPart invisible y sin colisión) para que los golpes lleguen de lejos
function Core.hitbox(e, size)
    local r = e and e:FindFirstChild("HumanoidRootPart")
    if not r then return end
    size = size or Core.HITBOX
    if size <= 0 then return end
    if r.Size.X ~= size then r.Size = Vector3.new(size, size, size) end
    r.Transparency = 1
    r.CanCollide = false
end

-- una sola vez por mob: quieto, sin colisiones (no se apilan ni empujan), sin animaciones
function Core.prepMob(e, size)
    local h = e:FindFirstChildOfClass("Humanoid")
    local r = e:FindFirstChild("HumanoidRootPart")
    if not (h and r) then return end
    Core.hitbox(e, size)
    if prepped[e] then return end
    prepped[e] = true

    h.WalkSpeed, h.JumpPower = 0, 0
    for _, p in ipairs(e:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
    local an = h:FindFirstChildOfClass("Animator")
    if an then an:Destroy() end
    if not r:FindFirstChild("Lock") then
        local bv = Instance.new("BodyVelocity")
        bv.Name = "Lock"
        bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        bv.Velocity = Vector3.zero
        bv.Parent = r
    end
    pcall(function() h:ChangeState(Enum.HumanoidStateType.StrafingNoPhysics) end)
end

-- ───────── fast attack (método de as_1.lua) ─────────
-- Cada tick: RegisterAttack(delay) + RegisterHit(parte, {{enemigo, parte}, ...}, nil, nil, token)
-- Golpea a los MAX_HITS enemigos más cercanos dentro de RANGE (as_1 usa 50 de rango y 2 golpes).
Core.ATTACK = {
    DELAY    = 0,    -- 0 = un golpe por cuadro (como as_1); sube a 0.1-0.3 si ves problemas
    RANGE    = 60,   -- distancia máxima de golpe (as_1: 50)
    MAX_HITS = 2,    -- enemigos golpeados por tick (as_1: 2)
}

local RS = game:GetService("ReplicatedStorage")
local attackOn = false
local attackThread
local BODY_PARTS = {"RightLowerArm", "RightUpperArm", "LeftLowerArm", "LeftUpperArm", "RightHand", "LeftHand"}
local TOOL_TIPS = {Melee = true, Sword = true}

local regAttack, regHit
local function loadRemotes()
    if regAttack and regHit then return true end
    pcall(function()
        local net = RS:WaitForChild("Modules", 5):WaitForChild("Net", 5)
        regAttack = net:FindFirstChild("RE/RegisterAttack")
        -- igual que as_1: RegisterHit sale del módulo Net
        local ok, hit = pcall(function() return require(net):RemoteEvent("RegisterHit", true) end)
        regHit = (ok and hit) or net:FindFirstChild("RE/RegisterHit")
    end)
    return regAttack ~= nil and regHit ~= nil
end

local lastHaki = 0
local function attackTick()
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local tool = char and char:FindFirstChildOfClass("Tool")
    if not (root and hum and hum.Health > 0 and tool and TOOL_TIPS[tool.ToolTip]) then return end

    if not char:FindFirstChild("HasBuso") and os.clock() - lastHaki > 3 then
        lastHaki = os.clock()
        pcall(function() RS.Remotes.CommF_:InvokeServer("Buso") end)
    end

    if not loadRemotes() then return end
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return end

    -- enemigos vivos en rango, ordenados por distancia
    local list = {}
    for _, e in ipairs(enemies:GetChildren()) do
        if not e:GetAttribute("IsBoat") then
            local h, r = e:FindFirstChildOfClass("Humanoid"), e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if h and r and h.Health > 0 then
                local d = (r.Position - root.Position).Magnitude
                if d <= Core.ATTACK.RANGE then list[#list + 1] = {e, r, d} end
            end
        end
    end
    if #list == 0 then return end
    table.sort(list, function(x, y) return x[3] < y[3] end)

    local partName = BODY_PARTS[math.random(#BODY_PARTS)]
    local hits, first = {}, nil
    for i = 1, math.min(#list, Core.ATTACK.MAX_HITS) do
        local part = list[i][1]:FindFirstChild(partName) or list[i][2]
        hits[#hits + 1] = {list[i][1], part}
        first = first or part
    end

    regAttack:FireServer(Core.ATTACK.DELAY)
    regHit:FireServer(first, hits, nil, nil,
        tostring(plr.UserId):sub(2, 4) .. tostring(coroutine.running()):sub(11, 15))
end

function Core.fastAttack(on)
    attackOn = on and true or false
    if attackOn and not attackThread then
        attackThread = task.spawn(function()
            while attackOn do
                pcall(attackTick)
                local d = Core.ATTACK.DELAY
                if d > 0 then task.wait(d) else task.wait() end
            end
            attackThread = nil
        end)
    end
end

-- ───────── API ─────────
function Core.noclip(on) noclipOn = on and true or false end

function Core.enable()
    Core.noclip(true)
    Core.fastAttack(true)
end

function Core.disable()
    Core.noclip(false)
    Core.fastAttack(false)
end

-- vuela en línea recta (atravesando todo) hasta pos (Vector3 o CFrame)
-- shouldStop: función opcional; si devuelve true se cancela el vuelo
-- Mueve el CFrame cuadro a cuadro (sin Tween ni BodyVelocity, nada de Anchored)
function Core.flyTo(pos, speed, shouldStop)
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return false end

    local dest = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
    speed = speed or 150

    local prev = noclipOn
    noclipOn = true

    local ok = false
    while true do
        if not root.Parent or (shouldStop and shouldStop()) then break end
        local dt = RunSvc.Heartbeat:Wait()
        local delta = dest.Position - root.Position
        local dist = delta.Magnitude
        local stepLen = speed * dt
        if dist <= stepLen then
            root.CFrame = dest
            ok = true
            break
        end
        root.CFrame = root.CFrame + delta.Unit * stepLen
    end

    root.AssemblyLinearVelocity = Vector3.zero
    noclipOn = prev
    return ok
end

function Core.destroy()
    for _, c in pairs(conns) do c:Disconnect() end
    noclipOn, attackOn = false, false
    pcall(function()
        if restore.quality then settings().Rendering.QualityLevel = restore.quality end
        if restore.shadows ~= nil then Lighting.GlobalShadows = restore.shadows end
        if Core.OPT.FPS_CAP > 0 then setfpscap(60) end
    end)
    _G.DS_CORE = nil
end

_G.DS_CORE = Core
Core.optimize()
print("[Core] listo (vuelo + noclip)")
