-- Dragonstorm | ayudante: corre en la cuenta AYUDANTE (la que escogiste en la UI)
-- Se mete al servidor de la cuenta principal y hace lo que le pida:
--   · Blue (Saikeirei): tira una fruta, la principal la agarra y se la devuelve
--   · Orange (Diplomacy): intercambio de Spin / Rocket
-- Para parar: _G.AY_RUN = false

-- FIX: antes, al volver a cargar este archivo (el Hub lo recarga), el viejo hacía AY_RUN=false y
-- el nuevo AY_RUN=true... y el VIEJO revivía también: dos copias atendiendo cada comando
-- (volaba dos veces, se sentaba dos veces, tiraba dos frutas). Ahora cada copia tiene su número
-- y solo la más nueva sigue viva.
_G.AY_GEN = (_G.AY_GEN or 0) + 1
local MY_GEN = _G.AY_GEN
if _G.AY_LOADED then _G.AY_RUN = false task.wait(0.6) end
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
    warn("[Ayudante] Tu executor no tiene writefile ni request: el modo pareja no funciona")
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

-- FIX: si la lectura del estado falla un instante, role() daba nil y el ayudante se apagaba.
-- Ahora solo se detiene si deja de ser ayudante por más de 10 s seguidos, o si pareja.lua se recargó.
local lastHelperOk = os.clock()
local function running()
    if not _G.AY_RUN or _G.AY_GEN ~= MY_GEN or _G.DS_PAIR ~= Pair then return false end
    if Pair.role() == "helper" then lastHelperOk = os.clock() return true end
    return os.clock() - lastHelperOk < 10
end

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

-- Orange: conseguir una fruta para intercambiar (la que tenga o girando una)
function handlers.get_fruit()
    local ok, n = Pair.getTradeFruit()
    if not ok then return false, n end
    return true, "lista", {give = n}
end

function handlers.unsit()
    return Pair.unsit(), "de pie"
end

-- Orange: preparar el intercambio (hacer espacio y decir qué fruta doy)
function handlers.trade_prepare(a)
    Pair.unsit()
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
-- FIX: antes volaba a la posición de la principal y buscaba CUALQUIER P2 libre (podía irse a otra
-- mesa). Ahora usa el asiento exacto que le manda la principal (a.seat) y exige que la principal
-- (a.partner) esté sentada en el otro lado de esa mesa.
function handlers.trade_sit(a)
    local target = Pair.toV3(a.seat) or Pair.toV3(a.pos)
    Pair.unsit()
    goNear(a.seat or a.pos)
    local ok = false
    for _ = 1, 3 do
        ok = Pair.sitNear(target, "P2", a.partner)
        if ok then break end
        task.wait(1)
    end
    return ok, ok and "sentado" or "no encontré el asiento junto a la principal (mira la consola del ayudante)"
end

-- Orange: hacer el intercambio (solo si Pair.TRADE.run está configurado)
function handlers.trade_do(a)
    if not Pair.TRADE.run then return false, "intercambio automático no configurado" end
    local ok, res = pcall(Pair.TRADE.run, "helper", a.partner, a.give)
    return ok and res and true or false, ok and "hecho" or tostring(res)
end

_G.AY_ALIVE = MY_GEN
Core.enable()
print("[Ayudante] listo, esperando a la cuenta principal (" .. tostring((Pair.get())) .. ")")

task.spawn(function()
    local ok, err = pcall(Pair.serve, handlers, running)
    if not ok then warn("[Ayudante] ERROR: " .. tostring(err)) end
    Core.disable()
    if _G.AY_ALIVE == MY_GEN then _G.AY_ALIVE = nil end
    print("[Ayudante] detenido (copia " .. MY_GEN .. ")")
end)
