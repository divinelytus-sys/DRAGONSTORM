-- Dragonstorm | Fase 3: Dojo Trainer (cinturones)
-- Automatiza White, Yellow, Green, Purple y Red.
-- Orange (intercambio con otro jugador), Blue (fruta con otro jugador) y
-- Black (evento Prehistoric) necesitan ayuda/manual: el script avisa y se detiene.
-- Para parar: _G.DJ_RUN = false

if _G.DJ_LOADED then _G.DJ_RUN = false task.wait(0.3) end
_G.DJ_LOADED = true
_G.DJ_RUN = true

local CFG = {
    TOOL        = "Dragon Talon",
    TRAINER_POS = Vector3.new(5868.45, 1207.78, 870.82), -- Dojo Trainer (Hydra Island)
    AUTO_MOB    = true,
    LEVEL_FARM  = false,
    MIN_QUEST   = 1500,
    MAX_LEVEL   = 2800,
    CHOCOLATE   = {["Cocoa Warrior"] = true, ["Chocolate Bar Battler"] = true, ["Sweet Thief"] = true, ["Candy Rebel"] = true},
    MOBS        = {},
    HEIGHT      = 20,
    SPEED       = 250,
    TRAVEL_SPEED = 180,
    CLICK_DELAY = 0.06,
    BRING       = true,
    BRING_COUNT = 4,
    BRING_RANGE = 150,
    CHOC_COUNT  = 4,
    CHOC_RANGE  = 150,
    POLL        = 3,
    RECHECK     = 180,  -- s farmeando lejos antes de volver al trainer a ver el progreso
    RECHECK_SEA = 420,  -- igual, para misiones en el mar / Elite (Yellow, Green, Red, Purple)
    NO_RENDER   = false,
    SEA_SPOT    = Vector3.new(-32975.9921875, 0, 25963.7109375), -- Rough Sea
    ELITE_NAMES = {["Deandre"] = true, ["Urban"] = true, ["Diablo"] = true},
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
local VIM     = game:GetService("VirtualInputManager")
local VUser   = game:GetService("VirtualUser")
local plr     = Players.LocalPlayer
local CommF   = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

pcall(function() sethiddenproperty(plr, "SimulationRadius", math.huge) end)

-- ───────── misión ─────────
local function dojo(cmd) return Core.dojo(cmd) end

local function getRoot()
    local char = plr.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function nearTrainer()
    return Core.nearTrainer(15)
end

local function goTrainer()
    Core.goTrainer(function() return not _G.DJ_RUN end)
end

-- estado compartido del loop (antes `mode` se declaraba DESPUÉS de farmStep, así que dentro
-- de farmStep era una global nil: `mode ~= "farm"` siempre era true y nunca atacaba)
local mode = "quest"
local kills, cycleStart, memSeen = 0, os.clock(), nil

-- ───────── farmeo de mobs normales ─────────
local EXCLUDED = {BartiloQuest = true, Trainees = true, MarineQuest = true, CitizenQuest = true}

local function cleanName(n) return (tostring(n):gsub(" %p?Lv%.? %d+%p?", "")) end

local function getLevel()
    local ok, v = pcall(function() return plr:WaitForChild("Data", 10):WaitForChild("Level", 10).Value end)
    return ok and tonumber(v) or nil
end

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

local wantedMob, spawnPos, spawnList, spawnIdx = nil, nil, {}, 1

local function refreshMob()
    if not CFG.AUTO_MOB then return end
    local mob, pos, level, req
    local lv = getLevel()
    if CFG.LEVEL_FARM and lv and lv < CFG.MAX_LEVEL then
        mob, pos, level, req = pickMob(CFG.CHOCOLATE)
    end
    if not mob then mob, pos, level, req = pickMob(nil, CFG.MIN_QUEST) end
    if mob and (mob ~= wantedMob) then
        wantedMob, spawnPos = mob, pos
        if Core.CHOCOLATE[mob] and Core.chocolateSpawns then
            spawnList = Core.chocolateSpawns()
        elseif Core.findSpawns then
            spawnList = Core.findSpawns(mob)
        else
            spawnList = {}
        end
        if #spawnList == 0 and pos then spawnList = {pos} end
        spawnIdx = 1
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

local function isAlive(e)
    local h = e and e.Parent and e:FindFirstChild("Humanoid")
    local r = e and e.Parent and e:FindFirstChild("HumanoidRootPart")
    return h and r and h.Health > 0
end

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

    target = nearest(root)
    if not target then
        Core.unhover()
        local pos = spawnList[spawnIdx] or spawnPos
        if pos then
            if (root.Position - pos).Magnitude > 80 then
                Core.flyTo(CFrame.new(pos + Vector3.new(0, CFG.HEIGHT, 0)), CFG.TRAVEL_SPEED,
                    function() return not _G.DJ_RUN or nearest(root) ~= nil end)
            elseif #spawnList > 1 then
                spawnIdx = spawnIdx % #spawnList + 1
                task.wait(0.4)
            end
        end
        return
    end

    repeat
        char = plr.Character
        hum  = char and char:FindFirstChildOfClass("Humanoid")
        root = getRoot()
        if not (hum and root) or hum.Health <= 0 or not _G.DJ_RUN or mode ~= "farm" then break end
        if not char:FindFirstChild(CFG.TOOL) then break end
        if not isAlive(target) then break end

        local tr = target:FindFirstChild("HumanoidRootPart")
        if not tr then break end

        if (root.Position - tr.Position).Magnitude > 55 then
            attacking = false
            Core.unhover()
            Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED,
                function() return not _G.DJ_RUN or mode ~= "farm" or not isAlive(target) end)
        else
            if CFG.BRING then
                Core.bring(target, CFG.BRING_COUNT, CFG.BRING_RANGE)
            end
            Core.hover(tr, CFG.HEIGHT)
            Core.buso()
            attacking = true
        end
        task.wait(0.08)
    until not _G.DJ_RUN or mode ~= "farm" or not isAlive(target)

    if target then
        local h = target:FindFirstChild("Humanoid")
        if (not target.Parent) or (h and h.Health <= 0) then kills = kills + 1 end
    end
    attacking = false
    Core.unhover()
    target = nil
end

-- ───────── mar (Yellow / Red / Green) ─────────
local function ensureBoat()
    return Core.prepareBoat(function() return not _G.DJ_RUN end)
end

local function roughSeaPoint(boat)
    local seat = boat and boat:FindFirstChild("VehicleSeat")
    if not seat then return nil end
    return Vector3.new(CFG.SEA_SPOT.X, seat.Position.Y, CFG.SEA_SPOT.Z)
end

local function findSeaTarget(kind)
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    local root = getRoot()
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        local want = false
        if kind == "red" then
            want = (e.Name == "Terrorshark")
        else
            local health = e:FindFirstChild("Health")
            if e:FindFirstChild("Engine") and health and health.Value > 0 then
                want = true
            else
                local n = cleanName(e.Name)
                want = (n == "Fish Crew Member" or n == "Shark" or n == "Piranha"
                    or n:find("SeaBeast", 1, true) ~= nil)
            end
        end
        if want then
            local r = e:FindFirstChild("HumanoidRootPart") or e:FindFirstChild("Engine")
            if r then
                local d = root and (r.Position - root.Position).Magnitude or 0
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    return best
end

local seaTarget = nil

local function seaStep(kind)
    attacking = false
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = getRoot()
    if not (hum and root) or hum.Health <= 0 then seaTarget = nil return end

    local boat = ensureBoat()
    if not boat then return end

    local tgt = findSeaTarget(kind)
    if tgt then
        seaTarget = tgt
        local part = tgt:FindFirstChild("HumanoidRootPart") or tgt:FindFirstChild("Engine")
        local th = tgt:FindFirstChildOfClass("Humanoid")
        if part and (root.Position - part.Position).Magnitude > 400 then
            Core.moveBoatTo(boat, part.Position, 350, function() return not _G.DJ_RUN end, 350)
        elseif part and (root.Position - part.Position).Magnitude > 60 then
            Core.flyTo(part.CFrame * CFrame.new(0, 20, 0), CFG.SPEED, function() return not _G.DJ_RUN end)
        elseif th and th.Health > 0 then
            Core.bring(tgt, CFG.BRING_COUNT, CFG.BRING_RANGE)
            Core.hover(part, CFG.HEIGHT)
            attacking = true
        elseif part then
            Core.hitPart(part)
            for _, k in ipairs({Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V}) do
                VIM:SendKeyEvent(true, k, false, game)
                VIM:SendKeyEvent(false, k, false, game)
            end
        end
        return
    end

    -- sin objetivo: navegar al Rough Sea para provocar eventos
    local dest = roughSeaPoint(boat)
    if dest and (boat.VehicleSeat.Position - dest).Magnitude > 300 then
        Core.moveBoatTo(boat, dest, 350, function() return not _G.DJ_RUN end, 300)
    else
        task.wait(1)
    end
end

local function dangerLevel()
    local ok, gui = pcall(function() return plr.PlayerGui:WaitForChild("Main", 5) end)
    local compass = ok and gui and gui:FindFirstChild("Compass")
    local frame = compass and compass:FindFirstChild("Frame")
    local dl = frame and frame:FindFirstChild("DangerLevel")
    if not dl or not dl.Visible then return nil end
    local label = dl:FindFirstChild("TextLabel")
    return tonumber(label and label.Text)
end

local function greenStep()
    attacking = false
    local boat = ensureBoat()
    if not boat then return end
    local lv = dangerLevel()
    if lv and lv >= 4 then
        task.wait(1)
        return
    end
    local dest = roughSeaPoint(boat)
    if dest and (boat.VehicleSeat.Position - dest).Magnitude > 300 then
        Core.moveBoatTo(boat, dest, 350, function() return not _G.DJ_RUN end, 300)
    else
        task.wait(1)
    end
end

-- ───────── Elite Pirates (Purple) ─────────
local lastElite = 0
local function purpleStep()
    attacking = false
    local root = getRoot()
    if not root then return end

    local folder = workspace:FindFirstChild("Enemies")
    local best
    if folder then
        for _, e in ipairs(folder:GetChildren()) do
            if CFG.ELITE_NAMES[e.Name] then
                local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
                if h and r and h.Health > 0 then best = e break end
            end
        end
    end

    if not best and os.clock() - lastElite > 10 then
        lastElite = os.clock()
        pcall(function() CommF:InvokeServer("EliteHunter") end)
        return
    end
    if not best then task.wait(1) return end

    local tr = best:FindFirstChild("HumanoidRootPart")
    if (root.Position - tr.Position).Magnitude > 60 then
        Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED, function() return not _G.DJ_RUN end)
        return
    end
    Core.bring(best, CFG.BRING_COUNT, CFG.BRING_RANGE)
    Core.hover(tr, CFG.HEIGHT)
    Core.buso()
    attacking = true
end

-- ───────── golpes ─────────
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

local lastPoll, lastBelt = 0, nil
local noQuestTries = 0

local function dump(v) return Core.dump and Core.dump(v) or tostring(v) end

local function stop(msg, blocked)
    _G.DJ_RUN = false
    if blocked then _G.DS_DOJO_BLOCKED = msg end
    warn("[Dojo] " .. msg)
end

local function questStep()
    Core.unhover()
    attacking = false
    if not nearTrainer() then
        goTrainer()
        Core.dojoReset()            -- al llegar, lectura nueva (no la de lejos)
        return
    end

    local q = Core.dojoQuest(true)  -- core hace Speak/prompt y respeta el anti-spam
    if q.failed and not q.target then
        -- el servidor no respondió y no hay quest recordada (no es "sin misión"): reintentar de cerca
        task.wait(1.5)
        return
    end
    if not q.target then
        noQuestTries = noQuestTries + 1
        if noQuestTries < 3 then task.wait(2) return end
        noQuestTries = 0
        print("[Dojo] respuesta SIN Quest:", dump(q.raw))
        _G.DS_DOJO_NOQUEST_AT = os.clock()   -- main lo lee y deja de insistir con fase3 un rato
        stop("El Dojo Trainer no tiene misión disponible (cooldown de 12h o ya terminaste).")
        return
    end
    noQuestTries = 0
    _G.DS_DOJO_NOQUEST_AT = nil
    kills, cycleStart, memSeen = 0, os.clock(), q.memT
    local quest = { BeltName = q.target, Progress = q.progress, Goal = q.goal }

    if q.live and quest.Goal > 0 and quest.Progress >= quest.Goal then
        print("[Dojo] misión completa, reclamando:", quest.BeltName)
        if Core.claimDojo then
            Core.claimDojo()
        else
            print("[Dojo] ClaimQuest:", dojo("ClaimQuest"))
        end
        task.wait(1.5)
        mode, lastBelt = "quest", nil
        return
    end

    local belt = tostring(quest.BeltName)
    if belt ~= lastBelt then
        lastBelt = belt
        print("[Dojo] cinturón actual: " .. belt, "progreso:", quest.Progress, "/", quest.Goal)
    else
        print(("[Dojo] %s %d/%d — sigo con la misión (aunque al alejarme ya no se vea)"):format(
            belt, quest.Progress, quest.Goal))
    end

    if belt == "White" then
        refreshMob()
        mode = "farm"
    elseif belt == "Yellow" or belt == "Red" then
        mode = "sea"
    elseif belt == "Green" then
        mode = "green"
    elseif belt == "Purple" then
        mode = "purple"
    elseif belt == "Black" then
        _G.DS_BLACK_QUEST = true
        stop("Cinturón Black aceptado. main.lua debe correr fase_prehistoric (evento + 3 huesos) y luego volver al Dojo.", true)
    elseif belt == "Orange" then
        stop("Cinturón Orange: necesitas completar un intercambio con otro jugador (manual o pareja.lua).", true)
    elseif belt == "Blue" then
        stop("Cinturón Blue: necesitas tirar/recoger una fruta con otro jugador (manual o pareja.lua).", true)
    else
        stop("Cinturón " .. belt .. " no soportado todavía.", true)
    end
    lastPoll = os.clock()
end

-- Lejos del trainer el servidor casi nunca responde, pero la misión sigue activa.
-- Se sigue farmeando y se vuelve al trainer cuando:
--   * una lectura (si el servidor sí contestó) dice que está completa, o
--   * las kills contadas alcanzan la meta (solo White / mobs), o
--   * pasó RECHECK s (para leer el progreso real y reclamar).
local function pollQuest()
    local q = Core.dojoQuest()
    if q.memT ~= memSeen then           -- llegó una lectura real nueva: recontar desde ahí
        memSeen, kills = q.memT, 0
    end
    if q.live and q.goal > 0 and q.progress >= q.goal then
        print("[Dojo] misión completa, vuelvo al trainer a reclamar")
        return true
    end
    if mode == "farm" and q.goal > 0 and (q.progress + kills) >= q.goal then
        print(("[Dojo] kills estimadas %d/%d, vuelvo al trainer a revisar"):format(q.progress + kills, q.goal))
        return true
    end
    local limit = (mode == "farm") and CFG.RECHECK or CFG.RECHECK_SEA
    if os.clock() - cycleStart > limit then
        print("[Dojo] vuelvo al trainer a revisar el progreso (la misión sigue activa)")
        return true
    end
    return false
end

task.spawn(function()
    local ok, err = xpcall(function()
        while _G.DJ_RUN do
            if mode == "quest" then
                questStep()
                task.wait(0.5)
            else
                local s, e
                if mode == "farm" then s, e = pcall(farmStep)
                elseif mode == "sea" then s, e = pcall(function() seaStep(lastBelt == "Red" and "red" or "yellow") end)
                elseif mode == "green" then s, e = pcall(greenStep)
                elseif mode == "purple" then s, e = pcall(purpleStep)
                end
                if not s then warn("[Dojo] " .. tostring(e)) end

                if os.clock() - lastPoll >= CFG.POLL then
                    lastPoll = os.clock()
                    if mode == "farm" then refreshMob() end
                    if pollQuest() then
                        -- vuelve al trainer para revisar / reclamar
                        attacking = false
                        Core.unhover()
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
