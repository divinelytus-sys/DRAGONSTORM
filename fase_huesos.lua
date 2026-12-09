-- Dragonstorm | Huesos: farmea Bones en el Haunted Castle (Third Sea)
-- Mobs: Reborn Skeleton, Living Zombie, Demonic Soul, Posessed Mummy
-- Para parar: _G.HU_RUN = false

if _G.HU_LOADED then _G.HU_RUN = false task.wait(0.5) end
_G.HU_LOADED = true
_G.HU_RUN = true

local CFG = {
    GOAL        = 50,                          -- huesos que quieres juntar (50 = 1 intento)
    TOOLS       = {"Dragon Talon", "Dragon Claw"}, -- estilo a usar (el primero que tengas)
    SKILLS      = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    USE_SKILLS = false,   -- false = solo clics (farm de mobs); true = también Z X C V (eventos marítimos)
    HEIGHT      = 25,     -- altura sobre el enemigo (DisFarm del original)
    SPEED       = 150,    -- velocidad del tween (studs/s)
    BRING       = true,   -- junta los mobs del mismo tipo bajo ti (más kills por golpe)
    BRING_RANGE = 250,    -- distancia máxima al jugador (bringfrec del original)
    BRING_MAX   = 8,      -- máximo de mobs juntados a la vez (evita pilas enormes)
    BRING_GAP   = 6,      -- si ya están a menos de esto del objetivo, no se vuelven a mover
    HITBOX      = 60,     -- tamaño de la hitbox de los mobs (0 = no tocar)
    NO_RENDER   = false,   -- apaga el render 3D
}

local THIRD_SEA = {[7449423635] = true, [100117331123089] = true}
if not THIRD_SEA[game.PlaceId] then
    _G.HU_RUN = false
    warn("[Huesos] Tienes que estar en el Third Sea")
    return
end

-- zonas del Haunted Castle (de oeste a este)
local ORDER = {"Reborn Skeleton", "Demonic Soul", "Posessed Mummy", "Living Zombie"}
local SPAWNS = {
    ["Reborn Skeleton"] = Vector3.new(-8763.72, 165.72, 6159.86),
    ["Demonic Soul"]    = Vector3.new(-9505.87, 172.10, 6158.99),
    ["Posessed Mummy"]  = Vector3.new(-9582.02, 6.25, 6205.48),
    ["Living Zombie"]   = Vector3.new(-10144.13, 138.63, 5838.09),
}

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local Tween   = game:GetService("TweenService")
local RunSvc  = game:GetService("RunService")
local VIM     = game:GetService("VirtualInputManager")
local VUser   = game:GetService("VirtualUser")
local plr     = Players.LocalPlayer
local CommF   = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

-- anti AFK
plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

pcall(function() sethiddenproperty(plr, "SimulationRadius", math.huge) end)

local function getBones()
    local ok, r = pcall(function() return CommF:InvokeServer("Bones", "Check") end)
    return ok and tonumber(r) or nil
end

local function press(key)
    VIM:SendKeyEvent(true, key, false, game)
    VIM:SendKeyEvent(false, key, false, game)
end

local function goTo(root, pos)
    local dest = CFrame.new(pos + Vector3.new(0, CFG.HEIGHT, 0))
    if _G.DS_CORE then
        _G.DS_CORE.flyTo(dest, CFG.SPEED, function() return not _G.HU_RUN end)
        return
    end
    local dist = (root.Position - pos).Magnitude
    local tw = Tween:Create(root, TweenInfo.new(dist / CFG.SPEED, Enum.EasingStyle.Linear), {CFrame = dest})
    tw:Play()
    tw.Completed:Wait()
end

local function nearest(root)
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return end
    local best, bestDist
    for _, e in ipairs(enemies:GetChildren()) do
        if SPAWNS[e.Name] then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local d = (r.Position - root.Position).Magnitude
                if not bestDist or d < bestDist then best, bestDist = e, d end
            end
        end
    end
    return best
end

local lastBring = 0

-- junta mobs del mismo tipo EN EL OBJETIVO (no en el jugador), como el BringMob original
local function bring(target, tr, root)
    if os.clock() - lastBring < 0.4 then return end
    lastBring = os.clock()

    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return end
    local core, moved = _G.DS_CORE, 0

    for _, e in ipairs(enemies:GetChildren()) do
        if e.Name == target.Name then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - root.Position).Magnitude <= CFG.BRING_RANGE then
                if core then core.prepMob(e, CFG.HITBOX) end
                if e ~= target and moved < CFG.BRING_MAX
                    and (r.Position - tr.Position).Magnitude > CFG.BRING_GAP then
                    r.CFrame = tr.CFrame
                    moved += 1
                end
            end
        end
    end
end

local target, zone = nil, 1
local lastCheck, lastPrint = 0, 0

local function checkBones()
    if os.clock() - lastCheck < 3 then return end
    lastCheck = os.clock()
    local b = getBones()
    if not b then return end
    if os.clock() - lastPrint > 30 then
        lastPrint = os.clock()
        print("[Huesos] " .. b .. "/" .. CFG.GOAL)
    end
    if b >= CFG.GOAL then
        _G.HU_RUN = false
        warn("[Huesos] Listo: " .. b .. " huesos")
    end
end

local function step()
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root) or hum.Health <= 0 then target = nil return end

    checkBones()
    if not _G.HU_RUN then return end

    -- equipar estilo
    local hasTool = false
    for _, n in ipairs(CFG.TOOLS) do
        if char:FindFirstChild(n) then hasTool = true break end
    end
    if not hasTool then
        for _, n in ipairs(CFG.TOOLS) do
            local t = plr.Backpack:FindFirstChild(n)
            if t then hum:EquipTool(t) return end
        end
    end

    -- elegir enemigo
    local alive = target and target.Parent and target:FindFirstChild("Humanoid")
        and target.Humanoid.Health > 0 and target:FindFirstChild("HumanoidRootPart")
    if not alive then
        target = nearest(root)
        if not target then
            -- no hay mobs cargados: ir a la siguiente zona del castillo
            local pos = SPAWNS[ORDER[zone]]
            if (root.Position - pos).Magnitude > 40 then
                goTo(root, pos)
            else
                zone = zone % #ORDER + 1
                task.wait(1)
            end
        end
        return
    end

    local tr = target.HumanoidRootPart
    if (root.Position - tr.Position).Magnitude > 60 then
        goTo(root, tr.Position)
        return
    end

    if _G.DS_CORE and CFG.HITBOX > 0 then _G.DS_CORE.hitbox(target, CFG.HITBOX) end
    if CFG.BRING then bring(target, tr, root) end

    root.CFrame = CFrame.lookAt(tr.Position + Vector3.new(0, CFG.HEIGHT, 0), tr.Position)
    root.AssemblyLinearVelocity = Vector3.zero

    -- el golpe lo da el fast attack de core (clics); las skills solo si USE_SKILLS = true
    if not _G.DS_CORE then VUser:ClickButton1(Vector2.new()) end
    if CFG.USE_SKILLS then
        for _, k in ipairs(CFG.SKILLS) do press(k) end
    end
end

if CFG.NO_RENDER then pcall(function() RunSvc:Set3dRenderingEnabled(false) end) end
if _G.DS_CORE then _G.DS_CORE.enable() end

task.spawn(function()
    local ok, err = xpcall(function()
        while _G.HU_RUN do
            local s, e = pcall(step)
            if not s then warn("[Huesos] " .. tostring(e)) end
            task.wait(0.12)
        end
    end, function(e) return tostring(e) end)
    if not ok then warn("[Huesos] ERROR: " .. tostring(err)) end
    if _G.DS_CORE then _G.DS_CORE.disable() end
    if CFG.NO_RENDER then pcall(function() RunSvc:Set3dRenderingEnabled(true) end) end
end)
