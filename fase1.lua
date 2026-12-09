-- Dragonstorm | Fase 1: farm de maestría (Dragon Breath)
-- Ligero: sin GUI, un solo loop, render 3D apagado (opcional)
-- Para parar: _G.DS_RUN = false

if _G.DS_LOADED then _G.DS_RUN = false task.wait(0.5) end
_G.DS_LOADED = true
_G.DS_RUN = true

local CFG = {
    TOOL      = "Dragon Claw",   -- nombre en código de Dragon Breath
    TARGET    = 400,             -- maestría meta de Dragon Breath
    SKILLS    = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    USE_SKILLS = false,   -- false = solo clics (farm de mobs); true = también Z X C V (eventos marítimos)
    HEIGHT    = 9,               -- altura sobre el enemigo
    SPEED     = 150,             -- velocidad del tween (studs/s)
    HITBOX    = 60,              -- tamaño de la hitbox del enemigo (0 = no tocar)
    NO_RENDER = false,            -- apaga el render 3D (menos lag/batería)
}

local Players  = game:GetService("Players")
local Tween    = game:GetService("TweenService")
local RunSvc   = game:GetService("RunService")
local VIM      = game:GetService("VirtualInputManager")
local VUser    = game:GetService("VirtualUser")
local plr      = Players.LocalPlayer

-- anti AFK
plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

local function getTool()
    local char = plr.Character
    return (char and char:FindFirstChild(CFG.TOOL)) or plr.Backpack:FindFirstChild(CFG.TOOL)
end

local function mastery()
    local t = getTool()
    local lv = t and t:FindFirstChild("Level")
    return lv and lv.Value or nil
end

local function nearest(root)
    local best, bestDist
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if h and r and h.Health > 0 then
            local d = (r.Position - root.Position).Magnitude
            if not bestDist or d < bestDist then best, bestDist = e, d end
        end
    end
    return best
end

local function press(key)
    VIM:SendKeyEvent(true, key, false, game)
    VIM:SendKeyEvent(false, key, false, game)
end

local target

local function step()
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root) or hum.Health <= 0 then target = nil return end

    -- fin
    local m = mastery()
    if m and m >= CFG.TARGET then
        _G.DS_RUN = false
        warn("[Dragonstorm] Maestría lista: " .. m)
        return
    end

    -- equipar estilo
    if not char:FindFirstChild(CFG.TOOL) then
        local t = plr.Backpack:FindFirstChild(CFG.TOOL)
        if t then hum:EquipTool(t) end
        return
    end

    -- elegir enemigo
    local alive = target and target.Parent and target:FindFirstChild("Humanoid")
        and target.Humanoid.Health > 0 and target:FindFirstChild("HumanoidRootPart")
    if not alive then target = nearest(root) return end

    local tr = target.HumanoidRootPart
    if _G.DS_CORE and CFG.HITBOX > 0 then _G.DS_CORE.hitbox(target, CFG.HITBOX) end
    local dist = (root.Position - tr.Position).Magnitude

    -- ir hacia el enemigo
    if dist > 60 then
        local dest = tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0)
        if _G.DS_CORE then
            _G.DS_CORE.flyTo(dest, CFG.SPEED, function() return not _G.DS_RUN end)
        else
            local tw = Tween:Create(root, TweenInfo.new(dist / CFG.SPEED, Enum.EasingStyle.Linear), {CFrame = dest})
            tw:Play()
            tw.Completed:Wait()
        end
        return
    end

    -- quedarse encima mirando al enemigo
    local pos = tr.Position + Vector3.new(0, CFG.HEIGHT, 0)
    root.CFrame = CFrame.lookAt(pos, tr.Position)
    root.AssemblyLinearVelocity = Vector3.zero

    -- atacar
    -- el golpe lo da el fast attack de core (clics); las skills solo si USE_SKILLS = true
    if not _G.DS_CORE then VUser:ClickButton1(Vector2.new()) end
    if CFG.USE_SKILLS then
        for _, k in ipairs(CFG.SKILLS) do press(k) end
    end
end

if CFG.NO_RENDER then pcall(function() RunSvc:Set3dRenderingEnabled(false) end) end
if _G.DS_CORE then _G.DS_CORE.enable() end

task.spawn(function()
    while _G.DS_RUN do
        pcall(step)
        task.wait(0.12)
    end
    if _G.DS_CORE then _G.DS_CORE.disable() end
    if CFG.NO_RENDER then pcall(function() RunSvc:Set3dRenderingEnabled(true) end) end
end)
