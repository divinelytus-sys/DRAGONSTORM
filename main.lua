-- Dragonstorm | main: revisa en qué paso vas y ejecuta el módulo que toca
-- Para parar todo: _G.DS_MAIN = false

local BASE = "https://raw.githubusercontent.com/divinelytus-sys/DRAGONSTORM/refs/heads/main/"

local CFG = {
    BREATH = "Dragon Claw",   -- nombre en código de Dragon Breath
    TALON  = "Dragon Talon",
    GOAL_BREATH = 400,
    GOAL_TALON  = 500,
    CHECK_EVERY = 0.2,        -- cada cuántos seg revisa el progreso
}

_G.DS_MAIN = false
task.wait(0.3)
_G.DS_MAIN = true

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer
local CommF   = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

-- ───────── inicio: LO PRIMERO es unirse a Marines ─────────
local function joinMarines()
    for attempt = 1, 6 do
        if plr.Team and plr.Team.Name == "Marines" then return true end
        pcall(function() CommF:InvokeServer("SetTeam", "Marines") end)
        local t0 = os.clock()
        while os.clock() - t0 < 3 and not (plr.Team and plr.Team.Name == "Marines") do
            task.wait(0.25)
        end
        if plr.Team and plr.Team.Name == "Marines" then break end
        warn("[Main] no pude unirme a Marines (intento " .. attempt .. "/6), reintento...")
    end
    local ok = plr.Team and plr.Team.Name == "Marines"
    print("[Main] equipo:", plr.Team and plr.Team.Name or "ninguno")
    return ok
end
joinMarines()

if not game:IsLoaded() then game.Loaded:Wait() end

local char0 = plr.Character or plr.CharacterAdded:Wait()
char0:WaitForChild("HumanoidRootPart", 15)
plr:WaitForChild("Backpack", 15)
task.wait(1) -- deja que carguen las herramientas antes de decidir el paso

local function tool(name)
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        local t = c and c:FindFirstChild(name)
        if t then return t end
    end
end

local function mastery(t)
    local lv = t and t:FindFirstChild("Level")
    return lv and lv.Value or 0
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

-- se revisa una sola vez; después lo actualiza fase_huesos al conseguirla
_G.DS_ESSENCE = hasEssence()

-- en qué paso estás (solo lecturas baratas)
local function state()
    if tool("Dragonstorm") then return "listo" end

    local talon = tool(CFG.TALON)
    if talon then
        if mastery(talon) < CFG.GOAL_TALON then return "fase2" end
        return "fase3"
    end

    local breath = tool(CFG.BREATH)
    if not breath then return "sin_breath" end
    if mastery(breath) < CFG.GOAL_BREATH then return "fase1" end

    if _G.DS_ESSENCE then return "comprar_talon" end
    return "fase_huesos"
end

local function stopAll()
    _G.DS_RUN = false
    _G.FE_RUN = false
    _G.HU_RUN = false
    _G.DJ_RUN = false
    task.wait(0.15)
end

local function run(name)
    local url = BASE .. name .. ".lua"
    local okG, src = pcall(function() return game:HttpGet(url) end)
    if not okG or type(src) ~= "string" or src:sub(1, 3) == "404" then
        warn("[Main] no pude descargar " .. url .. " (revisa que el archivo exista con ese nombre exacto)")
        return
    end
    local fn, cerr = loadstring(src)
    if not fn then
        warn("[Main] el archivo " .. name .. ".lua tiene un error: " .. tostring(cerr))
        return
    end
    local ok, err = pcall(fn)
    if not ok then warn("[Main] error ejecutando " .. name .. ": " .. tostring(err)) end
end

local MESSAGES = {
    sin_breath     = "No tienes Dragon Breath. Compralo con Sabi (Kingdom of Rose).",
    listo          = "Ya tienes Dragonstorm.",
}

run("core") -- vuelo + noclip + anti stun para los módulos

task.spawn(function()
    local current, talonFails = nil, 0
    while _G.DS_MAIN do
        local s = state()
        if s ~= current then
            current = s
            stopAll()
            print("[Main] paso actual: " .. s)
            if MESSAGES[s] then
                warn("[Main] " .. MESSAGES[s])
                if s ~= "sin_breath" then break end
            else
                run(s)
                if s == "comprar_talon" then
                    for _ = 1, 15 do -- espera hasta 3 seg, pero sale apenas aparezca
                        if tool(CFG.TALON) then break end
                        task.wait(0.2)
                    end
                    if not tool(CFG.TALON) then
                        talonFails = talonFails + 1
                        if talonFails >= 3 then
                            warn("[Main] No pude comprar Dragon Talon (revisa Beli, Fragmentos y la Fire Essence)")
                            break
                        end
                        _G.DS_ESSENCE = hasEssence()
                        current = nil -- vuelve a evaluar
                    end
                end
            end
        end
        task.wait(CFG.CHECK_EVERY)
    end
end)
