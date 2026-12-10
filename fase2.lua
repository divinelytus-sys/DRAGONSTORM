-- Dragonstorm | Fase 2: farm de maestría (Dragon Talon)
-- Ligero: sin GUI, un solo loop, render 3D apagado (opcional)
-- Para parar: _G.DS_RUN = false

if _G.DS_LOADED then _G.DS_RUN = false task.wait(0.25) end
_G.DS_LOADED = true
_G.DS_RUN = true

local CFG = {
    TOOL      = "Dragon Talon",  -- nombre en código de Dragon Talon
    TARGET    = 500,             -- maestría meta de Dragon Talon
    SKILLS    = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    USE_SKILLS  = false, -- false = solo golpes normales, true = también skills
    CLICK_DELAY = 0.06,  -- seg entre golpes
    HEIGHT    = 20,               -- altura sobre el ancla (te quedas quieto)
    SPEED     = 250,             -- velocidad al farmear (ir hacia los mobs)
    TRAVEL_SPEED = 180,          -- velocidad al viajar entre islas
    NO_RENDER = false,  -- true = pantalla negra (menos lag/batería)
    HYDRA     = true,   -- en el Third Sea farmea Hydra Island (Dragon Crew) para sacar Dragon Scales
    CHOCOLATE = false,  -- true = Isla de Chocolate en vez de Hydra
    PULL_COUNT    = 4,   -- cuántos mobs cercanos se juntan a la vez
    PULL_RANGE    = 150, -- radio máximo para juntar mobs
    RELOCATE_AFTER = 10, -- seg sin mobs cerca antes de moverse a otro punto
    PLAN_EVERY    = 8,   -- seg entre recalcular la misión/objetivo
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

local function press(key)
    VIM:SendKeyEvent(true, key, false, game)
    VIM:SendKeyEvent(false, key, false, game)
end

local attacking = false
local target, planSpawns, planFilter
local lastPlan, spawnIdx = 0, 1

local HYDRA_MOBS = { ["Dragon Crew Warrior"] = true, ["Dragon Crew Archer"] = true }
local HYDRA_SPAWNS = {
    Vector3.new(6619.22, 56.98, -781.64),
    Vector3.new(6186.10, 56.98, -1013.68),
    Vector3.new(6695.01, 56.98, -1434.23),
}

-- elige qué mobs farmear: Hydra Island (Dragon Scales), Chocolate o mejor del nivel
local function buildPlan()
    local C = _G.DS_CORE
    if not C then return end
    if CFG.HYDRA and C.thirdSea and C.thirdSea() then
        planSpawns = HYDRA_SPAWNS
        planFilter = function(e) return HYDRA_MOBS[C.cleanName(e.Name)] == true end
        if spawnIdx > #planSpawns then spawnIdx = 1 end
        return
    end
    if CFG.CHOCOLATE and C.chocolate then
        local mob, pos, spawns = C.chocolate()
        if mob then
            local list = (spawns and #spawns > 0 and spawns) or (pos and {pos} or {})
            planSpawns = list
            planFilter = function(e) return C.isChocMob(e.Name) end
            if spawnIdx > #planSpawns then spawnIdx = 1 end
            return
        end
    end
    if C.levelMob then
        local mob, pos = C.levelMob()
        if mob then
            local list = (C.findSpawns and C.findSpawns(mob)) or {}
            if #list == 0 and pos then list = {pos} end
            planSpawns = list
            planFilter = function(e) return C.cleanName(e.Name) == mob end
            if spawnIdx > #planSpawns then spawnIdx = 1 end
        end
    end
end

local function nearestEnemy(root)
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return nil end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if h and r and h.Health > 0 and (not planFilter or planFilter(e)) then
            local d = (r.Position - root.Position).Magnitude
            if not bestD or d < bestD then best, bestD = e, d end
        end
    end
    return best
end

local function isAlive(e)
    local h = e and e.Parent and e:FindFirstChild("Humanoid")
    local r = e and e.Parent and e:FindFirstChild("HumanoidRootPart")
    return h and r and h.Health > 0
end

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

    local C = _G.DS_CORE
    if not C then return end

    if not planSpawns or os.clock() - lastPlan > CFG.PLAN_EVERY then
        lastPlan = os.clock()
        buildPlan()
    end

    target = nearestEnemy(root)
    if not target then
        C.unhover()
        local pos = planSpawns and planSpawns[spawnIdx]
        if pos then
            if (root.Position - pos).Magnitude > 80 then
                C.flyTo(CFrame.new(pos + Vector3.new(0, CFG.HEIGHT, 0)), CFG.TRAVEL_SPEED,
                    function() return not _G.DS_RUN or nearestEnemy(root) ~= nil end)
            else
                spawnIdx = spawnIdx % #planSpawns + 1
                task.wait(0.4)
            end
        end
        return
    end

    -- esperar hasta que este enemigo muera antes de pasar a otro
    repeat
        char = plr.Character
        hum  = char and char:FindFirstChildOfClass("Humanoid")
        root = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and root) or hum.Health <= 0 or not _G.DS_RUN then break end
        if not char:FindFirstChild(CFG.TOOL) then break end
        if not isAlive(target) then break end

        local tr = target:FindFirstChild("HumanoidRootPart")
        if not tr then break end

        if (root.Position - tr.Position).Magnitude > 55 then
            attacking = false
            C.unhover()
            C.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED,
                function() return not _G.DS_RUN or not isAlive(target) end)
        else
            C.bring(target, CFG.PULL_COUNT, CFG.PULL_RANGE)
            C.hover(tr, CFG.HEIGHT)
            C.buso()
            attacking = true
            if CFG.USE_SKILLS then
                for _, k in ipairs(CFG.SKILLS) do press(k) end
            end
        end
        task.wait(0.08)
    until not _G.DS_RUN or not isAlive(target)

    attacking = false
    C.unhover()
    target = nil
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
