--[[ Pathwatch Quester - Logica.lua
     ¿Puedo coger esta misión? Las mismas reglas que el servidor (AzerothCore): raza, clase, nivel, oficio, misiones
     previas, grupos exclusivos y pistas. Y el emparejado de los objetivos del diario con la base de datos.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D = ns.P, ns.D
local L = {}
ns.L = L

local RAZA = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Tauren = 6, Gnome = 7, Troll = 8, BloodElf = 10, Draenei = 11 }
local CLASE = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, DEATHKNIGHT = 6, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
local band = bit.band

function L:Jugador()
	local _, raza = UnitRace("player")
	local _, clase = UnitClass("player")
	self.razaMask = 2 ^ ((RAZA[raza] or 1) - 1)
	self.claseMask = 2 ^ ((CLASE[clase] or 1) - 1)
	self.faccion = UnitFactionGroup("player") == "Horde" and "H" or "A"
	self.nivel = UnitLevel("player")
	self.oficios = {}
	if GetNumSkillLines then
		for i = 1, GetNumSkillLines() do
			local nombre, cab, _, rango = GetSkillLineInfo(i)
			if not cab and nombre then self.oficios[D.Normal(nombre)] = rango end
		end
	end
end

function L.Verde()
	if GetQuestGreenRange then return GetQuestGreenRange() end
	local n = UnitLevel("player")
	if n <= 5 then return 5 elseif n <= 39 then return math.floor(n / 10) + 5 elseif n <= 59 then return math.floor(n / 5) + 1 end
	return 9
end
function L.NivelReal(q) return (q.nivel == -1 or q.nivel == 0) and UnitLevel("player") or q.nivel end
function L.Gris(q) return UnitLevel("player") - L.NivelReal(q) > L.Verde() end

--- Para cosas como «¿le sirve a mi facción?»: "" = enemigo para los dos
function L.Amigo(ent)
	if not ent or ent.t == "o" or ent.t == "i" then return true end
	local f = ent.fac or ""
	return f:upper():find(L.faccion or "A", 1, true) ~= nil
end

local E
--- estado, motivo. estado: hecha | activa | disponible | gris | bajo | no | evento | oculta
function L:Estado(id)
	E = E or ns.E
	local q = D.Mision(id)
	if not q then return "no", "No está en la base de datos" end
	if E.log[id] then return "activa" end
	if E:Hecha(id) then return "hecha" end
	if P.db.ocultas[id] then return "oculta", "La ocultaste tú" end
	if q.razas ~= 0 and band(q.razas, self.razaMask) == 0 then return "no", "No es para tu raza" end
	if q.clases ~= 0 and band(q.clases, self.claseMask) == 0 then return "no", "No es para tu clase" end
	if q.max > 0 and self.nivel > q.max then return "no", ("Solo hasta el nivel %d"):format(q.max) end
	if q.oficio and D.Oficio(q.oficio) then
		local r = self.oficios[D.Normal(D.Oficio(q.oficio))]
		if not r then return "no", "Requiere " .. D.Oficio(q.oficio) end
		if q.oficioPts and r < q.oficioPts then return "no", ("Requiere %s (%d)"):format(D.Oficio(q.oficio), q.oficioPts) end
	end
	-- misiones previas: basta una (como el servidor), salvo grupos de «todas»
	if #q.pre > 0 or #q.preAct > 0 then
		local ok = false
		for _, p in ipairs(q.pre) do
			if E:Hecha(p) then
				local pq = D.Mision(p)
				if pq and pq.grupo < 0 then
					ok = true
					for _, o in ipairs(D.Indices().grupo[pq.grupo] or {}) do if not E:Hecha(o) then ok = false end end
				else ok = true end
			end
			if ok then break end
		end
		if not ok then for _, p in ipairs(q.preAct) do if E.log[p] then ok = true; break end end end
		if not ok then
			local p = q.pre[1] or q.preAct[1]
			local pq = p and D.Mision(p)
			return "no", "Antes: " .. (pq and pq.nombre or ("misión " .. tostring(p))), p
		end
	end
	-- grupo exclusivo: solo una de ellas
	if q.grupo > 0 then
		for _, o in ipairs(D.Indices().grupo[q.grupo] or {}) do
			if o ~= id and (E:Hecha(o) or E.log[o]) then
				local oq = D.Mision(o)
				return "no", "Ya hiciste otra del grupo: " .. (oq and oq.nombre or o)
			end
		end
	end
	-- pistas
	if q.pista ~= 0 and (E:Hecha(q.pista) or E.log[q.pista]) then return "no", "Ya llegaste a la misión a la que lleva" end
	for _, b in ipairs(D.Indices().pistas[id] or {}) do if E.log[b] then return "no", "Tienes la misión que te lleva hasta aquí" end end
	if q.evento and not P.db.mapa.eventos then return "evento", "Solo durante un evento del mundo" end
	if self.nivel < q.min then return "bajo", ("Desde el nivel %d"):format(q.min) end
	if L.Gris(q) then return "gris", "Ya no da mucha experiencia" end
	return "disponible"
end

-------------------------------------------------------------------------------
-- Objetivos del diario <-> base de datos
-------------------------------------------------------------------------------
local TIPO = { m = "monster", o = "object", i = "item", e = "event" }
local function NombresDe(o)
	local t = {}
	if o.t == "m" then for _, id in ipairs(o.ids) do local n = D.PNJ(id); if n then t[#t + 1] = D.Normal(n.nombre) end end
	elseif o.t == "o" then local n = D.Objeto(o.id); if n then t[1] = D.Normal(n.nombre) end
	elseif o.t == "i" then local n = D.Item(o.id); if n then t[1] = D.Normal(n.nombre) end end
	return t
end
function L:Emparejar(lq)
	local q = D.Mision(lq.id)
	lq.bd = q
	if not q then return end
	local porTipo = {}
	for _, o in ipairs(q.obj) do
		local t = TIPO[o.t]
		porTipo[t] = porTipo[t] or {}
		tinsert(porTipo[t], o)
	end
	local usados, cuenta = {}, {}
	for _, lo in ipairs(lq.obj) do
		local lista = porTipo[lo.tipo] or (lo.tipo == "object" and porTipo.monster) or (lo.tipo == "monster" and porTipo.object)
		local ref
		if lista then
			local nom = D.Normal(lo.nombre)
			for _, o in ipairs(lista) do
				if not usados[o] then
					for _, n in ipairs(NombresDe(o)) do if n ~= "" and nom:find(n, 1, true) then ref = o; break end end
				end
				if ref then break end
			end
			if not ref then
				for _, o in ipairs(lista) do if not usados[o] then ref = o; break end end
			end
		end
		if ref then usados[ref] = true end
		lo.ref = ref
	end
end

P.Escuchar("entrar", function() L:Jugador() end)
P.Escuchar("estado", function(que) if que == "nivel" then L:Jugador() end end)
P.On("SKILL_LINES_CHANGED", function() if P.listo then L:Jugador() end end)
