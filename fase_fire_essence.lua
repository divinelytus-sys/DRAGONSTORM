-- Dragonstorm | Fire Essence: intercambia 50 Bones con Death King hasta que salga
-- Máximo 10 intentos por ciclo; si no sale, espera 2h y repite.
-- Para parar: _G.FE_RUN = false

if _G.FE_LOADED then _G.FE_RUN = false task.wait(0.5) end
_G.FE_LOADED = true
_G.FE_RUN = true

local CFG = {
    MAX_TRIES   = 10,     -- intentos por ciclo (el juego da 10 cada 2h)
    WAIT_CYCLE  = 7230,   -- segundos entre ciclos (2h + 30s)
    TRY_DELAY   = 1.5,    -- segundos entre intentos
    NO_RENDER   = false,   -- apaga el render 3D mientras espera
    AUTO_TALON  = false,  -- true = compra Dragon Talon al salir la Fire Essence
}

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local RunSvc  = game:GetService("RunService")
local VUser   = game:GetService("VirtualUser")
local plr     = Players.LocalPlayer
local CommF   = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

-- anti AFK
plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

local function hasEssence()
    -- en el inventario
    local ok, inv = pcall(function() return CommF:InvokeServer("getInventory") end)
    if ok and type(inv) == "table" then
        for _, it in ipairs(inv) do
            local n = tostring(it.Name):lower()
            if n:find("fire") and n:find("essence") then return true end
        end
    end
    -- o como tool
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        if c then
            for _, t in ipairs(c:GetChildren()) do
                local n = t.Name:lower()
                if n:find("fire") and n:find("essence") then return true end
            end
        end
    end
    return false
end

local function bones()
    local ok, r = pcall(function() return CommF:InvokeServer("Bones", "Check") end)
    return ok and tonumber(r) or nil
end

local function stop(msg)
    _G.FE_RUN = false
    warn("[FireEssence] " .. msg)
end

if CFG.NO_RENDER then pcall(function() RunSvc:Set3dRenderingEnabled(false) end) end

local function loop()
    while _G.FE_RUN do
        for i = 1, CFG.MAX_TRIES do
            if not _G.FE_RUN then break end

            if hasEssence() then
                stop("¡Ya tienes la Fire Essence! Ve con Uzoth antes de morir o salir.")
                if CFG.AUTO_TALON then
                    local ok, res = pcall(function() return CommF:InvokeServer("BuyDragonTalon") end)
                    print("[FireEssence] BuyDragonTalon:", ok, res)
                end
                break
            end

            local b = bones()
            if b and b < 50 then
                stop("Te faltan huesos (" .. b .. "/50).")
                break
            end

            local ok, res = pcall(function() return CommF:InvokeServer("Bones", "Buy", 1, 1) end)
            print("[FireEssence] intento " .. i .. ":", ok, res)
            task.wait(CFG.TRY_DELAY)
        end

        if not _G.FE_RUN then break end
        print("[FireEssence] ciclo terminado, espero 2h...")
        task.wait(CFG.WAIT_CYCLE)
    end
end

task.spawn(function()
    local ok, err = xpcall(loop, function(e)
        return tostring(e) .. "\n" .. ((debug and debug.traceback) and debug.traceback() or "")
    end)
    if not ok then warn("[FireEssence] ERROR:\n" .. tostring(err)) end
    if CFG.NO_RENDER then pcall(function() RunSvc:Set3dRenderingEnabled(true) end) end
end)
