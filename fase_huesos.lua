-- Dragonstorm | Huesos: farmea Bones en el Haunted Castle (Third Sea)
-- y cambia 50 Bones por intentos de Fire Essence SIN dejar de farmear.
-- Se detiene solo cuando consigue la Fire Essence.
-- Mobs: Reborn Skeleton, Living Zombie, Demonic Soul, Posessed Mummy
-- Para parar: _G.HU_RUN = false

if _G.HU_LOADED then _G.HU_RUN = false task.wait(0.25) end
_G.HU_LOADED = true
_G.HU_RUN = true

local CFG = {
    TOOLS         = {"Dragon Talon", "Dragon Claw"}, -- estilo a usar (el primero que tengas)
    SKILLS        = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    USE_SKILLS  = false, -- false = solo golpes normales, true = también skills
    CLICK_DELAY = 0.06,  -- seg entre golpes
    HEIGHT        = 20,      -- altura sobre el enemigo
    SPEED         = 250,    -- velocidad al farmear (ir hacia los mobs)
    TRAVEL_SPEED  = 180,    -- velocidad al viajar entre islas
    BRING         = true,   -- junta los mobs del mismo tipo bajo ti (false = apagado)
    BRING_COUNT = 4,      -- cuántos mobs junta
    BRING_RANGE   = 150,
    CHOC_COUNT    = 4,     -- en Isla de Chocolate: junta mobs cercanos
    CHOC_RANGE    = 150,
    NO_RENDER     = false,  -- true = pantalla negra (menos lag/batería)
    BONES_PER_TRY = 50,     -- huesos por intercambio
    MAX_TRIES     = 10,     -- intentos por ventana (el juego da 10 cada 2h)
    COOLDOWN      = 7230,   -- seg de la ventana (2h + 30s)
    CASTLE_CENTER = Vector3.new(-9450, 100, 6100), -- centro del Haunted Castle
    CASTLE_RADIUS = 1800,   -- si estás más lejos que esto, vuela primero al castillo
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

-- ───────── huesos / fire essence ─────────
local function getBones()
    local ok, r = pcall(function() return CommF:InvokeServer("Bones", "Check") end)
    return ok and tonumber(r) or nil
end

local function hasEssence()
    local ok, inv = pcall(function() return CommF:InvokeServer("getInventory") end)
    if ok and type(inv) == "table" then
        for _, it in ipairs(inv) do
            local n = tostring(it.Name):lower()
            if n:find("fire") and n:find("essence") then return true end
        end
    end
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        for _, t in ipairs(c and c:GetChildren() or {}) do
            local n = t.Name:lower()
            if n:find("fire") and n:find("essence") then return true end
        end
    end
    return false
end

local tries, windowStart, busy = 0, os.clock(), false

local function exchange()
    local ok, res = pcall(function() return CommF:InvokeServer("Bones", "Buy", 1, 1) end)
    tries = tries + 1
    print("[Huesos] intercambio " .. tries .. "/" .. CFG.MAX_TRIES .. ":", ok, res)
    if hasEssence() then
        _G.DS_ESSENCE = true
        _G.HU_RUN = false
        warn("[Huesos] ¡Fire Essence conseguida!")
    end
    busy = false
end

-- revisa huesos aparte, así el farmeo nunca se detiene
task.spawn(function()
    local lastPrint, nilCount = 0, 0
    while _G.HU_RUN do
        if os.clock() - windowStart >= CFG.COOLDOWN then
            tries, windowStart = 0, os.clock()
        end

        local b = getBones()
        if not b then
            nilCount = nilCount + 1
            if nilCount == 3 then warn("[Huesos] No pude leer tus huesos") end
        else
            if os.clock() - lastPrint > 30 then
                lastPrint = os.clock()
                print("[Huesos] " .. b .. " huesos")
            end
            if not busy and tries < CFG.MAX_TRIES and b >= CFG.BONES_PER_TRY then
                if tries == 0 then windowStart = os.clock() end
                busy = true
                task.spawn(exchange)
            end
        end
        task.wait(1)
    end
end)

-- ───────── farmeo ─────────
local function press(key)
    VIM:SendKeyEvent(true, key, false, game)
    VIM:SendKeyEvent(false, key, false, game)
end

local function goTo(root, pos, speed)
    speed = speed or CFG.SPEED
    local dest = CFrame.new(pos + Vector3.new(0, CFG.HEIGHT, 0))
    if _G.DS_CORE then
        _G.DS_CORE.flyTo(dest, speed, function() return not _G.HU_RUN end)
        return
    end
    local dist = (root.Position - pos).Magnitude
    local tw = Tween:Create(root, TweenInfo.new(dist / speed, Enum.EasingStyle.Linear), {CFrame = dest})
    tw:Play()
    tw.Completed:Wait()
end

local function nearest(root, only)
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return end
    local best, bestDist
    for _, e in ipairs(enemies:GetChildren()) do
        if (only and _G.DS_CORE and _G.DS_CORE.isChocMob(e.Name)) or (not only and SPAWNS[e.Name]) then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local d = (r.Position - root.Position).Magnitude
                if not bestDist or d < bestDist then best, bestDist = e, d end
            end
        end
    end
    return best
end

local function bring(target, tr)
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return end
    for _, e in ipairs(enemies:GetChildren()) do
        if e ~= target and e.Name == target.Name then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 and (r.Position - tr.Position).Magnitude <= CFG.BRING_RANGE then
                r.CFrame = tr.CFrame
                r.CanCollide = false
                h.WalkSpeed = 0
                h.JumpPower = 0
            end
        end
    end
end

-- ───────── estilo de combate ─────────
local blocked, fails = {}, {}

local function ensureStyle(char, hum)
    local best, owned = nil, false
    for _, n in ipairs(CFG.TOOLS) do
        if char:FindFirstChild(n) or plr.Backpack:FindFirstChild(n) then
            owned = true
            if not blocked[n] then best = n break end
        end
    end
    if not best then
        _G.HU_RUN = false
        warn(owned and "[Huesos] No deja equipar ni Dragon Talon ni Dragon Breath, me detengo."
            or "[Huesos] No tienes Dragon Talon ni Dragon Breath, me detengo.")
        return false
    end
    if char:FindFirstChild(best) then return true end -- ya está puesto: a farmear

    local t = plr.Backpack:FindFirstChild(best)
    pcall(function() hum:EquipTool(t) end)
    task.wait(0.4)
    if char:FindFirstChild(best) then return true end

    fails[best] = (fails[best] or 0) + 1
    if fails[best] >= 3 then
        blocked[best] = true
        warn("[Huesos] No deja equipar " .. best .. ", pruebo con el siguiente estilo")
    end
    return false
end

local target, zone, chocIdx = nil, 1, 1

local attacking = false

local function step()
    attacking = false
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root) or hum.Health <= 0 then target = nil return end

    -- estilo: Dragon Talon primero; si no deja, Dragon Breath; si ninguno deja, se detiene
    if not ensureStyle(char, hum) then return end

    -- dónde farmear:
    --   · giros disponibles (menos de MAX_TRIES) -> Haunted Castle (huesos)
    --   · giros agotados, esperando la ventana   -> Isla de Chocolate (subir nivel)
    local mode, cMob, cPos, cSpawns = "castle", nil, nil, nil
    if tries >= CFG.MAX_TRIES and _G.DS_CORE then
        local m, p, sp = _G.DS_CORE.chocolate()
        if m then mode, cMob, cPos, cSpawns = "choc", m, p, sp end
    end

    if mode == "castle" and (root.Position - CFG.CASTLE_CENTER).Magnitude > CFG.CASTLE_RADIUS then
        target = nil
        goTo(root, SPAWNS[ORDER[zone]], CFG.TRAVEL_SPEED)
        return
    end

    target = nearest(root, cMob)
    if not target then
        if _G.DS_CORE then _G.DS_CORE.unhover() end
        if mode == "choc" then
            local list = (cSpawns and #cSpawns > 0 and cSpawns) or (cPos and {cPos} or {})
            local pos = list[chocIdx] or cPos
            if pos and (root.Position - pos).Magnitude > 80 then
                goTo(root, pos, CFG.TRAVEL_SPEED)
            elseif #list > 1 then
                chocIdx = chocIdx % #list + 1
                task.wait(0.5)
            else
                task.wait(1)
            end
        else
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

    repeat
        char = plr.Character
        hum  = char and char:FindFirstChildOfClass("Humanoid")
        root = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and root) or hum.Health <= 0 or not _G.HU_RUN then break end
        if not ensureStyle(char, hum) then break end
        local th = target and target.Parent and target:FindFirstChild("Humanoid")
        local tr = target and target.Parent and target:FindFirstChild("HumanoidRootPart")
        if not (th and tr and th.Health > 0) then break end

        if (root.Position - tr.Position).Magnitude > 55 then
            attacking = false
            if _G.DS_CORE then _G.DS_CORE.unhover() end
            goTo(root, tr.Position)
        else
            if CFG.BRING then
                if _G.DS_CORE then _G.DS_CORE.bring(target, CFG.BRING_COUNT, CFG.BRING_RANGE)
                else bring(target, tr) end
            end
            if _G.DS_CORE then
                _G.DS_CORE.hover(tr, CFG.HEIGHT)
                _G.DS_CORE.buso()
            else
                root.CFrame = CFrame.lookAt(tr.Position + Vector3.new(0, CFG.HEIGHT, 0), tr.Position)
                root.AssemblyLinearVelocity = Vector3.zero
            end
            attacking = true
            if CFG.USE_SKILLS then
                for _, k in ipairs(CFG.SKILLS) do press(k) end
            end
        end
        task.wait(0.08)
    until not _G.HU_RUN or not (target and target.Parent and target:FindFirstChild("Humanoid") and target.Humanoid.Health > 0)

    attacking = false
    if _G.DS_CORE then _G.DS_CORE.unhover() end
    target = nil
end

-- golpes rápidos, aparte del loop principal
task.spawn(function()
    while _G.HU_RUN do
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
