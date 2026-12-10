-- Dragonstorm | Fase 1: farm de maestría (Dragon Breath)
-- Ligero: sin GUI, un solo loop, render 3D apagado (opcional)
-- Para parar: _G.DS_RUN = false

if _G.DS_LOADED then _G.DS_RUN = false task.wait(0.25) end
_G.DS_LOADED = true
_G.DS_RUN = true

local CFG = {
    TOOL      = "Dragon Claw",   -- nombre en código de Dragon Breath
    TARGET    = 400,             -- maestría meta de Dragon Breath
    SKILLS    = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    USE_SKILLS  = false, -- false = solo golpes normales, true = también skills
    CLICK_DELAY = 0.06,  -- seg entre golpes
    BRING       = true,  -- junta mobs del mismo tipo bajo el objetivo
    BRING_COUNT = 5,
    BRING_RANGE = 250,
    CHOC_COUNT  = 60,   -- en Isla de Chocolate: junta todos los mobs de la isla
    CHOC_RANGE  = 1500,
    HEIGHT    = 20,               -- altura sobre el enemigo
    SPEED     = 250,             -- velocidad al farmear (ir hacia los mobs)
    TRAVEL_SPEED = 180,          -- velocidad al viajar entre islas
    NO_RENDER = false,  -- true = pantalla negra (menos lag/batería)
    CHOCOLATE = true,   -- en el Third Sea con nivel 2300+, farmea en la Isla de Chocolate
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

local function nearest(root, only)
    local best, bestDist
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if h and r and h.Health > 0 and (not only or (_G.DS_CORE and _G.DS_CORE.isChocMob(e.Name))) then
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

local attacking = false

local function step()
    attacking = false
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
    local cMob, cPos
    if CFG.CHOCOLATE and _G.DS_CORE then cMob, cPos = _G.DS_CORE.chocolate() end

    local alive = target and target.Parent and target:FindFirstChild("Humanoid")
        and target.Humanoid.Health > 0 and target:FindFirstChild("HumanoidRootPart")
        and (not cMob or _G.DS_CORE.isChocMob(target.Name))
    if not alive then
        target = nearest(root, cMob)
        if not target and cPos and (root.Position - cPos).Magnitude > 80 then
            _G.DS_CORE.flyTo(CFrame.new(cPos + Vector3.new(0, CFG.HEIGHT, 0)), CFG.TRAVEL_SPEED, function() return not _G.DS_RUN end)
        end
        return
    end

    local tr = target.HumanoidRootPart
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
    if CFG.BRING and _G.DS_CORE then _G.DS_CORE.bring(target, cMob and CFG.CHOC_COUNT or CFG.BRING_COUNT, cMob and CFG.CHOC_RANGE or CFG.BRING_RANGE) end

    if _G.DS_CORE then
        _G.DS_CORE.hover(tr, CFG.HEIGHT)
    else
        root.CFrame = CFrame.lookAt(tr.Position + Vector3.new(0, CFG.HEIGHT, 0), tr.Position)
        root.AssemblyLinearVelocity = Vector3.zero
    end

    -- atacar
    if _G.DS_CORE then _G.DS_CORE.buso() end
    attacking = true
    if CFG.USE_SKILLS then
        for _, k in ipairs(CFG.SKILLS) do press(k) end
    end
end

-- golpes rápidos, aparte del loop principal
task.spawn(function()
    while _G.DS_RUN do
        if attacking then
            if not (_G.DS_CORE and _G.DS_CORE.punch()) then
                VUser:ClickButton1(Vector2.new())
            end
        end
        task.wait(CFG.CLICK_DELAY)
    end
end)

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
