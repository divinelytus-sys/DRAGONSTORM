-- Dragonstorm | main: progresión completa (13 pasos)
-- Revisa en qué paso vas y ejecuta el módulo que toca.
-- Para parar todo: _G.DS_MAIN = false
--
-- Orden que sigue:
--   1) Dragon Breath (Sabi) -> 2) maestría 400 -> 3) Bones/Fire Essence ->
--   4) Dragon Talon (Uzoth) -> 5) maestría 500 -> 6) 10 Dragon Scales ->
--   7) Dojo (White..Black, Orange/Blue son manuales) -> 8) Blaze Embers ->
--   9) Volcanic Magnet -> 10) Dragon Tether -> 11) Prehistoric (2 Eggs + 10 Bones)
--   12) verificar materiales -> 13) craftear Dragonstorm.
--
-- NOTA: los módulos se descargan del repo. Sube los archivos nuevos a GitHub
-- (rama main) antes de ejecutar main.lua en el juego.

local BASE = "https://raw.githubusercontent.com/divinelytus-sys/DRAGONSTORM/refs/heads/main/"
local MAIN_VERSION = "dojo-mem v3"
print("[Main] versión: " .. MAIN_VERSION)

local CFG = {
    BREATH        = "Dragon Claw",   -- nombre interno de Dragon Breath
    TALON         = "Dragon Talon",
    GOAL_BREATH   = 400,
    GOAL_TALON    = 500,
    SCALES        = 5,               -- receta real usa 5 (antes 10 y nunca terminaba)
    EMBERS_CRAFT  = 30,              -- receta Dragonstorm
    EMBERS_MAGNET = 15,              -- receta Volcanic Magnet
    EGGS          = 2,
    BONES         = 10,
    CHECK_EVERY   = 0.5,
    NOQUEST_CONFIRM = 3,             -- lecturas seguidas sin quest antes de liberar Embers/Magnet
    SWITCH_CONFIRM = 3,              -- lecturas seguidas iguales antes de cambiar de módulo
    RESPAWN_HOLD  = 3,               -- seg de espera tras reaparecer (la mochila tarda en cargar)
    NOQUEST_HOLD  = 900,             -- seg que se confía en que fase3 vio "sin misión" estando junto al trainer
    NOQUEST_HOLD_SHORT = 90,         -- igual, pero si aún no tienes cinturón / el Hunter está bloqueado
    MODULE_GRACE  = 6,               -- seg antes de considerar que un módulo se atascó
}

-- Estado que consume el Divinity Hub (y cualquier HUD externo)
_G.DS_STATE = _G.DS_STATE or {}

-- cada ejecución tiene su número: una copia vieja de main (que seguía esperando dentro de su
-- bucle cuando se recargó) ya no revive al volver DS_MAIN a true; solo la más nueva sigue.
_G.DS_MAIN_GEN = (_G.DS_MAIN_GEN or 0) + 1
local MAIN_GEN = _G.DS_MAIN_GEN
_G.DS_MAIN = false
task.wait(0.3)
_G.DS_MAIN = true

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer
local CommF   = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

-- ───────── mar / nivel ─────────
local SEA = {
    [2753915549]      = 1, -- First Sea
    [85211729168715]  = 1, -- First Sea (place alterno)
    [4442272183]      = 2, -- Second Sea
    [79091703265657]  = 2, -- Second Sea (place alterno)
    [7449423635]      = 3, -- Third Sea
    [100117331123089] = 3, -- Third Sea (place alterno)
}
local function sea() return SEA[game.PlaceId] end
local SEA_NAME = {[1] = "First Sea", [2] = "Second Sea", [3] = "Third Sea"}
local TRAVEL = {[1] = "TravelMain", [2] = "TravelDressrosa", [3] = "TravelZou"}

local function requestTravel(n)
    local cmd = TRAVEL[n]
    if not cmd then return false end
    warn(("[Main] viajando al %s (%s)... vuelve a ejecutar main al cargar."):format(SEA_NAME[n], cmd))
    local ok = pcall(function() CommF:InvokeServer(cmd) end)
    task.wait(3)
    return ok
end

-- ───────── utilidades ─────────
local function tool(name)
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        local t = c and c:FindFirstChild(name)
        if t then return t end
    end
end

local function hasTool(name) return tool(name) ~= nil end

local function mastery(t)
    local lv = t and (t:FindFirstChild("Level") or t:FindFirstChild("Mastery"))
    return (lv and lv:IsA("ValueBase")) and (tonumber(lv.Value) or 0) or 0
end

local function hasEssence()
    local C = _G.DS_CORE
    if C and C.findItem and C.findItem("fire essence") then return true end
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        for _, t in ipairs(c and c:GetChildren() or {}) do
            local n = tostring(t.Name):lower()
            if n:find("fire") and n:find("essence") then return true end
        end
    end
    return false
end

local function countAny(names)
    local C = _G.DS_CORE
    if not C then return 0 end
    local best = 0
    for _, n in ipairs(names) do
        local v = C.itemCount(n)
        if v > best then best = v end
    end
    return best
end

local function eggs()   return countAny({"Dragon Egg", "DragonEgg"}) end
local function bones()  return countAny({"Dinosaur Bone", "Dino Bone", "DinoBone", "Bone"}) end
local function scales() return countAny({"Dragon Scale", "Dragon Scales"}) end
local function embers() return countAny({"Blaze Ember", "Blaze Embers"}) end
local function scrap()  return countAny({"Scrap Metal"}) end

-- ───────── equipos ─────────
local function joinMarines()
    if plr.Team and plr.Team.Name == "Marines" then return true end
    pcall(function() CommF:InvokeServer("SetTeam", "Marines") end)
    local t0 = os.clock()
    while os.clock() - t0 < 2 and not (plr.Team and plr.Team.Name == "Marines") do
        task.wait(0.25)
    end
    print("[Main] equipo:", plr.Team and plr.Team.Name or "ninguno")
    return plr.Team and plr.Team.Name == "Marines"
end

-- ───────── carga de módulos ─────────
local function run(name)
    local url = BASE .. name .. ".lua"
    -- ?t= evita que raw.githubusercontent.com entregue una versión vieja en caché
    local okG, src = pcall(function() return game:HttpGet(url .. "?t=" .. tostring(os.time())) end)
    if not okG or type(src) ~= "string" or src:sub(1, 3) == "404" then
        warn("[Main] no pude descargar " .. url)
        warn("[Main] revisa que " .. name .. ".lua exista en GitHub (rama main).")
        return false
    end
    local fn, cerr = loadstring(src)
    if not fn then
        warn("[Main] " .. name .. ".lua tiene un error: " .. tostring(cerr))
        return false
    end
    local ok, err = pcall(fn)
    if not ok then warn("[Main] error ejecutando " .. name .. ": " .. tostring(err)) end
    return ok
end

local FLAGS = {
    fase1                  = "_G.DS_RUN",
    fase2                  = "_G.DS_RUN",
    ["fase_huesos"]        = "_G.HU_RUN",
    ["comprar_breath"]     = "_G.CB_RUN",
    ["comprar_talon"]      = "_G.CT_RUN",
    fase3                  = "_G.DJ_RUN",
    ["fase_scales"]        = "_G.DS_SCALES_RUN",
    ["fase_dragon_hunter"] = "_G.DH_RUN",
    ["fase_magnet"]        = "_G.MG_RUN",
    ["aprender_tether"]    = "_G.TT_RUN",
    ["fase_prehistoric"]   = "_G.PH_RUN",
    ["fase_dragonstorm"]   = "_G.DS_CRAFT_RUN",
}

local function stopAll()
    _G.DS_RUN, _G.HU_RUN, _G.FE_RUN, _G.DJ_RUN = false, false, false, false
    _G.CB_RUN, _G.CT_RUN, _G.DS_SCALES_RUN, _G.DH_RUN, _G.MG_RUN = false, false, false, false, false
    _G.TT_RUN, _G.PH_RUN, _G.DS_CRAFT_RUN = false, false, false
    pcall(function()
        local C = _G.DS_CORE
        if not C then return end
        if C.clearAnchor then C.clearAnchor() end
        if C.unhover then C.unhover() end
    end)
    task.wait(0.3)
end

local function moduleRunning(name)
    local expr = FLAGS[name]
    if not expr then return false end
    return _G[expr:gsub("^_G%.", "")] == true
end

-- ───────── estado ─────────
local noQuest = 0
local lastSpawn = os.clock()
plr.CharacterAdded:Connect(function() lastSpawn = os.clock() end)

-- muerto / respawneando / mochila sin cargar: no decidir nada (la mochila vacía parece "sin Breath/Talon")
local function playerReady()
    local ch  = plr.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (hum and hum.Health > 0 and plr:FindFirstChild("Backpack")) then return false end
    return os.clock() - lastSpawn > CFG.RESPAWN_HOLD
end

local function hasDragonstorm()
    if hasTool("Dragonstorm") or hasTool("Dragon Storm") then return true end
    local C = _G.DS_CORE
    if C and C.findItem and (C.findItem("dragonstorm") or C.findItem("dragon storm")) then
        return true
    end
    return false
end

-- Blaze Embers / Volcanic Magnet. Solo se llama en dos casos:
--   full=true  -> el Dojo está en cooldown (sin quest): se aprovecha para juntar todo (45, o 30 si ya hay Magnet)
--   full=false -> toca el volcán (Prehistoric): solo lo necesario para tener el Magnet (15 Embers)
-- Devuelve (estado, mensaje) o nil si no hace falta nada.
local function emberStep(C, full)
    local magnet = C.findItem("Volcanic Magnet")
    local need
    if full then
        need = magnet and CFG.EMBERS_CRAFT or (CFG.EMBERS_CRAFT + CFG.EMBERS_MAGNET)
    else
        need = magnet and 0 or CFG.EMBERS_MAGNET
    end
    if embers() < need then
        _G.DS_EMBER_TARGET = need
        return "fase_dragon_hunter",
            ("Farmando Blaze Embers con el Dragon Hunter: %d/%d..."):format(embers(), need)
    end
    if not magnet then
        return "fase_magnet",
            ("Crafteando Volcanic Magnet (Scrap %d/10, Embers %d/15)..."):format(scrap(), embers())
    end
end

local function state()
    local C = _G.DS_CORE
    if not C then return "core_missing", "core.lua no se cargó." end

    if hasDragonstorm() then
        return "done", "¡Ya tienes Dragonstorm!"
    end

    local talon  = tool(CFG.TALON)
    local breath = tool(CFG.BREATH)

    -- 1-2) Dragon Breath
    if not breath and not talon then
        if sea() == 2 then
            return "comprar_breath", "Comprando Dragon Breath con Sabi (1,500 Fragmentos)..."
        end
        if (C.level() or 0) >= 700 then
            return "travel2", "Viajando al Second Sea para comprar Dragon Breath (nivel 700+)..."
        end
        return "need_level700",
            "Necesitas nivel 700 para pasar al Second Sea y comprar Dragon Breath."
    end
    if breath and mastery(breath) < CFG.GOAL_BREATH and not talon then
        return "fase1", ("Subiendo Dragon Breath: %d/%d de maestría..."):format(mastery(breath), CFG.GOAL_BREATH)
    end

    -- 3-4) Fire Essence + Dragon Talon
    if not talon then
        if sea() == 3 then
            if not hasEssence() then
                return "fase_huesos", "Farmando Bones en Haunted Castle y buscando Fire Essence (50 huesos por intento)..."
            end
            return "comprar_talon", "Comprando Dragon Talon con Uzoth (Fire Essence + 3M Beli + 5,000 Frags)..."
        end
        if (C.level() or 0) >= 1500 then
            return "travel3", "Viajando al Third Sea para farmear Fire Essence y comprar Dragon Talon (nivel 1500+)..."
        end
        return "need_level1500",
            "Necesitas nivel 1500 para pasar al Third Sea y conseguir Fire Essence + Dragon Talon."
    end

    -- 5) maestría Dragon Talon (Check constante reforzado antes de pasar a Dragon Scales)
    local talonCheck = tool(CFG.TALON)
    if not talonCheck then
        return "fase_huesos", "Verificando Dragon Talon en inventario..."
    end
    if mastery(talonCheck) < CFG.GOAL_TALON then
        return "fase2", ("Subiendo Dragon Talon: %d/%d de maestría..."):format(mastery(talonCheck), CFG.GOAL_TALON)
    end

    -- 6) Dragon Scales
    if sea() ~= 3 then
        if (C.level() or 0) >= 1500 then
            return "travel3", "Viajando al Third Sea para farmear Dragon Scales en Hydra Island..."
        end
        return "need_level1500", "Necesitas nivel 1500 y el Third Sea para farmear Dragon Scales."
    end
    if scales() < CFG.SCALES then
        return "fase_scales", ("Farmando Dragon Scales en Hydra: %d/%d..."):format(scales(), CFG.SCALES)
    end

    -- 7) Dojo  (PRIORIDAD ABSOLUTA sobre Embers / Magnet)
    -- core recuerda la quest activa (_G.DS_DOJO_MEM): lejos del trainer el servidor no la
    -- muestra, pero sigue activa, así que se sigue haciendo y luego se vuelve a revisar.
    local owned = C.ownedBelt()
    if not owned and _G.DS_LAST_TARGET and C.BELT_PREV then owned = C.BELT_PREV[_G.DS_LAST_TARGET] end
    local noBelt       = (not owned) and _G.DS_LAST_TARGET == "White"
    local hunterLocked = _G.DS_HUNTER_LOCKED and os.clock() - _G.DS_HUNTER_LOCKED < 900

    local q = C.dojoQuest()
    -- fase3 (junto al trainer) confirmó "sin misión": se le cree un rato. Si aún no tienes
    -- cinturón (o el Hunter está bloqueado) se vuelve a mirar mucho antes.
    local hold = (noBelt or hunterLocked or not owned) and CFG.NOQUEST_HOLD_SHORT or CFG.NOQUEST_HOLD
    if not (q and q.target) and _G.DS_DOJO_NOQUEST_AT and os.clock() - _G.DS_DOJO_NOQUEST_AT < hold then
        q = { target = nil, owned = _G.DS_BELT_OWNED, none = true, raw = q and q.raw }
    end

    -- lejos y sin quest recordada: hay que ir al trainer a pedirla / leerla
    if q and q.far and not q.target and not q.none then
        return "fase3", "Yendo al Dojo Trainer a pedir la misión (solo responde de cerca)..."
    end

    local ownedRank = C.beltRank(owned)
    local target    = q and q.target
    local progress  = q and q.progress or 0
    local goal      = q and q.goal or 0

    if target then
        if target ~= _G.DS_LAST_TARGET then
            print("[Main] Dojo quest " .. tostring(target) .. ", respuesta:", C.dump(q.raw))
        end
        _G.DS_LAST_TARGET = target
        noQuest = 0
        _G.DS_CD_LOGGED = nil
    elseif q and q.none then
        noQuest = noQuest + 1
    end

    -- Black: con los huesos ya juntados, volver al trainer para que se actualice/reclame
    if target == "Black" and _G.DS_BLACK_BASE and bones() >= _G.DS_BLACK_BASE + 3
        and not (q.live and progress >= goal and goal > 0) then
        if q.live and not q.far then
            _G.DS_BLACK_BASE = bones()     -- el trainer aún no lo cuenta: hacen falta más
        else
            return "dojo_return", "Huesos de la prueba Black listos: volviendo al Dojo Trainer a entregar..."
        end
    end

    if target and goal > 0 and progress >= goal then
        return "claim", ("Quest %s completa. Reclamando cinturón..."):format(target)
    end

    -- 7a) quests farmeables del Dojo (White/Yellow/Green/Purple/Red)
    if target == "White" or target == "Yellow" or target == "Green"
        or target == "Purple" or target == "Red" then
        return "fase3", ("Haciendo quests del Dojo: cinturón %s (%s/%s)..."):format(
            target, tostring(progress), tostring(goal))
    end

    -- 7b) Black: completar el evento Prehistoric y juntar 3 DinoBones nuevos
    if target == "Black" then
        local st, em = emberStep(C, false)   -- el Magnet hace falta para encontrar la isla
        if st then return st, em end
        _G.DS_PH_KEEP  = true
        _G.DS_PH_EGGS  = 0
        _G.DS_BLACK_BASE = _G.DS_BLACK_BASE or bones() -- se fija UNA vez (antes la meta subía con cada hueso)
        _G.DS_PH_BONES = _G.DS_BLACK_BASE + 3          -- la quest pide 3 huesos NUEVOS
        return "fase_prehistoric",
            ("Prueba Black: completa el evento Prehistoric y recoge 3 huesos nuevos (tienes %d)..."):format(bones())
    end

    -- 7c) Orange / Blue: con la cuenta ayudante lista, fase3 los hace solo (pareja.lua + ayudante.lua)
    if (target == "Orange" or target == "Blue") and not _G.DS_DOJO_BLOCKED then
        if not _G.DS_PAIR then pcall(run, "pareja") end
        local P = _G.DS_PAIR
        local okP, role, helper = pcall(function()
            local _, h = P.get()
            return P.role(), h
        end)
        if okP and P and P.fsOk and role == "main" and helper and P.online(helper) then
            return "fase3", ("Dojo %s con la cuenta ayudante (%s)..."):format(target, tostring(helper))
        end
    end

    -- quests manuales del Dojo (también van ANTES de Embers/Magnet)
    if target == "Orange" then
        return "manual_belt",
            "Dojo Belt Orange (Diplomacy): haz un intercambio con otro jugador (pareja.lua/ayudante.lua o a mano). main lo reclama solo al completarse."
    elseif target == "Blue" then
        return "manual_belt",
            "Dojo Belt Blue (Saikeirei): suelta una fruta y recógela con otro jugador (pareja.lua/ayudante.lua). main lo reclama solo al completarse."
    elseif target then
        return "fase3", ("Haciendo quests del Dojo: cinturón %s (%s/%s)..."):format(
            target, tostring(progress), tostring(goal))
    end

    -- la lectura del Dojo falló (no es lo mismo que "sin quest"): seguir junto al trainer
    if q and q.failed then
        return "dojo_check", "El Dojo Trainer no respondió, hablando con él y reintentando de cerca..."
    end

    -- sin quest: confirmar varias lecturas seguidas antes de soltar el Dojo
    if not owned and noQuest < CFG.NOQUEST_CONFIRM then
        return "dojo_check", "Revisando si el Dojo Trainer tiene quests..."
    end
    if noQuest < CFG.NOQUEST_CONFIRM then
        return "dojo_check", "Confirmando que el Dojo no tiene quests disponibles..."
    end

    if ownedRank == 0 and not noBelt then ownedRank = 2 end

    -- 8-9) COOLDOWN del Dojo (sin quest confirmada): aprovechar para Blaze Embers + Magnet
    if not _G.DS_CD_LOGGED then
        _G.DS_CD_LOGGED = true
        print("[Main] Dojo sin quest (cooldown). Respuesta del servidor:", C.dump(q and q.raw))
    end
    if ownedRank >= 2 and not hunterLocked then
        -- con Black ya no hay más cinturones que esperar: solo lo necesario para el Magnet
        local st, em = emberStep(C, owned ~= "Black")
        if st then return st, em end
    end

    if noBelt or hunterLocked then
        return "dojo_wait",
            "El Dojo no tiene misión disponible y aún no tienes el cinturón Yellow (el Dragon Hunter está bloqueado). Reviso de nuevo en un momento..."
    end

    if owned and owned ~= "Black" then
        return "dojo_wait",
            ("Dojo en cooldown (12h). Cinturón actual: %s. Vuelve a ejecutar main cuando haya quests nuevas."):format(owned)
    end

    -- 10) Dragon Tether
    if not C.hasTether() then
        if _G.DS_TETHER_NEEDS_MANUAL then
            return "tether_manual",
                "No pude aprender Dragon Tether por script. Habla con el Dragon Wizard (sala izquierda del Dojo), pulsa 'Dragon Tether' y di Yes; luego ejecuta _G.DS_TETHER=true y vuelve a correr main."
        end
        return "aprender_tether", "Aprendiendo Dragon Tether con el Dragon Wizard..."
    end

    -- 11) Prehistoric: 2 Dragon Eggs + 10 Dinosaur Bones
    local e, b = eggs(), bones()
    if e < CFG.EGGS or b < CFG.BONES then
        local st, em = emberStep(C, false)   -- Magnet antes de navegar al volcán
        if st then return st, em end
        _G.DS_PH_KEEP  = false
        _G.DS_PH_EGGS  = CFG.EGGS
        _G.DS_PH_BONES = CFG.BONES
        return "fase_prehistoric",
            ("Prehistoric: Eggs %d/%d, Bones %d/%d..."):format(e, CFG.EGGS, b, CFG.BONES)
    end

    -- 12) Embers para el craft (solo ahora que ya se hizo el volcán)
    if embers() < CFG.EMBERS_CRAFT then
        _G.DS_EMBER_TARGET = CFG.EMBERS_CRAFT
        return "fase_dragon_hunter",
            ("Farmando Blaze Embers para el craft: %d/%d..."):format(embers(), CFG.EMBERS_CRAFT)
    end

    -- 13) craft
    if _G.DS_CRAFT_NEEDS_MANUAL then
        return "craft_manual",
            "El craft de Dragonstorm falló. Revisa Red Belt, materiales y el nombre del item; luego vuelve a ejecutar main."
    end
    return "fase_dragonstorm", "Crafteando Dragonstorm con el Dragon Hunter..."
end

-- ───────── reporte inicial ─────────
local function report()
    local C = _G.DS_CORE
    if not C then return end
    print("[Main] ─── Dragonstorm: estado actual ───")
    print(("[Main] Mar: %s | Nivel: %s | Beli: %s | Frags: %s"):format(
        SEA_NAME[sea()] or tostring(game.PlaceId), tostring(C.level()), tostring(C.beli()), tostring(C.frags())))
    print(("[Main] Breath %s | Talon %s | Scales %d | Embers %d | Scrap %d | Eggs %d | Bones %d | Tether %s"):format(
        hasTool(CFG.BREATH) and tostring(mastery(tool(CFG.BREATH))) or "-",
        hasTool(CFG.TALON) and tostring(mastery(tool(CFG.TALON))) or "-",
        scales(), embers(), scrap(), eggs(), bones(), C.hasTether() and "sí" or "no"))
    local q = C.dojoQuest()
    print("[Main] Dojo quest:", q and (q.target and (q.target .. (q.far and " (recordada, lejos del trainer)" or ""))
        or (q.far and "lejos del trainer, hay que ir a pedirla") or "sin quest") or "sin respuesta",
        q and q.target and ("(" .. tostring(q.progress) .. "/" .. tostring(q.goal) .. ")") or "")
    print("[Main] ─────────────────────────────────")
end

-- ───────── estado para el Divinity Hub ─────────
local PHASE_PCT = {
    core_missing = 0,   need_level700 = 3,  travel2 = 4,
    comprar_breath = 5, fase1 = 8,          need_level1500 = 12, travel3 = 13,
    fase_huesos = 16,   comprar_talon = 20, fase2 = 24,          fase_scales = 28,
    fase3 = 35,         claim = 36,          manual_belt = 38,
    dojo_check = 40,    dojo_wait = 40,     dojo_return = 40,
    fase_dragon_hunter = 48, fase_magnet = 55,
    aprender_tether = 62, tether_manual = 62,
    fase_prehistoric = 78, fase_dragonstorm = 92, craft_manual = 92,
    done = 100,
}
local PHASE_LABEL = {
    core_missing = "Cargando core",         need_level700 = "Necesitas nivel 700",
    travel2 = "Viajando al Second Sea",     comprar_breath = "Dragon Breath (Sabi)",
    fase1 = "Maestría Dragon Breath 400",   need_level1500 = "Necesitas nivel 1500",
    travel3 = "Viajando al Third Sea",      fase_huesos = "Bones / Fire Essence",
    comprar_talon = "Dragon Talon (Uzoth)", fase2 = "Maestría Dragon Talon 500",
    fase_scales = "Dragon Scales",          fase3 = "Dojo belts",
    claim = "Reclamando cinturón",          manual_belt = "Cinturón manual (Orange/Blue)",
    dojo_check = "Revisando Dojo",          dojo_wait = "Dojo en cooldown",
    dojo_return = "Volviendo al Dojo",
    fase_dragon_hunter = "Blaze Embers",    fase_magnet = "Volcanic Magnet",
    aprender_tether = "Dragon Tether",      tether_manual = "Dragon Tether (manual)",
    fase_prehistoric = "Prehistoric (evento)", fase_dragonstorm = "Craft Dragonstorm",
    craft_manual = "Craft manual",          done = "¡Dragonstorm listo!",
}

local function publishState(step, msg)
    local C = _G.DS_CORE
    local breath, talon = 0, 0
    if C then
        local bt = tool(CFG.BREATH)
        local tt = tool(CFG.TALON)
        breath = bt and mastery(bt) or 0
        talon  = tt and mastery(tt) or 0
    end
    local belt   = (C and C.ownedBelt) and C.ownedBelt() or nil
    local tether = (C and C.hasTether) and C.hasTether() or false
    local e, b, sc = eggs(), bones(), scales()

    local label = PHASE_LABEL[step] or step
    local req = ("Breath %d/400 · Talon %d/500\nScales %d/5 · Embers %d/30\nEggs %d/2 · Bones %d/10 · Belt: %s")
        :format(breath, talon, sc, embers(), e, b, belt or "NO")

    _G.DS_STATE = {
        step = step, label = label, msg = msg or "",
        progress = (step == "done") and 100 or (PHASE_PCT[step] or 0),
        target = msg or "", status = req, req = req,
        breath = breath, talon = talon, scales = sc, embers = embers(),
        eggs = e, bones = b, scrap = scrap(),
        belt = belt or "NO", tether = tether,
    }
end

-- ───────── arranque ─────────
joinMarines()
if not game:IsLoaded() then game.Loaded:Wait() end
local char0 = plr.Character or plr.CharacterAdded:Wait()
char0:WaitForChild("HumanoidRootPart", 15)
plr:WaitForChild("Backpack", 15)
task.wait(1)

-- funciones que este main necesita del core: si falta alguna, el core en memoria es viejo
local CORE_NEEDS = {"chocolateSpawns", "inventory", "dojoQuest", "goTrainer", "nearTrainer",
    "dojoReset", "dojoForget", "dump", "claimDojo"}
local function coreOk()
    local C = _G.DS_CORE
    if not C then return false end
    for _, f in ipairs(CORE_NEEDS) do
        if type(C[f]) ~= "function" then return false, f end
    end
    return true
end

if not coreOk() then
    if _G.DS_CORE then
        pcall(function() if _G.DS_CORE.disable then _G.DS_CORE.disable(true) end end)
        _G.DS_CORE = nil
        print("[Main] core en memoria desactualizado, recargando...")
    end
    if not run("core") then
        _G.DS_MAIN = false
        return
    end
end
do
    local ok, missing = coreOk()
    if not ok then
        warn("[Main] core.lua de GitHub está DESACTUALIZADO (falta Core." .. tostring(missing) .. ").")
        warn("[Main] Sube el core.lua nuevo al repo (rama main) y vuelve a ejecutar main.lua.")
        _G.DS_MAIN = false
        return
    end
end
-- ───────── memoria de la quest del Dojo ─────────
-- Lejos del trainer el servidor responde "sin quest". Se guarda la última lectura real
-- (en _G y en un archivo, por si hay teleport / reinicio) y se sigue usando hasta que:
--   * se reclama el cinturón, o
--   * cerca del trainer el servidor dice "sin quest" 3 veces seguidas.
local MEM_FILE = "DS_dojo_mem_" .. plr.Name .. ".json"
local function memLoad()
    if _G.DS_QUEST_MEM ~= nil then return _G.DS_QUEST_MEM or nil end
    local ok, res = pcall(function()
        if type(isfile) == "function" and isfile(MEM_FILE) then
            return game:GetService("HttpService"):JSONDecode(readfile(MEM_FILE))
        end
    end)
    local m = (ok and type(res) == "table" and res.belt) and res or nil
    _G.DS_QUEST_MEM = m or false
    return m
end
local function memSave(m)
    _G.DS_QUEST_MEM = m or false
    pcall(function()
        if type(writefile) ~= "function" then return end
        if m then
            writefile(MEM_FILE, game:GetService("HttpService"):JSONEncode(m))
        elseif type(isfile) == "function" and isfile(MEM_FILE) and type(delfile) == "function" then
            delfile(MEM_FILE)
        end
    end)
end

do
    local C = _G.DS_CORE
    if C and not C._qmemWrapped then
        C._qmemWrapped = true
        local origQuest, origClaim = C.dojoQuest, C.claimDojo
        local noneReads = 0
        C.dojoQuest = function(...)
            local q = origQuest(...)
            local mem = memLoad()
            -- ya tienes ese cinturón (o uno mayor): la quest quedó atrás
            if mem and _G.DS_BELT_OWNED and C.beltRank(_G.DS_BELT_OWNED) >= C.beltRank(mem.belt) then
                memSave(nil) mem = nil
            end
            if q and q.target then
                noneReads = 0
                if q.live == true or (q.live == nil and not q.far) then   -- lectura real: guardar
                    if not mem or mem.belt ~= q.target or mem.progress ~= q.progress or mem.goal ~= q.goal then
                        memSave({belt = q.target, goal = q.goal, progress = q.progress, t = os.time()})
                    end
                end
                return q
            end
            if not mem then return q end
            local near = false
            pcall(function() near = C.nearTrainer(40) end)
            if near and not (q and q.failed) then
                noneReads = noneReads + 1
                if noneReads >= 3 then noneReads = 0 memSave(nil) return q end   -- confirmado: sin quest
            end
            -- lejos (o lectura dudosa): seguir con la quest recordada
            return {target = mem.belt, progress = mem.progress, goal = mem.goal, far = true, live = false,
                memT = mem.t, owned = C.BELT_PREV and C.BELT_PREV[mem.belt], raw = q and q.raw}
        end
        C.claimDojo = function(...)
            local ok = origClaim(...)
            if ok then noneReads = 0 memSave(nil) end
            return ok
        end
    end
end
-- cargar pareja.lua ANTES de decidir nada: así main sabe desde el primer ciclo si esta cuenta es el ayudante
if not _G.DS_PAIR then pcall(run, "pareja") end
task.wait(0.4)
report()

-- ───────── bucle principal ─────────
task.spawn(function()
    local active, activeSince = nil, 0
    local lastMsg, claimTries = nil, 0
    local stoppedAt = nil

    local pending, pendingN = nil, 0

    while _G.DS_MAIN and _G.DS_MAIN_GEN == MAIN_GEN do
        if not playerReady() then
            task.wait(0.5)
            continue
        end

        -- FIX: si ESTA cuenta es el ayudante, main no debe farmear: sus módulos (hover/vuelo)
        -- peleaban con ayudante.lua y lo sacaban del asiento o lo alejaban de la principal.
        do
            local P = _G.DS_PAIR
            local okR, role = false, nil
            if P then okR, role = pcall(P.role) end
            if okR and role == "helper" then
                -- la cuenta ayudante NUNCA farmea con main: solo la maneja ayudante.lua
                -- (antes, si ayudante.lua aún no estaba vivo, main arrancaba fase_huesos y se pisaban)
                if active or not _G.DS_HELPER_NOTED then
                    _G.DS_HELPER_NOTED = true
                    print("[Main] esta cuenta es el AYUDANTE: main no farmea aquí, solo ayudante.lua")
                    stopAll()
                    active = nil
                end
                task.wait(2)
                continue
            end
        end

        local s, msg = state()
        local sleepFor = CFG.CHECK_EVERY

        -- antirrebote: un cambio de paso solo cuenta si se repite varias lecturas seguidas.
        -- Si el módulo activo ya se detuvo solo, se cambia sin esperar.
        if active ~= nil and s ~= active then
            local stalled = FLAGS[active] ~= nil and not moduleRunning(active)
            if not stalled then
                if s == pending then pendingN = pendingN + 1 else pending, pendingN = s, 1 end
                if pendingN < CFG.SWITCH_CONFIRM then
                    task.wait(CFG.CHECK_EVERY)
                    continue
                end
            end
        end
        pending, pendingN = nil, 0
        publishState(s, msg)

        if s ~= active then
            stopAll()
            active, activeSince = s, os.clock()
            lastMsg, claimTries, stoppedAt = nil, 0, nil
            if s ~= "claim" and s ~= "manual_belt" and s ~= "dojo_wait"
                and s ~= "dojo_check" and s ~= "dojo_return" and s ~= "done" and s ~= "core_missing"
                and s ~= "tether_manual" and s ~= "craft_manual"
                and s ~= "travel2" and s ~= "travel3"
                and s ~= "need_level700" and s ~= "need_level1500" then
                print("[Main] paso: " .. s)
                print(("[Main] check -> Talon mastery: %s | Scales: %d/%d"):format(
                    hasTool(CFG.TALON) and tostring(mastery(tool(CFG.TALON))) or "sin Talon", scales(), CFG.SCALES))
                run(s)
                activeSince = os.clock()
            end
        end

        if msg and msg ~= lastMsg then
            lastMsg = msg
            print("[Main] " .. msg)
        end

        if s == "done" or s == "core_missing" or s == "need_level700"
            or s == "need_level1500" or s == "tether_manual" or s == "craft_manual" then
            _G.DS_MAIN = false

        elseif s == "travel2" or s == "travel3" then
            requestTravel(s == "travel2" and 2 or 3)
            -- tras el teleport el mapa recarga; main debe volver a ejecutarse
            _G.DS_MAIN = false

        elseif s == "claim" then
            local C = _G.DS_CORE
            if C and not C.nearTrainer() then C.goTrainer(function() return not _G.DS_MAIN end) end
            local ok = C and C.claimDojo and C.claimDojo()
            claimTries = claimTries + 1
            if ok then
                noQuest = 0; _G.DS_DOJO_NOQUEST_AT = nil; _G.DS_HUNTER_LOCKED = nil
                _G.DS_BLACK_BASE = nil
                _G.DS_DOJO_BLOCKED = nil
                _G.DS_BLACK_QUEST = nil
                _G.DS_PH_KEEP = nil
                print("[Main] cinturón reclamado. Sigo con el siguiente paso.")
                active = nil
            elseif claimTries >= 4 then
                warn("[Main] no pude reclamar la quest del Dojo. Vuelve a ejecutar main.")
                _G.DS_MAIN = false
            end
            sleepFor = 2

        elseif s == "manual_belt" then
            local C = _G.DS_CORE
            if C and C.claimDojo and C.claimDojo() then
                noQuest = 0; _G.DS_DOJO_NOQUEST_AT = nil; _G.DS_HUNTER_LOCKED = nil
                _G.DS_DOJO_BLOCKED = nil
                print("[Main] quest manual completada. Reclamando cinturón...")
                active = nil
            end
            sleepFor = 2

        elseif s == "dojo_wait" then
            sleepFor = 30

        elseif s == "dojo_check" or s == "dojo_return" then
            -- la quest solo se lee de cerca: quedarse junto al Dojo Trainer
            local C = _G.DS_CORE
            if C then
                C.goTrainer(function() return not _G.DS_MAIN end)
                if s == "dojo_return" then C.dojoReset() end
            end
            sleepFor = 2

        else
            -- módulo normal: si se detuvo sin cambiar de estado, esperar y avisar
            local running = moduleRunning(s)
            if not running then
                if not stoppedAt then
                    stoppedAt = os.clock()
                elseif os.clock() - stoppedAt > CFG.MODULE_GRACE then
                    warn("[Main] el módulo " .. s .. " se detuvo sin completar el paso.")
                    warn("[Main] Revisa la consola (arriba) para ver el motivo. main se detiene.")
                    _G.DS_MAIN = false
                end
            else
                stoppedAt = nil
            end
        end

        task.wait(sleepFor)
    end

    if _G.DS_MAIN_GEN ~= MAIN_GEN then return end   -- copia vieja: no apagar a la nueva
    stopAll()
    pcall(function() if _G.DS_CORE and _G.DS_CORE.disable then _G.DS_CORE.disable(true) end end)
    local st = _G.DS_STATE or {}
    if st.step ~= "done" then
        _G.DS_STATE = { step = st.step or "idle", label = st.label or "Detenido", msg = st.msg or "",
            progress = st.progress or 0, target = "", status = st.status or "main detenido",
            req = st.req or "", breath = st.breath or 0, talon = st.talon or 0,
            scales = st.scales or 0, embers = st.embers or 0, eggs = st.eggs or 0,
            bones = st.bones or 0, scrap = st.scrap or 0, belt = st.belt or "NO", tether = st.tether or false }
    end
    print("[Main] detenido.")
end)
