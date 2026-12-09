-- Dragonstorm | Comprar Dragon Talon con Uzoth (vuela hasta él y reintenta)
-- Necesitas: 400 maestría en Dragon Breath, Fire Essence, 3M Beli y 5,000 Fragmentos

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local Tween   = game:GetService("TweenService")
local plr     = Players.LocalPlayer
local Remotes = RS:WaitForChild("Remotes")
local CommF   = Remotes:WaitForChild("CommF_")

-- posición de Uzoth en el Dragon Dojo (Hydra Island), sacada de as_1.lua
local UZOTH_POS = Vector3.new(5661.89, 1211.32, 864.84)

local MAX_TRIES = 10
local SPEED     = 150

local function hasTalon()
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        if c and c:FindFirstChild("Dragon Talon") then return true end
    end
    return false
end

local function findUzoth()
    for _, root in ipairs({workspace, RS}) do
        for _, d in ipairs(root:GetDescendants()) do
            if d.Name == "Uzoth" and d:IsA("Model") then return d end
        end
    end
end

local function goTo(pos)
    local char = plr.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local dest = CFrame.new(pos + Vector3.new(0, 4, 6))
    if _G.DS_CORE then
        _G.DS_CORE.flyTo(dest, SPEED)
    else
        local dist = (root.Position - dest.Position).Magnitude
        local tw = Tween:Create(root, TweenInfo.new(dist / SPEED, Enum.EasingStyle.Linear), {CFrame = dest})
        tw:Play()
        tw.Completed:Wait()
    end
end

if hasTalon() then
    print("[Talon] Ya tienes Dragon Talon")
    return
end

for i = 1, MAX_TRIES do
    if hasTalon() then break end

    local npc = findUzoth()
    local pos = npc and npc:GetPivot().Position or UZOTH_POS
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if root and (root.Position - pos).Magnitude > 15 then goTo(pos) end

    pcall(function() Remotes.OnTalkToNPC:FireServer("Uzoth") end)
    task.wait(0.5)

    local okC, check = pcall(function() return CommF:InvokeServer("BuyDragonTalon", true) end)
    print("[Talon] revisión:", okC, check)
    task.wait(0.5)

    local okB, res = pcall(function() return CommF:InvokeServer("BuyDragonTalon") end)
    print("[Talon] compra:", okB, res)

    task.wait(1.5)
    if hasTalon() then break end
    task.wait(3)
end

print(hasTalon() and "[Talon] ¡Dragon Talon comprado!" or "[Talon] No se compró, revisa Beli/Fragmentos y los mensajes de arriba")
