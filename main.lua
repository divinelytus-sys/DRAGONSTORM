-- Dragonstorm | main: revisa en qué paso vas y ejecuta el módulo que toca
-- Para parar todo: _G.DS_MAIN = false

local BASE = "https://raw.githubusercontent.com/divinelytus-sys/DRAGONSTORM/refs/heads/main/"

local CFG = {
    BREATH = "Dragon Claw",   -- nombre en código de Dragon Breath
    TALON  = "Dragon Talon",
    GOAL_BREATH = 400,
    GOAL_TALON  = 500,
    BONES_PER_TRY = 50,       -- huesos por intercambio
    CHECK_EVERY = 20,         -- cada cuántos seg revisa el progreso
}

_G.DS_MAIN = false
task.wait(0.3)
_G.DS_MAIN = true

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer
local CommF   = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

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

local function bones()
    local ok, r = pcall(function() return CommF:InvokeServer("Bones", "Check") end)
    return ok and tonumber(r) or nil
end

-- en qué paso estás
local function state()
    if tool("Dragonstorm") then return "listo" end

    local talon = tool(CFG.TALON)
    if talon then
        if mastery(talon) < CFG.GOAL_TALON then return "fase2" end
        return "talon_completo"
    end

    local breath = tool(CFG.BREATH)
    if not breath then return "sin_breath" end
    if mastery(breath) < CFG.GOAL_BREATH then return "fase1" end

    if hasEssence() then return "comprar_talon" end

    local b = bones()
    if b and b < CFG.BONES_PER_TRY then return "fase_huesos" end
    return "fase_fire_essence"
end

local function stopAll()
    _G.DS_RUN = false
    _G.FE_RUN = false
    _G.HU_RUN = false
    task.wait(0.6)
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
    talon_completo = "Dragon Talon al 500. Siguiente: cinturones del Dojo (aún sin módulo).",
    listo          = "Ya tienes Dragonstorm.",
}

run("core") -- vuelo + noclip + anti stun para los módulos

task.spawn(function()
    local current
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
            end
        end
        task.wait(CFG.CHECK_EVERY)
    end
end)
