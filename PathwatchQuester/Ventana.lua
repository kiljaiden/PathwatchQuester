--[[ Pathwatch Quester - Ventana.lua
     El diario: misiones de cada zona (disponibles, en curso, hechas y las que aún no puedes coger y por qué),
     buscador de misiones, PNJ y objetos, la ficha de cada cosa (con su cadena de misiones, dónde está y la flecha),
     el registro del viaje, los ajustes y los créditos.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D, K, UI, L = ns.P, ns.D, ns.K, ns.UI, ns.L
local C, HEX = UI.C, UI.HEX
local W = { pages = {}, order = {} }
ns.W = W

local function Page(key, title, def, conDetalle) def.key, def.title, def.detalle = key, title, conDetalle; W.pages[key] = def; W.order[#W.order + 1] = key end
local function Color(q) return ns.Mapa.Color(q) end
local function Nivel(q) return q.nivel > 0 and q.nivel or "?" end

local ESTADO = {
	disponible = { "Disponible", HEX.accent }, gris = { "Disponible (poca experiencia)", HEX.dim }, activa = { "En curso", HEX.text },
	hecha = { "Hecha", HEX.good }, bajo = { "Aún no", HEX.warn }, no = { "No disponible", HEX.bad }, evento = { "Evento del mundo", HEX.violet },
	oculta = { "Oculta", HEX.faint },
}

-------------------------------------------------------------------------------
-- Abrir el mapa del mundo en una zona
-------------------------------------------------------------------------------
local CZ
function W.AbrirMapa(clave)
	local base = clave > 10000 and math.floor(clave / 100) or clave
	if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
	if SetMapByID then SetMapByID(base); return end
	if not CZ then
		CZ = {}
		for c in ipairs({ GetMapContinents() }) do
			for z in ipairs({ GetMapZones(c) }) do
				SetMapZoom(c, z)
				CZ[GetCurrentMapAreaID()] = { c, z }
			end
		end
	end
	local cz = CZ[base]
	if cz then SetMapZoom(cz[1], cz[2]) else P.Print("No puedo abrir ese mapa (" .. D.NombreZona(clave) .. ").") end
end

--- primer punto de una entidad: zona, x, y (prefiere la zona del jugador)
local function PrimerPunto(ent)
	if not ent or not ent.puntos then return end
	local z = ns.Pos.clave
	if ent.puntos[z] and ent.puntos[z][1] then local p = ent.puntos[z][1]; return z, p[1], p[2], p[3] end
	for zona, l in pairs(ent.puntos) do if l[1] then return zona, l[1][1], l[1][2], l[1][3] end end
end

-------------------------------------------------------------------------------
-- Panel de ficha (constructor de líneas y botones)
-------------------------------------------------------------------------------
local F = { textos = {}, botones = {}, nt = 0, nb = 0, y = 0 }
W.Ficha = F
function F:Crear(parent)
	local sf = CreateFrame("ScrollFrame", nil, parent)
	self.sf = sf
	local c = CreateFrame("Frame", nil, sf); c:SetSize(10, 10)
	sf:SetScrollChild(c)
	self.c = c
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(s, d)
		local max = math.max(0, c:GetHeight() - s:GetHeight())
		s:SetVerticalScroll(math.max(0, math.min(max, s:GetVerticalScroll() - d * 40)))
	end)
	sf:SetScript("OnSizeChanged", function(s, w) c:SetWidth(w) end)
	return sf
end
function F:Reset()
	for i = 1, self.nt do self.textos[i]:Hide() end
	for i = 1, self.nb do self.botones[i]:Hide() end
	self.nt, self.nb, self.y = 0, 0, 6
	self.sf:SetVerticalScroll(0)
end
function F:Texto(t, size, color, sangria)
	self.nt = self.nt + 1
	local fs = self.textos[self.nt]
	if not fs then fs = UI.Text(self.c, 12); self.textos[self.nt] = fs end
	fs:SetFont(UI.FONT, size or 12, "")
	UI.Color(fs, color or C.text)
	fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", self.c, "TOPLEFT", 8 + (sangria or 0), -self.y)
	fs:SetWidth(math.max(100, self.sf:GetWidth() - 24 - (sangria or 0)))
	fs:SetJustifyH("LEFT")
	fs:SetText(t)
	fs:Show()
	self.y = self.y + fs:GetStringHeight() + 4
	self.c:SetHeight(self.y + 10)
	return fs
end
function F:Espacio(n) self.y = self.y + (n or 8) end
function F:Seccion(t) self:Espacio(6); self:Texto(t:upper(), 10, C.accent) end
--- fila: texto + botones { {etiqueta, fn, tip}, ... } a la derecha
function F:Fila(t, botones, sangria, color)
	local y0 = self.y
	local fs = self:Texto(t, 11, color or C.text, sangria)
	local x = -8
	local ancho = 0
	for i = #(botones or {}), 1, -1 do
		local bd = botones[i]
		self.nb = self.nb + 1
		local b = self.botones[self.nb]
		if not b then b = UI.Button(self.c, "", nil, 18, "ghost"); self.botones[self.nb] = b end
		b:SetLabel(bd[1])
		b:SetScript("OnClick", bd[2])
		b.tip = bd[3] and { bd[1], bd[3] } or nil
		b:ClearAllPoints(); b:SetPoint("TOPRIGHT", self.c, "TOPRIGHT", x, -y0 + 2)
		b:Show()
		x = x - b:GetWidth() - 4
		ancho = ancho - x
	end
	if botones and #botones > 0 then
		fs:SetWidth(math.max(80, self.sf:GetWidth() - 24 - (sangria or 0) + x))
		self.y = y0 + math.max(fs:GetStringHeight(), 16) + 6
		self.c:SetHeight(self.y + 10)
	end
	return fs
end

-- botones habituales de una entidad: Flecha y Mapa
local function BotonesEnt(ent, titulo, q)
	local z, x, y, inst = PrimerPunto(ent)
	if not z then return nil end
	return {
		{ "Flecha", function() ns.F:Fijar({ zona = z, x = x, y = y, titulo = titulo or ent.nombre, q = q }) end, "Pone la flecha en este sitio" },
		{ "Mapa", function() W.AbrirMapa(z) end, "Abre el mapa del mundo en " .. D.NombreZona(z) },
	}
end
local function Donde(ent)
	if not ent or not ent.puntos then return HEX.faint .. "sin sitio conocido|r" end
	local t = {}
	for zona, l in pairs(ent.puntos) do
		local p = l[1]
		if p then
			t[#t + 1] = D.NombreZona(zona) .. (#l == 1 and (" (%.0f, %.0f)"):format(p[1] * 100, p[2] * 100) or (" (%d sitios)"):format(#l))
				.. (p[3] and (HEX.warn .. " · " .. (D.Instancia(p[3]) or "instancia") .. "|r") or "")
		end
		if #t >= 3 then break end
	end
	return #t > 0 and (HEX.dim .. table.concat(t, ", ") .. "|r") or (HEX.faint .. "sin sitio conocido|r")
end

-------------------------------------------------------------------------------
-- Fichas
-------------------------------------------------------------------------------
local function NombreQ(id)
	local q = D.Mision(id)
	if not q then return "misión " .. id end
	local e = L:Estado(id)
	local marca = e == "hecha" and (HEX.good .. "+ ") or (e == "activa" and (HEX.accent .. "» ")) or (e == "disponible" and (HEX.accent .. "! ")) or (HEX.faint .. "· ")
	return marca .. "|r" .. Color(q) .. "[" .. Nivel(q) .. "] " .. q.nombre .. "|r"
end

function W:FichaMision(id)
	local q = D.Mision(id)
	F:Reset()
	if not q then F:Texto("Misión " .. id .. " no está en la base de datos.", 12, C.dim); return end
	local lq = ns.E.log[id]
	F:Texto(Color(q) .. q.nombre .. "|r", 16)
	local est, motivo = L:Estado(id)
	local e = ESTADO[est] or { est, HEX.text }
	local tags = {}
	if q.diaria then tags[#tags + 1] = "Diaria" end
	if q.semanal then tags[#tags + 1] = "Semanal" end
	if q.repetible then tags[#tags + 1] = "Repetible" end
	if q.grupal then tags[#tags + 1] = "De grupo" end
	if q.evento then tags[#tags + 1] = "Evento" end
	if q.servidor then tags[#tags + 1] = "Propia de UltimoWoW" end
	local cat = D.Categoria(q.sort)
	F:Texto(e[2] .. e[1] .. "|r" .. (motivo and (HEX.dim .. " — " .. motivo .. "|r") or "") .. (#tags > 0 and (HEX.violet .. "  ·  " .. table.concat(tags, ", ") .. "|r") or ""), 11)
	local xp = D.XP(q, UnitLevel("player"))
	local partes = { ("Nivel %s"):format(Nivel(q)), ("mínimo %d"):format(q.min) }
	if q.max > 0 then partes[#partes + 1] = ("máximo %d"):format(q.max) end
	if xp > 0 then partes[#partes + 1] = ("%d PX"):format(xp) end
	if q.dinero > 0 then partes[#partes + 1] = GetCoinTextureString and GetCoinTextureString(q.dinero) or (q.dinero .. " c") end
	if cat then partes[#partes + 1] = cat end
	F:Texto(HEX.dim .. table.concat(partes, "  ·  ") .. "  ·  ID " .. id .. "|r", 10)
	local acciones = {}
	if lq then acciones[#acciones + 1] = { ns.F.q == id and "Quitar foco" or "Poner en foco", function() if ns.F.q == id then ns.F:Quitar() else ns.F:Foco(id) end; W:FichaMision(id) end } end
	acciones[#acciones + 1] = { "Al chat", function() ChatEdit_InsertLink(("|cffffff00|Hquest:%d:%d|h[%s]|h|r"):format(id, q.nivel, q.nombre)) end, "Enlaza la misión en el chat" }
	if not lq then
		if P.pj.marcadas[id] then acciones[#acciones + 1] = { "Desmarcar", function() P.pj.marcadas[id] = nil; ns.E:Cambio("completas"); W:FichaMision(id) end }
		elseif est ~= "hecha" then acciones[#acciones + 1] = { "Marcar hecha", function() P.pj.marcadas[id] = true; ns.E:Cambio("completas"); W:FichaMision(id) end, "Si ya la hiciste y el servidor no lo dice" } end
		acciones[#acciones + 1] = { P.db.ocultas[id] and "Mostrar" or "Ocultar", function() P.db.ocultas[id] = not P.db.ocultas[id] or nil; ns.E:Cambio("ocultas"); W:FichaMision(id) end, "Quitarla (o volver a ponerla) del mapa" }
	end
	F:Fila(" ", acciones)

	F:Seccion("La da")
	if #q.inicio == 0 then F:Texto(HEX.faint .. (q.servidor and "Aún no se sabe: habla con quien la da y Quester lo apuntará." or "Nadie (se consigue de otra forma)") .. "|r", 11) end
	for _, en in ipairs(q.inicio) do
		local ent = D.Ent(en.t, en.id)
		if ent then
			if en.t == "i" then F:Fila("Objeto: " .. ent.nombre, { { "Ver", function() W:Detalle("i", en.id) end } })
			else F:Fila(ent.nombre .. "  " .. Donde(ent), BotonesEnt(ent, "Coger: " .. q.nombre, id) and { { "Ver", function() W:Detalle(en.t, en.id) end }, unpack(BotonesEnt(ent, "Coger: " .. q.nombre, id)) } or { { "Ver", function() W:Detalle(en.t, en.id) end } }) end
		end
	end
	F:Seccion("Se entrega a")
	for _, en in ipairs(q.fin) do
		local ent = D.Ent(en.t, en.id)
		if ent then
			local b = BotonesEnt(ent, "Entregar: " .. q.nombre, id)
			local l = { { "Ver", function() W:Detalle(en.t, en.id) end } }
			if b then l[2], l[3] = b[1], b[2] end
			F:Fila(ent.nombre .. "  " .. Donde(ent), l)
		end
	end
	if #q.obj > 0 then
		F:Seccion("Objetivos")
		for k, o in ipairs(q.obj) do
			local lo
			if lq then for _, x in ipairs(lq.obj) do if x.ref == o then lo = x end end end
			local prog = lo and ((lo.hecho and HEX.good or HEX.text) .. lo.n .. "/" .. lo.max .. "|r  ") or ""
			if o.t == "m" or o.t == "o" then
				local ent = D.Ent(o.t == "m" and "n" or "o", o.id)
				local verbo = o.t == "m" and "Matar o ayudar a" or "Usar"
				local l = { { "Ver", function() W:Detalle(o.t == "m" and "n" or "o", o.id) end } }
				local b = ent and BotonesEnt(ent, q.nombre, id)
				if b then l[2], l[3] = b[1], b[2] end
				F:Fila(prog .. verbo .. " " .. o.n .. " × " .. (ent and ent.nombre or "?") .. "  " .. Donde(ent), l, 0)
				if #o.ids > 1 then F:Texto(HEX.faint .. ("(también cuentan %d PNJ parecidos)"):format(#o.ids - 1) .. "|r", 10, nil, 12) end
			elseif o.t == "i" then
				local it = D.Item(o.id)
				F:Fila(prog .. "Conseguir " .. o.n .. " × " .. (it and it.nombre or "?"), { { "Ver", function() W:Detalle("i", o.id) end } }, 0)
				for k2, f in ipairs(K.FuentesItem(o.id)) do
					if k2 > 4 then break end
					local ent = D.Ent(f.t, f.id)
					if ent then
						local l = {}
						local b = BotonesEnt(ent, (it and it.nombre or "") .. " — " .. q.nombre, id)
						if b then l = b end
						F:Fila(HEX.dim .. (f.vende and "se compra a " or (f.t == "o" and "en " or "lo suelta ")) .. "|r" .. ent.nombre
							.. (f.ch and (HEX.faint .. (" (%s%%)"):format(f.ch >= 10 and math.floor(f.ch + 0.5) or f.ch) .. "|r") or "") .. "  " .. Donde(ent), l, 14)
					end
				end
			elseif o.t == "e" then
				local pts = D.Exploracion(o.id)
				local z, p
				if pts then for zz, l in pairs(pts) do z, p = zz, l[1]; break end end
				F:Fila(prog .. "Explorar un lugar" .. (z and ("  " .. HEX.dim .. D.NombreZona(z) .. (" (%.0f, %.0f)"):format(p[1] * 100, p[2] * 100) .. "|r") or ""),
					z and { { "Flecha", function() ns.F:Fijar({ zona = z, x = p[1], y = p[2], titulo = q.nombre, q = id }) end }, { "Mapa", function() W.AbrirMapa(z) end } } or nil, 0)
			end
		end
	end
	if lq and #lq.obj > 0 then
		local sin = {}
		for _, lo in ipairs(lq.obj) do if not lo.ref then sin[#sin + 1] = lo.texto end end
		if #sin > 0 then for _, s in ipairs(sin) do F:Texto(HEX.dim .. "· " .. s .. "|r", 11) end end
	end
	-- cadena
	local IX = D.Indices()
	local hijos = IX.hijos[id] or {}
	if #q.pre > 0 or #q.preAct > 0 or #hijos > 0 or q.sig > 0 then
		F:Seccion("Cadena")
		for _, p in ipairs(q.pre) do F:Fila("Antes: " .. NombreQ(p), { { "Ver", function() W:Detalle("q", p) end } }) end
		for _, p in ipairs(q.preAct) do F:Fila("Con esta en el diario: " .. NombreQ(p), { { "Ver", function() W:Detalle("q", p) end } }) end
		local vistos = {}
		for _, h in ipairs(hijos) do vistos[h] = true; F:Fila("Después: " .. NombreQ(h), { { "Ver", function() W:Detalle("q", h) end } }) end
		if q.sig > 0 and not vistos[q.sig] then F:Fila("Después: " .. NombreQ(q.sig), { { "Ver", function() W:Detalle("q", q.sig) end } }) end
	end
	if q.grupo > 0 then
		local otras = {}
		for _, o in ipairs(IX.grupo[q.grupo] or {}) do if o ~= id then otras[#otras + 1] = o end end
		if #otras > 0 then
			F:Seccion("Solo una de estas")
			for _, o in ipairs(otras) do F:Fila(NombreQ(o), { { "Ver", function() W:Detalle("q", o) end } }) end
		end
	end
	if q.oficio then F:Seccion("Requisitos"); F:Texto("Oficio: " .. (D.Oficio(q.oficio) or q.oficio) .. (q.oficioPts and (" (" .. q.oficioPts .. ")") or ""), 11) end
	if q.rep then F:Texto("Reputación con " .. (D.Faccion(q.rep) or ("facción " .. q.rep)) .. ": " .. (q.repValor or 0), 11) end
	local g = ns.G:Lineas(id)
	if g then F:Seccion("Tu grupo"); for _, s in ipairs(g) do F:Texto(s, 11) end end
end

function W:FichaEnt(t, id)
	local ent = D.Ent(t, id)
	F:Reset()
	if not ent then F:Texto("No está en la base de datos.", 12, C.dim); return end
	local color = C.text
	if t == "i" and GetItemQualityColor then local r, g, b = GetItemQualityColor(ent.calidad or 1); color = { r or 1, g or 1, b or 1 } end
	F:Texto(ent.nombre, 16, color)
	local tipo = t == "n" and "PNJ" or t == "o" and "Cosa del mundo" or "Objeto"
	local partes = { tipo, "ID " .. id }
	if t == "n" then
		if ent.sub then tinsert(partes, 2, "<" .. ent.sub .. ">") end
		if ent.aprendido then partes[#partes + 1] = HEX.violet .. "sitio aprendido jugando|r" end
		partes[#partes + 1] = "nivel " .. tostring(ent.nivel)
		local f = ent.fac or ""
		partes[#partes + 1] = (f:upper():find(L.faccion or "A", 1, true) and (HEX.good .. "amistoso|r")) or (f == "" and (HEX.bad .. "hostil|r")) or (HEX.warn .. "no es de tu facción|r")
	end
	F:Texto(HEX.dim .. table.concat(partes, "  ·  ") .. "|r", 10)
	if t == "i" then
		F:Fila(" ", { { "Al chat", function() local _, link = GetItemInfo(id); ChatEdit_InsertLink(link or ("item:" .. id)) end } })
	end
	if ent.puntos then
		F:Seccion("Dónde")
		local n = 0
		for zona, l in pairs(ent.puntos) do
			n = n + 1
			if n > 12 then break end
			local p = l[1]
			F:Fila(D.NombreZona(zona) .. HEX.dim .. (#l == 1 and (" (%.0f, %.0f)"):format(p[1] * 100, p[2] * 100) or (" — %d sitios"):format(#l)) .. "|r"
				.. (p[3] and (HEX.warn .. "  entrada de " .. (D.Instancia(p[3]) or "la instancia") .. "|r") or ""),
				{ { "Flecha", function() ns.F:Fijar({ zona = zona, x = p[1], y = p[2], titulo = ent.nombre }) end }, { "Mapa", function() W.AbrirMapa(zona) end } })
		end
		if n == 0 then F:Texto(HEX.faint .. "Sin sitio conocido (sale con un evento, lo invoca otro o está dentro de una instancia sin mapa).|r", 11) end
	end
	local IX = D.Indices()
	local function seccion(titulo, lista)
		if lista and #lista > 0 then
			F:Seccion(titulo)
			for k, qid in ipairs(lista) do
				if k > 25 then F:Texto(HEX.faint .. ("y %d más"):format(#lista - 25) .. "|r", 10); break end
				F:Fila(NombreQ(qid), { { "Ver", function() W:Detalle("q", qid) end } })
			end
		end
	end
	seccion("Da las misiones", IX.da[t .. id])
	seccion("Recibe las misiones", IX.recibe[t .. id])
	seccion("Objetivo de", (t == "n" and IX.objN[id]) or (t == "o" and IX.objO[id]) or (t == "i" and IX.objI[id]))
	if t == "i" then
		if ent.mision > 0 then seccion("Empieza", { ent.mision }) end
		if #ent.pnj + #ent.obj + #ent.vende > 0 then
			F:Seccion("Se consigue")
			for k, f in ipairs(ent.pnj) do
				if k > 10 then break end
				local n = D.PNJ(f.id)
				if n then F:Fila((HEX.dim .. "lo suelta |r") .. n.nombre .. (f.ch and (HEX.faint .. (" (%s%%)"):format(f.ch >= 10 and math.floor(f.ch + 0.5) or f.ch) .. "|r") or "") .. "  " .. Donde(n), { { "Ver", function() W:Detalle("n", f.id) end } }) end
			end
			for k, f in ipairs(ent.obj) do
				if k > 6 then break end
				local o = D.Objeto(f.id)
				if o then F:Fila((HEX.dim .. "en |r") .. o.nombre .. "  " .. Donde(o), { { "Ver", function() W:Detalle("o", f.id) end } }) end
			end
			for k, v in ipairs(ent.vende) do
				local n = D.PNJ(v)
				if n then F:Fila((HEX.dim .. "lo vende |r") .. n.nombre .. "  " .. Donde(n), { { "Ver", function() W:Detalle("n", v) end } }) end
			end
		end
	end
end

function W:Detalle(t, id)
	self.ultimo = { t, id }
	local pg = self.pages[self.cur]
	if not (pg and pg.detalle) then self:Show("zona") end
	if t == "q" then self:FichaMision(id) else self:FichaEnt(t, id) end
end

-------------------------------------------------------------------------------
-- Zona
-------------------------------------------------------------------------------
local Z = { filtro = { disponible = true, activa = true, hecha = false, no = false } }
Page("zona", "Zona", Z, true)

local porZona
local function MisionesDeZona(clave)
	if not porZona then
		porZona = {}
		for _, id in ipairs(D.Indices().todas) do
			local q = D.Mision(id)
			for z in pairs(D.ZonasDeMision(q)) do porZona[z] = porZona[z] or {}; tinsert(porZona[z], id) end
		end
	end
	return porZona[clave] or {}
end

local function FilaQ(r)
	r.bg = UI.Tex(r, "BACKGROUND", C.card); r.bg:SetPoint("TOPLEFT", 0, -1); r.bg:SetPoint("BOTTOMRIGHT", 0, 1)
	r.ico = r:CreateTexture(nil, "ARTWORK"); r.ico:SetSize(16, 16); r.ico:SetPoint("LEFT", 6, 0)
	r.txt = UI.Text(r, 11); r.txt:SetPoint("LEFT", r.ico, "RIGHT", 6, 0); r.txt:SetPoint("RIGHT", -110, 0); r.txt:SetJustifyH("LEFT")
	if r.txt.SetWordWrap then r.txt:SetWordWrap(false) end
	r.der = UI.Text(r, 10, C.dim); r.der:SetPoint("RIGHT", -8, 0); r.der:SetWidth(100); r.der:SetJustifyH("RIGHT")
	r:SetScript("OnEnter", function(s) s.bg:SetVertexColor(C.cardHi[1], C.cardHi[2], C.cardHi[3]) end)
	r:SetScript("OnLeave", function(s) if W.sel ~= s.item then s.bg:SetVertexColor(C.card[1], C.card[2], C.card[3]) end end)
	r:SetScript("OnClick", function(s) W.sel = s.item; W:Detalle(s.item.t, s.item.id); if W.lista then W.lista:Refresh() end end)
end
local ICONO_EST = { disponible = "Disponible", gris = "DisponibleGris", activa = "Entregar", hecha = "Llegada", bajo = "DisponibleGris", no = "EntregarGris", evento = "Evento", oculta = "EntregarGris" }
local function PintaQ(r, it)
	local sel = W.sel == it
	local c = sel and C.cardHi or C.card
	r.bg:SetVertexColor(c[1], c[2], c[3])
	if it.t == "q" then
		local q = D.Mision(it.id)
		local ico = ICONO_EST[it.estado] or "Disponible"
		if it.estado == "disponible" then ico = ns.K.ICONO[ns.K.TipoDisponible(q)] or ico end
		r.ico:SetTexture(UI.MEDIA .. ico); r.ico:Show()
		r.txt:SetText(Color(q) .. "[" .. Nivel(q) .. "]|r " .. q.nombre)
		local e = ESTADO[it.estado] or { it.estado, HEX.dim }
		r.der:SetText(e[2] .. e[1] .. "|r")
	else
		local ICO = { n = "Matar", o = "Usar", i = "Recoger" }
		r.ico:SetTexture(UI.MEDIA .. ICO[it.t]); r.ico:Show()
		r.txt:SetText(it.nombre)
		r.der:SetText(HEX.dim .. ({ n = "PNJ", o = "Cosa del mundo", i = "Objeto" })[it.t] .. "|r")
	end
end

local ORDEN_EST = { activa = 1, disponible = 2, gris = 3, bajo = 4, evento = 5, no = 6, oculta = 7, hecha = 8 }
function Z:Build(f)
	self.dd = UI.Dropdown(f, 250, function() return D.NombreZona(self.zona or ns.Pos.clave or 0) end, function()
		local t = {}
		local actual = self.zona or ns.Pos.clave
		local lista = {}
		for k in pairs(PathwatchQuesterDatos.Z) do
			local z = D.Zona(k)
			if z and z.planta == 0 and #MisionesDeZona(k) > 0 then lista[#lista + 1] = k end
		end
		table.sort(lista, function(a, b) return D.NombreZona(a) < D.NombreZona(b) end)
		t[1] = { text = "Donde estoy: " .. D.NombreZona(ns.Pos.clave or 0), func = function() self.zona = nil; self:Update() end }
		for _, k in ipairs(lista) do t[#t + 1] = { text = D.NombreZona(k) .. HEX.faint .. "  " .. #MisionesDeZona(k) .. "|r", checked = k == actual, func = function() self.zona = k; self:Update() end } end
		return t
	end, "Zona:")
	self.dd:SetPoint("TOPLEFT", 14, -12)
	local x = 14
	self.fb = {}
	for _, d in ipairs({ { "disponible", "Disponibles" }, { "activa", "En curso" }, { "no", "Aún no / no" }, { "hecha", "Hechas" } }) do
		local b = UI.Button(f, d[2], nil, 22, "ghost")
		b:SetPoint("TOPLEFT", x, -42)
		b:SetScript("OnClick", function() self.filtro[d[1]] = not self.filtro[d[1]]; self:Update() end)
		self.fb[d[1]] = b
		x = x + b:GetWidth() + 4
	end
	self.cuenta = UI.Text(f, 10, C.dim); self.cuenta:SetPoint("TOPLEFT", 14, -70)
	self.lista = UI.List(f, 24, FilaQ, PintaQ)
	self.lista:SetPoint("TOPLEFT", 14, -86); self.lista:SetPoint("BOTTOMLEFT", 14, 12); self.lista:SetWidth(380)
end
function Z:Update()
	W.lista = self.lista
	local clave = self.zona or ns.Pos.clave or 0
	self.dd:Refresh()
	for k, b in pairs(self.fb) do b:SetOn(self.filtro[k]) end
	local items, cuenta = {}, {}
	for _, id in ipairs(MisionesDeZona(clave)) do
		local e = L:Estado(id)
		cuenta[e] = (cuenta[e] or 0) + 1
		local grupo = (e == "disponible" or e == "gris") and "disponible" or (e == "bajo" or e == "no" or e == "evento" or e == "oculta") and "no" or e
		if self.filtro[grupo] then items[#items + 1] = { t = "q", id = id, estado = e } end
	end
	-- las del diario de esta zona aunque se cojan fuera
	for id, lq in pairs(ns.E.log) do
		local ya = false
		for _, it in ipairs(items) do if it.id == id then ya = true end end
		if not ya and self.filtro.activa and lq.cabecera == D.NombreZona(clave) then items[#items + 1] = { t = "q", id = id, estado = "activa" } end
	end
	table.sort(items, function(a, b)
		local oa, ob = ORDEN_EST[a.estado] or 9, ORDEN_EST[b.estado] or 9
		if oa ~= ob then return oa < ob end
		local qa, qb = D.Mision(a.id), D.Mision(b.id)
		return (qa.min or 0) < (qb.min or 0) or ((qa.min or 0) == (qb.min or 0) and a.id < b.id)
	end)
	self.lista:SetItems(items, true)
	self.cuenta:SetText(("%s%d disponibles|r · %d en curso · %d aún no · %d no · %s%d hechas|r"):format(HEX.accent, (cuenta.disponible or 0) + (cuenta.gris or 0),
		cuenta.activa or 0, cuenta.bajo or 0, (cuenta.no or 0) + (cuenta.evento or 0) + (cuenta.oculta or 0), HEX.good, cuenta.hecha or 0))
	if not W.ultimo then
		F:Reset()
		F:Texto("Elige una misión de la lista para ver su ficha.", 12, C.dim)
		F:Texto(HEX.faint .. "En la ficha: quién la da y dónde, objetivos con dónde conseguirlos, la cadena entera y la flecha hasta cada sitio.|r", 11)
	end
end

-------------------------------------------------------------------------------
-- Buscar
-------------------------------------------------------------------------------
local B = {}
Page("buscar", "Buscar", B, true)
function B:Build(f)
	self.edit = UI.Edit(f, 380, 26, "Nombre o número de misión, PNJ u objeto...")
	self.edit:SetPoint("TOPLEFT", 14, -12)
	self.edit.onChange = function(v) P.Pedir("buscar", 0.35, function() B:Buscar(v, true) end) end
	self.cuenta = UI.Text(f, 10, C.dim); self.cuenta:SetPoint("TOPLEFT", 14, -44)
	self.lista = UI.List(f, 24, FilaQ, PintaQ)
	self.lista:SetPoint("TOPLEFT", 14, -60); self.lista:SetPoint("BOTTOMLEFT", 14, 12); self.lista:SetWidth(380)
end
function B:Buscar(txt, desdeEdit)
	if not self.edit then return end
	if not desdeEdit then self.edit:SetText(txt or "") end
	local r = D.Buscar(txt or "", 80)
	local items = {}
	for _, x in ipairs(r.q) do items[#items + 1] = { t = "q", id = x.id, estado = L:Estado(x.id) } end
	for _, x in ipairs(r.n) do items[#items + 1] = { t = "n", id = x.id, nombre = x.nombre } end
	for _, x in ipairs(r.o) do items[#items + 1] = { t = "o", id = x.id, nombre = x.nombre } end
	for _, x in ipairs(r.i) do items[#items + 1] = { t = "i", id = x.id, nombre = x.nombre } end
	self.items = items
	self.lista:SetItems(items)
	self.cuenta:SetText(("%d misiones · %d PNJ · %d cosas del mundo · %d objetos"):format(#r.q, #r.n, #r.o, #r.i))
end
function B:Update()
	W.lista = self.lista
	if not self.items then F:Reset(); F:Texto("Escribe al menos dos letras. Sin tildes también vale.", 12, C.dim) end
end

-------------------------------------------------------------------------------
-- Viaje
-------------------------------------------------------------------------------
local V = {}
Page("viaje", "Viaje", V)
local VTIPO = { acepta = { "Aceptada", HEX.text }, entrega = { "Entregada", HEX.good }, abandona = { "Abandonada", HEX.bad }, nivel = { "¡Nivel %d!", HEX.accent } }
function V:Build(f)
	self.res = UI.Text(f, 11, C.text); self.res:SetPoint("TOPLEFT", 16, -14); self.res:SetPoint("RIGHT", -16, 0); self.res:SetJustifyH("LEFT")
	self.lista = UI.List(f, 22, function(r)
		r.bg = UI.Tex(r, "BACKGROUND", C.card); r.bg:SetPoint("TOPLEFT", 0, -1); r.bg:SetPoint("BOTTOMRIGHT", 0, 1)
		r.t = UI.Text(r, 10, C.faint); r.t:SetPoint("LEFT", 8, 0); r.t:SetWidth(110); r.t:SetJustifyH("LEFT")
		r.txt = UI.Text(r, 11); r.txt:SetPoint("LEFT", 122, 0); r.txt:SetPoint("RIGHT", -150, 0); r.txt:SetJustifyH("LEFT")
		r.z = UI.Text(r, 10, C.dim); r.z:SetPoint("RIGHT", -8, 0); r.z:SetWidth(140); r.z:SetJustifyH("RIGHT")
		r:SetScript("OnClick", function(s) if s.item.q and s.item.tipo ~= "nivel" then W:Detalle("q", s.item.q) end end)
	end, function(r, it)
		r.t:SetText(date("%d/%m %H:%M", it.t))
		local v = VTIPO[it.tipo] or { it.tipo, HEX.text }
		if it.tipo == "nivel" then r.txt:SetText(v[2] .. v[1]:format(it.q or 0) .. "|r")
		else
			local q = D.Mision(it.q)
			r.txt:SetText(v[2] .. v[1] .. ":|r " .. (q and q.nombre or ("misión " .. tostring(it.q))) .. HEX.faint .. "  (nivel " .. (it.nivel or "?") .. ")|r")
		end
		r.z:SetText(it.zona or "")
	end)
	self.lista:SetPoint("TOPLEFT", 16, -70); self.lista:SetPoint("BOTTOMRIGHT", -16, 12)
end
function V:Update()
	local v = P.pj.viaje
	local items = {}
	local hoy, semana, total = 0, 0, 0
	local t0 = time() - 86400
	for i = #v, 1, -1 do
		local e = v[i]
		items[#items + 1] = e
		if e.tipo == "entrega" then total = total + 1; if e.t > t0 then hoy = hoy + 1 end; if e.t > time() - 7 * 86400 then semana = semana + 1 end end
	end
	local hechas = 0
	for _ in pairs(P.pj.completas) do hechas = hechas + 1 end
	self.res:SetText(("%sMisiones hechas (según el servidor):|r %d     %sÚltimas 24 h:|r %d     %sÚltimos 7 días:|r %d     %sDesde que usas Quester:|r %d\n%sCada misión que aceptas, entregas o abandonas, y cada nivel, queda apuntado aquí con la hora y la zona.|r")
		:format(HEX.accent, hechas, HEX.accent, hoy, HEX.accent, semana, HEX.accent, total, HEX.faint))
	self.lista:SetItems(items, true)
end

-------------------------------------------------------------------------------
-- Ajustes
-------------------------------------------------------------------------------
local O = {}
Page("ajustes", "Ajustes", O)
local function Paso(f, x, y, ancho, get, set, fmt, min, max, step)
	local st = CreateFrame("Frame", nil, f); st:SetSize(ancho or 150, 22); st:SetPoint("TOPLEFT", x, y)
	st.bg = UI.Tex(st, "BACKGROUND", C.card); st.bg:SetAllPoints()
	local v = UI.Text(st, 11); v:SetPoint("CENTER")
	local function pinta() v:SetText(fmt(get())) end
	local mn = UI.Link(st, "<", 13, C.accent); mn:SetPoint("LEFT", 4, 0)
	local mx = UI.Link(st, ">", 13, C.accent); mx:SetPoint("RIGHT", -4, 0)
	mn:SetScript("OnClick", function() set(math.max(min, get() - step)); pinta() end)
	mx:SetScript("OnClick", function() set(math.min(max, get() + step)); pinta() end)
	pinta()
	st.Refresh = pinta
	return st
end
function O:Build(f)
	self.t = {}
	local db = P.db
	local function head(text, x, y) local t = UI.Text(f, 10, C.accent); t:SetPoint("TOPLEFT", x, y); t:SetText(text:upper()) end
	local function aviso() P.Avisar("ajustes") end
	local function tog(label, desc, tabla, clave, x, y, w)
		local t = UI.Toggle(f, label, desc, function() return tabla[clave] end, function(v) tabla[clave] = v; aviso() end, w or 300)
		t:SetPoint("TOPLEFT", x, y)
		self.t[#self.t + 1] = t
		return desc and 38 or 22
	end
	local x1, x2, x3 = 16, 316, 616
	local y = -12
	head("Mapa del mundo", x1, y); y = y - 18
	y = y - tog("Iconos en el mapa", nil, db.mapa, "activo", x1, y)
	y = y - tog("Misiones que puedes coger (!)", nil, db.mapa, "disponibles", x1, y)
	y = y - tog("También las de poca experiencia (grises)", nil, db.mapa, "grises", x1, y)
	y = y - tog("Diarias y repetibles", nil, db.mapa, "diarias", x1, y)
	y = y - tog("Misiones de eventos del mundo", nil, db.mapa, "eventos", x1, y)
	y = y - tog("Objetivos de tus misiones", nil, db.mapa, "objetivos", x1, y)
	y = y - tog("Dónde entregar las listas (?)", nil, db.mapa, "entregas", x1, y)
	y = y - tog("Dónde se entregan las que aún no acabaste", nil, db.mapa, "entregaAntes", x1, y)
	y = y - tog("Zonas de objetivo cuando no hay sitio exacto", nil, db.mapa, "zonas", x1, y)
	y = y - tog("Tus objetivos en el mapa del continente", nil, db.mapa, "continente", x1, y)
	y = y - 6
	local t = UI.Text(f, 11, C.dim); t:SetPoint("TOPLEFT", x1, y); t:SetText("Tamaño de los iconos")
	self.p1 = Paso(f, x1 + 150, y + 4, 120, function() return db.mapa.escala end, function(v) db.mapa.escala = v; aviso() end, function(v) return ("%d%%"):format(v * 100 + 0.5) end, 0.6, 2, 0.1)
	y = y - 28
	t = UI.Text(f, 11, C.dim); t:SetPoint("TOPLEFT", x1, y); t:SetText("Enseñar las de niveles más")
	self.p2 = Paso(f, x1 + 150, y + 4, 120, function() return db.mapa.proximas end, function(v) db.mapa.proximas = v; aviso() end, function(v) return v == 0 and "no" or ("+%d"):format(v) end, 0, 10, 1)
	y = y - 34
	head("Más cosas en el mapa", x1, y); y = y - 18
	local ex = db.mapa.extras
	y = y - tog("Cementerios de tu facción", nil, ex, "cementerio", x1, y)
	y = y - tog("Maestros de armas", nil, ex, "maestro", x1, y)
	y = y - tog("Hierbas (si eres herborista)", nil, ex, "hierba", x1, y)
	y = y - tog("Minerales (si eres minero)", nil, ex, "mineral", x1, y)
	y = y - tog("Hierbas y minerales sin tener el oficio", nil, ex, "sinOficio", x1, y)
	y = y - tog("Bancos de peces", nil, ex, "pesca", x1, y)

	y = -12
	head("Minimapa", x2, y); y = y - 18
	y = y - tog("Iconos en el minimapa", nil, db.minimapa, "activo", x2, y)
	y = y - tog("Misiones que puedes coger", nil, db.minimapa, "disponibles", x2, y)
	y = y - tog("Objetivos y entregas", nil, db.minimapa, "objetivos", x2, y)
	y = y - tog("Hierbas, minerales y peces", nil, db.minimapa, "extras", x2, y)
	t = UI.Text(f, 11, C.dim); t:SetPoint("TOPLEFT", x2, y - 4); t:SetText("Tamaño")
	self.p3 = Paso(f, x2 + 150, y, 120, function() return db.minimapa.escala end, function(v) db.minimapa.escala = v end, function(v) return ("%d%%"):format(v * 100 + 0.5) end, 0.6, 2, 0.1)
	y = y - 34
	head("Rastreador", x2, y); y = y - 18
	y = y - tog("Rastreador de Quester", nil, db.rastreador, "activo", x2, y)
	y = y - tog("Ocultar el de Blizzard", nil, db.rastreador, "sustituir", x2, y)
	y = y - tog("Distancia a cada misión", nil, db.rastreador, "distancia", x2, y)
	y = y - tog("Solo las que sigues", nil, db.rastreador, "soloSeguidas", x2, y)
	y = y - tog("Bloqueado (no se mueve)", nil, db.rastreador, "bloqueado", x2, y)
	t = UI.Text(f, 11, C.dim); t:SetPoint("TOPLEFT", x2, y - 4); t:SetText("Tamaño")
	self.p4 = Paso(f, x2 + 150, y, 120, function() return db.rastreador.escala end, function(v) db.rastreador.escala = v; aviso() end, function(v) return ("%d%%"):format(v * 100 + 0.5) end, 0.6, 2, 0.05)
	y = y - 28
	t = UI.Text(f, 11, C.dim); t:SetPoint("TOPLEFT", x2, y - 4); t:SetText("Ancho")
	self.p5 = Paso(f, x2 + 150, y, 120, function() return db.rastreador.ancho end, function(v) db.rastreador.ancho = v; aviso() end, function(v) return v .. " px" end, 180, 420, 10)
	y = y - 28
	t = UI.Text(f, 11, C.dim); t:SetPoint("TOPLEFT", x2, y - 4); t:SetText("Misiones como mucho")
	self.p6 = Paso(f, x2 + 150, y, 120, function() return db.rastreador.max end, function(v) db.rastreador.max = v; aviso() end, function(v) return tostring(v) end, 3, 25, 1)

	y = -12
	head("Flecha", x3, y); y = y - 18
	y = y - tog("Flecha de navegación", nil, db.flecha, "activo", x3, y, 270)
	y = y - tog("Saltar sola al siguiente objetivo", "Y poner en foco cada misión que aceptas si no hay otra.", db.flecha, "auto", x3, y, 270)
	t = UI.Text(f, 11, C.dim); t:SetPoint("TOPLEFT", x3, y - 4); t:SetText("Tamaño")
	self.p7 = Paso(f, x3 + 130, y, 120, function() return db.flecha.escala end, function(v) db.flecha.escala = v; ns.F:Colocar() end, function(v) return ("%d%%"):format(v * 100 + 0.5) end, 0.5, 2, 0.1)
	y = y - 34
	head("Automático (Mayús lo pausa)", x3, y); y = y - 18
	y = y - tog("Aceptar misiones", nil, db.auto, "aceptar", x3, y, 270)
	y = y - tog("Entregar misiones", "Nunca elige recompensa por ti.", db.auto, "entregar", x3, y, 270)
	y = y - tog("Saltar las grises", nil, db.auto, "saltarGrises", x3, y, 270)
	y = y - tog("Saltar las diarias", nil, db.auto, "saltarDiarias", x3, y, 270)
	y = y - tog("Saltar charla de una sola opción", nil, db.auto, "dialogo", x3, y, 270)
	y = y - 10
	head("Otros", x3, y); y = y - 18
	y = y - tog("Misiones en los tooltips", nil, db, "tooltips", x3, y, 270)
	y = y - tog("Compartir mi progreso con el grupo", nil, db.grupo, "compartir", x3, y, 270)
	y = y - tog("Aprender jugando", "Apunta quién da las misiones propias del servidor y dónde está.", db, "aprender", x3, y, 270)
	y = y - 10
	head("Letra y escala de esta ventana", x3, y)
	ns.Letra:Controls(f, x3, y - 18, { texto = C.text, tenue = C.dim, acento = C.accent, fondo = C.card }, true, 160)
end
function O:Update()
	for _, t in ipairs(self.t or {}) do t:Refresh() end
	for _, k in ipairs({ "p1", "p2", "p3", "p4", "p5", "p6", "p7" }) do if self[k] then self[k]:Refresh() end end
end

-------------------------------------------------------------------------------
-- Acerca de
-------------------------------------------------------------------------------
local A = {}
Page("acerca", "Acerca de", A)
function A:Build(f)
	local logo = f:CreateTexture(nil, "ARTWORK"); logo:SetTexture(UI.MEDIA .. "Logo"); logo:SetSize(84, 84); logo:SetPoint("TOPLEFT", 20, -16)
	local t = UI.Text(f, 18); t:SetPoint("TOPLEFT", logo, "TOPRIGHT", 14, -10); t:SetText("Pathwatch Quester " .. P.VERSION)
	local s = UI.Text(f, 11, C.dim); s:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -6); s:SetText("Creado por Don Arequipa - Líder de la Comunidad Wargames")
	local d = PathwatchQuesterDatos
	local n = { q = 0, n = 0, o = 0, i = 0 }
	for _ in pairs(d.Q) do n.q = n.q + 1 end
	for _ in pairs(d.N) do n.n = n.n + 1 end
	for _ in pairs(d.O) do n.o = n.o + 1 end
	for _ in pairs(d.I) do n.i = n.i + 1 end
	local b = UI.Text(f, 11, C.dim); b:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -18); b:SetPoint("RIGHT", -20, 0); b:SetJustifyH("LEFT")
	b:SetText(table.concat({
		HEX.text .. "Qué hace|r",
		"Iconos en el mapa y el minimapa: " .. HEX.accent .. "!|r misiones que puedes coger, " .. HEX.accent .. "?|r dónde entregar, espada = matar, bolsa = recoger, engranaje = usar, bandera = explorar, anillo = zona del objetivo.",
		"Rastreador propio con distancias y objeto de misión, flecha hasta el objetivo más cercano, tooltips con tu progreso y el de tu grupo,",
		"diario con las misiones de cada zona (y por qué no puedes coger alguna), buscador, cadenas de misiones, registro del viaje y aceptar/entregar solas.",
		" ",
		HEX.text .. "Órdenes|r",
		"/pwq (diario) · /pwq buscar <texto> · /pwq flecha · /pwq rastreador · /pwq viaje · /pwq ajustes · /pwq recolocar · /pwq hecha <id> · /pwq aprendido",
		" ",
		HEX.text .. "Base de datos|r  " .. HEX.faint .. "(" .. (d.version or "") .. ")|r",
		("%d misiones, %d PNJ, %d cosas del mundo y %d objetos de WotLK 3.3.5a, con nombres en español."):format(n.q, n.n, n.o, n.i),
		"Generada con herramientas propias a partir de la base de datos de AzerothCore (AGPL-3.0), los mapas del propio cliente y,",
		"para las misiones propias de UltimoWoW (Viajeros del tiempo...), la caché del juego. Lo que falta lo aprende jugando.",
		"Idea: Questie (rastreador de misiones de WoW Classic). Código, base de datos, arte y diseño de Pathwatch Quester hechos aparte.",
	}, "\n"))
end
function A:Update() end

-------------------------------------------------------------------------------
-- Ventana
-------------------------------------------------------------------------------
function W:Build()
	if self.f then return self.f end
	local db = P.db
	local f = CreateFrame("Frame", "PathwatchQuesterFrame", UIParent)
	self.f = f
	f:SetSize(db.w or 920, db.h or 620)
	f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true)
	f:EnableMouse(true); f:SetMovable(true); f:SetResizable(true)
	if f.SetMinResize then f:SetMinResize(900, 560) end
	if db.pos then f:SetPoint(db.pos[1], UIParent, db.pos[3], db.pos[4], db.pos[5]) else f:SetPoint("CENTER") end
	f.bg = UI.Tex(f, "BACKGROUND", C.bg, 0.97); f.bg:SetAllPoints()
	UI.Border(f, C.line); UI.Shadow(f, 18)
	tinsert(UISpecialFrames, "PathwatchQuesterFrame")
	local function save()
		local p, _, rp, x, y = f:GetPoint(1)
		db.pos = { p, nil, rp, x, y }; db.w, db.h = math.floor(f:GetWidth()), math.floor(f:GetHeight())
	end
	local head = CreateFrame("Frame", nil, f); head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(56)
	head.bg = UI.Tex(head, "BACKGROUND", C.rail); head.bg:SetAllPoints()
	head:EnableMouse(true); head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() f:StartMoving() end)
	head:SetScript("OnDragStop", function() f:StopMovingOrSizing(); save() end)
	local logo = head:CreateTexture(nil, "ARTWORK"); logo:SetTexture(UI.MEDIA .. "Logo"); logo:SetSize(42, 42); logo:SetPoint("LEFT", 10, 0)
	local t1 = UI.Text(head, 14); t1:SetPoint("TOPLEFT", logo, "TOPRIGHT", 8, -5); t1:SetText("Pathwatch")
	local t2 = UI.Text(head, 10, C.accent); t2:SetPoint("TOPLEFT", t1, "BOTTOMLEFT", 0, -3); t2:SetText("Quester")
	local close = UI.Link(head, "x", 16, C.dim); close:SetPoint("TOPRIGHT", -8, -6); close:SetScript("OnClick", function() f:Hide() end)
	self.tabs = {}
	local prev
	for _, key in ipairs(self.order) do
		local b = UI.Button(head, self.pages[key].title, nil, 28, "ghost")
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("LEFT", logo, "RIGHT", 110, 0) end
		b:SetScript("OnClick", function() W:Show(key) end)
		self.tabs[key] = b; prev = b
	end
	local hl = UI.Tex(head, "BORDER", C.line); hl:SetPoint("BOTTOMLEFT"); hl:SetPoint("BOTTOMRIGHT"); hl:SetHeight(1)
	self.body = CreateFrame("Frame", nil, f); self.body:SetPoint("TOPLEFT", 0, -56); self.body:SetPoint("BOTTOMRIGHT")
	-- panel de ficha (a la derecha en Zona y Buscar)
	local det = CreateFrame("Frame", nil, f)
	det:SetPoint("TOPLEFT", self.body, "TOPLEFT", 408, -10); det:SetPoint("BOTTOMRIGHT", self.body, "BOTTOMRIGHT", -12, 12)
	det.bg = UI.Tex(det, "BACKGROUND", C.rail); det.bg:SetAllPoints()
	UI.Border(det, C.line)
	local sf = F:Crear(det); sf:SetPoint("TOPLEFT", 4, -4); sf:SetPoint("BOTTOMRIGHT", -4, 4)
	self.det = det
	local grip = CreateFrame("Button", nil, f); grip:SetSize(14, 14); grip:SetPoint("BOTTOMRIGHT", -2, 2); grip:SetFrameLevel(f:GetFrameLevel() + 20)
	for i = 1, 3 do local tx = UI.Tex(grip, "OVERLAY", C.lineHi); tx:SetSize(i * 4, 1); tx:SetPoint("BOTTOMRIGHT", -2, 2 + (i - 1) * 4) end
	grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); save() end)
	f:SetScript("OnShow", function() W:Show(W.cur or "zona") end)
	ns.Letra:Add(f, { escala = true })
	f:Hide()
	return f
end

function W:Show(key)
	local f = self:Build()
	if self.cur and self.cur ~= key and self.pages[self.cur].frame then self.pages[self.cur].frame:Hide() end
	self.cur = key
	local pg = self.pages[key]
	if not pg.frame then
		pg.frame = CreateFrame("Frame", nil, self.body); pg.frame:SetAllPoints(self.body)
		pg:Build(pg.frame)
	end
	pg.frame:Show()
	UI.Show(self.det, pg.detalle)
	for k, b in pairs(self.tabs) do b:SetOn(k == key) end
	if not f:IsShown() then f:Show() return end
	pg:Update()
	if pg.detalle and self.ultimo then
		if self.ultimo[1] == "q" then self:FichaMision(self.ultimo[2]) else self:FichaEnt(self.ultimo[1], self.ultimo[2]) end
	end
end
function W:Toggle() local f = self:Build(); if f:IsShown() then f:Hide() else self:Show(self.cur or "zona") end end
local function Refrescar()
	if W.f and W.f:IsShown() and W.cur then
		local pg = W.pages[W.cur]
		pg:Update()
		if pg.detalle and W.ultimo then
			if W.ultimo[1] == "q" then W:FichaMision(W.ultimo[2]) else W:FichaEnt(W.ultimo[1], W.ultimo[2]) end
		end
	end
end
P.Escuchar("log", function() P.Pedir("ventana", 0.5, Refrescar) end)
P.Escuchar("estado", function() P.Pedir("ventana", 0.5, Refrescar) end)
