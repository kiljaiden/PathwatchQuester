--[[ Pathwatch Quester - Estado.lua
     Lo que sabe del personaje: misiones del diario con su progreso, misiones hechas (las que dice el servidor, las que
     se entregan mientras juegas y las diarias de hoy), abandonos y el registro del viaje.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D = ns.P, ns.D
local E = { log = {}, abandonando = nil, abandonadas = {} }
ns.E = E

local function Parse(txt)
	local nom, a, b = (txt or ""):gsub("\239\188\154", ":"):match("^(.-):%s*(%d+)%s*/%s*(%d+)%s*$")
	return nom, tonumber(a), tonumber(b)
end

-------------------------------------------------------------------------------
-- Hechas
-------------------------------------------------------------------------------
local function ResetDiario() return time() + (GetQuestResetTime and GetQuestResetTime() or 0) - 86400 end
function E:Hecha(id)
	local q = D.Mision(id)
	if q and (q.diaria or q.repetible or q.semanal) then
		local t = P.pj.diarias[id]
		if q.diaria then return t and t > ResetDiario() or false end
		if q.semanal then return t and t > time() - 7 * 86400 or false end
		return false
	end
	return P.pj.completas[id] or P.pj.marcadas[id] or false
end
function E:Activa(id) return self.log[id] end

function E:Pedir()
	P.Pedir("escaneo", 0.25, function() E:Escanear() end)
end
function E:Cambio(que, id)
	P.Avisar("estado", que, id)
end

local function Viaje(tipo, id)
	local v = P.pj.viaje
	v[#v + 1] = { t = time(), tipo = tipo, q = id, nivel = UnitLevel("player"), zona = GetRealZoneText() }
	while #v > 3000 do tremove(v, 1) end
end
E.Viaje = Viaje

-------------------------------------------------------------------------------
-- Diario
-------------------------------------------------------------------------------
local ultimoExpand = 0
function E:Escanear()
	local n, numQuests = GetNumQuestLogEntries()
	local nuevo, cab, vistas = {}, nil, 0
	for i = 1, n do
		local title, level, tag, group, isHeader, isCollapsed, isComplete, isDaily, qid = GetQuestLogTitle(i)
		if isHeader then
			cab = title
		elseif qid and qid > 0 then
			vistas = vistas + 1
			local q = { id = qid, indice = i, nombre = title, nivel = level, tag = tag, grupo = group, completa = isComplete, diaria = isDaily, cabecera = cab, obj = {} }
			local nb = GetNumQuestLeaderBoards(i) or 0
			for k = 1, nb do
				local txt, tipo, hecho = GetQuestLogLeaderBoard(k, i)
				local nom, a, b = Parse(txt)
				q.obj[k] = { texto = txt or "", tipo = tipo, hecho = hecho and true or false, n = a or (hecho and 1 or 0), max = b or 1, nombre = nom or txt or "" }
			end
			q.listo = isComplete == 1 or (nb == 0 and isComplete ~= -1)
			q.fallida = isComplete == -1
			nuevo[qid] = q
		end
	end
	-- con cabeceras plegadas el juego no enseña sus misiones: se despliegan (como mucho una vez cada 10 s)
	if numQuests and vistas < numQuests and GetTime() - ultimoExpand > 10 then
		ultimoExpand = GetTime()
		ExpandQuestHeader(0)
		self:Pedir()
		return
	end
	local viejo = self.log
	local cambios = {}
	-- la primera foto del diario solo vale cuando ya ha llegado (al entrar puede venir vacío un momento)
	if not self.base and vistas == 0 and GetTime() - (P.tLogin or 0) < 10 then
		self.log = nuevo
		P.Pedir("escaneo", 2, function() E:Escanear() end)
		return
	end
	if self.base then
		-- nuevas
		for id, q in pairs(nuevo) do
			local v = viejo[id]
			if not v then
				Viaje("acepta", id)
				cambios[#cambios + 1] = { tipo = "acepta", id = id }
			else
				for k, o in ipairs(q.obj) do
					local vo = v.obj[k]
					if vo and (o.n > vo.n or (o.hecho and not vo.hecho)) then
						cambios[#cambios + 1] = { tipo = "progreso", id = id, k = k, obj = o }
					end
				end
				if q.listo and not v.listo then cambios[#cambios + 1] = { tipo = "lista", id = id } end
			end
		end
		-- se fueron (si el diario no se ha vaciado de golpe, que pasa en las pantallas de carga)
		local cuantas, viejas = 0, 0
		for _ in pairs(nuevo) do cuantas = cuantas + 1 end
		for _ in pairs(viejo) do viejas = viejas + 1 end
		if not (cuantas == 0 and viejas > 2) then
			for id in pairs(viejo) do
				if not nuevo[id] then
					local ab = self.abandonadas[id]
					if ab and GetTime() - ab < 30 then
						Viaje("abandona", id)
						cambios[#cambios + 1] = { tipo = "abandona", id = id }
					else
						P.pj.completas[id] = true
						local q = D.Mision(id)
						if q and (q.diaria or q.semanal or q.repetible) then P.pj.diarias[id] = time() end
						Viaje("entrega", id)
						cambios[#cambios + 1] = { tipo = "entrega", id = id }
						P.Pedir("consulta", 4, function() E:Consultar() end)
					end
					self.abandonadas[id] = nil
				end
			end
		end
	end
	self.log = nuevo
	self.base = true
	for _, q in pairs(nuevo) do ns.L:Emparejar(q) end
	P.Avisar("log", cambios)
end

function E:Lista(t)
	local l = {}
	for id, q in pairs(t or self.log) do l[#l + 1] = q end
	table.sort(l, function(a, b) return a.indice < b.indice end)
	return l
end

-------------------------------------------------------------------------------
-- Misiones hechas según el servidor
-------------------------------------------------------------------------------
function E:Consultar()
	if QueryQuestsCompleted then QueryQuestsCompleted() end
end
P.On("QUEST_QUERY_COMPLETE", function()
	local t = {}
	GetQuestsCompleted(t)
	local n = 0
	for id in pairs(t) do n = n + 1 end
	if n > 0 then
		P.pj.completas = t
		E.servidor = n
		E:Cambio("completas")
	end
end)

-- abandonar: se mira qué misión estaba elegida al pedir abandonarla
hooksecurefunc("SetAbandonQuest", function()
	local i = GetQuestLogSelection()
	E.abandonando = i and i > 0 and select(9, GetQuestLogTitle(i)) or nil
end)
hooksecurefunc("AbandonQuest", function()
	if E.abandonando then E.abandonadas[E.abandonando] = GetTime() end
	E.abandonando = nil
end)

P.On("QUEST_LOG_UPDATE", function() if P.listo then E:Pedir() end end)
P.On("UNIT_QUEST_LOG_CHANGED", function(u) if u == "player" and P.listo then E:Pedir() end end)
P.On("PLAYER_LEVEL_UP", function(nivel)
	Viaje("nivel", tonumber(nivel))
	P.After(0.5, function() E:Cambio("nivel") end)
end)
P.Escuchar("entrar", function()
	E:Escanear()
	P.After(3, function() E:Consultar() end)
end)
