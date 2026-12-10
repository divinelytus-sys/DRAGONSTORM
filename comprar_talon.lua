-- Dragonstorm | Comprar Dragon Talon con Uzoth (una sola vez)
-- Necesitas: 400 maestría en Dragon Breath, Fire Essence, 3M Beli y 5,000 Fragmentos
-- Si no estás cerca de Uzoth (Dragon Dojo, Hydra Island) y no compra, acércate

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer
local Remotes = RS:WaitForChild("Remotes")
local CommF   = Remotes:WaitForChild("CommF_")

local function hasTalon()
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        if c and c:FindFirstChild("Dragon Talon") then return true end
    end
    return false
end

if hasTalon() then
    print("[Talon] Ya tienes Dragon Talon")
    return
end

-- hablar con Uzoth (igual que hace el juego)
pcall(function() Remotes.OnTalkToNPC:FireServer("Uzoth") end)

-- revisar requisitos
local okC, check = pcall(function() return CommF:InvokeServer("BuyDragonTalon", true) end)
print("[Talon] revisión:", okC, check)

task.wait(0.2)

-- comprar
local okB, res = pcall(function() return CommF:InvokeServer("BuyDragonTalon") end)
print("[Talon] compra:", okB, res)

for _ = 1, 10 do
    if hasTalon() then break end
    task.wait(0.2)
end
print(hasTalon() and "[Talon] ¡Dragon Talon comprado!" or "[Talon] No se compró, revisa los mensajes de arriba")
