-- Dragonstorm | Comprar Dragon Breath con Sabi (Kingdom of Rose, Second Sea)
-- Requisitos: 1,500 Fragmentos. Si no estás en el Second Sea, el NPC no aparecerá.
-- Para parar: _G.CB_RUN = false

if _G.CB_LOADED then _G.CB_RUN = false task.wait(0.3) end
_G.CB_LOADED = true
_G.CB_RUN = true

local Core = _G.DS_CORE
if not Core then
    _G.CB_RUN = false
    warn("[Breath] Falta core.lua (ejecuta main.lua)")
    return
end

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local VUser   = game:GetService("VirtualUser")
local plr     = Players.LocalPlayer
local CommF   = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

local function hasBreath()
    for _, c in ipairs({plr.Backpack, plr.Character}) do
        if c and c:FindFirstChild("Dragon Claw") then return true end
    end
    return false
end

if hasBreath() then
    _G.CB_RUN = false
    print("[Breath] Ya tienes Dragon Breath")
    return
end

Core.enable()
print("[Breath] buscando a Sabi... (se compra con 1,500 Fragmentos)")

local fails = 0

task.spawn(function()
    while _G.CB_RUN do
        local ok, err = pcall(function()
            if hasBreath() then
                _G.CB_RUN = false
                warn("[Breath] ¡Dragon Breath comprado!")
                return
            end

            local m = Core.goNPC("Sabi", 7, function() return not _G.CB_RUN end)
            if not m then
                _G.CB_RUN = false
                warn("[Breath] No encontré a Sabi. Tienes que estar en el Second Sea (Kingdom of Rose).")
                return
            end

            local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
            local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
            if not (hrp and root) then return end

            if (root.Position - hrp.Position).Magnitude <= 9 then
                pcall(function() CommF:InvokeServer("BlackbeardReward", "DragonClaw", "1") end)
                task.wait(0.3)
                pcall(function() CommF:InvokeServer("BlackbeardReward", "DragonClaw", "2") end)
                task.wait(0.6)
                if not hasBreath() then
                    fails = fails + 1
                    if fails == 3 then
                        warn("[Breath] No se compró. Revisa tus Fragmentos (necesitas 1,500).")
                    end
                    if fails >= 6 then
                        _G.CB_RUN = false
                        warn("[Breath] Me detengo: revisa Fragmentos y que Sabi esté disponible.")
                    end
                end
            end
        end)
        if not ok then warn("[Breath] " .. tostring(err)) end
        task.wait(0.5)
    end
    Core.disable()
end)
