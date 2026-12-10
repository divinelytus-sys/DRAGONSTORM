-- Dragonstorm | Prehistoric Island: evento del volcán, Lava Golems, sellar rocas,
-- recoger Dragon Eggs y Dinosaur Bones.
-- Configura objetivos con _G.DS_PH_BONES y _G.DS_PH_EGGS (main.lua los pone).
-- Los Dragon Eggs necesitan Dragon Tether (aprender_tether.lua) para recogerse.
-- Para parar: _G.PH_RUN = false

if _G.PH_LOADED then _G.PH_RUN = false task.wait(0.4) end
_G.PH_LOADED = true
_G.PH_RUN = true

local Core = _G.DS_CORE
if not Core then
    _G.PH_RUN = false
    warn("[Prehistoric] Falta core.lua (ejecuta main.lua)")
    return
end

local CFG = {
    EGGS         = tonumber(_G.DS_PH_EGGS) or 0,
    BONES        = tonumber(_G.DS_PH_BONES) or 10,
    TOOLS        = {"Dragon Talon", "Dragon Claw"},
    SKILLS       = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    HEIGHT       = 20,
    SPEED        = 250,
    TRAVEL_SPEED = 180,
    CLICK_DELAY  = 0.06,
    SAIL_SPEED   = 240,
    SAIL_MAX     = 300,
    BRING_COUNT  = 4,
    BRING_RANGE  = 150,
}

local Players = game:GetService("Players")
local VIM     = game:GetService("VirtualInputManager")
local VUser   = game:GetService("VirtualUser")
local plr     = Players.LocalPlayer

plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

pcall(function() sethiddenproperty(plr, "SimulationRadius", math.huge) end)

local function island() return workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("PrehistoricIsland") end

local function findEgg()
    local i = island()
    local core = i and i:FindFirstChild("Core")
    local spawned = core and core:FindFirstChild("SpawnedDragonEggs")
    if not spawned then return end
    for _, g in ipairs(spawned:GetChildren()) do
        if g.Name == "DragonEgg" and g:FindFirstChild("Molten") and g.Molten:FindFirstChild("ProximityPrompt") then
            return g
        end
    end
end

local function findBone()
    for _, g in ipairs(workspace:GetChildren()) do
        if g.Name == "DinoBone" then return g end
    end
end

local function findGolem()
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        if e.Name == "Lava Golem" then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then return e end
        end
    end
end

local function findRock()
    local i = island()
    local core = i and i:FindFirstChild("Core")
    local rocks = core and core:FindFirstChild("VolcanoRocks")
    if not rocks then return end
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    local best, bestD
    for _, r in ipairs(rocks:GetChildren()) do
        if r.Name == "Rock" and r:FindFirstChild("VFXLayer") and r.VFXLayer:FindFirstChild("Specs")
            and r.VFXLayer.Specs.Enabled then
            local d = root and (root.Position - r.WorldPivot.Position).Magnitude or 0
            if not bestD or d < bestD then best, bestD = r, d end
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

local function press(key)
    VIM:SendKeyEvent(true, key, false, game)
    VIM:SendKeyEvent(false, key, false, game)
end

local lastLavaClear = 0
local function clearLava()
    if os.clock() - lastLavaClear < 2 then return end
    lastLavaClear = os.clock()
    local i = island()
    if not i then return end
    local core = i and i:FindFirstChild("Core")
    local lava = core and core:FindFirstChild("InteriorLava")
    if lava then
        for _, g in ipairs(lava:GetChildren()) do pcall(function() g:Destroy() end) end
    end
    for _, g in ipairs(i:GetDescendants()) do
        if g.Name == "TouchInterest" and g.Parent and g.Parent.Name ~= "TrialTeleport" then
            pcall(function() g:Destroy() end)
        end
    end
end

local golem, rock = nil, nil
local attacking = false

local function step()
    attacking = false
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root) or hum.Health <= 0 then golem, rock = nil, nil return end

    local eggs  = Core.itemCount("Dragon Egg")
    local bones = Core.itemCount("Dinosaur Bone")
    if bones < 1 then bones = Core.itemCount("Dino Bone") end
    if bones < 1 then bones = Core.itemCount("Bone") end

    -- con DS_PH_KEEP no paramos hasta que el evento termine (quest Black)
    local keepEvent = _G.DS_PH_KEEP and (Core.raidActive() or findBone() ~= nil)
    if eggs >= CFG.EGGS and bones >= CFG.BONES and not keepEvent then
        _G.PH_RUN = false
        warn("[Prehistoric] Listo: " .. eggs .. " Dragon Eggs / " .. bones .. " Dinosaur Bones")
        return
    end

    local i = island()
    if not i then
        -- buscar la isla navegando
        local boat = Core.prepareBoat(function() return not _G.PH_RUN end)
        if not boat then return end
        print("[Prehistoric] navegando para encontrar la isla...")
        Core.sailForward(boat, CFG.SAIL_SPEED, CFG.SAIL_MAX, function()
            return not _G.PH_RUN or Core.prehistoricSpawned() or Core.raidActive()
        end)
        return
    end

    if not ensureTool(char, hum) then
        _G.PH_RUN = false
        warn("[Prehistoric] No tengo Dragon Talon ni Dragon Breath")
        return
    end

    clearLava()

    -- recoger huevo si ya hay (solo con Tether)
    local egg = findEgg()
    if egg and eggs < CFG.EGGS then
        if not Core.hasTether() then
            warn("[Prehistoric] Hay un Dragon Egg pero falta Dragon Tether. Corre aprender_tether.lua.")
        else
            local part = egg.Molten
            if (root.Position - part.Position).Magnitude > 10 then
                Core.flyTo(part.CFrame, CFG.SPEED, function() return not _G.PH_RUN end)
            else
                Core.prompt(part:FindFirstChild("ProximityPrompt"))
                task.wait(1)
            end
            return
        end
    end

    -- recoger hueso
    local bone = findBone()
    if bone and bones < CFG.BONES then
        local part = bone:FindFirstChildWhichIsA("BasePart", true) or bone:FindFirstChild("Handle")
        if part then
            if (root.Position - part.Position).Magnitude > 8 then
                Core.flyTo(part.CFrame, CFG.SPEED, function() return not _G.PH_RUN end)
            else
                if firetouchinterest then
                    pcall(function()
                        firetouchinterest(root, part, 0)
                        firetouchinterest(root, part, 1)
                    end)
                end
                Core.prompt(bone:FindFirstChildWhichIsA("ProximityPrompt", true))
                task.wait(0.5)
            end
            return
        end
    end

    if not Core.raidActive() then
        -- evento apagado: activar prompt o buscar Fossil Expert
        local core = i:FindFirstChild("Core")
        local act = core and core:FindFirstChild("ActivationPrompt")
        if act and act:FindFirstChild("ProximityPrompt") then
            if (root.Position - act.Position).Magnitude > 8 then
                Core.flyTo(act.CFrame, CFG.SPEED, function() return not _G.PH_RUN end)
            else
                Core.prompt(act.ProximityPrompt)
                task.wait(3)
            end
            return
        end
        local m = Core.goNPC("Fossil Expert", 8, function() return not _G.PH_RUN end)
        if not m then task.wait(1) end
        return
    end

    -- evento activo: matar golem
    golem = golem or findGolem()
    if golem then
        local tr = golem:FindFirstChild("HumanoidRootPart")
        if tr and golem.Humanoid and golem.Humanoid.Health > 0 then
            if (root.Position - tr.Position).Magnitude > 60 then
                Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED, function() return not _G.PH_RUN end)
            else
                Core.bring(golem, CFG.BRING_COUNT, CFG.BRING_RANGE)
                Core.hover(tr, CFG.HEIGHT)
                Core.buso()
                attacking = true
            end
        else
            golem = nil
        end
        return
    end

    -- sellar rocas del volcán
    if rock and (not rock.Parent or not (rock:FindFirstChild("VFXLayer") and rock.VFXLayer:FindFirstChild("Specs") and rock.VFXLayer.Specs.Enabled)) then
        rock = nil
    end
    rock = rock or findRock()
    if rock then
        local part = rock.PrimaryPart or rock:FindFirstChildWhichIsA("BasePart", true)
        if part then
            if (root.Position - part.Position).Magnitude > 12 then
                Core.flyTo(part.CFrame * CFrame.new(0, 8, 0), CFG.SPEED, function() return not _G.PH_RUN end)
            else
                Core.hitPart(part)
            end
        end
    else
        task.wait(0.5)
    end
end

-- hilo de ataque (golem / roca)
task.spawn(function()
    while _G.PH_RUN do
        local char = plr.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if root then
            if attacking then
                if not Core.punch() then VUser:ClickButton1(Vector2.new()) end
            elseif rock and rock.Parent then
                local part = rock.PrimaryPart or rock:FindFirstChildWhichIsA("BasePart", true)
                if part and (root.Position - part.Position).Magnitude < 60 then
                    Core.hitPart(part)
                    for _, k in ipairs(CFG.SKILLS) do press(k) end
                    VUser:ClickButton1(Vector2.new())
                end
            end
        end
        task.wait(CFG.CLICK_DELAY)
    end
end)

Core.enable()

task.spawn(function()
    while _G.PH_RUN do
        local ok, err = pcall(step)
        if not ok then warn("[Prehistoric] " .. tostring(err)) end
        task.wait(0.15)
    end
    Core.disable()
    print("[Prehistoric] detenido")
end)
