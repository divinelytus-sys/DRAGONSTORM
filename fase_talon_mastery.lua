-- fase_talon_mastery.lua (Para Divinity Hub)
-- Sube Dragon Talon a maestría 500 en Isla de Chocolate con check constante antes de farmear Dragon Scales.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local plr = Players.LocalPlayer

local CFG = {
    TARGET_MASTERY = 500,
    CHOCOLATE_POS  = CFrame.new(233.2, 24.8, -12136.5), -- Centro de Isla de Chocolate (Third Sea)
    CHOCOLATE_MOBS = {"Cocoa Warrior", "Chocolate Bar Battler", "Sweet Thief", "Candy Rebel"},
    CHECK_RATE     = 0.5, -- Check constante cada 0.5s
}

local M = {}
M.Active = false

-- 1. Check constante de maestría real de Dragon Talon
function M.getTalonMastery()
    local char = plr.Character
    local bp = plr:FindFirstChild("Backpack")
    for _, container in ipairs({char, bp}) do
        if container then
            local tool = container:FindFirstChild("Dragon Talon")
            if tool then
                local lvl = tool:FindFirstChild("Level") or tool:FindFirstChild("Mastery")
                if lvl and lvl:IsA("ValueBase") then
                    return tonumber(lvl.Value) or 0
                end
            end
        end
    end
    return -1 -- Retorna -1 si aún no tienes Dragon Talon comprado
end

-- 2. Equipa Dragon Talon automáticamente
local function equipTalon()
    local char = plr.Character
    local bp = plr:FindFirstChild("Backpack")
    if not char or not bp then return end
    if not char:FindFirstChild("Dragon Talon") then
        local tool = bp:FindFirstChild("Dragon Talon")
        if tool and char:FindFirstChildOfClass("Humanoid") then
            char:FindFirstChildOfClass("Humanoid"):EquipTool(tool)
        end
    end
end

-- 3. Busca el mob más cercano en Isla de Chocolate
local function getClosestChocolateMob()
    local enemies = workspace:FindFirstChild("Enemies")
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if not enemies or not root then return nil end

    local best, dist = nil, math.huge
    for _, v in ipairs(enemies:GetChildren()) do
        local hum = v:FindFirstChildOfClass("Humanoid")
        local hrp = v:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then
            for _, name in ipairs(CFG.CHOCOLATE_MOBS) do
                if v.Name:find(name) then
                    local d = (hrp.Position - root.Position).Magnitude
                    if d < dist then
                        dist = d
                        best = v
                    end
                end
            end
        end
    end
    return best
end

-- 4. Bucle principal con check constante
function M.run(Core)
    M.Active = true
    while M.Active do
        local mastery = M.getTalonMastery()

        -- Si no tienes Dragon Talon aún, devuelve el control a fase_huesos
        if mastery == -1 then
            warn("[Divinity Hub] Dragon Talon no detectado. Volviendo a fase_huesos...")
            M.Active = false
            return "NEED_TALON"
        end

        -- Si ya llegaste a 500, libera el paso para farmear Dragon Scales
        if mastery >= CFG.TARGET_MASTERY then
            print("[Divinity Hub] Dragon Talon al 500 completado. Pasando a Dragon Scales...")
            M.Active = false
            return "DONE"
        end

        -- Mantenerse en Isla de Chocolate y farmear
        local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        if root then
            local mob = getClosestChocolateMob()
            if mob and mob:FindFirstChild("HumanoidRootPart") then
                equipTalon()
                -- Posicionarse encima del mob (usa Core.tween si tu core.lua lo tiene)
                local targetCFrame = mob.HumanoidRootPart.CFrame * CFrame.new(0, 14, 0)
                if Core and type(Core.tween) == "function" then
                    Core.tween(targetCFrame)
                else
                    root.CFrame = targetCFrame
                end
                -- Activar ataque (usa tu función de FastAttack de core.lua si existe)
                if Core and type(Core.attack) == "function" then
                    Core.attack(mob)
                end
            else
                -- Si no hay mobs cargados cerca, ir al centro de Isla de Chocolate
                if (root.Position - CFG.CHOCOLATE_POS.Position).Magnitude > 250 then
                    if Core and type(Core.tween) == "function" then
                        Core.tween(CFG.CHOCOLATE_POS)
                    else
                        root.CFrame = CFG.CHOCOLATE_POS
                    end
                end
            end
        end

        task.wait(CFG.CHECK_RATE)
    end
end

return M
