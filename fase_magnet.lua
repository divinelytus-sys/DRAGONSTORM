-- Dragonstorm | Volcanic Magnet (Dragon Hunter / Hydra, Third Sea)
-- Necesita 10 Scrap Metal + 15 Blaze Ember y se craftea con RF/Craft.
-- Scrap Metal: Jungle Pirate / Musketeer Pirate (Deep Forest Island)
-- Si te faltan Blaze Embers, corre antes fase_dragon_hunter.lua.
-- Para parar: _G.MG_RUN = false

if _G.MG_LOADED then _G.MG_RUN = false task.wait(0.3) end
_G.MG_LOADED = true
_G.MG_RUN = true

local Core = _G.DS_CORE
if not Core then
    _G.MG_RUN = false
    warn("[Magnet] Falta core.lua (ejecuta main.lua)")
    return
end

local CFG = {
    SCRAP        = 10,
    EMBER        = 15,
    TOOLS        = {"Dragon Talon", "Dragon Claw"},
    NAMES        = {["Jungle Pirate"] = true, ["Musketeer Pirate"] = true},
    SPAWNS       = {
        Vector3.new(-11982.221679688, 376.32522583008, -10451.415039063),
        Vector3.new(-13282.3046875, 496.23684692383, -9565.150390625),
    },
    HEIGHT       = 20,
    SPEED        = 250,
    TRAVEL_SPEED = 180,
    CLICK_DELAY  = 0.06,
    BRING_COUNT  = 4,
    BRING_RANGE  = 150,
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

local function nearest(root)
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        if CFG.NAMES[clean(e.Name)] then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local d = (r.Position - root.Position).Magnitude
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    return best
end

local function tryCraft()
    warn("[Magnet] crafteando Volcanic Magnet...")
    local ok, res = Core.craft("Volcanic Magnet", 1)
    print("[Magnet] Craft:", ok, res)
    task.wait(2)
    if Core.findItem("Volcanic Magnet") then
        _G.MG_RUN = false
        warn("[Magnet] ¡Volcanic Magnet listo!")
        return true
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

    if Core.findItem("Volcanic Magnet") then
        _G.MG_RUN = false
        warn("[Magnet] Ya tienes Volcanic Magnet")
        return
    end

    local scrap  = Core.itemCount("Scrap Metal")
    local embers = Core.itemCount("Blaze Ember")

    if scrap >= CFG.SCRAP and embers >= CFG.EMBER then
        tryCraft()
        return
    end

    if scrap < CFG.SCRAP then
        if not ensureTool(char, hum) then
            _G.MG_RUN = false
            warn("[Magnet] No tengo Dragon Talon ni Dragon Breath")
            return
        end

        target = nearest(root)
        if not target then
            Core.unhover()
            local pos = CFG.SPAWNS[spawnIdx]
            if (root.Position - pos).Magnitude > 60 then
                Core.flyTo(CFrame.new(pos + Vector3.new(0, CFG.HEIGHT, 0)), CFG.TRAVEL_SPEED,
                    function() return not _G.MG_RUN or nearest(root) ~= nil end)
            else
                spawnIdx = spawnIdx % #CFG.SPAWNS + 1
                task.wait(0.5)
            end
            return
        end

        repeat
            char = plr.Character
            hum  = char and char:FindFirstChildOfClass("Humanoid")
            root = char and char:FindFirstChild("HumanoidRootPart")
            if not (hum and root) or hum.Health <= 0 or not _G.MG_RUN then break end
            if not ensureTool(char, hum) then break end
            local th = target and target.Parent and target:FindFirstChild("Humanoid")
            local tr = target and target.Parent and target:FindFirstChild("HumanoidRootPart")
            if not (th and tr and th.Health > 0) then break end

            if (root.Position - tr.Position).Magnitude > 55 then
                attacking = false
                Core.unhover()
                Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED,
                    function() return not _G.MG_RUN or not (target.Parent and th.Health > 0) end)
            else
                Core.bring(target, CFG.BRING_COUNT, CFG.BRING_RANGE)
                Core.hover(tr, CFG.HEIGHT)
                Core.buso()
                attacking = true
            end
            task.wait(0.08)
        until not _G.MG_RUN or not (target and target.Parent and target:FindFirstChild("Humanoid") and target.Humanoid.Health > 0)

        attacking = false
        Core.unhover()
        target = nil
        return
    end

    -- falta Blaze Ember
    _G.MG_RUN = false
    warn("[Magnet] Tengo " .. scrap .. " Scrap Metal pero me faltan Blaze Embers (" ..
        embers .. "/" .. CFG.EMBER .. "). Corre fase_dragon_hunter.lua primero.")
end

task.spawn(function()
    while _G.MG_RUN do
        if attacking then
            if not Core.punch() then VUser:ClickButton1(Vector2.new()) end
        end
        task.wait(CFG.CLICK_DELAY)
    end
end)

Core.enable()

task.spawn(function()
    while _G.MG_RUN do
        local ok, err = pcall(step)
        if not ok then warn("[Magnet] " .. tostring(err)) end
        task.wait(0.15)
    end
    Core.disable()
    print("[Magnet] detenido")
end)
