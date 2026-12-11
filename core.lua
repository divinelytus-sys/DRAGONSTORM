-- Dragonstorm | core: vuelo, intangible (noclip) y anti stun
-- Lo carga main.lua primero; los demás módulos lo usan desde _G.DS_CORE
-- Para quitarlo: _G.DS_CORE.destroy()

if _G.DS_CORE then pcall(_G.DS_CORE.destroy) end

local Players = game:GetService("Players")
local RunSvc  = game:GetService("RunService")
local Tween   = game:GetService("TweenService")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer

local Core = {}
local noclipOn, stunOn = false, false
local conns = {}

-- nombres de valores que usa el juego para el stun (agrega más si hace falta)
Core.STUN_NAMES = {"Stun", "Stunned"}

-- ───────── noclip ─────────
local cache, cacheChar, cacheT = {}, nil, 0
local function parts(char)
    if char ~= cacheChar or os.clock() - cacheT > 2 then
        cache = {}
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then cache[#cache + 1] = p end
        end
        cacheChar, cacheT = char, os.clock()
    end
    return cache
end

conns.noclip = RunSvc.Stepped:Connect(function()
    if not noclipOn then return end
    local char = plr.Character
    if not char then return end
    for _, p in ipairs(parts(char)) do
        if p.CanCollide then p.CanCollide = false end
    end
end)

-- ───────── anti stun ─────────
local function clearValue(v)
    if v:IsA("BoolValue") then
        if v.Value then v.Value = false end
    elseif v:IsA("NumberValue") or v:IsA("IntValue") then
        if v.Value ~= 0 then v.Value = 0 end
    end
end

local last = 0
conns.stun = RunSvc.Heartbeat:Connect(function()
    if not stunOn or os.clock() - last < 0.1 then return end
    last = os.clock()
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end

    for _, name in ipairs(Core.STUN_NAMES) do
        local v = char:FindFirstChild(name)
        if v then clearValue(v) end
    end

    if hum.PlatformStand then hum.PlatformStand = false end
    local st = hum:GetState()
    if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
        hum:ChangeState(Enum.HumanoidStateType.Running)
    end
end)

-- ───────── hover (quedarse quieto encima de un punto u objetivo) ─────────
local holding, hoverPart, hoverPos, hoverH = false, nil, nil, 8

conns.hover = RunSvc.Heartbeat:Connect(function()
    if not holding then return end
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local base
    if hoverPos then
        base = hoverPos
    elseif hoverPart and hoverPart.Parent then
        base = hoverPart.Position
    end
    if base then
        local pos = base + Vector3.new(0, hoverH, 0)
        -- solo giro horizontal: el personaje se ve derecho, no mirando al piso
        local look = root.CFrame.LookVector
        look = Vector3.new(look.X, 0, look.Z)
        if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
        root.CFrame = CFrame.lookAt(pos, pos + look)
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
end)

-- ───────── API ─────────
function Core.noclip(on) noclipOn = on and true or false end
function Core.antiStun(on) stunOn = on and true or false end

-- Contador: cuando main cambia de módulo, el módulo viejo termina su ciclo y llama
-- Core.disable() DESPUÉS de que el nuevo ya hizo Core.enable(); sin contador eso apagaba
-- noclip / anti-stun / hover del módulo nuevo (se quedaba quieto o sin atravesar paredes).
local enableN = 0

function Core.enable()
    enableN = enableN + 1
    Core.noclip(true)
    Core.antiStun(true)
    Core.autoBuso(true)
end

function Core.disable(force)
    if force then enableN = 0 else enableN = math.max(0, enableN - 1) end
    if enableN > 0 then return end
    Core.noclip(false)
    Core.antiStun(false)
    Core.autoBuso(false)
    holding, hoverPart, hoverPos = false, nil, nil
    if Core.clearAnchor then Core.clearAnchor() end
end

-- queda quieto sobre la parte "part" (o sobre un Vector3/CFrame fijo)
function Core.hover(part, height)
    if typeof(part) == "Vector3" then
        hoverPart, hoverPos = nil, part
    elseif typeof(part) == "CFrame" then
        hoverPart, hoverPos = nil, part.Position
    else
        hoverPart, hoverPos = part, nil
    end
    hoverH = height or 8
    holding = true
end

function Core.unhover()
    holding, hoverPart, hoverPos = false, nil, nil
end

-- vuela en línea recta (atravesando todo) hasta pos (Vector3 o CFrame)
-- shouldStop: función opcional; si devuelve true se cancela el vuelo
function Core.flyTo(pos, speed, shouldStop)
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return false end

    local dest = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
    local dist = (root.Position - dest.Position).Magnitude
    if dist < 1 then return true end

    local prev = noclipOn
    noclipOn = true
    holding, hoverPart = false, nil -- no pelear con el vuelo

    local bv = Instance.new("BodyVelocity")
    bv.Velocity = Vector3.zero
    bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bv.Parent = root

    local spd = tonumber(speed) or tonumber(_G.DS_SPEED) or 220
    local tw = Tween:Create(root, TweenInfo.new(dist / math.max(spd, 1), Enum.EasingStyle.Linear), {CFrame = dest})
    local done = false
    tw.Completed:Connect(function() done = true end)
    tw:Play()

    while not done do
        if not root.Parent or (shouldStop and shouldStop()) then
            tw:Cancel()
            break
        end
        task.wait(0.1)
    end

    bv:Destroy()
    noclipOn = prev
    return done
end

-- ───────── golpes (hitbox expandida) ─────────
-- Igual que Banana: avisa al server con RegisterAttack y manda los enemigos
-- dentro de REACH con RegisterHit. Así el golpe ignora la hitbox normal.
-- Si los remotes no cargan, usa el controlador viejo como respaldo.
Core.REACH = 55
Core.ATTACK_SPEED = 1.3 -- velocidad de golpes: 1 = normal, 1.5 = 50% más rápido (más alto = más riesgo de kick)
Core.BASE_DELAY = 0.4   -- seg entre golpes a velocidad 1
local lastHit = 0
local net = {}
task.spawn(function()
    pcall(function()
        local Net = RS:WaitForChild("Modules", 10):WaitForChild("Net", 10)
        net.attack = Net:WaitForChild("RE/RegisterAttack", 10)
        net.hit    = Net:FindFirstChild("RE/RegisterHit") or Net:WaitForChild("RE/RegisterHit", 10)
    end)
    if not (net.attack and net.hit) then
        pcall(function()
            local Net = require(RS.Modules.Net)
            net.attack = net.attack or RS.Modules.Net:FindFirstChild("RE/RegisterAttack")
            net.hit    = net.hit or Net:RemoteEvent("RegisterHit", true)
        end)
    end
    if net.attack and net.hit then print("[Core] hitbox expandida lista") end
end)

local HITPARTS = {"UpperTorso", "Head", "LowerTorso", "RightUpperArm", "LeftUpperArm"}
local function collectHits(root)
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    local list = {}
    for _, e in ipairs(enemies:GetChildren()) do
        local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if h and r and h.Health > 0 and (r.Position - root.Position).Magnitude <= Core.REACH then
            for _, n in ipairs(HITPARTS) do
                local p = e:FindFirstChild(n)
                if p then list[#list + 1] = {e, p} break end
            end
        end
    end
    return #list > 0 and list or nil
end

local combat = nil
local function getController()
    if not combat then
        pcall(function()
            local old = require(plr:WaitForChild("PlayerScripts"):WaitForChild("CombatFramework"))
            local getups = (getgenv and getgenv().getupvalues) or (debug and debug.getupvalues)
            if type(getups) == "function" then
                local ups = getups(old)
                combat = ups and ups[2]
            end
        end)
    end
    return combat and combat.activeController
end

function Core.punch()
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return false end

    if net.attack and net.hit then
        local stun = char:FindFirstChild("Stun")
        if stun and stun.Value ~= 0 then return true end
        if os.clock() - lastHit < Core.BASE_DELAY / Core.ATTACK_SPEED then return true end
        local list = collectHits(root)
        if not list then return true end
        lastHit = os.clock()
        local ok = pcall(function()
            net.attack:FireServer(0)
            local first = table.remove(list, 1)
            net.hit:FireServer(first[2], list)
        end)
        if ok then return true end
    end

    -- respaldo: controlador de combate
    local c = getController()
    if not c then return false end
    return (pcall(function()
        c.hitboxMagnitude = Core.REACH
        c.timeToNextAttack = 0
        c.attacking = false
        c.increment = 3
        c.blocking = false
        c.timeToNextBlock = 0
        if c.attack then c:attack() end
    end))
end

-- golpe directo a una parte cualquiera (rocas del volcán, etc.)
function Core.hitPart(part)
    if not part then return false end
    if net.attack and net.hit then
        local ok = pcall(function()
            net.attack:FireServer(0)
            net.hit:FireServer(part, {})
        end)
        if ok then return true end
    end
    return false
end

-- ───────── bring: junta mobs del mismo tipo bajo el objetivo ─────────
local ignored = setmetatable({}, {__mode = "k"})
local brought = setmetatable({}, {__mode = "k"})

local function owns(part)
    local ok, r = pcall(function() return isnetworkowner(part) end)
    if ok and r ~= nil then return r end
    return part.ReceiveAge == 0
end

local function noCollide(mob)
    for _, p in ipairs(mob:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
    end
end
Core.noCollide = noCollide

-- mobs fijados: posición fija bajo el objetivo, sin moverse
local pinned, center, centerFor = {}, nil, nil

local simSet = false
function Core.bring(target, count, range)
	count = math.min(count or 4, 5)
	range = math.min(range or 150, 150)
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local enemies = workspace:FindFirstChild("Enemies")
    local tr = target and target:FindFirstChild("HumanoidRootPart")
    if not (root and enemies and tr) then return end
    if (root.Position - tr.Position).Magnitude > 60 then return end -- solo cuando ya estás cerca

    if not simSet then
        simSet = true
        pcall(function() sethiddenproperty(plr, "SimulationRadius", 5000) end)
    end

    noCollide(target)
    if centerFor ~= target then
        centerFor, center, pinned = target, tr.CFrame, {}
        ignored = setmetatable({}, {__mode = "k"})
    end
    pinned[target] = Vector3.zero
    local n = 0
    for _, e in ipairs(enemies:GetChildren()) do
        if n >= count then break end
        if e ~= target and (e.Name == target.Name or (Core.isChocMob and Core.isChocMob(e.Name) and Core.isChocMob(target.Name))) and not ignored[e] then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - tr.Position).Magnitude <= range and owns(r) then
                local b = brought[e]
                if not b then
                    brought[e] = {t = os.clock(), hp = h.Health}
                    noCollide(e)
                elseif os.clock() - b.t > 2.5 then
                    -- si en 2.5 seg no le bajó la vida, lo deja en paz
                    if h.Health >= b.hp then ignored[e] = true else b.t, b.hp = os.clock(), h.Health end
                end
                if not pinned[e] then
                    pinned[e] = Vector3.new(math.random(-20, 20) / 10, math.random(0, 10) / 10, math.random(-20, 20) / 10)
                end
                n = n + 1
            end
        end
    end
end

conns.pin = RunSvc.Heartbeat:Connect(function()
    if not holding or not center then return end
    for e, off in pairs(pinned) do
        local h, r = e.Parent and e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if h and r and h.Health > 0 then
            r.CFrame = center * CFrame.new(off)
            r.AssemblyLinearVelocity = Vector3.zero
            r.AssemblyAngularVelocity = Vector3.zero
            if h.WalkSpeed ~= 0 then h.WalkSpeed = 0 end
        else
            pinned[e] = nil
        end
    end
end)

-- ───────── ancla de farmeo: te quedas quieto y traes los mobs ─────────
-- Esto evita el vaivén de perseguir a cada NPC por toda la isla.
local anchorPos = nil

local function releasePinned()
    for e in pairs(pinned) do
        local h = e.Parent and e:FindFirstChildOfClass("Humanoid")
        if h and h.WalkSpeed == 0 then h.WalkSpeed = 16 end
    end
    pinned = {}
end

function Core.clearAnchor()
    releasePinned()
    anchorPos, center, centerFor = nil, nil, nil
    hoverPos, hoverPart, holding = nil, nil, false
end

-- fija el punto donde te quedas. height = altura sobre el ancla (20 por defecto)
function Core.anchor(pos, height)
    local p = typeof(pos) == "Vector3" and pos
        or (typeof(pos) == "CFrame" and pos.Position)
        or (pos and pos.Position)
    if not p then return nil end
    if not anchorPos or (p - anchorPos).Magnitude > 0.5 then
        releasePinned()
        anchorPos, center, centerFor = p, CFrame.new(p), "anchor"
    end
    hoverPart, hoverPos, hoverH = nil, p, height or hoverH or 20
    holding = true
    return p
end

-- trae (teletransporta) hasta "count" mobs dentro de "range" del ancla.
-- filter(mob) opcional para limitar el tipo de mob.
function Core.pull(count, range, filter)
    local p = anchorPos
    if not p then return 0 end
    local enemies = workspace:FindFirstChild("Enemies")
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (enemies and root) then return 0 end

    if not simSet then
        simSet = true
        pcall(function() sethiddenproperty(plr, "SimulationRadius", 5000) end)
    end

    holding = true
    local n = 0
    for _, e in ipairs(enemies:GetChildren()) do
        if n >= (count or 50) then break end
        local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
        if h and r and h.Health > 0 and (r.Position - p).Magnitude <= (range or 900) then
            if (not filter or filter(e)) and (pinned[e] or owns(r)) then
                if not pinned[e] then
                    noCollide(e)
                    pinned[e] = Vector3.new(math.random(-18, 18) / 10, math.random(0, 8) / 10, math.random(-18, 18) / 10)
                end
                n = n + 1
            end
        end
    end
    return n
end

-- Buso Haki: revisa que esté activo y lo reactiva si lo apagan.
-- El remote "Buso" alterna, así que solo se llama cuando de verdad está apagado
-- y con espera de 2 seg para no apagarlo por error mientras replica.
local busoOn, busoBusy, busoLast, alive = false, false, 0, true

local function busoActive(char)
    if char:FindFirstChild("HasBuso") then return true end
    for _, c in ipairs(char:GetChildren()) do
        if string.match(c.Name, "_BusoLayer1") then return true end
    end
    return false
end

function Core.buso()
    if busoBusy or os.clock() - busoLast < 2 then return end
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 or busoActive(char) then return end
    busoBusy, busoLast = true, os.clock()
    task.spawn(function()
        pcall(function()
            RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("Buso")
        end)
        busoLast = os.clock()
        busoBusy = false
    end)
end

function Core.autoBuso(on) busoOn = on and true or false end

task.spawn(function()
    while alive do
        if busoOn then Core.buso() end
        task.wait(1)
    end
end)

-- ───────── Isla de Chocolate (para subir maestría de estilos) ─────────
-- Mobs de la isla (quest 1 y quest 2): se farmean todos, no solo 2.
Core.CHOCOLATE = {
    ["Cocoa Warrior"]         = true,
    ["Chocolate Bar Battler"] = true,
    ["Sweet Thief"]           = true,
    ["Candy Rebel"]           = true,
}
Core.CHOCOLATE_ORDER = {
    "Cocoa Warrior",         -- Quest 1
    "Chocolate Bar Battler", -- Quest 1
    "Sweet Thief",           -- Quest 2
    "Candy Rebel",           -- Quest 2
}
local THIRD_SEA = {[7449423635] = true, [100117331123089] = true}
local EXCLUDED = {BartiloQuest = true, Trainees = true, MarineQuest = true, CitizenQuest = true}

local function cleanName(n) return (tostring(n):gsub(" %p?Lv%.? %d+%p?", "")) end
Core.cleanName = cleanName
function Core.isChocMob(name) return Core.CHOCOLATE[cleanName(name)] == true end

local function addUniquePos(list, pos, minDist)
    for _, p in ipairs(list) do
        if (p - pos).Magnitude < (minDist or 40) then return end
    end
    list[#list + 1] = pos
end

function Core.findSpawns(mob)
    local list = {}
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local spawns = origin and origin:FindFirstChild("EnemySpawns")
    if spawns then
        for _, p in ipairs(spawns:GetChildren()) do
            if p:IsA("BasePart") and cleanName(p.Name) == mob then
                addUniquePos(list, p.Position, 40)
            end
        end
    end
    if getnilinstances then
        for _, p in ipairs(getnilinstances()) do
            if p:IsA("BasePart") and cleanName(p.Name) == mob then
                addUniquePos(list, p.Position, 40)
            end
        end
    end
    return list
end

local function findSpawn(mob)
    local list = Core.findSpawns(mob)
    return list[1]
end

function Core.chocolateSpawns()
    local list = {}
    for _, mob in ipairs(Core.CHOCOLATE_ORDER) do
        for _, p in ipairs(Core.findSpawns(mob)) do
            addUniquePos(list, p, 40)
        end
    end
    return list
end

-- devuelve mob, posición de spawn del mob de misión más alto que tu nivel permite (filtrado por "only")
function Core.levelMob(only)
    local okL, level = pcall(function() return plr:WaitForChild("Data", 10):WaitForChild("Level", 10).Value end)
    if not okL then return end
    local okQ, Quests = pcall(function() return require(RS:WaitForChild("Quests")) end)
    if not okQ then return end
    local cands = {}
    for qname, group in pairs(Quests) do
        if not EXCLUDED[qname] then
            for _, q in pairs(group) do
                if type(q) == "table" and q.LevelReq and q.LevelReq <= level and q.Task then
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
        if pos then return c.mob, pos end
    end
end

-- Isla de Chocolate: solo en el Third Sea y con nivel suficiente; si no, devuelve nil (farmeo normal)
local chocCache, chocT = nil, -10
function Core.chocolate()
    if not THIRD_SEA[game.PlaceId] then return end
    if os.clock() - chocT > 5 then
        chocT = os.clock()
        local mob, pos = Core.levelMob(Core.CHOCOLATE)
        local spawns = mob and Core.chocolateSpawns() or nil
        chocCache = mob and {mob, pos, spawns} or false
        if mob then print("[Core] Isla de Chocolate (quest 1 y 2): " .. mob) end
    end
    if chocCache then return chocCache[1], chocCache[2], chocCache[3] end
end

-- ════════════════════════════════════════════════════════════════════
-- Inventario / datos / NPC / remotos / barco
-- (lo usan los módulos nuevos: Dragon Hunter, magnet, Prehistoric, etc.)
-- ════════════════════════════════════════════════════════════════════

function Core.thirdSea() return THIRD_SEA[game.PlaceId] == true end
function Core.placeId() return game.PlaceId end

local ItemRS, ItemCfg
task.spawn(function()
    pcall(function()
        ItemRS  = require(RS:WaitForChild("ItemReplicationService", 20))
        ItemCfg = require(RS:WaitForChild("ItemConfig", 20))
    end)
end)

local invCache, invT = {}, -10
local rsCache, rsT = nil, -100   -- última lectura buena de ItemReplicationService

local function scanInventory()
    local out = {}
    if ItemRS and ItemCfg then
        local ok = pcall(function()
            local keys = ItemRS.KEYS
            for _, it in ipairs(ItemRS:GetItems(keys.QUANTITY)) do
                if it.Value and it.Value > 0 then
                    local ok2, def = pcall(function() return ItemCfg.match(it.ItemId):unwrap() end)
                    if ok2 and def and def.Display then
                        local name = def.Display.Name or (def.Index and def.Index.StorageKey)
                        if name then out[name] = (out[name] or 0) + it.Value end
                    end
                end
            end
        end)
        if ok and next(out) then return out, "rs" end
    end
    local ok, inv = pcall(function()
        return RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("getInventory")
    end)
    if ok and type(inv) == "table" then
        for _, it in ipairs(inv) do
            if type(it) == "table" and it.Name then
                local n = tonumber(it.Count or it.Amount or it.Quantity) or 1
                out[it.Name] = (out[it.Name] or 0) + n
            end
        end
    end
    return out, "remote"
end

function Core.inventory()
    if os.clock() - invT > 1 then
        invT = os.clock()
        local inv, src = scanInventory()
        if src == "rs" then
            rsCache, rsT = inv, os.clock()
            invCache = inv
        elseif rsCache and os.clock() - rsT < 30 then
            -- ItemRS falló un instante y el respaldo remoto NO trae materiales
            -- (Blaze Ember, Scrap Metal...): conserva la última lectura buena
            -- en vez de que todo cuente 0 y main cambie de paso.
        elseif next(inv) or not next(invCache) then
            invCache = inv
        end
    end
    return invCache or {}
end

function Core.itemCount(name)
    local inv, low = Core.inventory(), tostring(name):lower()
    if inv[name] then return inv[name] end
    for k, v in pairs(inv) do
        if tostring(k):lower() == low then return v end
    end
    return 0
end

function Core.hasItem(name, n) return Core.itemCount(name) >= (n or 1) end

-- primer item cuyo nombre contenga "pattern"
function Core.findItem(pattern)
    local low = tostring(pattern):lower()
    for k, v in pairs(Core.inventory()) do
        if v > 0 and tostring(k):lower():find(low, 1, true) then return k, v end
    end
end

local function dataValue(key)
    local d = plr:FindFirstChild("Data")
    if not d then return nil end
    local v = d:FindFirstChild(key)
    if not v then return nil end
    return tonumber(v.Value) or v.Value
end
Core.dataValue = dataValue
function Core.beli() return tonumber(dataValue("Beli")) or tonumber(dataValue("Money")) or 0 end
function Core.frags() return tonumber(dataValue("Fragments")) or tonumber(dataValue("Fragment")) or 0 end
function Core.level() return tonumber(dataValue("Level")) or 0 end

-- ───────── compatibilidad con el Divinity Hub ─────────
local marinesBusy, marinesLast = false, -10

function Core.isMarines()
    return plr.Team ~= nil and tostring(plr.Team.Name):lower() == "marines"
end

function Core.selectMarines(force)
    if not force and Core.isMarines() then return true end
    if marinesBusy or os.clock() - marinesLast < 3 then return false end
    marinesBusy, marinesLast = true, os.clock()
    local remotes = RS:FindFirstChild("Remotes")
    local CommF_  = remotes and remotes:FindFirstChild("CommF_")
    local ok = false
    if CommF_ then
        ok = pcall(function() CommF_:InvokeServer("SetTeam", "Marines") end)
    end
    marinesBusy = false
    return ok
end

function Core.autoTeam(on)
    _G.DS_AUTOTEAM = on and true or false
    if _G.DS_AUTOTEAM and not Core.isMarines() then Core.selectMarines(false) end
end

-- ───────── Dojo: cinturones ─────────
-- Los cinturones NO son items del inventario: se deducen de la quest del Dojo.
local BELT_ORDER = {"White", "Yellow", "Orange", "Green", "Blue", "Purple", "Red", "Black"}
local BELT_PREV = {
    White = nil, Yellow = "White", Orange = "Yellow", Green = "Orange",
    Blue = "Green", Purple = "Blue", Red = "Purple", Black = "Red",
}
Core.BELT_ORDER = BELT_ORDER
Core.BELT_PREV  = BELT_PREV

function Core.beltRank(name)
    for i, n in ipairs(BELT_ORDER) do if n == name then return i end end
    return 0
end

-- respaldo: algunos usuarios tienen el cinturón como item
function Core.belt()
    local inv = Core.inventory()
    for i = #BELT_ORDER, 1, -1 do
        local color = BELT_ORDER[i]
        for k, v in pairs(inv) do
            local low = tostring(k):lower()
            if v > 0 and low:find("belt", 1, true) and low:find(color:lower(), 1, true) then
                return color
            end
        end
    end
end

-- ───────── Quest del Dojo ─────────
-- Cómo se comporta el servidor (visto en los logs):
--   * Solo entrega la quest si estás CERCA del Dojo Trainer.
--   * Si te alejas, deja de responder, pero la quest SIGUE ACTIVA.
--   * Si se le pregunta muy seguido (spam de RequestQuest) contesta nil aunque haya quest.
-- Por eso:
--   * hay un único lector (esta función) con intervalo mínimo entre lecturas reales;
--   * la última quest leída se guarda en _G.DS_DOJO_MEM y se sigue usando lejos del NPC;
--   * nil NUNCA borra la quest recordada (solo una respuesta explícita sin Quest, el
--     reclamo del cinturón o muchas lecturas nil seguidas estando junto al trainer).
-- Devuelve { target, progress, goal, owned, live, far, failed, none, remembered, raw }
local questCacheT, questCacheV = -10, nil
local lastCall, lastActivate = -100, -100
local nilN, noQuestN = 0, 0

Core.TRAINER_POS     = Vector3.new(5868.45, 1207.78, 870.82)
Core.DOJO_READ_RANGE = 20
Core.DOJO_MIN_GAP    = 4    -- s entre lecturas reales cerca del trainer
Core.DOJO_FAR_GAP    = 12   -- s entre intentos de lectura lejos (por si el servidor sí responde)
Core.DOJO_NIL_LIMIT  = 6    -- lecturas nil seguidas (cerca, sin quest recordada) = "sin misión"
Core.DOJO_NIL_FORGET = 15   -- lecturas nil seguidas (cerca, CON quest recordada) para olvidarla

function Core.nearTrainer(range)
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    return root ~= nil and (root.Position - Core.TRAINER_POS).Magnitude <= (range or Core.DOJO_READ_RANGE)
end

-- vuela junto al Dojo Trainer (devuelve true si quedó cerca)
function Core.goTrainer(stopFn)
    if Core.nearTrainer(12) then return true end
    pcall(function() Core.unhover() end)
    pcall(function() Core.clearAnchor() end)
    Core.flyTo(CFrame.new(Core.TRAINER_POS + Vector3.new(0, 4, 0)), 180, stopFn)
    return Core.nearTrainer()
end

-- "hablar" con el trainer (ProximityPrompt + Speak): a veces hace falta para que entregue la quest
function Core.dojoActivate()
    if os.clock() - lastActivate < 15 then return end
    lastActivate = os.clock()
    pcall(function()
        local npc = Core.npc("Dojo Trainer")
        if npc then Core.prompt(npc:FindFirstChildWhichIsA("ProximityPrompt", true)) end
    end)
    task.wait(0.6)
    Core.dojo("Speak")
    task.wait(0.6)
end

-- JSON seguro para los logs (JSONEncode falla con Instances / tablas mixtas y salía "null")
function Core.dump(v, depth)
    depth = depth or 0
    if type(v) ~= "table" then
        if type(v) == "string" then return ("%q"):format(v) end
        return tostring(v)
    end
    if depth > 3 then return "{...}" end
    local parts = {}
    for k, val in pairs(v) do
        parts[#parts + 1] = tostring(k) .. "=" .. Core.dump(val, depth + 1)
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

local function fromMem(extra)
    local m = _G.DS_DOJO_MEM
    local r = {
        target     = m and m.target or nil,
        progress   = m and m.progress or 0,
        goal       = m and m.goal or 0,
        owned      = (m and BELT_PREV[m.target]) or _G.DS_BELT_OWNED,
        remembered = m ~= nil,
        raw        = m and m.raw or nil,
        memT       = m and m.t or nil,
    }
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
end

function Core.dojoQuest(force)
    local near = Core.nearTrainer()
    local gap  = near and Core.DOJO_MIN_GAP or Core.DOJO_FAR_GAP
    local now  = os.clock()

    if questCacheV and (now - questCacheT) < gap and not force then
        questCacheV.far = not near
        return questCacheV
    end
    -- aun con force, nunca más de una lectura real cada 2 s (el servidor contesta nil al spam)
    if now - lastCall < 2 then
        if questCacheV then questCacheV.far = not near; return questCacheV end
        return fromMem({ far = not near, failed = near and not _G.DS_DOJO_MEM })
    end

    lastCall = now
    local res = Core.dojo("RequestQuest")
    questCacheT = os.clock()
    local q = type(res) == "table" and res.Quest or nil

    if q then
        -- quest viva: se recuerda (sirve lejos del trainer)
        _G.DS_DOJO_MEM = {
            target   = tostring(q.BeltName),
            progress = tonumber(q.Progress) or 0,
            goal     = tonumber(q.Goal) or 0,
            t        = os.clock(),
            raw      = res,
        }
        nilN, noQuestN = 0, 0
        _G.DS_DOJO_NOQUEST_AT = nil
        questCacheV = fromMem({ live = true, far = not near })
        return questCacheV
    end

    if not near then
        -- lejos: el silencio no significa nada, se usa la quest recordada
        questCacheV = fromMem({ far = true })
        return questCacheV
    end

    -- cerca del trainer y sin Quest en la respuesta
    if res == nil then nilN = nilN + 1 else noQuestN = noQuestN + 1 end

    if _G.DS_DOJO_MEM then
        if noQuestN >= 3 or nilN >= Core.DOJO_NIL_FORGET then
            print("[Core] el Dojo ya no tiene la quest " .. tostring(_G.DS_DOJO_MEM.target) .. ", la olvido.")
            _G.DS_DOJO_MEM = nil
        else
            if res == nil then Core.dojoActivate() end
            questCacheV = fromMem({ failed = (res == nil) })
            return questCacheV
        end
    end

    if res == nil and nilN < Core.DOJO_NIL_LIMIT then
        Core.dojoActivate()
        questCacheV = { target = nil, owned = _G.DS_BELT_OWNED, failed = true, raw = res }
        return questCacheV
    end

    questCacheV = { target = nil, owned = _G.DS_BELT_OWNED, none = true, raw = res }
    return questCacheV
end

-- borra la caché (NO la quest recordada) para forzar una lectura nueva
function Core.dojoReset() questCacheT, questCacheV = -10, nil end
-- olvida la quest recordada
function Core.dojoForget() _G.DS_DOJO_MEM = nil; nilN, noQuestN = 0, 0; Core.dojoReset() end

-- Reclama la quest del Dojo si ya está completa. Devuelve true si reclamó.
function Core.claimDojo()
    if os.clock() - lastCall < 2 then task.wait(2 - (os.clock() - lastCall)) end
    lastCall = os.clock()
    local res = Core.dojo("RequestQuest")
    local q = type(res) == "table" and res.Quest or nil
    if not q then return false end
    if (tonumber(q.Progress) or 0) >= (tonumber(q.Goal) or 1) then
        Core.dojo("ClaimQuest")
        _G.DS_BELT_OWNED = tostring(q.BeltName)
        Core.dojoForget()
        return true
    end
    _G.DS_DOJO_MEM = {
        target = tostring(q.BeltName), progress = tonumber(q.Progress) or 0,
        goal = tonumber(q.Goal) or 0, t = os.clock(), raw = res,
    }
    return false
end

-- Cinturón que ya tienes (deducido de la quest o de lo reclamado en esta sesión)
function Core.ownedBelt()
    local q = Core.dojoQuest()
    if _G.DS_BELT_OWNED then return _G.DS_BELT_OWNED end
    if q and q.owned then return q.owned end
    return Core.belt()
end

function Core.hasBlackBelt() return Core.ownedBelt() == "Black" end

function Core.hasTether()
    if _G.DS_TETHER then return true end
    local d = plr:FindFirstChild("Data")
    if d then
        for _, k in ipairs({"DragonTether", "Tether", "HasTether"}) do
            local v = d:FindFirstChild(k)
            if v and (v.Value == true or v.Value == 1) then return true end
        end
    end
    local name = Core.findItem("tether")
    return name ~= nil
end

-- ───────── NPC ─────────
function Core.npc(name)
    local folders = {workspace:FindFirstChild("NPCs"), RS:FindFirstChild("NPCs")}
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    local best, bestD
    for _, folder in ipairs(folders) do
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if m.Name == name then
                    local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
                    if hrp then
                        local d = root and (root.Position - hrp.Position).Magnitude or 0
                        if not bestD or d < bestD then best, bestD = m, d end
                    end
                end
            end
        end
    end
    if not best then
        pcall(function()
            local mgr = require(RS:WaitForChild("NPCManager", 10))
            local list = mgr.getNPCsByName(name)
            local e = list and list[1]
            best = e and e._modelState and e._modelState._instance
        end)
    end
    return best
end

-- vuela hasta el NPC y devuelve el modelo (o nil si no existe)
function Core.goNPC(name, dist, stopFn)
    local m = Core.npc(name)
    if not m then return nil end
    local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if not (hrp and root) then return m end
    dist = dist or 6
    if (root.Position - hrp.Position).Magnitude > dist then
        Core.flyTo(hrp.CFrame * CFrame.new(0, 3, dist * 0.5), 180, stopFn)
    end
    return m
end

-- ───────── remotos del juego ─────────
function Core.net(name)
    local ok, net = pcall(function()
        return RS:WaitForChild("Modules", 10):WaitForChild("Net", 10):WaitForChild(name, 10)
    end)
    return ok and net or nil
end

function Core.craft(item, count)
    local rf = Core.net("RF/Craft")
    if not rf then return false, "sin RF/Craft" end
    local ok, res = pcall(function() return rf:InvokeServer("Craft", item, count or 1, {}) end)
    return ok, res
end

function Core.dojo(cmd)
    local rf = Core.net("RF/InteractDragonQuest")
    if not rf then return nil end
    local ok, res = pcall(function() return rf:InvokeServer({NPC = "Dojo Trainer", Command = cmd}) end)
    return ok and res or nil
end

function Core.wizard(cmd, extra)
    local rf = Core.net("RF/InteractDragonQuest")
    if not rf then return nil end
    local args = {NPC = "Dragon Wizard", Command = cmd}
    if type(extra) == "table" then for k, v in pairs(extra) do args[k] = v end end
    local ok, res = pcall(function() return rf:InvokeServer(args) end)
    return ok and res or nil
end

function Core.dragonHunter(context)
    local rf = Core.net("RF/DragonHunter")
    if not rf then return nil end
    local ok, res = pcall(function() return rf:InvokeServer({Context = context}) end)
    return ok and res or nil
end

function Core.prompt(prox)
    if not prox then return false end
    local ok = pcall(function() fireproximityprompt(prox, 1) end)
    if not ok and fireproximityprompt then pcall(function() fireproximityprompt(prox) end) end
    return ok
end

function Core.waitFor(fn, secs)
    local t0 = os.clock()
    while os.clock() - t0 < (secs or 5) do
        local ok, r = pcall(fn)
        if ok and r then return r end
        task.wait(0.2)
    end
end

-- ───────── barco / viaje ─────────
Core.PORT = CFrame.new(-16204.0810546875, 9.0863618850708, 479.2259521484375)

function Core.boat()
    local boats = workspace:FindFirstChild("Boats")
    if not boats then return nil end
    for _, b in ipairs(boats:GetChildren()) do
        local owner = b:FindFirstChild("Owner")
        local hum = b:FindFirstChild("Humanoid")
        if owner and tostring(owner.Value) == plr.Name and (not hum or hum.Value > 0) then return b end
    end
end

function Core.noclipModel(model)
    if not model then return end
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
    end
end

function Core.buyBoat(kind)
    local ok = pcall(function()
        RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("BuyBoat", kind or "PirateBrigade")
    end)
    return ok
end

function Core.sitBoat(boat)
    boat = boat or Core.boat()
    if not boat then return false end
    local seat = boat:FindFirstChild("VehicleSeat") or boat:FindFirstChildWhichIsA("VehicleSeat", true)
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (seat and hum) then return false end
    if hum.Sit then return true end
    Core.unhover()
    Core.flyTo(seat.CFrame * CFrame.new(0, 2, 0), 180)
    return Core.waitFor(function() return hum.Sit end, 8) ~= nil
end

-- compra/recupera barco y se sienta; devuelve el barco o nil
function Core.prepareBoat(stopFn)
    local boat = Core.boat()
    if not boat then
        local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        if root and (root.Position - Core.PORT.Position).Magnitude > 12 then
            Core.flyTo(Core.PORT, 180, stopFn)
            return nil
        end
        Core.buyBoat()
        boat = Core.waitFor(function() return Core.boat() end, 12)
        if not boat then return nil end
    end
    if not Core.sitBoat(boat) then return nil end
    return boat
end

-- mueve el asiento del barco hacia adelante (eje local Z) a "speed" studs/s
-- hasta que shouldStop() sea true o pasen maxSecs
function Core.sailForward(boat, speed, maxSecs, shouldStop)
    boat = boat or Core.boat()
    local seat = boat and boat:FindFirstChild("VehicleSeat")
    local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
    if not (seat and hum) then return false end
    Core.noclipModel(boat)
    speed = speed or 220
    local t0 = os.clock()
    while seat.Parent and not shouldStop() do
        if os.clock() - t0 > (maxSecs or 300) then break end
        if hum.SeatPart ~= seat then break end
        local dt = task.wait(0.1) or 0.1
        seat.CFrame = seat.CFrame * CFrame.new(0, 0, speed * dt)
        seat.AssemblyLinearVelocity = Vector3.zero
        seat.AssemblyAngularVelocity = Vector3.zero
    end
    return shouldStop()
end

-- mueve el asiento del barco hacia un punto (Vector3) a "speed" studs/s
function Core.moveBoatTo(boat, dest, speed, stopFn, tol)
    boat = boat or Core.boat()
    local seat = boat and boat:FindFirstChild("VehicleSeat")
    local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
    if not (seat and hum) then return false end
    Core.noclipModel(boat)
    speed, tol = speed or 300, tol or 40
    while seat.Parent and (seat.Position - dest).Magnitude > tol do
        if stopFn and stopFn() then return false end
        if hum.SeatPart ~= seat then return false end
        local dt = task.wait(0.1) or 0.1
        local dir = (dest - seat.Position)
        if dir.Magnitude < 1 then break end
        seat.CFrame = seat.CFrame + dir.Unit * (speed * dt)
        seat.AssemblyLinearVelocity = Vector3.zero
        seat.AssemblyAngularVelocity = Vector3.zero
    end
    return (seat.Position - dest).Magnitude <= tol
end

-- ───────── timers de raid/evento ─────────
local function hudVisible(name)
    local ok, gui = pcall(function() return plr.PlayerGui:WaitForChild("Main", 5) end)
    local th = ok and gui and gui:FindFirstChild("TopHUDList")
    local t = th and th:FindFirstChild(name)
    return (t and t.Visible) or false
end
function Core.raidActive()
    return hudVisible("PrehistoricRaidTimer") or hudVisible("RaidTimer")
end
function Core.prehistoricSpawned()
    local map = workspace:FindFirstChild("Map")
    return map and map:FindFirstChild("PrehistoricIsland") ~= nil
end

function Core.destroy()
    for _, c in pairs(conns) do c:Disconnect() end
    noclipOn, stunOn, holding, busoOn, alive = false, false, false, false, false
    _G.DS_CORE = nil
end

_G.DS_CORE = Core
print("[Core] listo (vuelo + noclip + anti stun)")
