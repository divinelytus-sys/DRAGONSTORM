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

-- ───────── API ─────────
function Core.noclip(on) noclipOn = on and true or false end

function Core.enable()
    Core.noclip(true)
end

function Core.disable()
    Core.noclip(false)
end

-- vuela en línea recta (atravesando todo) hasta pos (Vector3 o CFrame)
-- shouldStop: función opcional; si devuelve true se cancela el vuelo
-- Mueve el CFrame cuadro a cuadro (sin Tween ni BodyVelocity, nada de Anchored)
function Core.flyTo(pos, speed, shouldStop)
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return false end

    local dest = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
    speed = speed or 100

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
    noclipOn = false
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
