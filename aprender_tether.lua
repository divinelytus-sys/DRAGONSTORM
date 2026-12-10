-- Dragonstorm | Aprender Dragon Tether con el Dragon Wizard (Dragon Dojo, Hydra)
-- Requisitos: Dojo Belt (Black) + Volcanic Magnet.
-- El remoto exacto de Tether no está confirmado en Banana, así que se prueban
-- varios comandos y se imprime lo que responda el servidor para ajustarlo.
-- Para parar: _G.TT_RUN = false

if _G.TT_LOADED then _G.TT_RUN = false task.wait(0.3) end
_G.TT_LOADED = true
_G.TT_RUN = true

local Core = _G.DS_CORE
if not Core then
    _G.TT_RUN = false
    warn("[Tether] Falta core.lua (ejecuta main.lua)")
    return
end

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer
local CommF   = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

local function dump(v, depth)
    depth = depth or 0
    if type(v) ~= "table" then return tostring(v) end
    if depth > 2 then return "{...}" end
    local parts = {}
    for k, val in pairs(v) do
        parts[#parts + 1] = tostring(k) .. "=" .. dump(val, depth + 1)
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

if Core.hasTether() then
    _G.DS_TETHER = true
    _G.TT_RUN = false
    print("[Tether] Ya tienes Dragon Tether")
    return
end

local belt = Core.ownedBelt and Core.ownedBelt() or Core.belt()
if belt ~= "Black" then
    warn("[Tether] Necesitas Dojo Belt (Black). Ahora tienes: " .. tostring(belt or "desconocido"))
end
if not Core.findItem("Volcanic Magnet") then
    warn("[Tether] Necesitas el Volcanic Magnet crafteado.")
end

Core.enable()

local COMMANDS = {
    {cmd = "Speak"},
    {cmd = "DragonTether"},
    {cmd = "LearnDragonTether"},
    {cmd = "LearnTether"},
    {cmd = "Tether"},
    {cmd = "Learn"},
    {cmd = "BuyTether"},
    {cmd = "GetTether"},
    {cmd = "UnlockTether"},
}
local COMMF_COMMANDS = {
    "DragonTether", "LearnTether", "Tether", "BuyDragonTether",
    "UnlockTether", "LearnDragonTether", "GetDragonTether",
}

task.spawn(function()
    local m = Core.goNPC("Dragon Wizard", 8, function() return not _G.TT_RUN end)
    if not m then
        _G.TT_RUN = false
        warn("[Tether] No encontré al Dragon Wizard (habitación izquierda del Dragon Dojo, Hydra)")
        Core.disable()
        return
    end

    local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if not (hrp and root) then _G.TT_RUN = false Core.disable() return end
    if (root.Position - hrp.Position).Magnitude > 10 then
        Core.flyTo(hrp.CFrame * CFrame.new(0, 2, 5), 180, function() return not _G.TT_RUN end)
    end

    -- abrir el diálogo (algunos servidores exigen el prompt antes del remoto)
    Core.prompt(m:FindFirstChildWhichIsA("ProximityPrompt", true))
    task.wait(0.5)

    for _, entry in ipairs(COMMANDS) do
        if not _G.TT_RUN then break end
        if Core.hasTether() then break end
        local res = Core.wizard(entry.cmd, entry.action)
        print("[Tether] RF " .. entry.cmd .. " -> " .. dump(res))
        task.wait(0.6)
        if Core.hasTether() then break end
    end

    for _, cmd in ipairs(COMMF_COMMANDS) do
        if not _G.TT_RUN then break end
        if Core.hasTether() then break end
        local ok, res = pcall(function() return CommF:InvokeServer(cmd) end)
        print("[Tether] CommF " .. cmd .. " -> " .. dump(ok and res))
        task.wait(0.6)
        if Core.hasTether() then break end
    end

    -- segundo intento tras Speak (por si el diálogo habilita la acción)
    for _, entry in ipairs(COMMANDS) do
        if not _G.TT_RUN then break end
        if Core.hasTether() then break end
        local res = Core.wizard(entry.cmd, entry.action)
        print("[Tether] RF2 " .. entry.cmd .. " -> " .. dump(res))
        task.wait(0.5)
        if Core.hasTether() then break end
    end

    if Core.hasTether() then
        _G.DS_TETHER = true
        warn("[Tether] ¡Dragon Tether aprendido!")
    else
        warn("[Tether] No pude confirmar Tether. Hazlo a mano desde el diálogo del Dragon Wizard.")
        warn("[Tether] Copia lo que salió arriba y lo ajustamos.")
        _G.DS_TETHER_NEEDS_MANUAL = true
    end
    _G.TT_RUN = false
    Core.disable()
end)
