-- Dragonstorm | recorder: graba lo que pasa cuando haces el trade A MANO
-- Corre en cualquiera de las dos cuentas (mejor en las dos). Qué hace:
--   · Cuando te sientas en una mesa de intercambio: guarda la zona y los asientos (pareja.lua los usa
--     después para volar y sentarse solo), y registra mesa, asientos, quién está al lado y distancias.
--   · Registra remotos del juego (trade, CommF_, etc.) mientras estás sentado, frutas que entran/salen
--     del almacén y la mochila, y ventanas/botones con "trade" en el nombre.
--   · Vigila TODOS los contadores tipo "0/5" de la interfaz (y la quest del Dojo): cuando cambian
--     (0/5 -> 1/5) escribe un RESUMEN con todo lo que pasó justo antes.
-- Salida: consola (F9) y archivo DragonstormPair/rec_<cuenta>.txt. _G.DS_REC.dump() copia todo al portapapeles.
-- Para parar: _G.DS_REC.stop()

if _G.DS_REC and _G.DS_REC.stop then pcall(_G.DS_REC.stop) end

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local plr     = Players.LocalPlayer

local REC = {running = false}
local conns, buf, events = {}, {}, {}
local DIR  = "DragonstormPair"
local hasFs = type(writefile) == "function" and type(isfile) == "function" and type(makefolder) == "function"
local FILE = DIR .. "/rec_" .. plr.Name .. ".txt"
if hasFs then pcall(function() if not (isfolder and isfolder(DIR)) then makefolder(DIR) end end) end

local function f3(v) return ("%.1f, %.1f, %.1f"):format(v.X, v.Y, v.Z) end

local function ser(v, depth)
    depth = depth or 0
    local ty = typeof(v)
    if ty == "Instance" then return "<" .. v.ClassName .. ":" .. v:GetFullName() .. ">" end
    if ty == "string" then return string.format("%q", v) end
    if ty == "Vector3" then return "V3(" .. f3(v) .. ")" end
    if ty == "table" then
        if depth > 3 then return "{...}" end
        local parts = {}
        for k, val in pairs(v) do parts[#parts + 1] = "[" .. ser(k, depth + 1) .. "]=" .. ser(val, depth + 1) end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    return tostring(v)
end

local function log(kind, msg, noEvent)
    local line = os.date("%H:%M:%S") .. " [" .. kind .. "] " .. msg
    print("[Rec] " .. line)
    buf[#buf + 1] = line
    if not noEvent then
        events[#events + 1] = line
        if #events > 40 then table.remove(events, 1) end
    end
    if hasFs then
        pcall(function()
            if appendfile and isfile(FILE) then appendfile(FILE, line .. "\n")
            else writefile(FILE, ((isfile(FILE) and readfile(FILE)) or "") .. line .. "\n") end
        end)
    end
end

local function myRoot() return plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") end
local function myHum() return plr.Character and plr.Character:FindFirstChildOfClass("Humanoid") end
local function isSeat(s) return typeof(s) == "Instance" and (s:IsA("Seat") or s:IsA("VehicleSeat")) end
local function occName(s)
    local h = isSeat(s) and s.Occupant
    return h and h.Parent and h.Parent.Name or "libre"
end

-- ───────── resumen: qué pasó antes de un cambio ─────────
function REC.snapshot(reason)
    log("RESUMEN", "══════ " .. tostring(reason) .. " ══════", true)
    local r = myRoot()
    local hum = myHum()
    log("RESUMEN", "yo: " .. plr.Name .. " pos=" .. (r and f3(r.Position) or "?")
        .. " sentado=" .. ((hum and hum.SeatPart) and hum.SeatPart:GetFullName() or "no"), true)
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= plr and p.Character and p.Character:FindFirstChild("HumanoidRootPart") and r then
            local d = (p.Character.HumanoidRootPart.Position - r.Position).Magnitude
            if d < 60 then
                log("RESUMEN", ("cerca: %s a %.1f studs"):format(p.Name, d), true)
            end
        end
    end
    if REC.lastTable then log("RESUMEN", "mesa guardada: " .. REC.lastTable, true) end
    log("RESUMEN", "últimos eventos (de más viejo a más nuevo):", true)
    for _, e in ipairs(events) do log("RESUMEN", "   " .. e, true) end
    log("RESUMEN", "═══════════════════════════════════", true)
    REC.lastTrade = {t = os.time(), reason = reason, events = {table.unpack(events)}}
end

function REC.dump()
    local txt = table.concat(buf, "\n")
    if setclipboard then setclipboard(txt) print("[Rec] copiado al portapapeles (" .. #buf .. " líneas)")
    else print(txt) end
end

-- ───────── asientos / mesa ─────────
local lastSeat = nil
local seatedAt = 0

local function otherSeat(seat)
    local par = seat.Parent
    if not par then return nil end
    for _, d in ipairs(par:GetChildren()) do
        if isSeat(d) and d ~= seat then return d end
    end
    if par.Parent then
        for _, d in ipairs(par.Parent:GetDescendants()) do
            if isSeat(d) and d ~= seat then return d end
        end
    end
end

local function onSeated(seat)
    seatedAt = os.clock()
    local other = otherSeat(seat)
    log("SENTADO", ("%s | Name=%s | Disabled=%s | pos=%s | padre=%s (%s)"):format(
        seat:GetFullName(), seat.Name, tostring(seat.Disabled), f3(seat.Position),
        seat.Parent and seat.Parent.Name or "?", seat.Parent and seat.Parent.ClassName or "?"))
    if other then
        log("SENTADO", ("otro asiento: %s | pos=%s | ocupado por=%s | distancia=%.1f"):format(
            other:GetFullName(), f3(other.Position), occName(other), (other.Position - seat.Position).Magnitude))
    else
        log("SENTADO", "no encontré el otro asiento de esta mesa")
    end

    -- guardar zona y asientos para que pareja.lua vuele y se siente sola
    local s1, s2 = seat, other
    if seat.Name == "P2" then s1, s2 = other, seat end
    local seatsList = {}
    if s1 then seatsList[#seatsList + 1] = {s1.Position.X, s1.Position.Y, s1.Position.Z} end
    if s2 then seatsList[#seatsList + 1] = {s2.Position.X, s2.Position.Y, s2.Position.Z} end
    local mid = other and (seat.Position + other.Position) / 2 or seat.Position
    REC.lastTable = seat:GetFullName() .. " (zona " .. f3(mid) .. ")"
    local P = _G.DS_PAIR
    if P and P.configure then
        P.configure({tradePos = {mid.X, mid.Y, mid.Z}, tradeSeats = (#seatsList == 2) and seatsList or nil})
        log("GUARDADO", "zona de mesas y asientos guardados en la configuración de esta cuenta (pareja.lua)")
    else
        log("GUARDADO", "pareja.lua no está cargada: solo quedó en el archivo (zona " .. f3(mid) .. ")")
    end
end

task.spawn(function()
    while REC.running do
        local hum = myHum()
        local seat = hum and hum.SeatPart
        if seat ~= lastSeat then
            if lastSeat and not seat then
                log("DE PIE", ("me levanté (estuve %.0f s sentado en %s)"):format(os.clock() - seatedAt, lastSeat.Name))
            end
            lastSeat = seat
            if seat and isSeat(seat) and not seat:IsA("VehicleSeat") then onSeated(seat) end
        end
        -- compañero sentado al lado
        if seat and os.clock() - seatedAt > 0 then
            local other = otherSeat(seat)
            local who = other and occName(other) or "?"
            if REC.lastNeighbor ~= who then
                REC.lastNeighbor = who
                log("MESA", "en el otro asiento ahora: " .. who)
            end
        end
        task.wait(0.5)
    end
end)

-- ───────── frutas (almacén + mochila) ─────────
local function fruitsNow()
    local out = {}
    local ok, inv = pcall(function()
        return RS:WaitForChild("Remotes"):WaitForChild("CommF_"):InvokeServer("getInventoryFruits")
    end)
    if ok and type(inv) == "table" then
        for _, it in pairs(inv) do
            if type(it) == "table" and it.Name then
                out["almacén:" .. it.Name] = (out["almacén:" .. it.Name] or 0) + (tonumber(it.Count or it.Amount or it.Quantity) or 1)
            end
        end
    end
    for _, c in ipairs({plr.Character, plr:FindFirstChild("Backpack")}) do
        for _, t in ipairs(c and c:GetChildren() or {}) do
            if t:IsA("Tool") and t.Name:find("Fruit") then out["mochila:" .. t.Name] = 1 end
        end
    end
    return out
end

task.spawn(function()
    local last = fruitsNow()
    local names = {}
    for k in pairs(last) do names[#names + 1] = k end
    log("FRUTAS", "al empezar: " .. (#names > 0 and table.concat(names, ", ") or "ninguna"), true)
    while REC.running do
        task.wait(3)
        local now = fruitsNow()
        for k, v in pairs(now) do
            if last[k] ~= v then log("FRUTAS", ("+ %s (%s -> %s)"):format(k, tostring(last[k] or 0), tostring(v))) end
        end
        for k, v in pairs(last) do
            if now[k] == nil then log("FRUTAS", ("- %s (salió)"):format(k)) end
        end
        last = now
    end
end)

-- ───────── remotos (salientes) ─────────
local NOISY_COMMF = {Buso = true, getInventory = true, getInventoryFruits = true, SetTeam = true}
local NOISY_NAME  = {"hit", "attack", "ping", "camera", "mouse", "walk", "sound", "idle", "stat"}

_G.DS_REC_SPY = function(self, m, args)
    if not REC.running or typeof(self) ~= "Instance" then return end
    local n = self.Name
    local low = n:lower()
    local first = args[1]
    local isTrade = low:find("trade", 1, true) or (type(first) == "string" and first:lower():find("trade", 1, true))
    local seated = lastSeat ~= nil
    local interesting = isTrade
    if not interesting and n == "CommF_" then
        interesting = not (type(first) == "string" and NOISY_COMMF[first])
    elseif not interesting and seated then
        interesting = true
        for _, w in ipairs(NOISY_NAME) do if low:find(w, 1, true) then interesting = false break end end
    end
    if interesting and type(first) == "table" and first.Command == "RequestQuest" then interesting = false end
    if interesting then
        log("REMOTO", self:GetFullName() .. ":" .. m .. "(" .. ser(args) .. ")")
    end
end

if not _G.DS_REC_HOOKED and hookmetamethod and getnamecallmethod then
    _G.DS_REC_HOOKED = true
    local wrap = newcclosure or function(f) return f end
    local orig
    orig = hookmetamethod(game, "__namecall", wrap(function(self, ...)
        local m = getnamecallmethod()
        if m == "FireServer" or m == "InvokeServer" then
            local f = _G.DS_REC_SPY
            if f then
                local args = {...}
                task.spawn(f, self, m, args)
            end
        end
        return orig(self, ...)
    end))
elseif not hookmetamethod then
    log("AVISO", "tu executor no tiene hookmetamethod: no se grabarán los remotos (el resto sí)", true)
end

-- ───────── remotos entrantes con "trade" en el nombre ─────────
local hooked = setmetatable({}, {__mode = "k"})
local function hookIncoming(d)
    if hooked[d] or not d:IsA("RemoteEvent") or not d.Name:lower():find("trade", 1, true) then return end
    hooked[d] = true
    conns[#conns + 1] = d.OnClientEvent:Connect(function(...)
        if REC.running then log("RECIBIDO", d:GetFullName() .. " (" .. ser({...}) .. ")") end
    end)
end
for _, d in ipairs(RS:GetDescendants()) do pcall(hookIncoming, d) end
conns[#conns + 1] = RS.DescendantAdded:Connect(function(d) pcall(hookIncoming, d) end)

-- ───────── interfaz: ventanas "trade" y contadores n/m ─────────
local function counterOf(text)
    local a, b = tostring(text):match("(%d+)%s*/%s*(%d+)")
    a, b = tonumber(a), tonumber(b)
    if a and b and b >= 1 and b <= 30 then return a, b end
end

local watched = setmetatable({}, {__mode = "k"})
local lastCounter = setmetatable({}, {__mode = "k"})
local lastLog = setmetatable({}, {__mode = "k"})

local function watchLabel(l)
    if watched[l] then return end
    watched[l] = true
    local a0, b0 = counterOf(l.Text)
    if a0 then lastCounter[l] = a0 .. "/" .. b0 end
    conns[#conns + 1] = l:GetPropertyChangedSignal("Text"):Connect(function()
        if not REC.running then return end
        local a, b = counterOf(l.Text)
        local old = lastCounter[l]
        if a then
            local nw = a .. "/" .. b
            lastCounter[l] = nw
            if old and old ~= nw and os.clock() - (lastLog[l] or -10) > 0.5 then
                lastLog[l] = os.clock()
                log("CONTADOR", ("%s: %s -> %s   (texto: %q)"):format(l:GetFullName(), old, nw, l.Text))
                REC.snapshot("CONTADOR " .. old .. " -> " .. nw)
            end
        else
            lastCounter[l] = nil
        end
    end)
end

local pg = plr:WaitForChild("PlayerGui")
local function watchTree(root)
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then pcall(watchLabel, d) end
    end
end
watchTree(pg)
conns[#conns + 1] = pg.DescendantAdded:Connect(function(d)
    if not REC.running then return end
    if d:IsA("TextLabel") or d:IsA("TextButton") then pcall(watchLabel, d) end
    if d.Name:lower():find("trade", 1, true) and (d:IsA("Frame") or d:IsA("ScreenGui")) then
        log("UI", "apareció " .. d:GetFullName() .. " (" .. d.ClassName .. ")")
        if d:IsA("GuiObject") then
            conns[#conns + 1] = d:GetPropertyChangedSignal("Visible"):Connect(function()
                if REC.running then log("UI", d:GetFullName() .. " Visible=" .. tostring(d.Visible)) end
            end)
        end
    end
end)

-- ───────── quest del Dojo (solo responde cerca del trainer) ─────────
task.spawn(function()
    local lastQ
    while REC.running do
        local C = _G.DS_CORE
        if C and C.dojo then
            local res = C.dojo("RequestQuest")
            local q = type(res) == "table" and res.Quest or nil
            if q then
                local key = tostring(q.BeltName) .. ":" .. tostring(q.Progress) .. "/" .. tostring(q.Goal)
                if key ~= lastQ then
                    log("DOJO", ("quest %s progreso %s/%s | respuesta: %s"):format(
                        tostring(q.BeltName), tostring(q.Progress), tostring(q.Goal), ser(res)))
                    if lastQ then REC.snapshot("QUEST DEL DOJO " .. lastQ .. " -> " .. key) end
                    lastQ = key
                end
            end
        end
        task.wait(8)
    end
end)

-- ───────── control ─────────
function REC.start()
    log("INICIO", "grabando como " .. plr.Name .. ". Siéntate en la mesa y haz el trade a mano. Archivo: " .. (hasFs and FILE or "(sin writefile)"), true)
end

function REC.stop()
    REC.running = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    conns = {}
    log("FIN", "grabación detenida (" .. #buf .. " líneas)", true)
end

REC.running = true
_G.DS_REC = REC
REC.start()
