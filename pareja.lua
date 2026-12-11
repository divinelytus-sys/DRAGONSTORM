-- Dragonstorm | pareja: dos cuentas trabajando juntas (cinturones Orange y Blue)
-- IMPORTANTE: las dos cuentas deben correr en la MISMA PC y el MISMO executor,
-- porque se comunican con archivos (writefile/readfile) en la carpeta DragonstormPair.
--
-- API para la UI:
--   _G.DS_PAIR.set("CuentaPrincipal", "CuentaAyudante")  -- guarda la pareja (las dos cuentas la ven)
--   _G.DS_PAIR.get()        -> principal, ayudante
--   _G.DS_PAIR.players()    -> nombres de jugadores en el servidor (para el dropdown)
--   _G.DS_PAIR.role()       -> "main", "helper" o nil (esta cuenta)
--   _G.DS_PAIR.online(name) -> true si esa cuenta tiene el script corriendo
--   _G.DS_PAIR.CFG          -> ajustes (frutas, almacén, etc.)

local HttpService = game:GetService("HttpService")
local Players     = game:GetService("Players")
local RS          = game:GetService("ReplicatedStorage")
local VIM         = game:GetService("VirtualInputManager")
local plr         = Players.LocalPlayer
local CommF       = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

local old = _G.DS_PAIR
if old and old.destroy then pcall(old.destroy) end

local Pair = {}
local CFG = {
    DIR       = "DragonstormPair",
    -- solo estas frutas se usan para intercambiar / tirar (nombre del almacén)
    FRUITS    = {"Spin-Spin", "Rocket-Rocket"},
    MAX_STACK = 1,    -- cuántas de la misma fruta caben en tu almacén (1 normal, +1 por cada pase "+1 Fruit Storage")
    TIMEOUT   = 120,  -- seg máximos esperando al ayudante
    BUY_FRUIT = true, -- si no hay fruta para tirar, compra Spin/Rocket al Blox Fruit Dealer (si está en stock)
    -- Blue: girar fruta con el Blox Fruit Dealer Cousin (gacha). Necesita nivel 50 y Beli suficiente.
    ROLL_WAIT = 8,    -- seg esperando a que aparezca la fruta física tras girar
    -- Orange: qué fruta pone cada cuenta en el intercambio (nombre del almacén)
    MAIN_GIVES   = "Rocket-Rocket",   -- la principal da Rocket
    HELPER_GIVES = "Spin-Spin",       -- el ayudante da Spin (giro)
}
Pair.CFG = CFG

-- ───────── archivos ─────────
Pair.fsOk = type(writefile) == "function" and type(readfile) == "function"
    and type(isfile) == "function" and type(makefolder) == "function"
if Pair.fsOk then pcall(function() if not isfolder or not isfolder(CFG.DIR) then makefolder(CFG.DIR) end end) end

local function writeJson(path, tbl)
    if not Pair.fsOk then return false end
    return (pcall(function() writefile(path, HttpService:JSONEncode(tbl)) end))
end

local function readJson(path)
    if not Pair.fsOk then return nil end
    local ok, res = pcall(function()
        if not isfile(path) then return nil end
        return HttpService:JSONDecode(readfile(path))
    end)
    return ok and res or nil
end

local function appendText(path, line)
    if not Pair.fsOk then return end
    pcall(function()
        if appendfile and isfile(path) then appendfile(path, line .. "\n")
        else writefile(path, ((isfile(path) and readfile(path)) or "") .. line .. "\n") end
    end)
end

-- ───────── escoger cuentas (lo usa la UI) ─────────
local cfgCache, cfgT = nil, -10

function Pair.set(mainName, helperName)
    cfgCache = {main = mainName, helper = helperName}
    cfgT = os.clock()
    _G.DS_PAIR_CFG = cfgCache
    writeJson(CFG.DIR .. "/config.json", cfgCache)
    print(("[Pareja] principal: %s | ayudante: %s"):format(tostring(mainName), tostring(helperName)))
end

function Pair.get()
    if os.clock() - cfgT > 2 then
        cfgT = os.clock()
        cfgCache = readJson(CFG.DIR .. "/config.json") or _G.DS_PAIR_CFG or cfgCache
    end
    if cfgCache then return cfgCache.main, cfgCache.helper end
end

function Pair.role()
    local m, h = Pair.get()
    if m and plr.Name == m then return "main" end
    if h and plr.Name == h then return "helper" end
end

function Pair.partner()
    local m, h = Pair.get()
    if plr.Name == m then return h end
    if plr.Name == h then return m end
end

function Pair.players()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do list[#list + 1] = p.Name end
    table.sort(list)
    return list
end

-- ───────── estado de cada cuenta (un archivo por cuenta) ─────────
local mine = {name = plr.Name}
local function myPath(name) return CFG.DIR .. "/" .. name .. ".json" end

local function publish()
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    mine.t, mine.job, mine.place = os.time(), game.JobId, game.PlaceId
    mine.pos = root and {root.Position.X, root.Position.Y, root.Position.Z} or nil
    writeJson(myPath(plr.Name), mine)
end

function Pair.state(name) return readJson(myPath(name)) end

function Pair.online(name)
    local s = name and Pair.state(name)
    return s ~= nil and type(s.t) == "number" and os.time() - s.t <= 15, s
end

function Pair.sameServer(name)
    return Players:FindFirstChild(name) ~= nil
end

local alive = true
task.spawn(function()
    while alive do
        pcall(publish)
        task.wait(2)
    end
end)

-- ───────── mensajes: la principal manda, el ayudante responde ─────────
local seq = 0

-- (principal) manda un comando y espera la respuesta del ayudante
function Pair.call(cmd, args, timeout)
    local partner = Pair.partner()
    if not partner then return false, "no hay pareja escogida" end
    seq = seq + 1
    local id = tostring(os.time()) .. "-" .. seq
    mine.cmd, mine.args, mine.id, mine.cmdT = cmd, args or {}, id, os.time()
    publish()
    local t0 = os.clock()
    while os.clock() - t0 < (timeout or CFG.TIMEOUT) do
        local s = Pair.state(partner)
        if s and s.ack == id then
            mine.cmd = nil
            publish()
            return s.status == "ok", s.msg, s.data
        end
        task.wait(0.5)
    end
    mine.cmd = nil
    publish()
    return false, "el ayudante no respondió a '" .. cmd .. "'"
end

-- (ayudante) atiende comandos; handlers[cmd] = function(args) return ok, msg, data end
function Pair.serve(handlers, running)
    handlers = handlers or {}
    if not handlers.ensure_fruit then
        handlers.ensure_fruit = function(args)
            local ok, msg = Pair.ensureFruit(args and args.name)
            return ok, msg
        end
    end
    local last
    while running() do
        local partner = Pair.partner()
        local s = partner and Pair.state(partner)
        if s and s.cmd and s.id and s.id ~= last and type(s.cmdT) == "number" and os.time() - s.cmdT < 90 then
            last = s.id
            print("[Pareja] comando: " .. s.cmd)
            local h = handlers[s.cmd]
            local ok, a, b, c = pcall(h or function() return false, "comando desconocido: " .. tostring(s.cmd) end, s.args or {})
            mine.ack = s.id
            mine.status = (ok and a) and "ok" or "err"
            mine.msg = ok and tostring(b or "") or tostring(a)
            mine.data = ok and c or nil
            publish()
        end
        task.wait(0.4)
    end
end

-- ───────── frutas ─────────
local function invoke(...)
    local args = {...}
    local ok, r = pcall(function() return CommF:InvokeServer(table.unpack(args)) end)
    return ok and r or nil
end

local function toolNameOf(storeName) -- "Rocket-Rocket" -> "Rocket Fruit"
    return ((storeName:match("^(.-)%-") or storeName) .. " Fruit")
end
Pair.toolNameOf = toolNameOf

local function storeNameOf(tool) -- tool -> "Rocket-Rocket"
    local base = tool.Name:gsub(" Fruit$", "")
    return tool:GetAttribute("OriginalName") or (base .. "-" .. base)
end

function Pair.vec(v) return {v.X, v.Y, v.Z} end
function Pair.toV3(t) return t and Vector3.new(t[1], t[2], t[3]) or nil end

-- frutas guardadas: nombre -> cantidad
function Pair.stored()
    local inv, out = invoke("getInventoryFruits"), {}
    if type(inv) == "table" then
        for _, it in pairs(inv) do
            if type(it) == "table" and it.Name then
                local n = tonumber(it.Count or it.Amount or it.Quantity) or 1
                out[it.Name] = (out[it.Name] or 0) + n
            end
        end
    end
    return out
end

-- fruta física en la mochila o en la mano (toolName opcional: "Rocket Fruit")
function Pair.heldFruit(toolName)
    for _, c in ipairs({plr.Character, plr.Backpack}) do
        for _, t in ipairs(c and c:GetChildren() or {}) do
            if t:IsA("Tool") and t.Name:find("Fruit") and (not toolName or t.Name == toolName) then return t end
        end
    end
end

function Pair.isMax(storeName)
    return (Pair.stored()[storeName] or 0) >= CFG.MAX_STACK
end

-- primera fruta de la lista (Spin / Rocket) que tengo guardada
function Pair.tradeFruit()
    local s = Pair.stored()
    for _, n in ipairs(CFG.FRUITS) do
        if (s[n] or 0) >= 1 then return n end
    end
end

local function waitFor(fn, secs)
    local t0 = os.clock()
    while os.clock() - t0 < secs do
        local r = fn()
        if r then return r end
        task.wait(0.25)
    end
end

function Pair.reset()
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.Health = 0 end
    waitFor(function()
        local c = plr.Character
        return c ~= char and c and c:FindFirstChild("HumanoidRootPart") and c
    end, 30)
    task.wait(2)
end

-- si el almacén de esa fruta está lleno: la saca y resetea (la fruta se pierde) para hacer espacio
function Pair.freeSlot(storeName)
    if not storeName or not Pair.isMax(storeName) then return true end
    print("[Pareja] almacén lleno de " .. storeName .. ": la saco y reseteo")
    invoke("LoadFruit", storeName)
    if not waitFor(function() return Pair.heldFruit(toolNameOf(storeName)) end, 6) then
        return false, "no pude sacar " .. storeName .. " del almacén"
    end
    Pair.reset()
    if Pair.isMax(storeName) then return false, "sigue lleno el almacén de " .. storeName end
    return true
end

-- guarda una fruta física; si no cabe, devuelve false
function Pair.store(tool)
    if not tool then return true end
    invoke("StoreFruit", storeNameOf(tool), tool)
    task.wait(1)
    return not tool.Parent or (tool.Parent ~= plr.Backpack and tool.Parent ~= plr.Character)
end

-- consigue una fruta que se pueda TIRAR (las que ya estuvieron guardadas no se pueden tirar)
function Pair.droppable()
    local t = Pair.heldFruit()
    if t and t.CanBeDropped then return t end
    if t and not Pair.store(t) then
        return nil, "tienes " .. t.Name .. " en la mochila, no se puede tirar ni guardar"
    end
    if not CFG.BUY_FRUIT then return nil, "no tengo fruta para tirar (BUY_FRUIT = false)" end

    local list = invoke("GetFruits", false)
    for _, name in ipairs(CFG.FRUITS) do
        for _, f in ipairs(type(list) == "table" and list or {}) do
            if f.Name == name and f.OnSale then
                invoke("PurchaseRawFruit", name)
                local nt = waitFor(function() return Pair.heldFruit(toolNameOf(name)) end, 5)
                if nt and nt.CanBeDropped then return nt end
                if nt then Pair.store(nt) end
            end
        end
    end
    return nil, "ni Spin ni Rocket están en stock en el Blox Fruit Dealer (o la comprada no se puede tirar)"
end

local function pressKey(k)
    VIM:SendKeyEvent(true, k, false, game)
    task.wait(0.05)
    VIM:SendKeyEvent(false, k, false, game)
end

function Pair.drop(tool)
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (tool and hum) then return false end
    if tool.Parent ~= char then pcall(function() hum:EquipTool(tool) end) task.wait(0.4) end

    -- 1) remote propio de la fruta, si tiene uno de "drop"
    for _, d in ipairs(tool:GetDescendants()) do
        local n = d.Name:lower()
        if n:find("drop") then
            if d:IsA("RemoteEvent") then pcall(function() d:FireServer() end)
            elseif d:IsA("RemoteFunction") then pcall(function() d:InvokeServer() end) end
        end
    end
    -- 2) soltar normal de Roblox (Backspace)
    if tool.Parent == char then pressKey(Enum.KeyCode.Backspace) end

    return waitFor(function()
        return tool.Parent ~= char and tool.Parent ~= plr.Backpack
    end, 4) and true or false
end

-- agarra una fruta tirada en el suelo (toolName opcional) cerca de "near" (Vector3 opcional)
function Pair.pickup(toolName, near, secs)
    local t0 = os.clock()
    while os.clock() - t0 < (secs or 20) do
        if Pair.heldFruit(toolName) then return true end
        local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        if root then
            for _, t in ipairs(workspace:GetChildren()) do
                local h = t:IsA("Tool") and t.Name:find("Fruit") and (not toolName or t.Name == toolName)
                    and t:FindFirstChild("Handle")
                if h and (not near or (h.Position - near).Magnitude < 300) then
                    if _G.DS_CORE then
                        _G.DS_CORE.unhover()
                        _G.DS_CORE.flyTo(h.CFrame, 180)
                    else
                        root.CFrame = h.CFrame
                    end
                    if firetouchinterest then
                        pcall(function()
                            firetouchinterest(root, h, 0)
                            firetouchinterest(root, h, 1)
                        end)
                    end
                    task.wait(0.4)
                    break
                end
            end
        end
        task.wait(0.3)
    end
    return Pair.heldFruit(toolName) ~= nil
end

-- ───────── intercambio (Orange) ─────────
-- El remote del intercambio NO está en Banana y no lo pude confirmar.
-- Si lo conoces, llena Pair.TRADE.run; si no, el script pasa a modo manual y
-- guarda en DragonstormPair/trade_log_<cuenta>.txt todo lo que el juego manda
-- al intercambiar. Con ese log se puede automatizar.
Pair.TRADE = {
    -- run = function(role, partnerName, giveFruit) ... return true end,
    run = nil,
}

local spyOn, spyHooked = false, false
local function ser(v, depth)
    depth = depth or 0
    local ty = typeof(v)
    if ty == "Instance" then return "<" .. v.ClassName .. ":" .. v:GetFullName() .. ">" end
    if ty == "string" then return string.format("%q", v) end
    if ty == "table" then
        if depth > 3 then return "{...}" end
        local parts = {}
        for k, val in pairs(v) do parts[#parts + 1] = "[" .. ser(k, depth + 1) .. "]=" .. ser(val, depth + 1) end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    return tostring(v)
end

function Pair.spyTrade(on)
    spyOn = on and true or false
    if not spyOn or spyHooked then return end
    if not (hookmetamethod and getnamecallmethod) then
        warn("[Pareja] tu executor no tiene hookmetamethod: no puedo registrar el intercambio")
        return
    end
    spyHooked = true
    local logPath = CFG.DIR .. "/trade_log_" .. plr.Name .. ".txt"
    local wrap = newcclosure or function(f) return f end
    local orig
    orig = hookmetamethod(game, "__namecall", wrap(function(self, ...)
        if spyOn then
            local m = getnamecallmethod()
            if (m == "FireServer" or m == "InvokeServer") and typeof(self) == "Instance" then
                local args = {...}
                local isTrade = self.Name:lower():find("trade")
                    or (self.Name == "CommF_" and type(args[1]) == "string" and args[1]:lower():find("trade"))
                if isTrade then
                    task.spawn(function()
                        local line = os.date("%H:%M:%S") .. " " .. self:GetFullName() .. ":" .. m .. "(" .. ser(args) .. ")"
                        print("[Pareja][trade] " .. line)
                        appendText(logPath, line)
                    end)
                end
            end
        end
        return orig(self, ...)
    end))
    print("[Pareja] registrando el intercambio en " .. logPath)
end


-- ───────── girar fruta (Blue) ─────────
-- Si conoces otra forma de girar, llena Pair.ROLL.run = function() ... end (debe dejar la fruta en la mochila).
Pair.ROLL = { run = nil }

local function fruitTools()
    local set = {}
    for _, c in ipairs({plr.Character, plr.Backpack}) do
        for _, t in ipairs(c and c:GetChildren() or {}) do
            if t:IsA("Tool") and t.Name:find("Fruit") then set[t] = true end
        end
    end
    return set
end

local function newFruit(before)
    for t in pairs(fruitTools()) do
        if not before[t] then return t end
    end
end

local function storedTotal()
    local n = 0
    for _, c in pairs(Pair.stored()) do n = n + c end
    return n
end

-- Gira una fruta y devuelve la Tool nueva (tirable). Si ya tengo una fruta tirable en la mochila, usa esa
-- y no gasta Beli. Devuelve nil, motivo si no se pudo.
function Pair.rollFruit()
    local held = Pair.heldFruit()
    if held and held.CanBeDropped then return held end
    if held and not Pair.store(held) then
        return nil, "tienes " .. held.Name .. " en la mochila, no se puede tirar ni guardar"
    end

    local before, storedBefore = fruitTools(), storedTotal()
    local function result()
        local nt = waitFor(function() return newFruit(before) end, CFG.ROLL_WAIT)
        if nt then
            if nt.CanBeDropped then return nt end
            Pair.store(nt)
            return nil, "la fruta que salió (" .. nt.Name .. ") no se puede tirar"
        end
        if storedTotal() > storedBefore then
            return nil, "la fruta salió directo al almacén (no se puede tirar)"
        end
        return nil, "no salió ninguna fruta al girar (¿Beli insuficiente?)"
    end

    if Pair.ROLL.run then
        local ok = pcall(Pair.ROLL.run)
        if not ok then return nil, "Pair.ROLL.run falló" end
        return result()
    end

    local box = "DLCBoxData"
    pcall(function()
        local Banner = require(RS:WaitForChild("Controllers"):WaitForChild("BannerClient"))
        local item = Banner.TryGetBannerItemIfActiveAsync()
        if item and item.BoxName then box = item.BoxName end
    end)

    -- Check devuelve (mis Beli, mi nivel, costo del giro)
    local okC, money, level, cost = pcall(function() return CommF:InvokeServer("Cousin", "Check", box) end)
    print("[Pareja] Cousin Check:", okC, money, level, cost)
    if not okC then return nil, "el Cousin no respondió" end
    if (level or 0) < 50 then return nil, "el Cousin pide nivel 50" end
    if (money or 0) < (cost or math.huge) then
        return nil, ("Beli insuficiente para girar (tienes %s, cuesta %s)"):format(tostring(money), tostring(cost))
    end
    if invoke("Cousin", "CheckTime", box) ~= true then return nil, "el Cousin está en cooldown" end

    local res = invoke("Cousin", box)
    print("[Pareja] girar fruta ->", ser(res))
    if res ~= 1 then return nil, "el giro no se completó (respuesta " .. ser(res) .. ")" end
    return result()
end

-- ───────── conseguir Spin / Rocket guardada (Orange) ─────────
-- Si no tengo la fruta guardada: saca la física que tenga, o la compra al Blox Fruit Dealer, y la guarda.
function Pair.ensureFruit(storeName)
    if not storeName then return false, "sin nombre de fruta" end
    if (Pair.stored()[storeName] or 0) >= 1 then return true, "ya tengo " .. storeName end

    local tn = toolNameOf(storeName)
    local t = Pair.heldFruit(tn)
    if not t then
        if not CFG.BUY_FRUIT then return false, "no tengo " .. storeName .. " (BUY_FRUIT = false)" end
        local list, found = invoke("GetFruits", false), false
        for _, f in ipairs(type(list) == "table" and list or {}) do
            if f.Name == storeName and f.OnSale then found = true break end
        end
        if not found then return false, storeName .. " no está en stock en el Blox Fruit Dealer" end
        invoke("PurchaseRawFruit", storeName)
        t = waitFor(function() return Pair.heldFruit(tn) end, 6)
        if not t then return false, "no pude comprar " .. storeName end
    end
    if not Pair.store(t) then return false, "no pude guardar " .. storeName .. " en el almacén" end
    if (Pair.stored()[storeName] or 0) < 1 then return false, storeName .. " no quedó guardada" end
    return true, "conseguí " .. storeName
end

-- mesas de intercambio: Model "TradeTable" con dos asientos "P1" y "P2"
local function isSeat(s) return s and (s:IsA("Seat") or s:IsA("VehicleSeat")) end
local function seatFree(s) return isSeat(s) and s.Occupant == nil and not s.Disabled end

function Pair.tradeTables()
    local list = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d.Name == "TradeTable" and d:IsA("Model") then
            local p1, p2 = d:FindFirstChild("P1"), d:FindFirstChild("P2")
            if isSeat(p1) and isSeat(p2) then list[#list + 1] = {model = d, p1 = p1, p2 = p2} end
        end
    end
    return list
end

-- compatibilidad: todos los asientos P1/P2
function Pair.tradeSeats()
    local seats = {}
    for _, t in ipairs(Pair.tradeTables()) do seats[#seats + 1] = t.p1 seats[#seats + 1] = t.p2 end
    return seats
end

-- se sienta en la mesa más cercana a "pos".
--   principal -> P1, y exige que P1 y P2 estén libres
--   ayudante  -> P2 de la mesa donde ya está sentada la principal (P1 ocupado, P2 libre)
function Pair.sitNear(pos, which)
    which = which or (Pair.role() == "helper" and "P2" or "P1")
    local best, bd
    for _, t in ipairs(Pair.tradeTables()) do
        local seat = (which == "P2") and t.p2 or t.p1
        local ok = seatFree(seat)
        if which == "P1" then ok = ok and seatFree(t.p2) end   -- los 2 lugares libres
        if ok then
            local d = (seat.Position - pos).Magnitude
            if not bd or d < bd then best, bd = seat, d end
        end
    end
    if not best then return false end
    local char = plr.Character
    local hum, root = char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root) then return false end
    if _G.DS_CORE then _G.DS_CORE.unhover() _G.DS_CORE.flyTo(best.CFrame * CFrame.new(0, 3, 0), 180) end
    root.CFrame = best.CFrame * CFrame.new(0, 1.5, 0)
    return waitFor(function() return hum.SeatPart == best end, 4) and true or false, best
end

function Pair.destroy()
    alive = false
    spyOn = false
    _G.DS_PAIR = nil
end

_G.DS_PAIR = Pair
-- si la UI ya escogió las cuentas antes de cargar
if _G.DS_PAIR_CFG and _G.DS_PAIR_CFG.main then Pair.set(_G.DS_PAIR_CFG.main, _G.DS_PAIR_CFG.helper) end
print("[Pareja] listo" .. (Pair.fsOk and "" or " (SIN writefile: el modo pareja no funcionará)"))
