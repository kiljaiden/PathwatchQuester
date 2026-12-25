--[[ Pathwatch Quester - Aprender.lua
     Aprende jugando lo que la base de datos no sabe (misiones propias del servidor, como «Viajeros del tiempo» de
     UltimoWoW): al hablar con un PNJ apunta qué misiones da y recibe y dónde está. Se guarda para toda la cuenta,
     así que lo que descubre un personaje lo ven todos en el mapa.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D = ns.P, ns.D
local A = { pendientes = {} }
ns.A = A

local function Quien()
	local guid = UnitGUID("npc")
	if not guid then return end
	local tipo = tonumber(guid:sub(5, 5), 16)
	if not tipo then return end
	tipo = tipo % 8
	local id = tonumber(guid:sub(7, 12), 16)
	if tipo == 3 or tipo == 5 then return "n", id elseif tipo == 1 then return "o", id end
end

--- apunta dónde está el PNJ (si la base de datos no lo tiene en esta zona)
local function Apuntar(t, id)
	local Pos = ns.Pos
	Pos:Actualizar()
	if not Pos.ok then return false end
	local ent = D.Ent(t, id)
	if ent and not ent.aprendido and ent.puntos and ent.puntos[Pos.clave] and #ent.puntos[Pos.clave] > 0 then return false end
	local a = P.db.aprendido
	local reg = a[t][id] or {}
	a[t][id] = reg
	reg.nombre = UnitName("npc") or reg.nombre
	reg.pts = reg.pts or {}
	for _, p in ipairs(reg.pts) do
		if p[1] == Pos.clave and math.abs(p[2] - Pos.zx) < 0.01 and math.abs(p[3] - Pos.zy) < 0.01 then return false end
	end
	if #reg.pts >= 5 then tremove(reg.pts, 1) end
	tinsert(reg.pts, { Pos.clave, math.floor(Pos.zx * 1000) / 1000, math.floor(Pos.zy * 1000) / 1000 })
	return true
end

--- rol = "inicio" | "fin"
local function Relacion(qid, rol, t, id)
	local q = D.Mision(qid)
	if q then for _, e in ipairs(q[rol]) do if e.t == t and e.id == id then return false end end end
	local a = P.db.aprendido
	local aq = a.q[qid] or {}
	a.q[qid] = aq
	aq[rol] = aq[rol] or {}
	if aq[rol][t .. id] then return false end
	aq[rol][t .. id] = true
	return true
end

local function Hecho(nuevo, t, id)
	if not nuevo then return end
	Apuntar(t, id)
	P.Pedir("aprendido", 0.5, function()
		D.Olvidar()
		ns.E:Cambio("aprendido")
	end)
end

local function DeLog(titulo)
	for qid, lq in pairs(ns.E.log) do if lq.nombre == titulo then return qid end end
end

--- misiones que ofrece: si el título es de una sola misión conocida, ya está; si no, se espera a que la aceptes
local function Ofrece(titulo, nivel, t, id)
	if not titulo or titulo == "" then return end
	local ids = D.PorTitulo(titulo)
	if #ids == 1 then Hecho(Relacion(ids[1], "inicio", t, id), t, id)
	else A.pendientes[titulo] = { t = t, id = id, nivel = nivel, cuando = GetTime() } end
end
local function Recibe(titulo, t, id)
	local qid = titulo and DeLog(titulo)
	if qid then Hecho(Relacion(qid, "fin", t, id), t, id) end
end

local function Mirar()
	if not P.listo or P.db.aprender == false then return end
	local t, id = Quien()
	if not t then return end
	-- un PNJ que no está en la base de datos siempre se apunta
	if not D.Ent(t, id) or (D.Ent(t, id) and D.Ent(t, id).aprendido) then Hecho(true, t, id) end
	return t, id
end

P.On("GOSSIP_SHOW", function()
	local t, id = Mirar()
	if not t then return end
	local disp = { GetGossipAvailableQuests() }
	for i = 1, #disp, 5 do Ofrece(disp[i], disp[i + 1], t, id) end
	local act = { GetGossipActiveQuests() }
	for i = 1, #act, 4 do Recibe(act[i], t, id) end
end)
P.On("QUEST_GREETING", function()
	local t, id = Mirar()
	if not t then return end
	for i = 1, GetNumAvailableQuests() do Ofrece(GetAvailableTitle(i), nil, t, id) end
	for i = 1, GetNumActiveQuests() do Recibe(GetActiveTitle(i), t, id) end
end)
P.On("QUEST_DETAIL", function()
	local t, id = Mirar()
	if t then Ofrece(GetTitleText(), nil, t, id) end
end)
for _, ev in ipairs({ "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
	P.On(ev, function()
		local t, id = Mirar()
		if t then Recibe(GetTitleText(), t, id) end
	end)
end

-- al aceptar una misión que estaba pendiente: ya sabemos su número
P.Escuchar("log", function(cambios)
	for _, c in ipairs(cambios or {}) do
		if c.tipo == "acepta" then
			local lq = ns.E.log[c.id]
			local pend = lq and A.pendientes[lq.nombre]
			if pend and GetTime() - pend.cuando < 600 then
				A.pendientes[lq.nombre] = nil
				local nuevo = Relacion(c.id, "inicio", pend.t, pend.id)
				if not PathwatchQuesterDatos.Q[c.id] then
					local aq = P.db.aprendido.q[c.id]
					aq.nombre, aq.nivel = lq.nombre, lq.nivel
				end
				if nuevo then P.Pedir("aprendido", 0.5, function() D.Olvidar(); ns.E:Cambio("aprendido") end) end
			end
		end
	end
end)

function A:Resumen()
	local a = P.db.aprendido
	local nq, nn, no = 0, 0, 0
	for _ in pairs(a.q) do nq = nq + 1 end
	for _ in pairs(a.n) do nn = nn + 1 end
	for _ in pairs(a.o) do no = no + 1 end
	return nq, nn, no
end
