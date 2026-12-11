-- Dragonstorm | pareja: dos cuentas trabajando juntas (cinturones Orange y Blue)
--
-- COMUNICACIÓN (nuevo): cada cuenta guarda SOLO su propia configuración (rol + con quién va),
-- así que ya no hace falta que las dos estén en la misma PC.
--   · Modo "local": archivos en DragonstormPair/ (misma PC y mismo executor).
--   · Modo "relay": las dos cuentas hablan por internet usando una base REST tipo Firebase
--     Realtime Database (URL + código de sala que escoges en el panel). Sirve en PCs distintas.
--   En los dos modos las cuentas deben estar en el MISMO servidor de Roblox para intercambiar.
--
-- API (la usa el panel):
--   Pair.configure({role="main"|"helper", partner="Nombre", mode="local"|"relay", relay=url, room=codigo})
--   Pair.settings()  -> copia de la configuración de ESTA cuenta
--   Pair.get()       -> principal, ayudante (según el rol de esta cuenta)
--   Pair.role()      -> "main", "helper" o nil
--   Pair.others()    -> jugadores del servidor menos tú (para el selector)
--   Pair.online(n)   -> true si esa cuenta tiene el script corriendo
--   Pair.status()    -> tabla con estado de la conexión (para mostrar en el panel)
--   Pair.testRelay() -> ok, mensaje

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
    FRUITS    = {"Spin-Spin", "Rocket-Rocket"},
    MAX_STACK = 1,
    TIMEOUT   = 120,
    BUY_FRUIT = true,
    ROLL_WAIT = 8,
    MAIN_GIVES   = "Rocket-Rocket",
    HELPER_GIVES = "Spin-Spin",
}
Pair.CFG = CFG

-- ───────── capacidades del executor ─────────
local hasFs = type(writefile) == "function" and type(readfile) == "function"
    and type(isfile) == "function" and type(makefolder) == "function"
local httpFn = request or http_request or (syn and syn.request) or (http and http.request)
Pair.hasFs, Pair.hasHttp = hasFs, httpFn ~= nil
-- "ok" = hay alguna forma de comunicar las cuentas (archivos o internet)
Pair.fsOk = hasFs or httpFn ~= nil
if hasFs then pcall(function() if not isfolder or not isfolder(CFG.DIR) then makefolder(CFG.DIR) end end) end

-- ───────── configuración de ESTA cuenta ─────────
local SET_FILE = CFG.DIR .. "/local_" .. plr.Name .. ".json"
local S = {role = nil, partner = nil, mode = "local", relay = "", room = ""}

local function saveSettings()
    _G.DS_PAIR_SET = {role = S.role, partner = S.partner, mode = S.mode, relay = S.relay, room = S.room, tradePos = S.tradePos, tradeSeats = S.tradeSeats}
    if hasFs then pcall(function() writefile(SET_FILE, HttpService:JSONEncode(_G.DS_PAIR_SET)) end) end
end

do
    local src = _G.DS_PAIR_SET
    if not src and hasFs then
        local ok, res = pcall(function()
            if isfile(SET_FILE) then return HttpService:JSONDecode(readfile(SET_FILE)) end
        end)
        if ok and type(res) == "table" then src = res end
    end
    if type(src) == "table" then
        for _, k in ipairs({"role", "partner", "mode", "relay", "room", "tradePos", "tradeSeats"}) do
            if src[k] ~= nil then S[k] = src[k] end
        end
    end
    if not hasFs and S.mode == "local" and httpFn then S.mode = "relay" end
end

-- ───────── transporte: archivos o relay HTTP ─────────
local lastErr = nil
local function useRelay() return S.mode == "relay" and httpFn ~= nil and S.relay ~= "" and S.room ~= "" end

local function relayUrl(name)
    local base = tostring(S.relay):gsub("%s+", ""):gsub("/+$", "")
    local room = tostring(S.room):gsub("[^%w_%-]", "")
    return base .. "/dragonstorm/" .. room .. "/" .. name .. ".json"
end

local function http(method, url, body)
    local ok, res = pcall(httpFn, {Url = url, Method = method, Headers = {["Content-Type"] = "application/json"}, Body = body})
    if not ok or type(res) ~= "table" then return false, tostring(res) end
    local code = tonumber(res.StatusCode) or 0
    if res.Success or (code >= 200 and code < 300) then return true, res.Body end
    return false, "HTTP " .. tostring(code)
end

local function writeJson(name, tbl)
    if useRelay() then
        local ok, err = http("PUT", relayUrl(name), HttpService:JSONEncode(tbl))
        lastErr = (not ok) and err or nil
        return ok
    end
    if not hasFs then return false end
    return (pcall(function() writefile(CFG.DIR .. "/" .. name .. ".json", HttpService:JSONEncode(tbl)) end))
end

-- si una lectura falla un instante (JSON a medias / red), se usa la última buena (máx 10 s)
local lastGood = {}
local function readJson(name)
    local key = (useRelay() and "r:" or "f:") .. name
    local ok, res
    if useRelay() then
        local okH, body = http("GET", relayUrl(name))
        if okH then
            lastErr = nil
            if body == nil or body == "null" or body == "" then ok, res = true, false
            else ok, res = pcall(function() return HttpService:JSONDecode(body) end) end
        else
            lastErr = body
            ok = false
        end
    elseif hasFs then
        local path = CFG.DIR .. "/" .. name .. ".json"
        ok, res = pcall(function()
            if not isfile(path) then return false end
            return HttpService:JSONDecode(readfile(path))
        end)
    else
        return nil
    end
    if ok and type(res) == "table" then
        lastGood[key] = {v = res, t = os.clock()}
        return res
    end
    if ok and res == false then return nil end
    local c = lastGood[key]
    if c and os.clock() - c.t < 10 then return c.v end
    return nil
end

local function appendText(path, line)
    if not hasFs then return end
    pcall(function()
        if appendfile and isfile(path) then appendfile(path, line .. "\n")
        else writefile(path, ((isfile(path) and readfile(path)) or "") .. line .. "\n") end
    end)
end

-- ───────── escoger rol / pareja (lo usa el panel) ─────────
function Pair.settings()
    return {role = S.role, partner = S.partner, mode = S.mode, relay = S.relay, room = S.room, tradePos = S.tradePos, tradeSeats = S.tradeSeats}
end

function Pair.configure(t)
    if type(t) ~= "table" then return end
    for _, k in ipairs({"role", "partner", "mode", "relay", "room", "tradePos", "tradeSeats"}) do
        if t[k] ~= nil then S[k] = (t[k] ~= "") and t[k] or nil end
    end
    if S.partner == plr.Name then S.partner = nil end
    if S.mode ~= "relay" then S.mode = "local" end
    S.relay, S.room = S.relay or "", S.room or ""
    saveSettings()
end

-- compatibilidad con el set(principal, ayudante) de antes
function Pair.set(mainName, helperName)
    if mainName == plr.Name then Pair.configure({role = "main", partner = helperName or ""})
    elseif helperName == plr.Name then Pair.configure({role = "helper", partner = mainName or ""}) end
end

function Pair.get()
    if S.role == "main" then return plr.Name, S.partner end
    if S.role == "helper" then return S.partner, plr.Name end
end

function Pair.role()
    if S.role and S.partner then return S.role end
end

function Pair.partner() return S.partner end

-- posición de la zona de intercambio (se guarda parándote junto a una mesa; sirve aunque esté lejos/sin cargar)
function Pair.getTradePos()
    local t = S.tradePos
    if type(t) == "table" and t[1] then return Vector3.new(t[1], t[2], t[3]) end
end

function Pair.saveTradePos()
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    local v = root.Position
    Pair.configure({tradePos = {v.X, v.Y, v.Z}})
    return true
end

function Pair.players()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do list[#list + 1] = p.Name end
    table.sort(list)
    return list
end

function Pair.others()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= plr then list[#list + 1] = p.Name end
    end
    table.sort(list)
    return list
end

-- ───────── estado de cada cuenta ─────────
local mine = {name = plr.Name}
local publishing = false

local function publish()
    if publishing then return end
    publishing = true
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    mine.t, mine.job, mine.place = os.time(), game.JobId, game.PlaceId
    mine.beat = (mine.beat or 0) + 1
    mine.pos = root and {root.Position.X, root.Position.Y, root.Position.Z} or nil
    pcall(writeJson, plr.Name, mine)
    publishing = false
end

function Pair.state(name) return readJson(name) end

-- PCs distintas pueden tener la hora desfasada: se detecta "vivo" porque el latido (beat) cambia
local seen = {}
function Pair.online(name)
    local s = name and Pair.state(name)
    if not s then return false end
    local o = seen[name]
    if not o then
        o = {beat = s.beat, at = os.clock(), first = true}
        seen[name] = o
    elseif o.beat ~= s.beat then
        o = {beat = s.beat, at = os.clock(), first = false}
        seen[name] = o
    end
    if o.first then return math.abs(os.time() - (tonumber(s.t) or 0)) <= 120, s end
    return os.clock() - o.at <= 15, s
end

function Pair.sameServer(name)
    return name ~= nil and Players:FindFirstChild(name) ~= nil
end

function Pair.status()
    local p = S.partner
    local on = p and Pair.online(p) or false
    return {
        role = S.role, partner = p, mode = S.mode, relayActive = useRelay() and true or false,
        online = on, sameServer = p and Pair.sameServer(p) or false, err = lastErr,
        hasFs = hasFs, hasHttp = httpFn ~= nil, tradePos = S.tradePos ~= nil,
    }
end

function Pair.testRelay()
    if not httpFn then return false, "tu executor no tiene request/http_request" end
    if S.relay == "" or S.room == "" then return false, "falta la URL o el código de sala" end
    local url = relayUrl("ping_" .. plr.Name)
    local ok, err = http("PUT", url, HttpService:JSONEncode({t = os.time()}))
    if not ok then return false, "no pude escribir: " .. tostring(err) end
    local ok2, body = http("GET", url)
    if not ok2 then return false, "no pude leer: " .. tostring(body) end
    return true, "relay funcionando"
end

local alive = true
task.spawn(function()
    while alive do
        if S.role and S.partner then pcall(publish) end
        task.wait(2)
    end
end)

-- ───────── mensajes: la principal manda, el ayudante responde ─────────
local seq = 0

function Pair.call(cmd, args, timeout)
    local partner = Pair.partner()
    if not partner then return false, "no hay pareja escogida" end
    seq = seq + 1
    local id = tostring(os.time()) .. "-" .. seq
    mine.cmd, mine.args, mine.id = cmd, args or {}, id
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

function Pair.serve(handlers, running)
    handlers = handlers or {}
    if not handlers.ensure_fruit then
        handlers.ensure_fruit = function(args)
            local ok, msg = Pair.ensureFruit(args and args.name)
            return ok, msg
        end
    end
    -- un comando que ya estaba publicado al arrancar es viejo: se ignora (no depende de la hora)
    local last
    do
        local p = Pair.partner()
        local s0 = p and Pair.state(p)
        last = s0 and s0.id
    end
    while running() do
        local partner = Pair.partner()
        local s = partner and Pair.state(partner)
        if s and s.cmd and s.id and s.id ~= last then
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

Pair.logLines = {}
function Pair.log(m)
    print("[Pareja] " .. m)
    table.insert(Pair.logLines, os.date("%H:%M:%S ") .. m)
    while #Pair.logLines > 6 do table.remove(Pair.logLines, 1) end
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
    local names = {}
    for n, c in pairs(s) do if c >= 1 then names[#names + 1] = n end end
    table.sort(names)
    return names[1]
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
function Pair.rollFruit(any)
    local held = Pair.heldFruit()
    if held and held.CanBeDropped then return held end
    if held and not Pair.store(held) then
        return nil, "tienes " .. held.Name .. " en la mochila, no se puede tirar ni guardar"
    end

    local before, storedBefore = fruitTools(), storedTotal()
    local function result()
        local nt = waitFor(function() return newFruit(before) end, CFG.ROLL_WAIT)
        if nt then
            if nt.CanBeDropped or any then return nt end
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

-- ───────── conseguir una fruta para intercambiar (Orange) ─────────
-- Las frutas NO se pueden comprar a gusto: solo salen al girar con el Cousin (la que toque).
-- Usa la fruta que ya tengas guardada; si no, guarda la que cargues; si no, gira una.
function Pair.getTradeFruit()
    local n = Pair.tradeFruit()
    if n then return true, n end
    local t = Pair.heldFruit()
    if not t then
        Pair.log("sin fruta: giro una con el Cousin")
        local nt, why = Pair.rollFruit(true)
        if not nt then
            n = Pair.tradeFruit()                       -- a veces sale directo al almacén
            if n then return true, n end
            return false, why or "no pude girar una fruta"
        end
        t = nt
    end
    if not Pair.store(t) then return false, "no pude guardar " .. t.Name .. " en el almacén" end
    n = waitFor(function() return Pair.tradeFruit() end, 6)
    if not n then return false, t.Name .. " no quedó guardada" end
    Pair.log("fruta para el intercambio: " .. n)
    return true, n
end

-- ───────── conseguir Spin / Rocket guardada (Orange) ─────────
-- Si no tengo la fruta guardada: saca la física que tenga, o la compra al Blox Fruit Dealer, y la guarda.
function Pair.ensureFruit(storeName)
    if not storeName then return false, "sin nombre de fruta" end
    if (Pair.stored()[storeName] or 0) >= 1 then return true, "ya tengo " .. storeName end

    local tn = toolNameOf(storeName)
    local base = storeName:match("^(.-)%-") or storeName
    -- fruta física con ese nombre (exacto o que lo contenga)
    local function heldLike()
        local t = Pair.heldFruit(tn)
        if t then return t end
        for _, c in ipairs({plr.Character, plr.Backpack}) do
            for _, x in ipairs(c and c:GetChildren() or {}) do
                if x:IsA("Tool") and x.Name:lower():find(base:lower(), 1, true) and x.Name:find("Fruit") then return x end
            end
        end
    end

    local t = heldLike()
    if not t then
        if not CFG.BUY_FRUIT then return false, "no tengo " .. storeName .. " (BUY_FRUIT = false)" end
        local list, found = invoke("GetFruits", false), false
        for _, f in ipairs(type(list) == "table" and list or {}) do
            if f.Name == storeName and f.OnSale then found = true break end
        end
        if not found then return false, storeName .. " no está en stock en el Blox Fruit Dealer" end
        local res = invoke("PurchaseRawFruit", storeName)
        Pair.log("compra de " .. storeName .. " -> " .. tostring(res))
        -- el Dealer puede dejar la fruta en la mochila O mandarla directo al almacén
        local t0 = os.clock()
        while os.clock() - t0 < 8 do
            t = heldLike()
            if t then break end
            if (Pair.stored()[storeName] or 0) >= 1 then return true, "compré " .. storeName .. " (quedó en el almacén)" end
            task.wait(0.6)
        end
        if not t then return false, "no pude comprar " .. storeName .. " (respuesta del Dealer: " .. tostring(res) .. ")" end
    end
    if not Pair.store(t) then return false, "no pude guardar " .. storeName .. " en el almacén" end
    if (Pair.stored()[storeName] or 0) < 1 then return false, storeName .. " no quedó guardada" end
    return true, "conseguí " .. storeName
end

-- ───────── mesas de intercambio ─────────
-- FIX: antes solo aceptaba un Model llamado EXACTO "TradeTable" con hijos directos "P1"/"P2".
-- Ahora acepta cualquier Model cuyo nombre contenga "trade" y que tenga 2 asientos en sus
-- descendientes (prefiere los llamados P1/P2). Usa Pair.debugTables() para ver qué encuentra.
local function isSeat(s) return typeof(s) == "Instance" and (s:IsA("Seat") or s:IsA("VehicleSeat")) end
local function seatFree(s) return isSeat(s) and s.Occupant == nil end
local function occupantName(s)
    local h = isSeat(s) and s.Occupant
    return h and h.Parent and h.Parent.Name or nil
end

local function seatsOf(model)
    local p1, p2 = model:FindFirstChild("P1", true), model:FindFirstChild("P2", true)
    if isSeat(p1) and isSeat(p2) then return p1, p2 end
    -- P1/P2 pueden ser Models/Parts con el Seat adentro
    local function inner(x) if not x then return nil end if isSeat(x) then return x end
        for _, d in ipairs(x:GetDescendants()) do if isSeat(d) then return d end end end
    p1, p2 = inner(p1), inner(p2)
    if p1 and p2 and p1 ~= p2 then return p1, p2 end
    local seats = {}
    for _, d in ipairs(model:GetDescendants()) do if isSeat(d) then seats[#seats + 1] = d end end
    if #seats >= 2 then return seats[1], seats[2] end
end

local tableCache, tableCacheT = {}, -100
local function nameHit(n)
    n = tostring(n):lower()
    return n:find("trade", 1, true) or n:find("intercambio", 1, true) or n:find("exchange", 1, true)
end
local function inBoats(inst)
    local boats = workspace:FindFirstChild("Boats")
    return boats ~= nil and inst:IsDescendantOf(boats)
end

function Pair.tradeTables(force)
    if not force and os.clock() - tableCacheT < 5 then
        local alive = {}
        for _, t in ipairs(tableCache) do if t.p1.Parent and t.p2.Parent then alive[#alive + 1] = t end end
        if #alive > 0 then return alive end
    end
    local list, used = {}, {}
    local function add(container, p1, p2, how)
        if p1 and p2 and p1 ~= p2 and not used[p1] and not used[p2] then
            used[p1], used[p2] = true, true
            list[#list + 1] = {model = container, p1 = p1, p2 = p2, how = how}
        end
    end
    local desc = workspace:GetDescendants()
    -- 0) asientos guardados por recorder.lua (posiciones exactas de P1/P2 de la mesa)
    local saved = S.tradeSeats
    if type(saved) == "table" and saved[1] and saved[2] then
        local function nearSeat(t)
            local v = Vector3.new(t[1], t[2], t[3])
            local best, bd
            for _, d in ipairs(desc) do
                if isSeat(d) then
                    local dist = (d.Position - v).Magnitude
                    if dist < 6 and (not bd or dist < bd) then best, bd = d, dist end
                end
            end
            return best
        end
        local a, b2 = nearSeat(saved[1]), nearSeat(saved[2])
        if a and b2 then add(a.Parent, a, b2, "guardada") end
    end
    -- 1) cualquier Model/Folder/Part con "trade" en el nombre y 2 asientos adentro
    for _, d in ipairs(desc) do
        if (d:IsA("Model") or d:IsA("Folder") or d:IsA("BasePart")) and nameHit(d.Name) then
            local p1, p2 = seatsOf(d)
            add(d, p1, p2, "nombre")
        end
    end
    -- 2) asientos llamados P1 y P2 en el mismo padre
    if #list == 0 then
        for _, d in ipairs(desc) do
            if isSeat(d) and d.Name == "P1" and d.Parent and not inBoats(d) then
                local o = d.Parent:FindFirstChild("P2")
                if isSeat(o) then add(d.Parent, d, o, "P1/P2") end
            end
        end
    end
    -- 3) heurística: padres con exactamente 2 asientos (fuera de barcos)
    if #list == 0 then
        local by = {}
        for _, d in ipairs(desc) do
            if isSeat(d) and d.Parent and not inBoats(d) then
                by[d.Parent] = by[d.Parent] or {}
                table.insert(by[d.Parent], d)
            end
        end
        for par, seats in pairs(by) do
            if #seats == 2 then add(par, seats[1], seats[2], "2 asientos") end
        end
    end
    tableCache, tableCacheT = list, os.clock()
    return list
end

function Pair.tradeSeats()
    local seats = {}
    for _, t in ipairs(Pair.tradeTables()) do seats[#seats + 1] = t.p1 seats[#seats + 1] = t.p2 end
    return seats
end

-- para depurar desde la consola: _G.DS_PAIR.debugTables()
function Pair.debugTables()
    local list = Pair.tradeTables(true)
    print(("[Pareja] mesas encontradas: %d"):format(#list))
    for i, t in ipairs(list) do
        print(("  %d) %s | P1=%s (%s, Disabled=%s) | P2=%s (%s, Disabled=%s)"):format(i, t.model:GetFullName(),
            t.p1.Name, tostring(occupantName(t.p1) or "libre"), tostring(t.p1.Disabled),
            t.p2.Name, tostring(occupantName(t.p2) or "libre"), tostring(t.p2.Disabled)))
    end
    return list
end


-- lista TODOS los asientos del mapa (para ver cómo se llaman las mesas de intercambio)
function Pair.debugSeats()
    local n = 0
    print("[Pareja] asientos en workspace (fuera de barcos):")
    for _, d in ipairs(workspace:GetDescendants()) do
        if isSeat(d) and not inBoats(d) then
            n = n + 1
            if n <= 80 then
                print(("  %s | Disabled=%s | ocupa=%s | pos=%s"):format(d:GetFullName(), tostring(d.Disabled),
                    tostring(occupantName(d) or "libre"), tostring(d.Position)))
            end
        end
    end
    print(("[Pareja] total: %d"):format(n))
    return n
end

-- Prueba SOLO de los asientos (sin estilos, sin Dojo, sin frutas): la principal se sienta en P1,
-- el ayudante en P2, esperan unos segundos y se levantan. Corre desde el panel.
function Pair.testTrade()
    if Pair.role() ~= "main" then return false, "esta cuenta debe ser PRINCIPAL" end
    local helper = Pair.partner()
    if not helper then return false, "elige a la pareja" end
    if not Pair.sameServer(helper) then return false, helper .. " no está en este servidor" end
    if not Pair.online(helper) then return false, helper .. " no responde (¿Hub corriendo en esa cuenta y rol AYUDANTE?)" end
    local list = Pair.tradeTables(true)
    Pair.log(("mesas encontradas: %d"):format(#list))
    if #list == 0 then
        Pair.debugSeats()
        return false, "no encontré mesas: mira la consola (F9), salió la lista de asientos"
    end
    local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
    if not root then return false, "sin personaje" end
    -- la mesa libre más cercana
    Pair.unsit()
    local ok, seat = Pair.sitNear(root.Position, "P1")
    if not ok then return false, "no pude sentarme en P1 (mira la consola)" end
    Pair.log("principal sentada en " .. seat:GetFullName())
    root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") or root
    local ok2, msg2 = Pair.call("trade_sit", {
        pos = Pair.vec(root.Position), seat = Pair.vec(seat.Position), partner = plr.Name,
    }, 90)
    Pair.log("ayudante: " .. tostring(msg2))
    task.wait(4)
    pcall(Pair.call, "unsit", {}, 15)
    Pair.unsit()
    return ok2, ok2 and "los dos se sentaron bien" or tostring(msg2)
end

-- levantarse de cualquier asiento (si estás sentado, mover el root arrastra el asiento/soldadura)
function Pair.unsit()
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or not hum.SeatPart then return true end
    for _ = 1, 3 do
        pcall(function()
            local w = hum.SeatPart and hum.SeatPart:FindFirstChild("SeatWeld")
            if w then w:Destroy() end
            hum.Sit = false
            hum.Jump = true
        end)
        if waitFor(function() return hum.SeatPart == nil end, 1.5) then break end
    end
    task.wait(0.3)
    return hum.SeatPart == nil
end

-- sentarse en un asiento concreto (varios métodos, con reintentos)
function Pair.sitOn(seat)
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root and isSeat(seat)) then return false end
    if hum.SeatPart == seat then return true end
    Pair.unsit()
    local Core = _G.DS_CORE
    if Core then Core.unhover() end

    -- 1) volar hasta encima del asiento (así también carga la zona si hay streaming)
    if (root.Position - seat.Position).Magnitude > 10 and Core then
        Core.flyTo(seat.CFrame * CFrame.new(0, 3, 0), 180)
    end
    pcall(function() if seat.Disabled then seat.Disabled = false end end)
    for attempt = 1, 4 do
        if not seatFree(seat) then
            print("[Pareja] el asiento " .. seat:GetFullName() .. " lo ocupa " .. tostring(occupantName(seat)))
            return false
        end
        root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") or root
        root.AssemblyLinearVelocity = Vector3.zero
        hum.Sit = false
        -- 2) ponerse justo encima del asiento: el Seat sienta al tocarlo
        root.CFrame = seat.CFrame * CFrame.new(0, 1.5 + (attempt - 1) * 0.5, 0)
        -- 3) tocar el asiento a la fuerza (executor)
        if firetouchinterest then
            for _, part in ipairs({root, char:FindFirstChild("LowerTorso"), char:FindFirstChild("Torso")}) do
                if part then pcall(function()
                    firetouchinterest(part, seat, 0) task.wait() firetouchinterest(part, seat, 1)
                end) end
            end
        end
        -- 4) si la mesa usa ProximityPrompt / ClickDetector para sentarse
        for _, d in ipairs(seat:GetDescendants()) do
            if d:IsA("ProximityPrompt") and fireproximityprompt then
                pcall(fireproximityprompt, d)
            elseif d:IsA("ClickDetector") and fireclickdetector then
                pcall(fireclickdetector, d)
            end
        end
        -- 5) último recurso
        if attempt >= 3 then pcall(function() seat:Sit(hum) end) end
        if waitFor(function() return hum.SeatPart == seat end, 2) then
            print("[Pareja] sentado en " .. seat:GetFullName())
            return true
        end
        if hum.SeatPart and hum.SeatPart ~= seat then Pair.unsit() end
    end
    warn("[Pareja] no me pude sentar en " .. seat:GetFullName() .. " (Disabled=" .. tostring(seat.Disabled) .. ")")
    return false
end

-- se sienta en la mesa más cercana a "pos".
--   principal -> P1 de una mesa con P1 y P2 libres
--   ayudante  -> P2 de la mesa donde está sentada la principal (P1 ocupado por partnerName)
-- devuelve ok, seat
function Pair.sitNear(pos, which, partnerName)
    which = which or (Pair.role() == "helper" and "P2" or "P1")
    if not pos then
        local r = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        pos = r and r.Position
    end
    if not pos then return false end
    local ref = Pair.getTradePos() or pos
    -- vuela a la zona de mesas (si están lejos no están cargadas y no se ven) y pide que cargue
    local function ensureNear()
        local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        local Core = _G.DS_CORE
        if root and Core and (root.Position - ref).Magnitude > 25 then
            Pair.log(("volando a la zona de mesas (%d studs)"):format((root.Position - ref).Magnitude))
            Pair.unsit()
            Core.unhover()
            Core.flyTo(CFrame.new(ref + Vector3.new(0, 6, 0)), 180)
        end
        pcall(function() plr:RequestStreamAroundAsync(ref) end)
    end
    pcall(function() plr:RequestStreamAroundAsync(ref) end)

    local function pick()
        local best, bd
        for _, t in ipairs(Pair.tradeTables(true)) do
            local seat, other = t.p1, t.p2
            if which == "P2" then seat, other = t.p2, t.p1 end
            local ok
            if which == "P1" then
                ok = seatFree(seat) and seatFree(other)
            else
                local occ = occupantName(other)
                ok = (occ ~= nil and (not partnerName or occ == partnerName) and seatFree(seat))
                -- la principal pudo quedar en P2 por error: entonces me siento en P1
                if not ok and partnerName and occupantName(seat) == partnerName and seatFree(other) then
                    seat, ok = other, true
                end
            end
            if ok then
                local d = (seat.Position - ref).Magnitude
                if not bd or d < bd then best, bd = seat, d end
            end
        end
        return best
    end

    local best = pick()
    if not best then
        for _ = 1, 3 do
            ensureNear()
            task.wait(1.5)
            best = pick()
            if best then break end
        end
    end
    if not best then
        warn(("[Pareja] no encontré asiento %s libre cerca (mesas vistas: %d). Párate junto a una mesa y pulsa GUARDAR MESA AQUÍ en el panel (o _G.DS_PAIR.debugSeats())")
            :format(which, #Pair.tradeTables(true)))
        return false
    end
    return Pair.sitOn(best), best
end

function Pair.destroy()
    alive = false
    spyOn = false
    _G.DS_PAIR = nil
end

_G.DS_PAIR = Pair
print("[Pareja] listo (modo " .. S.mode .. ")" .. (Pair.fsOk and "" or " (SIN writefile ni request: el modo pareja no funcionará)"))
