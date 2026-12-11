-- Dragonstorm | Fase 3: Dojo Trainer (cinturones)
-- Automatiza White, Yellow, Green, Purple y Red.
-- Orange (intercambio con otro jugador), Blue (fruta con otro jugador) y
-- Black (evento Prehistoric) necesitan ayuda/manual: el script avisa y se detiene.
-- Para parar: _G.DJ_RUN = false

if _G.DJ_LOADED then _G.DJ_RUN = false task.wait(0.3) end
_G.DJ_LOADED = true
_G.DJ_RUN = true
-- token de esta carga: main recarga fase3 muchas veces; una copia vieja que seguía dentro de un
-- InvokeServer/wait volvía a ver DJ_RUN = true y seguía corriendo junto a la nueva (dos loops
-- peleando por hover/unhover/bring = el farmeo a puño se trababa).
_G.DJ_GEN = (_G.DJ_GEN or 0) + 1
local GEN = _G.DJ_GEN
local function alive() return _G.DJ_RUN == true and _G.DJ_GEN == GEN end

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
    RECHECK     = 7200, -- red de seguridad (s): normalmente vuelve solo al llegar a la meta por kills contadas
    RECHECK_SEA = 7200, -- igual (Green no tiene kills que contar: baja este valor si quieres que revise antes)
    NO_RENDER   = false,
    SEA_SPOT    = Vector3.new(-32975.9921875, 0, 25963.7109375), -- Rough Sea
    ELITE_NAMES = {["Deandre"] = true, ["Urban"] = true, ["Diablo"] = true},

    -- eventos del mar (lógica tomada de RJRKAITUN)
    SEA_RANGE         = 4000, -- radio de búsqueda de eventos desde el barco
    EVENT_HEIGHT      = 40,   -- altura sobre barcos / fantasma (usan skills)
    BEAST_Y           = 120,  -- altura fija sobre Sea Beasts
    LEV_HEIGHT        = 75,   -- altura sobre el Leviathan
    FIGHT_TIMEOUT     = 600,  -- s peleando el mismo evento antes de ignorarlo
    FIGHT_LEVIATHAN   = true, -- pelear el Leviathan si aparece (Yellow / Green)
    LEV_WAIT          = 10,   -- s de espera tras verlo aparecer (salen los segmentos)
    LEV_MISSING_GRACE = 15,   -- s sin verlo = ya murió / se fue
    FLEE_BOOST        = 1050, -- cuánto subir para evadir con poca vida
    SKILL_RANGE       = 80,
    SKILL_KEYS        = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    GREEN_FIGHT       = true, -- en Green también pelea eventos mientras llega a Danger 4

    -- Orange / Blue con la cuenta ayudante (pareja.lua + ayudante.lua)
    PAIR_TRIES        = 3,    -- intentos por cinturón antes de parar
    PAIR_RECHECK      = 8,    -- lecturas (cada ~3 s) esperando que el trainer cuente el progreso
    TRADE_WAIT        = 150,  -- s esperando el intercambio manual si Pair.TRADE.run no está configurado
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
    Core.goTrainer(function() return not alive() end)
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

-- cuenta TODOS los mobs buscados que mueren dentro del alcance de tus golpes (con bring pegas a
-- varios a la vez y la misión los cuenta todos). Cada mob se engancha una sola vez.
local tracked = setmetatable({}, {__mode = "k"})
local function trackKills(root)
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        if not tracked[e] and isWanted(e.Name) then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - root.Position).Magnitude <= Core.REACH then
                tracked[e] = true
                local conn
                conn = h.Died:Connect(function()
                    if conn then conn:Disconnect() end
                    local rr, me = e:FindFirstChild("HumanoidRootPart"), getRoot()
                    if rr and me and (rr.Position - me.Position).Magnitude <= Core.REACH + 15 then
                        kills = kills + 1
                    end
                end)
            end
        end
    end
end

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
                    function() return not alive() or nearest(root) ~= nil end)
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
        if not (hum and root) or hum.Health <= 0 or not alive() or mode ~= "farm" then break end
        if not char:FindFirstChild(CFG.TOOL) then break end
        if not isAlive(target) then break end

        local tr = target:FindFirstChild("HumanoidRootPart")
        if not tr then break end

        if (root.Position - tr.Position).Magnitude > 55 then
            attacking = false
            Core.unhover()
            Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED,
                function() return not alive() or mode ~= "farm" or not isAlive(target) end)
        else
            if CFG.BRING then
                Core.bring(target, CFG.BRING_COUNT, CFG.BRING_RANGE)
            end
            Core.hover(tr, CFG.HEIGHT)
            Core.buso()
            attacking = true
            trackKills(root)
        end
        task.wait(0.08)
    until not alive() or mode ~= "farm" or not isAlive(target)

    attacking = false
    Core.unhover()
    target = nil
end

-- ───────── mar (Yellow / Red / Green) ─────────
-- Caza de eventos con la lógica de RJRKAITUN: lista de mobs del mar (incluye SeaBeasts y
-- barcos), vida por Health/Humanoid, pararse arriba del evento, skills al estar cerca,
-- ignorar eventos atascados, y Leviathan con huida si baja la vida.

local function ensureBoat()
    return Core.prepareBoat(function() return not alive() end)
end

local function roughSeaPoint(boat)
    local seat = boat and boat:FindFirstChild("VehicleSeat")
    if not seat then return nil end
    return Vector3.new(CFG.SEA_SPOT.X, seat.Position.Y, CFG.SEA_SPOT.Z)
end

local SEA_MOBS = {
    {name = "Terrorshark",        folder = "Enemies",   skill = false},
    {name = "Piranha",            folder = "Enemies",   skill = false},
    {name = "Shark",              folder = "Enemies",   skill = false},
    {name = "Fish Crew Member",   folder = "Enemies",   skill = false},
    {name = "FishBoat",           folder = "Enemies",   skill = true},
    {name = "PirateBrigade",      folder = "Enemies",   skill = true},
    {name = "PirateGrandBrigade", folder = "Enemies",   skill = true},
    {name = "PirateBasic",        folder = "Enemies",   skill = true},
    {name = "SeaBeast1",          folder = "SeaBeasts", skill = true},
}

local function seaAlive(m)
    if not m or not m.Parent then return false end
    local hv = m:FindFirstChild("Health")
    if hv and hv:IsA("ValueBase") and hv.Value <= 0 then return false end
    local h = m:FindFirstChildOfClass("Humanoid")
    if h and h.Health <= 0 then return false end
    return (hv ~= nil and hv:IsA("ValueBase")) or h ~= nil or m.Name:find("Leviathan", 1, true) ~= nil
end

local function seaRoot(m)
    if not m then return nil end
    return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("RootPart")
        or m.PrimaryPart or m:FindFirstChild("Head") or m:FindFirstChildWhichIsA("BasePart", true)
end

local seaBoatRef = nil
local function seaOrigin()
    local seat = seaBoatRef and seaBoatRef.Parent and seaBoatRef:FindFirstChild("VehicleSeat")
    return seat or getRoot()
end

local seaStuck = setmetatable({}, {__mode = "k"})

local function findSeaMob(kind)
    local origin = seaOrigin()
    if not origin then return end
    local best, bestRoot, bestSkill, bestD = nil, nil, false, CFG.SEA_RANGE
    local function consider(m, skill)
        if seaStuck[m] or not seaAlive(m) then return end
        local r = seaRoot(m)
        if not r then return end
        local d = (r.Position - origin.Position).Magnitude
        if d < bestD then best, bestRoot, bestSkill, bestD = m, r, skill, d end
    end
    for _, d in ipairs(SEA_MOBS) do
        if kind ~= "red" or d.name == "Terrorshark" then
            local folder = workspace:FindFirstChild(d.folder)
            if folder then
                for _, m in ipairs(folder:GetChildren()) do
                    if m.Name == d.name then consider(m, d.skill) end
                end
            end
        end
    end
    if kind ~= "red" then
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then
            for _, m in ipairs(enemies:GetChildren()) do
                if m:FindFirstChild("Engine") then consider(m, true) end -- barcos enemigos sueltos
            end
        end
    end
    return best, bestRoot, bestSkill
end

-- Leviathan (segmentos dentro de workspace.SeaBeasts)
local levCache, levCacheAt = nil, 0
local function findLeviathan()
    if os.clock() - levCacheAt < 0.25 then return levCache end
    levCacheAt, levCache = os.clock(), nil
    local f = workspace:FindFirstChild("SeaBeasts")
    if f then
        for _, m in ipairs(f:GetChildren()) do
            if m.Name == "Leviathan Segment" and seaAlive(m) and seaRoot(m) then levCache = m break end
        end
        if not levCache then
            local l = f:FindFirstChild("Leviathan")
            if l and seaAlive(l) and seaRoot(l) then levCache = l end
        end
    end
    return levCache
end

-- ¿hay algo que pelear cerca? (cache 0.5 s, se usa para frenar el barco)
local nearCache, nearAt = false, 0
local function eventNear(kind)
    if os.clock() - nearAt < 0.5 then return nearCache end
    nearAt = os.clock()
    nearCache = (findSeaMob(kind) ~= nil)
        or (kind ~= "red" and CFG.FIGHT_LEVIATHAN and findLeviathan() ~= nil)
    return nearCache
end

-- bajarse del barco para pelear a pie
local function unseat()
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or not hum.SeatPart then return true end
    for _ = 1, 3 do
        pcall(function()
            hum.Sit = false
            hum.Jump = true
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
        pcall(function()
            VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
            task.wait()
            VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
        end)
        local t0 = os.clock()
        while os.clock() - t0 < 1.5 and hum.SeatPart do
            pcall(function() hum.Jump = true end)
            task.wait(0.1)
        end
        if not hum.SeatPart then return true end
    end
    return hum.SeatPart == nil
end

-- skills Z/X/C/V solo si están listas (lee el cooldown del HUD, como RJRKAITUN)
local skillCastAt = {}
local function castSkills(tgt)
    if not tgt or tgt.Name == "Terrorshark" then return end
    local char = plr.Character
    local tool = char and char:FindFirstChild(CFG.TOOL)
    if not tool then return end
    local pg = plr:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local skills = main and main:FindFirstChild("Skills")
    local box = skills and skills:FindFirstChild(CFG.TOOL)
    if not box then return end
    local now = os.clock()
    for _, k in ipairs(CFG.SKILL_KEYS) do
        local btn = box:FindFirstChild(k.Name)
        if btn and now - (skillCastAt[k.Name] or 0) >= 0.15 then
            local cd = btn:FindFirstChild("Cooldown", true)
            local ok, scale = pcall(function() return cd.Size.X.Scale end)
            if ok and scale == 0 then
                local lvlOk = true
                local lv = btn:FindFirstChild("Level")
                if lv and lv.Text ~= "" then
                    local need = tonumber(lv.Text:match("%d+"))
                    local have = tool:FindFirstChild("Level")
                    lvlOk = need ~= nil and have ~= nil and need <= have.Value
                end
                if lvlOk then
                    skillCastAt[k.Name] = now
                    VIM:SendKeyEvent(true, k, false, game)
                    VIM:SendKeyEvent(false, k, false, game)
                    return
                end
            end
        end
    end
end

-- pelea un paso contra un evento: subirse encima, bring (mobs normales), skills (barcos/bestias)
local function engage(tgt, part, skill, height)
    attacking = false
    local root = getRoot()
    if not root or not part then return end
    unseat()
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum and not char:FindFirstChild(CFG.TOOL) then
        local t = plr.Backpack:FindFirstChild(CFG.TOOL)
        if t then hum:EquipTool(t) end
    end
    local standPos = part.Position + Vector3.new(0, height, 0)
    if (root.Position - standPos).Magnitude > 40 then
        Core.unhover()
        Core.flyTo(CFrame.new(standPos), CFG.SPEED, function() return not alive() or not seaAlive(tgt) end)
        return
    end
    local th = tgt:FindFirstChildOfClass("Humanoid")
    if th and th.Health > 0 and not skill then
        Core.bring(tgt, CFG.BRING_COUNT, CFG.BRING_RANGE)
    end
    Core.hover(part, height)
    Core.buso()
    if skill then castSkills(tgt) end
    if th and th.Health > 0 then
        attacking = true
    else
        Core.hitPart(part)
    end
end

local seaCur, seaCurAt = nil, 0
local seaCounted = setmetatable({}, {__mode = "k"})
local levSeenAt, levLastSeen, fleeing, fleeY = nil, 0, false, nil

local function levStep(model)
    local part = seaRoot(model)
    local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
    local root = getRoot()
    if not (part and hum and root) then return end
    levLastSeen = os.clock()
    levSeenAt = levSeenAt or os.clock()
    if os.clock() - levSeenAt < CFG.LEV_WAIT then   -- esperar a que salgan los segmentos
        attacking = false
        task.wait(0.2)
        return
    end
    local low  = math.min(3000, hum.MaxHealth * 0.3)
    local safe = math.min(5000, hum.MaxHealth * 0.7)
    if hum.Health < low and not fleeing then
        fleeing, fleeY = true, root.Position.Y + CFG.FLEE_BOOST
        print("[Dojo] vida baja, subo a evadir al Leviathan")
    end
    if fleeing then
        if hum.Health >= safe then
            fleeing = false
            print("[Dojo] vida recuperada, sigo atacando al Leviathan")
        else
            attacking = false
            Core.unhover()
            if fleeY and root.Position.Y < fleeY - 30 then
                Core.flyTo(CFrame.new(root.Position.X, fleeY, root.Position.Z), CFG.SPEED,
                    function() return not alive() end)
            end
            task.wait(0.2)
            return
        end
    end
    engage(model, part, true, CFG.LEV_HEIGHT)
end

local function seaStep(kind)
    attacking = false
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = getRoot()
    if not (hum and root) or hum.Health <= 0 then seaCur = nil fleeing = false return end

    -- el evento que peleaba ya murió: cuenta como kill para saber cuándo termina la misión
    if seaCur and not seaAlive(seaCur) then
        if not seaCounted[seaCur] and not seaStuck[seaCur] and not seaCur.Name:find("Leviathan", 1, true) then
            seaCounted[seaCur] = true
            kills = kills + 1
        end
        seaCur = nil
    end

    local lev = (kind ~= "red" and CFG.FIGHT_LEVIATHAN) and findLeviathan() or nil
    if not lev and levSeenAt and os.clock() - levLastSeen > CFG.LEV_MISSING_GRACE then
        levSeenAt, fleeing = nil, false          -- ya murió o se fue
    end

    local tgt, part, skill
    if lev then
        tgt, part, skill = lev, seaRoot(lev), true
    else
        tgt, part, skill = findSeaMob(kind)
    end

    if tgt and part then
        if tgt ~= seaCur then seaCur, seaCurAt = tgt, os.clock() end
        if os.clock() - seaCurAt > CFG.FIGHT_TIMEOUT then   -- atascado: ignorarlo
            seaStuck[tgt] = true
            seaCur = nil
            return
        end
        if fleeing and tgt == lev then levStep(tgt) return end

        local dist = (root.Position - part.Position).Magnitude
        if dist > 400 then
            local boat = ensureBoat()
            if not boat then return end
            seaBoatRef = boat
            Core.moveBoatTo(boat, part.Position, 350,
                function() return not alive() or not seaAlive(tgt) end, 350)
            return
        end

        if tgt == lev then
            levStep(tgt)
        elseif tgt.Parent and tgt.Parent.Name == "SeaBeasts" then
            engage(tgt, part, skill, math.max(CFG.EVENT_HEIGHT, CFG.BEAST_Y - part.Position.Y))
        elseif skill then
            engage(tgt, part, skill, CFG.EVENT_HEIGHT)
        else
            engage(tgt, part, skill, CFG.HEIGHT)
        end
        return
    end

    -- sin objetivo: volver al barco y navegar al Rough Sea, frenando si aparece un evento
    seaCur = nil
    Core.unhover()
    local boat = ensureBoat()
    if not boat then return end
    seaBoatRef = boat
    local dest = roughSeaPoint(boat)
    if dest and (boat.VehicleSeat.Position - dest).Magnitude > 300 then
        Core.moveBoatTo(boat, dest, 350,
            function() return not alive() or eventNear(kind) end, 300)
    else
        task.wait(0.5)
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
    local lv = dangerLevel()
    if lv and lv >= 4 then          -- ya llegó a Danger 4: quedarse en el barco
        Core.unhover()
        local boat = ensureBoat()
        if boat then seaBoatRef = boat end
        task.wait(1)
        return
    end
    if CFG.GREEN_FIGHT then
        seaStep("green")
        return
    end
    local boat = ensureBoat()
    if not boat then return end
    local dest = roughSeaPoint(boat)
    if dest and (boat.VehicleSeat.Position - dest).Magnitude > 300 then
        Core.moveBoatTo(boat, dest, 350, function() return not alive() end, 300)
    else
        task.wait(1)
    end
end

-- ───────── Elite Pirates (Purple) ─────────
local lastElite, purpleCur = 0, nil
local function purpleStep()
    attacking = false
    local root = getRoot()
    if not root then return end
    if purpleCur and not isAlive(purpleCur) then kills = kills + 1 purpleCur = nil end  -- Elite derrotado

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

    if best then purpleCur = best end

    if not best and os.clock() - lastElite > 10 then
        lastElite = os.clock()
        pcall(function() CommF:InvokeServer("EliteHunter") end)
        return
    end
    if not best then task.wait(1) return end

    local tr = best:FindFirstChild("HumanoidRootPart")
    if (root.Position - tr.Position).Magnitude > 60 then
        Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED, function() return not alive() end)
        return
    end
    Core.bring(best, CFG.BRING_COUNT, CFG.BRING_RANGE)
    Core.hover(tr, CFG.HEIGHT)
    Core.buso()
    attacking = true
end

-- ───────── golpes ─────────
task.spawn(function()
    while alive() do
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
local actProg, actGoal = 0, 0     -- progreso real de la última lectura (kills se suman encima)
local noQuestTries = 0

local function dump(v) return Core.dump and Core.dump(v) or tostring(v) end

local function stop(msg, blocked)
    if _G.DJ_GEN ~= GEN then return end   -- copia vieja: no apagar a la nueva
    _G.DJ_RUN = false
    if blocked then _G.DS_DOJO_BLOCKED = msg end
    warn("[Dojo] " .. msg)
end

-- ───────── Orange / Blue con la cuenta ayudante ─────────
local pairTries, pairDone = {}, {}

local function pairReady()
    local Pair = _G.DS_PAIR
    if not Pair then return nil, "falta pareja.lua (ejecuta main.lua)" end
    if not Pair.fsOk then return nil, "el executor no tiene writefile/readfile" end
    if Pair.role() ~= "main" then return nil, "esta cuenta no es la principal (escoge la pareja en la UI)" end
    local _, helper = Pair.get()
    if not helper then return nil, "no hay ayudante escogido" end
    local t0 = os.clock()
    while alive() and os.clock() - t0 < 90 do
        local on = Pair.online(helper)
        if on and Pair.sameServer(helper) then return Pair, helper end
        task.wait(2)
    end
    return nil, "el ayudante (" .. tostring(helper) .. ") no está en mi servidor (corre ayudante.lua en esa cuenta)"
end

-- Blue (método anterior, respaldo): el ayudante tira una fruta, yo la agarro y se la devuelvo
local function blueFlowHelperDrops(Pair)
    local root = getRoot()
    if not root then return false, "sin personaje" end
    Core.unhover()
    local ok, msg, data = Pair.call("drop_fruit", {pos = Pair.vec(root.Position)}, 90)
    if not ok then return false, "ayudante no pudo tirar: " .. tostring(msg) end
    local name = data and data.name
    if not name then return false, "el ayudante no dijo qué fruta tiró" end
    if not Pair.pickup(name, root.Position, 25) then return false, "no pude agarrar " .. name end
    local tool = Pair.heldFruit(name)
    if not (tool and Pair.drop(tool)) then return false, "no pude devolver " .. name end
    root = getRoot() or root
    local ok2, msg2 = Pair.call("pickup_fruit", {pos = Pair.vec(root.Position), name = name}, 60)
    if not ok2 then return false, "el ayudante no recogió: " .. tostring(msg2) end
    return true
end

-- Blue: giro una fruta, se la tiro al ayudante (la recoge) y él me la devuelve (la tira y yo la recojo)
local function blueFlow(Pair)
    local root = getRoot()
    if not root then return false, "sin personaje" end
    Core.unhover()

    if not Pair.rollFruit then return blueFlowHelperDrops(Pair) end
    local tool, why = Pair.rollFruit()
    if not tool then
        warn("[Dojo] Blue: no pude girar fruta (" .. tostring(why) .. "), uso el método anterior (el ayudante tira primero)")
        return blueFlowHelperDrops(Pair)
    end

    local name = tool.Name
    print("[Dojo] Blue: fruta lista: " .. name .. ", se la tiro al ayudante")
    if not Pair.drop(tool) then return false, "no pude tirar " .. name end

    root = getRoot() or root
    local pos = root.Position
    local ok, msg = Pair.call("pickup_fruit", {pos = Pair.vec(pos), name = name}, 60)
    if not ok then
        Pair.pickup(name, pos, 15)      -- recuperar mi fruta del suelo
        return false, "el ayudante no recogió " .. name .. ": " .. tostring(msg)
    end

    -- el ayudante me la devuelve
    root = getRoot() or root
    local ok2, msg2, data = Pair.call("drop_fruit", {pos = Pair.vec(root.Position)}, 90)
    if not ok2 then return false, "el ayudante no pudo devolver " .. name .. ": " .. tostring(msg2) end
    local back = (data and data.name) or name
    if back ~= name then
        warn("[Dojo] Blue: el ayudante devolvió " .. tostring(back) .. " en vez de " .. name)
    end
    if not Pair.pickup(back, root.Position, 25) then return false, "no pude recoger " .. tostring(back) end
    print("[Dojo] Blue: recuperé " .. tostring(back))
    return true
end

-- Orange: Spin <-> Rocket en la mesa de intercambio
local function orangeFlow(Pair, helper)
    Pair.spyTrade(true)   -- deja log en DragonstormPair/trade_log_<cuenta>.txt
    -- las frutas no se compran: cada cuenta usa la que tenga o la que le salga al girar
    local okG, give = Pair.getTradeFruit()
    if not okG then return false, "no pude conseguir una fruta para mí: " .. tostring(give) end
    local okH, msgH, dataH = Pair.call("get_fruit", {}, 180)
    if not okH then return false, "el ayudante no pudo conseguir una fruta: " .. tostring(msgH) end
    local theirs = dataH and dataH.give
    if not theirs then return false, "el ayudante no dijo qué fruta tiene" end
    print(("[Dojo] Orange: yo doy %s, el ayudante da %s"):format(give, theirs))

    local ok, msg, data = Pair.call("trade_prepare", {receive = give}, 120)
    if not ok then return false, "ayudante no se preparó: " .. tostring(msg) end
    if data and data.give and data.give ~= theirs then
        warn("[Dojo] Orange: el ayudante ahora ofrece " .. tostring(data.give) .. " en vez de " .. theirs)
        theirs = data.give
    end
    if theirs == give then
        return false, "las dos cuentas tienen la misma fruta (" .. give .. "): una debe girar otra distinta"
    end
    local freed, why = Pair.freeSlot(theirs)
    if not freed then return false, tostring(why) end

    local root = getRoot()
    if not root then return false, "sin personaje" end
    Core.unhover()
    local seated, seat = Pair.sitNear(root.Position, "P1")
    if not seated then return false, "no pude sentarme en una mesa de intercambio (prueba _G.DS_PAIR.debugTables())" end
    root = getRoot() or root
    -- FIX: se manda el asiento exacto y mi nombre, para que el ayudante se siente en ESA mesa
    local ok2, msg2 = Pair.call("trade_sit", {
        pos = Pair.vec(root.Position), seat = Pair.vec(seat.Position), partner = plr.Name,
    }, 90)
    if not ok2 then return false, "el ayudante no se sentó: " .. tostring(msg2) end

    if Pair.TRADE and Pair.TRADE.run then
        task.spawn(function() Pair.call("trade_do", {give = theirs}, 120) end)
        local okT, res = pcall(Pair.TRADE.run, "main", helper, give)
        return okT and res and true or false, "intercambio automático falló"
    end
    print(("[Dojo] Orange: los dos sentados. Haz el intercambio a mano (%s <-> %s); espero %d s")
        :format(give, theirs, CFG.TRADE_WAIT))
    local t0 = os.clock()
    while alive() and os.clock() - t0 < CFG.TRADE_WAIT do
        if Pair.tradeFruit() == theirs then break end   -- ya me llegó la otra fruta
        task.wait(2)
    end
    return true
end

-- devuelve ok, mensaje, fatal (fatal = no hay pareja lista: se detiene como antes)
local function runPairBelt(belt)
    local Pair, helper = pairReady()
    if not Pair then return false, helper, true end
    local ok, msg
    if belt == "Blue" then ok, msg = blueFlow(Pair) else ok, msg = orangeFlow(Pair, helper) end
    unseat()
    if belt ~= "Blue" then pcall(Pair.call, "unsit", {}, 15) end   -- FIX: el ayudante también se levanta
    return ok, msg, false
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
    actProg, actGoal = q.progress or 0, q.goal or 0
    _G.DS_QUEST_KILLS = 0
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
        pairTries, pairDone = {}, {}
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
    elseif belt == "Orange" or belt == "Blue" then
        -- ya lo hice: no repetir (en Orange sería devolver la fruta); esperar a que el trainer
        -- lo cuente. Si la lectura marca progreso >= meta, el chequeo de arriba reclama solo.
        if pairDone[belt] then
            pairDone[belt] = pairDone[belt] + 1
            if pairDone[belt] <= CFG.PAIR_RECHECK then
                print(("[Dojo] %s: esperando que el trainer cuente el progreso (%d/%d)")
                    :format(belt, pairDone[belt], CFG.PAIR_RECHECK))
                task.wait(3)
                Core.dojoReset()
                lastPoll = os.clock()
                return
            end
            pairDone[belt] = nil    -- no se contó: se permite reintentar
        end
        local tries = (pairTries[belt] or 0) + 1
        pairTries[belt] = tries
        if tries > CFG.PAIR_TRIES then
            stop("Cinturón " .. belt .. ": ya intenté " .. CFG.PAIR_TRIES .. " veces con el ayudante y no se completó.", true)
        else
            print(("[Dojo] %s con el ayudante (intento %d/%d)"):format(belt, tries, CFG.PAIR_TRIES))
            local ok, msg, fatal = runPairBelt(belt)
            if fatal then
                stop("Cinturón " .. belt .. ": " .. tostring(msg) .. " (o hazlo manual).", true)
            elseif ok then
                pairDone[belt] = 0
                print("[Dojo] " .. belt .. ": hecho, vuelvo a revisar la misión")
            else
                warn("[Dojo] " .. belt .. " falló: " .. tostring(msg))
                task.wait(3)
            end
            mode = "quest"
        end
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
    -- lectura REAL nueva (el servidor sí contestó): recontar desde ahí
    if q.live == true and q.goal and q.goal > 0 and q.memT ~= memSeen then
        memSeen, kills, actProg, actGoal = q.memT, 0, q.progress or 0, q.goal
    end
    _G.DS_QUEST_KILLS = kills
    if q.live == true and q.goal and q.goal > 0 and q.progress >= q.goal then
        print("[Dojo] misión completa, vuelvo al trainer a reclamar")
        return true
    end
    -- sabe que terminó sin ir a revisar: progreso real + kills contadas
    if (mode == "farm" or mode == "sea" or mode == "purple") and actGoal > 0 and (actProg + kills) >= actGoal then
        print(("[Dojo] kills estimadas %d/%d: ya debería estar completa, vuelvo al trainer a reclamar"):format(actProg + kills, actGoal))
        return true
    end
    local limit = (mode == "green") and CFG.RECHECK_SEA or CFG.RECHECK
    if os.clock() - cycleStart > limit then
        print("[Dojo] vuelvo al trainer a revisar el progreso (seguro por tiempo, la misión sigue activa)")
        return true
    end
    return false
end

task.spawn(function()
    local ok, err = xpcall(function()
        while alive() do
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
