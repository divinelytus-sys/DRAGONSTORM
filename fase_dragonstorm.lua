-- Dragonstorm | Craftear el arma Dragonstorm con el Dragon Hunter (Hydra, Third Sea)
-- Requisitos del juego: Dojo Belt (Red), 2 Dragon Eggs, 10 Dinosaur Bones,
-- 5 Dragon Scales y 30 Blaze Embers. (Tus notas decían 10 Scales / 15 Scrap / $5M:
-- se comprueban ambos por si cambió el juego; ajusta RECIPE si hace falta.)
-- Para parar: _G.DS_CRAFT_RUN = false

if _G.DS_CRAFT_LOADED then _G.DS_CRAFT_RUN = false task.wait(0.3) end
_G.DS_CRAFT_LOADED = true
_G.DS_CRAFT_RUN = true

local Core = _G.DS_CORE
if not Core then
    _G.DS_CRAFT_RUN = false
    warn("[Dragonstorm] Falta core.lua (ejecuta main.lua)")
    return
end

local CFG = {
    ITEM    = "Dragonstorm",
    RECIPE  = {
        {name = "Dragon Egg",     count = 2},
        {name = "Dinosaur Bone",  count = 10},
        {name = "Dragon Scale",   count = 10},
        {name = "Blaze Ember",    count = 30},
        {name = "Scrap Metal",    count = 15},
    },
    BELI    = 5000000,
}

local Players = game:GetService("Players")
local plr     = Players.LocalPlayer

local function hasDragonstorm()
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        if c and (c:FindFirstChild("Dragonstorm") or c:FindFirstChild("Dragon Storm")) then return true end
    end
    if Core.findItem and (Core.findItem("dragonstorm") or Core.findItem("dragon storm")) then
        return true
    end
    return false
end

local function countAny(patterns)
    local best = 0
    for _, p in ipairs(patterns) do
        local n = Core.itemCount(p)
        if n > best then best = n end
    end
    return best
end

if hasDragonstorm() then
    _G.DS_CRAFT_RUN = false
    print("[Dragonstorm] Ya tienes el arma")
    return
end

local belt = Core.ownedBelt and Core.ownedBelt() or Core.belt()
if belt ~= "Red" and belt ~= "Black" then
    warn("[Dragonstorm] Necesitas Dojo Belt (Red) para desbloquear la receta. Ahora: " .. tostring(belt or "desconocido"))
end

local missing = {}
for _, r in ipairs(CFG.RECIPE) do
    local n
    if r.name == "Dinosaur Bone" then
        n = countAny({"Dinosaur Bone", "Dino Bone", "DinoBone"})
    elseif r.name == "Dragon Egg" then
        n = countAny({"Dragon Egg", "DragonEgg"})
    else
        n = Core.itemCount(r.name)
    end
    print(("[Dragonstorm] %s: %d/%d"):format(r.name, n, r.count))
    if n < r.count then missing[#missing + 1] = ("%s (%d/%d)"):format(r.name, n, r.count) end
end

if Core.beli() < CFG.BELI then
    missing[#missing + 1] = ("Beli (%d/%d)"):format(Core.beli(), CFG.BELI)
end

if #missing > 0 then
    warn("[Dragonstorm] Faltan materiales: " .. table.concat(missing, ", "))
    warn("[Dragonstorm] Vuelve a ejecutar main.lua cuando los tengas.")
    _G.DS_CRAFT_RUN = false
    return
end

Core.enable()

task.spawn(function()
    -- acercarse al artesano del Dojo (Dragon Hunter / Dragon Wizard)
    local m = Core.goNPC("Dragon Hunter", 8, function() return not _G.DS_CRAFT_RUN end)
        or Core.goNPC("Dragon Wizard", 8, function() return not _G.DS_CRAFT_RUN end)
    if m then
        local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
        local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        if hrp and root and (root.Position - hrp.Position).Magnitude > 10 then
            Core.flyTo(hrp.CFrame * CFrame.new(0, 2, 6), 180, function() return not _G.DS_CRAFT_RUN end)
        end
    end

    for _, name in ipairs({"Dragonstorm", "Dragon Storm"}) do
        if not _G.DS_CRAFT_RUN then break end
        print("[Dragonstorm] Craft -> " .. name)
        local ok, res = Core.craft(name, 1)
        print("[Dragonstorm] respuesta:", ok, res)
        task.wait(2)
        if hasDragonstorm() then break end
    end

    if hasDragonstorm() then
        warn("[Dragonstorm] ¡Dragonstorm crafteado! Equípalo y revisa tu inventario.")
    else
        warn("[Dragonstorm] No se crafteó. Revisa que tengas Red Belt, Dragon Tether y los materiales.")
        warn("[Dragonstorm] Si el remoto usa otro nombre, avísame con lo que salió en consola.")
        _G.DS_CRAFT_NEEDS_MANUAL = true
    end

    _G.DS_CRAFT_RUN = false
    Core.disable()
end)
