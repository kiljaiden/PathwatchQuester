--[[ Pathwatch Quester - BD.lua
     Lee la base de datos (PathwatchQuester_Datos): cada entrada es una cadena que se descompone la primera vez
     que hace falta y se guarda. También los índices (quién da, quién recibe, qué PNJ es objetivo de qué) y la búsqueda.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local D = {}
ns.D = D
local R                       -- PathwatchQuesterDatos
local INGLES = GetLocale() == "enUS" or GetLocale() == "enGB"
local cQ, cN, cO, cI, cZ, cE = {}, {}, {}, {}, {}, {}
local IX                      -- índices (D.Indices)

local function Campos(s)
	local t, i, n = {}, 1, 0
	while true do
		local j = s:find("|", i, true)
		n = n + 1
		if not j then t[n] = s:sub(i); return t end
		t[n] = s:sub(i, j - 1)
		i = j + 1
	end
end
D.Campos = Campos

local function Lista(s, f)
	local t = {}
	if s and s ~= "" then for p in s:gmatch("[^,]+") do t[#t + 1] = f and f(p) or tonumber(p) end end
	return t
end

-- "12:aabbccdd;1414@36:eeff" -> { [12] = { {x, y}, ... }, [1414] = { {x, y, inst} } }
local function Puntos(s)
	local res = {}
	if not s or s == "" then return res end
	for parte in s:gmatch("[^;]+") do
		local k, inst, p = parte:match("^(%d+)@?(%d*):(.*)$")
		if k then
			k = tonumber(k); inst = tonumber(inst)
			local l = res[k] or {}
			res[k] = l
			for i = 1, #p - 3, 4 do
				l[#l + 1] = { tonumber(p:sub(i, i + 1), 36) / 1000, tonumber(p:sub(i + 2, i + 3), 36) / 1000, inst }
			end
		end
	end
	return res
end
D.Puntos = Puntos

local function Entidad(p) return { t = p:sub(1, 1), id = tonumber(p:sub(2)) } end
local function Objetivo(p)
	local t = p:sub(1, 1)
	if t == "e" then return { t = "e", id = tonumber(p:sub(2)), n = 1 } end
	local ids, n = p:sub(2):match("^([%d+]+)x(%d+)$")
	local o = { t = t, ids = {}, n = tonumber(n) or 1 }
	for id in (ids or ""):gmatch("%d+") do o.ids[#o.ids + 1] = tonumber(id) end
	o.id = o.ids[1]
	return o
end

-------------------------------------------------------------------------------
-- Entradas
-------------------------------------------------------------------------------
local MisionAprendida
function D.Mision(id)
	local q = cQ[id]
	if q ~= nil then return q or nil end
	local s = R.Q[id]
	if not s then
		q = MisionAprendida(id)
		cQ[id] = q or false
		return q
	end
	local f = Campos(s)
	local pre, preAct = (f[10] or ""):match("^([^/]*)/?(.*)$")
	local sk, skp = (f[16] or ""):match("^(%d+):(%d+)$")
	local rf, rv = (f[17] or ""):match("^(%d+):(%-?%d+)$")
	q = {
		id = id, nombre = (INGLES and R.QEN[id]) or f[1], nivel = tonumber(f[2]) or 0, min = tonumber(f[3]) or 0, max = tonumber(f[4]) or 0,
		razas = tonumber(f[5]) or 0, clases = tonumber(f[6]) or 0,
		inicio = Lista(f[7], Entidad), fin = Lista(f[8], Entidad), obj = Lista(f[9], Objetivo),
		pre = Lista(pre), preAct = Lista(preAct), grupo = tonumber(f[11]) or 0, sig = tonumber(f[12]) or 0,
		sort = tonumber(f[13]) or 0, flags = tonumber(f[14]) or 0, info = tonumber(f[15]) or 0,
		oficio = sk and tonumber(sk), oficioPts = tonumber(skp), rep = rf and tonumber(rf), repValor = tonumber(rv),
		pista = tonumber(f[18]) or 0, eventos = Lista(f[19]), xpDif = tonumber(f[20]) or 0, dinero = tonumber(f[21]) or 0, poi = {},
	}
	for p in (f[22] or ""):gmatch("[^;]+") do
		local i, z, x, y = p:match("^(%-?%d+),(%d+),(%d+),(%d+)$")
		if i then q.poi[#q.poi + 1] = { idx = tonumber(i), zona = tonumber(z), x = tonumber(x) / 1000, y = tonumber(y) / 1000 } end
	end
	q.diaria = bit.band(q.flags, 1) ~= 0
	q.semanal = bit.band(q.flags, 2) ~= 0
	q.repetible = bit.band(q.flags, 4) ~= 0
	q.evento = bit.band(q.flags, 8) ~= 0
	q.jcj = q.info == 41 or q.sort == -25 or q.sort == -241
	q.grupal = bit.band(q.flags, 16) ~= 0
	q.servidor = bit.band(q.flags, 64) ~= 0
	D.MezclarAprendido(q)
	cQ[id] = q
	return q
end

-------------------------------------------------------------------------------
-- Lo aprendido jugando (Aprender.lua): quién da y recibe misiones que la base de datos no sabe, y dónde está
-------------------------------------------------------------------------------
local function Apr() return ns.P.db and ns.P.db.aprendido end
function D.MezclarAprendido(q)
	local a = Apr()
	local aq = a and a.q[q.id]
	if not aq then return end
	for clave, lista in pairs({ inicio = aq.inicio, fin = aq.fin }) do
		for ent in pairs(lista or {}) do
			local t, eid = ent:sub(1, 1), tonumber(ent:sub(2))
			local ya = false
			for _, e in ipairs(q[clave]) do if e.t == t and e.id == eid then ya = true end end
			if not ya then tinsert(q[clave], { t = t, id = eid, aprendido = true }) end
		end
	end
end
MisionAprendida = function(id)
	local a = Apr()
	local aq = a and a.q[id]
	if not aq then return end
	local q = { id = id, nombre = aq.nombre or ("Misión " .. id), nivel = aq.nivel or 0, min = aq.nivel and math.max(1, aq.nivel - 5) or 1, max = 0,
		razas = 0, clases = 0, inicio = {}, fin = {}, obj = {}, pre = {}, preAct = {}, grupo = 0, sig = 0, sort = 0, flags = 64, info = 0,
		pista = 0, eventos = {}, xpDif = 0, dinero = 0, poi = {}, servidor = true, soloAprendida = true }
	D.MezclarAprendido(q)
	return q
end
local function PuntosAprendidos(e)
	local a = Apr()
	local an = a and a[e.t][e.id]
	if not an then return e end
	e.puntos = e.puntos or {}
	for _, p in ipairs(an.pts or {}) do
		local l = e.puntos[p[1]] or {}
		e.puntos[p[1]] = l
		local cerca = false
		for _, x in ipairs(l) do if math.abs(x[1] - p[2]) < 0.01 and math.abs(x[2] - p[3]) < 0.01 then cerca = true end end
		if not cerca then l[#l + 1] = { p[2], p[3] } end
	end
	e.aprendido = true
	return e
end
--- olvida lo leído para volver a mezclar lo aprendido
function D.Olvidar() wipe(cQ); wipe(cN); wipe(cO); IX = nil end

function D.PNJ(id)
	local n = cN[id]
	if n ~= nil then return n or nil end
	local s = R.N[id]
	if not s then
		local a = Apr()
		local an = a and a.n[id]
		n = an and PuntosAprendidos({ id = id, t = "n", nombre = an.nombre or ("PNJ " .. id), sub = an.sub, nivel = "?", fac = "AH", rango = 0, puntos = {}, evento = 0 })
		cN[id] = n or false
		return n
	end
	local f = Campos(s)
	n = { id = id, t = "n", nombre = (INGLES and R.NEN[id]) or f[1], sub = f[2] ~= "" and f[2] or nil, nivel = f[3], fac = f[4] or "",
		rango = tonumber(f[5]) or 0, puntos = Puntos(f[6]), evento = tonumber(f[7]) or 0 }
	PuntosAprendidos(n)
	cN[id] = n
	return n
end

function D.Objeto(id)
	local o = cO[id]
	if o ~= nil then return o or nil end
	local s = R.O[id]
	if not s then
		local a = Apr()
		local an = a and a.o[id]
		o = an and PuntosAprendidos({ id = id, t = "o", nombre = an.nombre or ("Objeto " .. id), tipo = 0, puntos = {}, fac = "AH", evento = 0 })
		cO[id] = o or false
		return o
	end
	local f = Campos(s)
	o = { id = id, t = "o", nombre = (INGLES and R.OEN[id]) or f[1], tipo = tonumber(f[2]) or 0, puntos = Puntos(f[3]), fac = "AH", evento = tonumber(f[4]) or 0 }
	PuntosAprendidos(o)
	cO[id] = o
	return o
end

local function Fuentes(s)
	local t = {}
	for p in (s or ""):gmatch("[^,]+") do
		local id, ch = p:match("^(%d+):?([%d%.]*)$")
		if id then t[#t + 1] = { id = tonumber(id), ch = tonumber(ch) } end
	end
	return t
end
function D.Item(id)
	local o = cI[id]
	if o ~= nil then return o or nil end
	local s = R.I[id]
	if not s then cI[id] = false; return nil end
	local f = Campos(s)
	o = { id = id, t = "i", nombre = (INGLES and R.IEN[id]) or f[1], calidad = tonumber(f[2]) or 1, pnj = Fuentes(f[3]), obj = Fuentes(f[4]),
		items = Fuentes(f[5]), vende = Lista(f[6]), mision = tonumber(f[7]) or 0 }
	cI[id] = o
	return o
end

function D.Exploracion(id)
	local e = cE[id]
	if e ~= nil then return e or nil end
	e = R.E[id] and Puntos(R.E[id]) or false
	cE[id] = e
	return e or nil
end

--- Entidad genérica: { t = "n" | "o" | "i", id }
function D.Ent(t, id)
	if t == "n" then return D.PNJ(id) elseif t == "o" then return D.Objeto(id) elseif t == "i" then return D.Item(id) end
end

-------------------------------------------------------------------------------
-- Zonas y coordenadas
-------------------------------------------------------------------------------
function D.Zona(k)
	local z = cZ[k]
	if z ~= nil then return z or nil end
	local s = R.Z[k]
	if not s then cZ[k] = false; return nil end
	local f = Campos(s)
	z = { clave = k, nombre = f[1], map = tonumber(f[2]), left = tonumber(f[3]), right = tonumber(f[4]), top = tonumber(f[5]), bottom = tonumber(f[6]),
		planta = tonumber(f[7]) or 0, tipo = tonumber(f[8]) or 0 }
	z.ancho = z.left - z.right; z.alto = z.top - z.bottom
	cZ[k] = z
	return z
end
function D.NombreZona(k)
	local z = D.Zona(k)
	return z and z.nombre or ("Zona " .. tostring(k))
end
--- % de zona -> mundo (X norte, Y oeste) y mapa
function D.Mundo(k, x, y)
	local z = D.Zona(k)
	if not z or z.ancho == 0 then return end
	return z.top - y * z.alto, z.left - x * z.ancho, z.map
end
--- mundo -> % de una zona
function D.Pct(k, wx, wy)
	local z = D.Zona(k)
	if not z or z.ancho == 0 then return end
	return (z.left - wy) / z.ancho, (z.top - wx) / z.alto
end
local porMapa
--- zonas (sin plantas ni instancias) de un mapa del juego
function D.ZonasDeMapa(map)
	if not porMapa then
		porMapa = {}
		for k in pairs(R.Z) do
			local z = D.Zona(k)
			if z and z.planta == 0 and z.tipo == 0 and z.ancho ~= 0 then
				porMapa[z.map] = porMapa[z.map] or {}
				tinsert(porMapa[z.map], k)
			end
		end
	end
	return porMapa[map] or {}
end
function D.Instancia(map) return R.INST[map] end
function D.ZonaDeArea(area) return R.AREAZ[area] end
function D.Categoria(sort)
	if sort > 0 then return R.AREA[sort] or D.NombreZona(R.AREAZ[sort] or 0) end
	return R.SORT[-sort] or (sort == -284 and "UltimoWoW") or nil
end
function D.Oficio(id) return R.SKILL and R.SKILL[id] end
function D.Faccion(id) return R.FACCION and R.FACCION[id] end

-------------------------------------------------------------------------------
-- Experiencia (fórmula del servidor)
-------------------------------------------------------------------------------
function D.XP(q, nivelPJ)
	if not q or nivelPJ >= (MAX_PLAYER_LEVEL or 80) then return 0 end
	local ql = q.nivel == -1 and nivelPJ or q.nivel
	local fila = R.XP[ql]
	if not fila then return 0 end
	local base = tonumber((select(q.xpDif + 1, strsplit(",", fila)))) or 0
	local f = 2 * (ql - nivelPJ) + 20
	if f < 1 then f = 1 elseif f > 10 then f = 10 end
	local xp = math.floor(f * base / 10)
	if xp <= 100 then xp = 5 * math.floor((xp + 2) / 5)
	elseif xp <= 500 then xp = 10 * math.floor((xp + 5) / 10)
	elseif xp <= 1000 then xp = 25 * math.floor((xp + 12) / 25)
	else xp = 50 * math.floor((xp + 25) / 50) end
	return xp
end

-------------------------------------------------------------------------------
-- Índices (se hacen una vez, la primera vez que hacen falta)
-------------------------------------------------------------------------------
function D.Indices()
	if IX then return IX end
	IX = { da = {}, recibe = {}, objN = {}, objO = {}, objI = {}, grupo = {}, hijos = {}, pistas = {}, deItem = {}, porZona = {}, todas = {} }
	local function add(t, k, v) local l = t[k]; if not l then l = {}; t[k] = l end; l[#l + 1] = v end
	local ids = {}
	for id in pairs(R.Q) do ids[#ids + 1] = id end
	local a = Apr()
	if a then for id in pairs(a.q) do if not R.Q[id] then ids[#ids + 1] = id end end end
	for _, id in ipairs(ids) do
		local q = D.Mision(id)
		IX.todas[#IX.todas + 1] = id
		for _, e in ipairs(q.inicio) do add(IX.da, e.t .. e.id, id) end
		for _, e in ipairs(q.fin) do add(IX.recibe, e.t .. e.id, id) end
		for _, o in ipairs(q.obj) do
			if o.t == "m" then for _, n in ipairs(o.ids) do add(IX.objN, n, id) end
			elseif o.t == "o" then add(IX.objO, o.id, id)
			elseif o.t == "i" then add(IX.objI, o.id, id) end
		end
		if q.grupo ~= 0 then add(IX.grupo, q.grupo, id) end
		for _, p in ipairs(q.pre) do add(IX.hijos, p, id) end
		if q.pista ~= 0 then add(IX.pistas, q.pista, id) end
	end
	table.sort(IX.todas)
	return IX
end

-------------------------------------------------------------------------------
-- Extras del mapa: cementerios (1), maestros de armas (2), hierbas (3), minerales (4), bancos de peces (5)
-------------------------------------------------------------------------------
D.EXTRA = { "cementerio", "maestro", "hierba", "mineral", "pesca" }
local extrasZona
function D.Extras(clave)
	if not extrasZona then
		extrasZona = {}
		for k, s in pairs(R.X or {}) do
			local tipo, id = math.floor(k / 1000000), k % 1000000
			local f = Campos(s)
			local e = { tipo = D.EXTRA[tipo], id = id, nombre = f[1], det = f[2], fac = f[3] }
			for zona, lista in pairs(Puntos(f[4])) do
				local zl = extrasZona[zona] or {}
				extrasZona[zona] = zl
				for _, pt in ipairs(lista) do zl[#zl + 1] = { x = pt[1], y = pt[2], e = e } end
			end
		end
	end
	return extrasZona[clave]
end

local porTitulo
function D.PorTitulo(titulo)
	if not porTitulo then
		porTitulo = {}
		for id, s in pairs(R.Q) do
			local j = s:find("|", 1, true)
			local nom = D.Normal(INGLES and R.QEN[id] or s:sub(1, (j or 0) - 1))
			porTitulo[nom] = porTitulo[nom] or {}
			tinsert(porTitulo[nom], id)
		end
	end
	return porTitulo[D.Normal(titulo)] or {}
end

--- Zonas donde se coge cada misión (según dónde está quien la da)
function D.ZonasDeMision(q)
	local z = {}
	for _, e in ipairs(q.inicio) do
		local ent = D.Ent(e.t, e.id)
		if ent and ent.puntos then for k in pairs(ent.puntos) do z[k] = true end end
	end
	return z
end

-------------------------------------------------------------------------------
-- Búsqueda por nombre (sin distinguir mayúsculas ni tildes)
-------------------------------------------------------------------------------
local TILDES = { ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
	["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n" }
function D.Normal(s)
	s = (s or ""):lower()
	return (s:gsub("[\195][\128-\191]", TILDES))
end
local function NombreDe(s) local j = s:find("|", 1, true); return j and s:sub(1, j - 1) or s end
function D.Buscar(texto, max)
	local res = { q = {}, n = {}, o = {}, i = {} }
	texto = D.Normal(texto):gsub("^%s+", ""):gsub("%s+$", "")
	if #texto < 2 then return res end
	max = max or 60
	local num = tonumber(texto)
	for clave, src, en in pairs({ q = R.Q, n = R.N, o = R.O, i = R.I }) do
		local l = res[clave]
		local ingles = INGLES and ({ q = R.QEN, n = R.NEN, o = R.OEN, i = R.IEN })[clave]
		for id, s in pairs(src) do
			local nom = ingles and ingles[id] or NombreDe(s)
			if id == num or D.Normal(nom):find(texto, 1, true) then
				l[#l + 1] = { id = id, nombre = nom }
				if #l >= max then break end
			end
		end
		table.sort(l, function(a, b) return #a.nombre < #b.nombre or (#a.nombre == #b.nombre and a.nombre < b.nombre) end)
	end
	return res
end

local ns_P = ns.P
ns_P.Escuchar("cargado", function() R = PathwatchQuesterDatos end)
