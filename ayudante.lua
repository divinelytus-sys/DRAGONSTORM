-- Dragonstorm | ayudante: corre en la cuenta AYUDANTE (la que escogiste en la UI)
-- Se mete al servidor de la cuenta principal y hace lo que le pida:
--   · Blue (Saikeirei): tira una fruta, la principal la agarra y se la devuelve
--   · Orange (Diplomacy): intercambio de Spin / Rocket
-- Para parar: _G.AY_RUN = false

if _G.AY_LOADED then _G.AY_RUN = false task.wait(0.5) end
_G.AY_LOADED = true
_G.AY_RUN = true

local CFG = {
    FOLLOW_SERVER = true, -- se teletransporta al servidor de la principal (necesita autoexec para seguir)
    SPEED         = 180,
}

local Pair, Core = _G.DS_PAIR, _G.DS_CORE
if not (Pair and Core) then
    _G.AY_RUN = false
    warn("[Ayudante] Falta pareja.lua o core.lua (ejecuta main.lua)")
    return
end
if not Pair.fsOk then
    _G.AY_RUN = false
    warn("[Ayudante] Tu executor no tiene writefile/readfile: el modo pareja no funciona")
    return
end

local Players  = game:GetService("Players")
local Teleport = game:GetService("TeleportService")
local VUser    = game:GetService("VirtualUser")
local plr      = Players.LocalPlayer

plr.Idled:Connect(function()
    VUser:CaptureController()
    VUser:ClickButton2(Vector2.new())
end)

local function running() return _G.AY_RUN and Pair.role() == "helper" end

local function getRoot()
    local c = plr.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function goNear(posT)
    local pos = Pair.toV3(posT)
    local root = getRoot()
    if not (pos and root) then return end
    if (root.Position - pos).Magnitude > 8 then
        Core.unhover()
        Core.flyTo(CFrame.new(pos + Vector3.new(4, 2, 4)), CFG.SPEED, function() return not running() end)
    end
end

-- seguir a la principal de servidor
task.spawn(function()
    local lastTry = 0
    while running() do
        local main = Pair.get()
        local on, st = Pair.online(main)
        if CFG.FOLLOW_SERVER and on and st.job and st.job ~= game.JobId and st.place == game.PlaceId
            and not Pair.sameServer(main) and os.clock() - lastTry > 30 then
            lastTry = os.clock()
            print("[Ayudante] la principal está en otro servidor, me uno...")
            pcall(function() Teleport:TeleportToPlaceInstance(st.place, st.job, plr) end)
        end
        task.wait(5)
    end
end)

local handlers = {}

function handlers.ping() return true, "ok" end

function handlers.come(a)
    goNear(a.pos)
    return true, "llegué"
end

-- Blue: tirar una fruta al lado de la principal
function handlers.drop_fruit(a)
    goNear(a.pos)
    local tool, why = Pair.droppable()
    if not tool then return false, why end
    local name = tool.Name
    if not Pair.drop(tool) then return false, "no pude tirar " .. name end
    print("[Ayudante] tiré " .. name)
    return true, "tirada", {name = name}
end

-- Blue: recoger la fruta que devolvió la principal y guardarla
function handlers.pickup_fruit(a)
    goNear(a.pos)
    if not Pair.pickup(a.name, Pair.toV3(a.pos), 25) then return false, "no pude recoger " .. tostring(a.name) end
    local t = Pair.heldFruit(a.name)
    if t and not Pair.store(t) then print("[Ayudante] no cupo en el almacén, me la quedo en la mochila") end
    return true, "recogida"
end

-- Orange: preparar el intercambio (hacer espacio y decir qué fruta doy)
function handlers.trade_prepare(a)
    Pair.spyTrade(true)
    local give = Pair.tradeFruit()
    if a.receive and a.receive ~= give then
        local ok, why = Pair.freeSlot(a.receive)
        if not ok then return false, why end
        give = Pair.tradeFruit() -- por si el reset cambió algo
    end
    return true, "listo", {give = give}
end

-- Orange: sentarse en la mesa al lado de la principal
function handlers.trade_sit(a)
    goNear(a.pos)
    local ok = Pair.sitNear(Pair.toV3(a.pos))
    return ok, ok and "sentado" or "no encontré asiento de intercambio"
end

-- Orange: hacer el intercambio (solo si Pair.TRADE.run está configurado)
function handlers.trade_do(a)
    if not Pair.TRADE.run then return false, "intercambio automático no configurado" end
    local ok, res = pcall(Pair.TRADE.run, "helper", a.partner, a.give)
    return ok and res and true or false, ok and "hecho" or tostring(res)
end

Core.enable()
print("[Ayudante] listo, esperando a la cuenta principal (" .. tostring((Pair.get())) .. ")")

task.spawn(function()
    local ok, err = pcall(Pair.serve, handlers, running)
    if not ok then warn("[Ayudante] ERROR: " .. tostring(err)) end
    Core.disable()
    print("[Ayudante] detenido")
end)
