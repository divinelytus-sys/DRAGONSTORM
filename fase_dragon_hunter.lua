-- Dragonstorm | Farmear Blaze Embers con el Dragon Hunter (Dragon Dojo, Hydra)
-- Requisitos: Dragon Talon 500 de maestría y cinturón Yellow (el NPC te ignora si no).
-- Por defecto junta 45 (15 para Volcanic Magnet + 30 para Dragonstorm).
-- Ajusta con _G.DS_EMBER_TARGET.
-- Para parar: _G.DH_RUN = false

if _G.DH_LOADED then _G.DH_RUN = false task.wait(0.3) end
_G.DH_LOADED = true
_G.DH_RUN = true

local Core = _G.DS_CORE
if not Core then
    _G.DH_RUN = false
    warn("[Hunter] Falta core.lua (ejecuta main.lua)")
    return
end

local CFG = {
    TARGET       = tonumber(_G.DS_EMBER_TARGET) or 45,
    TOOLS        = {"Dragon Talon", "Dragon Claw"},
    SKILLS       = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V},
    HEIGHT       = 20,
    SPEED        = 250,
    TRAVEL_SPEED = 180,
    CLICK_DELAY  = 0.06,
    BRING_COUNT  = 4,
    BRING_RANGE  = 150,
    REFRESH      = 15, -- seg entre revisiones del NPC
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

local function press(key)
    VIM:SendKeyEvent(true, key, false, game)
    VIM:SendKeyEvent(false, key, false, game)
end

local function findEnemy(name)
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return end
    for _, e in ipairs(folder:GetChildren()) do
        if clean(e.Name) == name then
            local h, r = e:FindFirstChild("Humanoid"), e:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then return e end
        end
    end
end

local function findSpawn(name)
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local spawns = origin and origin:FindFirstChild("EnemySpawns")
    if spawns then
        for _, p in ipairs(spawns:GetChildren()) do
            if p:IsA("BasePart") and clean(p.Name) == name then return p end
        end
    end
    if getnilinstances then
        for _, p in ipairs(getnilinstances()) do
            if p:IsA("BasePart") and clean(p.Name) == name then return p end
        end
    end
end

local function findEmber()
    for _, y in ipairs(workspace:GetChildren()) do
        if y.Name == "EmberTemplate" and not y:FindFirstChild("Ignored")
            and y:FindFirstChild("Part") and y.Part.Position.Y > -100 then
            return y
        end
    end
end

local function findTree()
    local map = workspace:FindFirstChild("Map")
    local wf = map and map:FindFirstChild("Waterfall")
    local island = wf and wf:FindFirstChild("IslandModel")
    if not island then return end
    local function search(obj)
        for _, c in ipairs(obj:GetChildren()) do
            if c:IsA("Model") and c.Name == "Tree" and not c:GetAttribute("AlreadyDestroyedClient")
                and c:FindFirstChild("Group") and not c:FindFirstChild("Ignored") then
                if c.Group:FindFirstChild("Meshes/bambootree") or c.Group:FindFirstChild("Meshes/plant1_Icosphere") then
                    return c
                end
            end
            local d = search(c)
            if d then return d end
        end
    end
    return search(island)
end

-- ───────── estado ─────────
local questText, lastRefresh = nil, 0
local enemy, tree = nil, nil
local attacking = false

local function refreshQuest()
    local m = Core.goNPC("Dragon Hunter", 8, function() return not _G.DH_RUN end)
    if not m then
        warn("[Hunter] No encontré al Dragon Hunter (Dragon Dojo, Hydra)")
        return false
    end
    local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if not (hrp and root) or (root.Position - hrp.Position).Magnitude > 10 then return false end

    local ok, check = pcall(function() return Core.dragonHunter("Check") end)
    local text = ok and type(check) == "table" and check.Text or nil
    if not text then
        local ok2, req = pcall(function() return Core.dragonHunter("RequestQuest") end)
        text = ok2 and type(req) == "table" and req.Text or nil
        if not text and ok2 then
            -- el servidor a veces devuelve texto plano
            text = type(req) == "string" and req or nil
        end
    end
    if text then
        if text ~= questText then print("[Hunter] misión: " .. tostring(text)) end
        questText = text
    end
    lastRefresh = os.clock()
    return questText ~= nil
end

local function step()
    attacking = false
    local char = plr.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root) or hum.Health <= 0 then enemy, tree = nil, nil return end

    local have = Core.itemCount("Blaze Ember")
    if have >= CFG.TARGET then
        _G.DH_RUN = false
        warn("[Hunter] Listo: " .. have .. " Blaze Embers")
        return
    end

    if not ensureTool(char, hum) then
        _G.DH_RUN = false
        warn("[Hunter] No tengo Dragon Talon ni Dragon Breath")
        return
    end

    -- siempre recoger el EmberTemplate si aparece
    local ember = findEmber()
    if ember then
        local part = ember.Part
        if (root.Position - part.Position).Magnitude > 8 then
            Core.flyTo(part.CFrame, CFG.SPEED, function() return not _G.DH_RUN end)
        else
            if firetouchinterest then
                pcall(function()
                    firetouchinterest(root, part, 0)
                    firetouchinterest(root, part, 1)
                end)
            end
            Core.prompt(part:FindFirstChildWhichIsA("ProximityPrompt", true))
            task.wait(0.5)
        end
        return
    end

    if not questText or os.clock() - lastRefresh > CFG.REFRESH then
        refreshQuest()
        if not _G.DH_RUN then return end
        if not questText then task.wait(2) return end -- NPC no encontrado / sin texto: no martillar
    end

    local text = questText

    if text:lower():find("locked", 1, true) then
        _G.DS_HUNTER_LOCKED = os.clock()
        warn("[Hunter] El Dragon Hunter está bloqueado (Locked): falta el cinturón Yellow del Dojo. Detengo el módulo.")
        _G.DH_RUN = false
        return
    end

    if text:find("Hydra Enforcer", 1, true) then
        enemy = enemy or findEnemy("Hydra Enforcer")
        if not enemy then
            local sp = findSpawn("Hydra Enforcer")
            if sp then Core.flyTo(sp.CFrame * CFrame.new(0, 60, 0), CFG.TRAVEL_SPEED, function() return not _G.DH_RUN end) end
            return
        end
    elseif text:find("Venomous Assailant", 1, true) then
        enemy = enemy or findEnemy("Venomous Assailant")
        if not enemy then
            local sp = findSpawn("Venomous Assailant")
            if sp then Core.flyTo(sp.CFrame * CFrame.new(0, 60, 0), CFG.TRAVEL_SPEED, function() return not _G.DH_RUN end) end
            return
        end
    elseif text:find("tree", 1, true) or text:find("Tree", 1, true) then
        if tree and (not tree.Parent or tree:GetAttribute("AlreadyDestroyedClient")) then
            tree = nil
        end
        tree = tree or findTree()
        if tree then
            local pos = tree.WorldPivot.Position
            if (root.Position - pos).Magnitude > 12 then
                Core.flyTo(CFrame.new(pos + Vector3.new(0, 10, 8)), CFG.SPEED, function() return not _G.DH_RUN end)
            end
        else
            -- no hay árboles cargados: vuelve al NPC a revisar
            if os.clock() - lastRefresh > 5 then lastRefresh = 0 end
        end
        return
    else
        -- misión desconocida: avisa UNA vez por texto y revisa de nuevo más tarde
        if text ~= _G.DH_UNKNOWN_SEEN then
            _G.DH_UNKNOWN_SEEN = text
            warn("[Hunter] misión no soportada: " .. tostring(text))
        end
        questText = nil
        task.wait(3)
        return
    end

    local target = enemy
    local tr = target and target:FindFirstChild("HumanoidRootPart")
    if not (tr and target.Humanoid and target.Humanoid.Health > 0) then enemy = nil return end

    if (root.Position - tr.Position).Magnitude > 60 then
        Core.flyTo(tr.CFrame * CFrame.new(0, CFG.HEIGHT, 0), CFG.SPEED, function() return not _G.DH_RUN end)
        return
    end

    Core.bring(target, CFG.BRING_COUNT, CFG.BRING_RANGE)
    Core.hover(tr, CFG.HEIGHT)
    Core.buso()
    attacking = true
end

-- hilo de combate (mobs o árboles)
task.spawn(function()
    while _G.DH_RUN do
        local char = plr.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if tree and tree.Parent and root then
            local pos = tree.WorldPivot.Position
            local treePart = tree.PrimaryPart or tree:FindFirstChildWhichIsA("BasePart", true)
            if treePart then Core.hover(treePart, 10) end
            for _, p in ipairs(tree:GetDescendants()) do
                if p:IsA("BasePart") then
                    Core.hitPart(p)
                    break
                end
            end
            for _, k in ipairs(CFG.SKILLS) do press(k) end
            VUser:ClickButton1(Vector2.new())
        elseif attacking and root then
            if not Core.punch() then VUser:ClickButton1(Vector2.new()) end
        end
        task.wait(CFG.CLICK_DELAY)
    end
end)

Core.enable()

task.spawn(function()
    while _G.DH_RUN do
        local ok, err = pcall(step)
        if not ok then warn("[Hunter] " .. tostring(err)) end
        task.wait(0.15)
    end
    Core.disable()
    print("[Hunter] detenido")
end)
