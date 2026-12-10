-- Dragonstorm | Fase 3: Dojo Trainer (cinturones)
-- Pide la misión al Dojo Trainer, la reclama al completarla y farmea mobs
-- en los cinturones que se pasan matando enemigos (White).
-- Los cinturones de mar (Yellow, Green, Red) y Purple los hace a mano: el script avisa y se detiene.
-- Para parar: _G.DJ_RUN = false

if _G.DJ_LOADED then _G.DJ_RUN = false task.wait(0.25) end
_G.DJ_LOADED = true
_G.DJ_RUN = true

local CFG = {
    TOOL        = "Dragon Talon",
    TRAINER_POS = Vector3.new(5868.45, 1207.78, 870.82), -- Dojo Trainer (Hydra Island)
    KILL_BELTS  = {White = true},   -- cinturones que se pasan matando mobs
    AUTO_MOB    = true,             -- true = elige el mob según tu nivel y va a su isla
    LEVEL_FARM  = false,            -- true = mientras no tengas el nivel máximo, fuerza la Isla de Chocolate (false = cinturón blanco usa la isla de tu nivel)
    MIN_QUEST   = 1500,             -- solo misiones de Third Sea (nivel 1500+)
    MAX_LEVEL   = 2800,             -- nivel máximo (ajústalo si tu juego tiene otro tope)
    CHOCOLATE   = {["Cocoa Warrior"] = true, ["Chocolate Bar Battler"] = true}, -- mobs de la Isla de Chocolate
    MOBS        = {},               -- solo si AUTO_MOB = false: nombres de mobs a farmear ({} = cualquiera)
    HEIGHT      = 20,
    SPEED       = 250,   -- velocidad al farmear (ir hacia los mobs)
    TRAVEL_SPEED = 180,  -- velocidad al viajar entre islas
    CLICK_DELAY = 0.06,
    BRING       = true,
    BRING_COUNT = 5,
    BRING_RANGE = 250,
    CHOC_COUNT  = 60,   -- en Isla de Chocolate: junta todos los mobs de la isla
    CHOC_RANGE  = 1500,
    POLL        = 3,                -- seg entre revisiones del progreso de la misión
    NO_RENDER   = false,
}

local THIRD_SEA = {[7449423635] = true, [100117331123089] = true}
if not THIRD_SEA[game.PlaceId] then
    _G.DJ_RUN = false
    warn("[Dojo] Tienes que estar en el Third Sea")
    return
end
if not _G.DS_CORE then
    _G.DJ_RUN = false
    warn("[Dojo] Falta core.lua (ejecuta main.lua)")
    return
end

local Core    = _G.DS_CORE
local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local RunSvc  = game:GetService("RunService")
local VUser   = game:GetService("VirtualUser")
local plr     = Players.LocalPlayer

plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

pcall(function() sethiddenproperty(plr, "SimulationRadius", math.huge) end)

-- ───────── misión ─────────
local function dojo(cmd)
    local ok, res = pcall(function()
        return RS:WaitForChild("Modules"):WaitForChild("Net")
            :WaitForChild("RF/InteractDragonQuest")
            :InvokeServer({NPC = "Dojo Trainer", Command = cmd})
    end)
    return ok and res or nil
end

local function getRoot()
    local char = plr.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function nearTrainer()
    local root = getRoot()
    return root and (root.Position - CFG.TRAINER_POS).Magnitude <= 15
end

local function goTrainer()
    Core.flyTo(CFrame.new(CFG.TRAINER_POS + Vector3.new(0, 4, 0)), CFG.TRAVEL_SPEED, function() return not _G.DJ_RUN end)
end

-- ───────── farmeo ─────────
local EXCLUDED = {BartiloQuest = true, Trainees = true, MarineQuest = true, CitizenQuest = true}

local function cleanName(n)
    return (tostring(n):gsub(" %p?Lv%.? %d+%p?", ""))
end

-- nivel del jugador
local function getLevel()
    local ok, v = pcall(function() return plr:WaitForChild("Data", 10):WaitForChild("Level", 10).Value end)
    return ok and tonumber(v) or nil
end

-- busca el spawn de un mob en este mar (EnemySpawns)
local function findSpawn(mob)
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local spawns = origin and origin:FindFirstChild("EnemySpawns")
    if spawns then
        for _, p in ipairs(spawns:GetChildren()) do
            if p:IsA("BasePart") and cleanName(p.Name) == mob then return p.Position end
        end
    end
    if getnilinstances then
        for _, p in ipairs(getnilinstances()) do
            if p:IsA("BasePart") and cleanName(p.Name) == mob then return p.Position end
        end
    end
end

-- mob de la misión de nivel más alta que tu nivel permite y que existe en este mar
local function pickMob(only, minReq)
    local level = getLevel()
    if not level then return nil end
    local okQ, Quests = pcall(function() return require(RS:WaitForChild("Quests")) end)
    if not okQ then return nil end

    local cands = {}
    for qname, group in pairs(Quests) do
        if not EXCLUDED[qname] then
            for _, q in pairs(group) do
                if type(q) == "table" and q.LevelReq and q.LevelReq <= level and q.LevelReq >= (minReq or 0) and q.Task then
                    for mob, count in pairs(q.Task) do
                        if count > 1 and (not only or only[mob]) then cands[#cands + 1] = {mob = mob, req = q.LevelReq} end
                    end
                end
            end
        end
    end
    table.sort(cands, function(a, b) return a.req > b.req end)

    for _, c in ipairs(cands) do
        local pos = findSpawn(c.mob)
        if pos then return c.mob, pos, level, c.req end
    end
end

local wantedMob, spawnPos = nil, nil

local function refreshMob()
    if not CFG.AUTO_MOB then return end
    local mob, pos, level, req
    local lv = getLevel()
    if CFG.LEVEL_FARM and lv and lv < CFG.MAX_LEVEL then
        mob, pos, level, req = pickMob(CFG.CHOCOLATE) -- subir nivel: Isla de Chocolate
    end
    if not mob then mob, pos, level, req = pickMob(nil, CFG.MIN_QUEST) end
    if mob and (mob ~= wantedMob) then
        wantedMob, spawnPos = mob, pos
        print(("[Dojo] nivel %d -> farmeando %s (misión nivel %d)"):format(level, mob, req))
    elseif mob then
        spawnPos = pos
    elseif not wantedMob then
        warn("[Dojo] No encontré un mob para tu nivel en este mar")
    end
end

local manual = {}
for _, n in ipairs(CFG.MOBS) do manual[n] = true end

local function isWanted(name)
    name = cleanName(name)
    if CFG.AUTO_MOB then
        return name == wantedMob or (Core.CHOCOLATE[wantedMob] == true and Core.CHOCOLATE[name] == true)
    end
    return next(manual) == nil or manual[name] == true
end

local function nearest(root)
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    local best, bestDist
    for _, e in ipairs(folder:GetChildren()) do
        if isWanted(e.Name) then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local d = (r.Position - root.Position).Magnitude
                if not bestDist or d < bestDist then best, bestDist = e, d end
            end
        end
    end
    return best
end

local target
local attacking = false

local function farmStep()
    attacking = false
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = getRoot()
    if not (hum and root) or hum.Health <= 0 then target = nil return end

    if not char:FindFirstChild(CFG.TOOL) then
        local t = plr.Backpack:FindFirstChild(CFG.TOOL)
        if t then hum:EquipTool(t) end
        return
    end

    local alive = target and target.Parent and target:FindFirstChild("Humanoid")
        and target.Humanoid.Health > 0 and target:FindFirstChild("HumanoidRootPart")
    if not alive then
        target = nearest(root)
        if not target then
            -- no hay mobs cargados: ir a la isla del mob (o esperar a que reaparezcan)
            if spawnPos and (root.Position - spawnPos).Magnitude > 80 then
                Core.flyTo(CFrame.new(spawnPos + Vector3.new(0, CFG.HEIGHT, 0)), CFG.TRAVEL_SPEED, function() return not _G.DJ_RUN end)
            end
        end
        return
    end

    local tr = target.HumanoidRootPart
    if (root.Position - tr.Position).Magnitude > 60 then
        Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED, function() return not _G.DJ_RUN end)
        return
    end

    if CFG.BRING then local choc = Core.CHOCOLATE[wantedMob or ""] == true
        Core.bring(target, choc and CFG.CHOC_COUNT or CFG.BRING_COUNT, choc and CFG.CHOC_RANGE or CFG.BRING_RANGE) end
    Core.hover(tr, CFG.HEIGHT)
    Core.buso()
    attacking = true
end

task.spawn(function()
    while _G.DJ_RUN do
        if attacking then
            if not Core.punch() then VUser:ClickButton1(Vector2.new()) end
        end
        task.wait(CFG.CLICK_DELAY)
    end
end)

-- ───────── loop principal ─────────
if CFG.NO_RENDER then pcall(function() RunSvc:Set3dRenderingEnabled(false) end) end
Core.enable()

local mode, lastPoll, lastBelt = "quest", 0, nil

local function stop(msg)
    _G.DJ_RUN = false
    warn("[Dojo] " .. msg)
end

local function questStep()
    Core.unhover()
    if not nearTrainer() then goTrainer() return end

    local q = dojo("RequestQuest")
    local quest = type(q) == "table" and q.Quest
    if not quest then
        stop("El Dojo Trainer no tiene misión disponible (¿espera de cooldown? vuelve mañana o ya terminaste los cinturones).")
        return
    end

    if quest.Progress and quest.Goal and quest.Progress >= quest.Goal then
        print("[Dojo] misión completa, reclamando:", quest.BeltName)
        print("[Dojo] ClaimQuest:", dojo("ClaimQuest"))
        task.wait(1)
        return
    end

    local belt = tostring(quest.BeltName)
    if belt ~= lastBelt then
        lastBelt = belt
        print("[Dojo] cinturón actual: " .. belt, "progreso:", quest.Progress, "/", quest.Goal)
    end

    if CFG.KILL_BELTS[belt] then
        refreshMob()
        mode = "farm"
        lastPoll = os.clock()
    else
        stop("El cinturón " .. belt .. " es de eventos de mar / jefes: hazlo a mano y vuelve a ejecutar.")
    end
end

task.spawn(function()
    local ok, err = xpcall(function()
        while _G.DJ_RUN do
            if mode == "quest" then
                questStep()
                task.wait(0.5)
            else
                local s, e = pcall(farmStep)
                if not s then warn("[Dojo] " .. tostring(e)) end
                if os.clock() - lastPoll >= CFG.POLL then
                    lastPoll = os.clock()
                    refreshMob() -- por si subiste de nivel
                    local q = dojo("RequestQuest")
                    local quest = type(q) == "table" and q.Quest
                    if quest and quest.Progress and quest.Goal then
                        if quest.Progress >= quest.Goal then
                            attacking = false
                            mode = "quest"
                        end
                    elseif q ~= nil and not quest then
                        mode = "quest"
                    end
                end
                task.wait(0.12)
            end
        end
    end, function(e) return tostring(e) end)
    if not ok then warn("[Dojo] ERROR: " .. tostring(err)) end
    attacking = false
    Core.disable()
    if CFG.NO_RENDER then pcall(function() RunSvc:Set3dRenderingEnabled(true) end) end
end)
