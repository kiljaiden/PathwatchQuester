--[[ Pathwatch Quester - Marcas.lua
     Calcula los puntos del mapa: quién da misiones que puedes coger, dónde están tus objetivos y dónde entregar.
     Las disponibles se recalculan solo cuando cambia algo grande (nivel, entregas, aceptar); los objetivos, con cada
     avance del diario. Los puntos van agrupados: un punto por sitio y PNJ, con todas sus misiones dentro.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D, L = ns.P, ns.D, ns.L
local K = { disp = {}, act = {}, porMision = {}, version = 0 }
ns.K = K

-- tipos de entrada de un punto (orden = prioridad del icono)
K.ICONO = {
	entregar = "Entregar", diaria_e = "EntregarDiaria", evento_e = "EntregarEvento", jcj_e = "EntregarJcJ",
	disponible = "Disponible", diaria = "Diaria", evento = "Evento", jcj = "JcJ", pista = "Pista",
	m = "Matar", h = "Hablar", i = "Recoger", o = "Usar", e = "Explorar", poi = "Zona",
	gris = "DisponibleGris", bajo = "DisponibleGris", entregarAntes = "EntregarGris",
	cementerio = "Cementerio", maestro = "MaestroArmas", hierba = "Hierba", mineral = "Mineral", pesca = "Pesca",
}
K.PRIORIDAD = { entregar = 1, diaria_e = 1, evento_e = 1, jcj_e = 1, disponible = 2, diaria = 2, evento = 2, jcj = 2, pista = 2,
	m = 3, h = 3, i = 3, o = 3, e = 3, poi = 4, entregarAntes = 5, gris = 6, bajo = 6 }
--- tipos de punto que son «misión para coger» y «misión para entregar»
K.ES_DISP = { disponible = true, diaria = true, evento = true, jcj = true, pista = true, gris = true, bajo = true }
K.ES_ENTREGA = { entregar = true, diaria_e = true, evento_e = true, jcj_e = true }

--- tipo de icono de una misión que se puede coger
function K.TipoDisponible(q)
	if q.evento then return "evento" end
	if q.jcj then return "jcj" end
	if q.diaria or q.repetible or q.semanal then return "diaria" end
	if q.pista ~= 0 then return "pista" end
	return "disponible"
end
function K.TipoEntrega(q)
	if q.evento then return "evento_e" end
	if q.jcj then return "jcj_e" end
	if q.diaria or q.repetible or q.semanal then return "diaria_e" end
	return "entregar"
end

local function Grupo(dest, zona, x, y, inst, ent, entrada)
	local zl = dest[zona]
	if not zl then zl = { idx = {} }; dest[zona] = zl end
	local clave = (ent or "") .. ":" .. math.floor(x * 200) .. ":" .. math.floor(y * 200)
	local p = zl.idx[clave]
	if not p then
		p = { x = x, y = y, inst = inst, ent = ent, entradas = {} }
		zl.idx[clave] = p
		zl[#zl + 1] = p
	end
	p.entradas[#p.entradas + 1] = entrada
	local pr = K.PRIORIDAD[entrada.tipo] or 9
	if not p.prio or pr < p.prio then p.prio = pr; p.tipo = entrada.tipo end
	return p
end

local function PuntosDe(t, id)
	local e = D.Ent(t, id)
	return e and e.puntos, e
end

-------------------------------------------------------------------------------
-- Disponibles
-------------------------------------------------------------------------------
function K:Disponibles()
	local db = P.db.mapa
	local res = {}
	if not db.disponibles then self.disp = res; return end
	local nivel = UnitLevel("player")
	for _, id in ipairs(D.Indices().todas) do
		local q = D.Mision(id)
		if q.min <= nivel + (db.proximas or 0) and #q.inicio > 0 then
			local estado = L:Estado(id)
			local tipo
			if estado == "disponible" then tipo = K.TipoDisponible(q)
				if tipo == "diaria" and not db.diarias then tipo = nil end
			elseif estado == "gris" and db.grises then tipo = "gris"
			elseif estado == "bajo" and (db.proximas or 0) > 0 then tipo = "bajo" end
			if tipo then
				for _, e in ipairs(q.inicio) do
					if e.t ~= "i" then
						local pts, ent = PuntosDe(e.t, e.id)
						if pts and L.Amigo(ent) then
							for zona, lista in pairs(pts) do
								for _, pt in ipairs(lista) do
									Grupo(res, zona, pt[1], pt[2], pt[3], e.t .. e.id, { tipo = tipo, q = id })
								end
							end
						end
					end
				end
			end
		end
	end
	self.disp = res
end

-------------------------------------------------------------------------------
-- Objetivos y entregas de las misiones del diario
-------------------------------------------------------------------------------
local function FuentesItem(item)
	local it = D.Item(item)
	if not it then return {} end
	local l = {}
	local fuertes = 0
	for _, f in ipairs(it.pnj) do if (f.ch or 0) >= 2 then fuertes = fuertes + 1 end end
	for k, f in ipairs(it.pnj) do
		if k <= 8 and ((f.ch or 0) >= 2 or fuertes == 0) then l[#l + 1] = { t = "n", id = f.id, ch = f.ch } end
	end
	for k, f in ipairs(it.obj) do if k <= 6 then l[#l + 1] = { t = "o", id = f.id, ch = f.ch } end end
	if #l == 0 then for k, v in ipairs(it.vende) do if k <= 4 then l[#l + 1] = { t = "n", id = v, vende = true } end end end
	return l
end
K.FuentesItem = FuentesItem

--- zonas en las que se mueve una misión: quien la da, quien la recibe, sus zonas marcadas y su categoría
local function ZonasMision(q)
	local z = {}
	for _, lista in ipairs({ q.inicio, q.fin }) do
		for _, e in ipairs(lista) do
			local pts = PuntosDe(e.t, e.id)
			if pts then for k, l in pairs(pts) do if not (l[1] and l[1][3]) then z[k] = true end end end
		end
	end
	for _, poi in ipairs(q.poi) do z[poi.zona] = true end
	if q.sort > 0 and D.ZonaDeArea(q.sort) then z[D.ZonaDeArea(q.sort)] = true end
	return z
end
K.ZonasMision = ZonasMision

function K:Activas()
	local db = P.db.mapa
	local res, porMision = {}, {}
	local E = ns.E
	for id, lq in pairs(E.log) do
		local q = lq.bd
		local pm = {}
		porMision[id] = pm
		local function punto(zona, x, y, inst, ent, entrada)
			Grupo(res, zona, x, y, inst, ent, entrada)
			pm[#pm + 1] = { zona = zona, x = x, y = y, inst = inst, ent = ent, k = entrada.k, tipo = entrada.tipo }
		end
		-- los objetivos se juntan primero y, si alguno cae en las zonas de la misión, solo se pintan esos
		local rel = q and ZonasMision(q) or {}
		local tmp
		local function objetivo(zona, x, y, inst, ent, entrada) tmp[#tmp + 1] = { zona, x, y, inst, ent, entrada } end
		local function volcar()
			local hay = false
			for _, t in ipairs(tmp) do if rel[t[1]] then hay = true; break end end
			for _, t in ipairs(tmp) do if not hay or rel[t[1]] then punto(t[1], t[2], t[3], t[4], t[5], t[6]) end end
			return #tmp > 0
		end
		if q then
			local fin = lq.listo or lq.fallida
			if (lq.listo and db.entregas) or (not lq.listo and db.entregaAntes) then
				for _, e in ipairs(q.fin) do
					local pts = PuntosDe(e.t, e.id)
					if pts then
						for zona, lista in pairs(pts) do
							for _, pt in ipairs(lista) do
								punto(zona, pt[1], pt[2], pt[3], e.t .. e.id, { tipo = lq.listo and K.TipoEntrega(q) or "entregarAntes", q = id, k = 0 })
							end
						end
					end
				end
			end
			if not fin and db.objetivos then
				local usados = {}
				for k, lo in ipairs(lq.obj) do
					local o = lo.ref
					if o and not lo.hecho then
						usados[o] = true
						tmp = {}
						local puso = false
						local punto = objetivo
						if o.t == "m" or o.t == "o" then
							for _, nid in ipairs(o.t == "m" and o.ids or { o.id }) do
								local pts, ent = PuntosDe(o.t == "m" and "n" or "o", nid)
								-- «matar» a un PNJ amistoso es hablar con él o usar algo en él
								local tipoO = (o.t == "m" and ent and ent.fac ~= "" and L.Amigo(ent)) and "h" or o.t
								if pts then
									for zona, lista in pairs(pts) do
										for _, pt in ipairs(lista) do punto(zona, pt[1], pt[2], pt[3], (o.t == "m" and "n" or "o") .. nid, { tipo = tipoO, q = id, k = k }); puso = true end
									end
								end
							end
						elseif o.t == "i" then
							for _, f in ipairs(FuentesItem(o.id)) do
								local pts = PuntosDe(f.t, f.id)
								if pts then
									for zona, lista in pairs(pts) do
										for _, pt in ipairs(lista) do punto(zona, pt[1], pt[2], pt[3], f.t .. f.id, { tipo = "i", q = id, k = k, ch = f.ch, vende = f.vende }); puso = true end
									end
								end
							end
						elseif o.t == "e" then
							local pts = D.Exploracion(o.id)
							if pts then
								for zona, lista in pairs(pts) do for _, pt in ipairs(lista) do punto(zona, pt[1], pt[2], nil, "e" .. o.id, { tipo = "e", q = id, k = k }); puso = true end end
							end
						end
						puso = volcar()
						if not puso and db.zonas then
							for _, poi in ipairs(q.poi) do
								if poi.idx >= 0 then Grupo(res, poi.zona, poi.x, poi.y, nil, "poi" .. id, { tipo = "poi", q = id, k = k })
									pm[#pm + 1] = { zona = poi.zona, x = poi.x, y = poi.y, ent = "poi" .. id, k = k, tipo = "poi" } end
							end
						end
					elseif not o and not lo.hecho and db.zonas then
						for _, poi in ipairs(q.poi) do
							if poi.idx >= 0 then punto(poi.zona, poi.x, poi.y, nil, "poi" .. id, { tipo = "poi", q = id, k = k }) end
						end
					end
				end
				-- misiones sin objetivos en el diario pero con zona marcada
				if #lq.obj == 0 and db.zonas then
					for _, poi in ipairs(q.poi) do
						if poi.idx >= 0 then punto(poi.zona, poi.x, poi.y, nil, "poi" .. id, { tipo = "poi", q = id, k = 0 }) end
					end
				end
			end
		end
	end
	self.act, self.porMision = res, porMision
end

function K:Recalcular(todo)
	if todo then self:Disponibles() end
	self:Activas()
	self.version = self.version + 1
	P.Avisar("marcas")
end

--- Puntos que se ven en una zona: los propios y (opcional) los de las zonas del mismo mapa del juego
function K:Zona(clave)
	local a, b = self.disp[clave], self.act[clave]
	return a, b
end

P.Escuchar("log", function(cambios)
	local grande = false
	for _, c in ipairs(cambios or {}) do if c.tipo ~= "progreso" then grande = true end end
	if not K.primera then K.primera = true; grande = true end
	P.Pedir("marcas" .. (grande and "T" or "A"), 0.3, function() K:Recalcular(grande) end)
end)
P.Escuchar("estado", function() P.Pedir("marcasT", 0.5, function() K:Recalcular(true) end) end)
P.Escuchar("ajustes", function() P.Pedir("marcasT", 0.1, function() K:Recalcular(true) end) end)
