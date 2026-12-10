-- Dragonstorm | core: vuelo, intangible (noclip) y anti stun
-- Lo carga main.lua primero; los demás módulos lo usan desde _G.DS_CORE
-- Para quitarlo: _G.DS_CORE.destroy()

if _G.DS_CORE then pcall(_G.DS_CORE.destroy) end

local Players = game:GetService("Players")
local RunSvc  = game:GetService("RunService")
local Tween   = game:GetService("TweenService")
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
end

function Core.disable()
    Core.noclip(false)
    Core.antiStun(false)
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

    local tw = Tween:Create(root, TweenInfo.new(dist / (speed or 250), Enum.EasingStyle.Linear), {CFrame = dest})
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

-- Buso Haki: se activa una vez por personaje (el remote "Buso" alterna, así que no se repite)
local busoChar = nil
function Core.buso()
    local char = plr.Character
    if not char or char == busoChar then return end
    busoChar = char
    if char:FindFirstChild("HasBuso") then return end -- ya está activo
    task.spawn(function()
        pcall(function()
            local RS = game:GetService("ReplicatedStorage")
            RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("Buso")
        end)
    end)
end

function Core.destroy()
    for _, c in pairs(conns) do c:Disconnect() end
    noclipOn, stunOn, holding = false, false, false
    _G.DS_CORE = nil
end

_G.DS_CORE = Core
print("[Core] listo (vuelo + noclip + anti stun)")
