-- Dragonstorm | Farmear Dragon Scales (Hydra Island, Third Sea)
-- Mobs: Dragon Crew Warrior y Dragon Crew Archer
-- Por defecto junta 10 (5 para Dragonstorm + margen). Ajusta con _G.DS_SCALES_TARGET
-- Para parar: _G.DS_SCALES_RUN = false

if _G.DS_SCALES_LOADED then _G.DS_SCALES_RUN = false task.wait(0.3) end
_G.DS_SCALES_LOADED = true
_G.DS_SCALES_RUN = true

local Core = _G.DS_CORE
if not Core then
    _G.DS_SCALES_RUN = false
    warn("[Scales] Falta core.lua (ejecuta main.lua)")
    return
end

local CFG = {
    TARGET       = tonumber(_G.DS_SCALES_TARGET) or 10,
    TOOLS        = {"Dragon Talon", "Dragon Claw"},
    HEIGHT       = 20,
    SPEED        = 250,
    TRAVEL_SPEED = 180,
    CLICK_DELAY  = 0.06,
    BRING_COUNT  = 4,
    BRING_RANGE  = 150,
}

local NAMES = {["Dragon Crew Warrior"] = true, ["Dragon Crew Archer"] = true}
local SPAWNS = {
    Vector3.new(6241.9951171875, 51.522083282471, -1243.9771728516),
    Vector3.new(6488.9155273438, 383.38375854492, -110.66246032715),
}

local Players = game:GetService("Players")
local VUser   = game:GetService("VirtualUser")
local plr     = Players.LocalPlayer

plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

pcall(function() sethiddenproperty(plr, "SimulationRadius", math.huge) end)

local function clean(n) return (tostring(n):gsub(" %p?Lv%.? %d+%p?", "")) end

local function nearest(root)
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        if NAMES[clean(e.Name)] then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local d = (r.Position - root.Position).Magnitude
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    return best
end

local function ensureTool(char, hum)
    for _, n in ipairs(CFG.TOOLS) do
        if char:FindFirstChild(n) then return true end
    end
    for _, n in ipairs(CFG.TOOLS) do
        local t = plr.Backpack:FindFirstChild(n)
        if t then pcall(function() hum:EquipTool(t) end) task.wait(0.4) return char:FindFirstChild(n) ~= nil end
    end
    return false
end

local target, attacking, spawnIdx = nil, false, 1

local function step()
    attacking = false
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root) or hum.Health <= 0 then target = nil return end

    local have = Core.itemCount("Dragon Scale")
    if have >= CFG.TARGET then
        _G.DS_SCALES_RUN = false
        warn("[Scales] Listo: " .. have .. " Dragon Scales")
        return
    end

    if not ensureTool(char, hum) then
        _G.DS_SCALES_RUN = false
        warn("[Scales] No tengo Dragon Talon ni Dragon Breath")
        return
    end

    target = nearest(root)
    if not target then
        Core.unhover()
        local pos = SPAWNS[spawnIdx]
        if (root.Position - pos).Magnitude > 60 then
            Core.flyTo(CFrame.new(pos + Vector3.new(0, CFG.HEIGHT, 0)), CFG.TRAVEL_SPEED,
                function() return not _G.DS_SCALES_RUN or nearest(root) ~= nil end)
        else
            spawnIdx = spawnIdx % #SPAWNS + 1
            task.wait(0.5)
        end
        return
    end

    repeat
        char = plr.Character
        hum  = char and char:FindFirstChildOfClass("Humanoid")
        root = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and root) or hum.Health <= 0 or not _G.DS_SCALES_RUN then break end
        if not ensureTool(char, hum) then break end
        local th = target and target.Parent and target:FindFirstChild("Humanoid")
        local tr = target and target.Parent and target:FindFirstChild("HumanoidRootPart")
        if not (th and tr and th.Health > 0) then break end

        if (root.Position - tr.Position).Magnitude > 55 then
            attacking = false
            Core.unhover()
            Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED,
                function() return not _G.DS_SCALES_RUN or not (target.Parent and th.Health > 0) end)
        else
            Core.bring(target, CFG.BRING_COUNT, CFG.BRING_RANGE)
            Core.hover(tr, CFG.HEIGHT)
            Core.buso()
            attacking = true
        end
        task.wait(0.08)
    until not _G.DS_SCALES_RUN or not (target and target.Parent and target:FindFirstChild("Humanoid") and target.Humanoid.Health > 0)

    attacking = false
    Core.unhover()
    target = nil
end

task.spawn(function()
    while _G.DS_SCALES_RUN do
        if attacking then
            if not Core.punch() then VUser:ClickButton1(Vector2.new()) end
        end
        task.wait(CFG.CLICK_DELAY)
    end
end)

Core.enable()

task.spawn(function()
    while _G.DS_SCALES_RUN do
        local ok, err = pcall(step)
        if not ok then warn("[Scales] " .. tostring(err)) end
        task.wait(0.12)
    end
    Core.disable()
    print("[Scales] detenido")
end)
