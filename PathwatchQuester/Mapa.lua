--[[ Pathwatch Quester - Mapa.lua
     Iconos en el mapa del mundo (zonas, plantas de mazmorra y, más pequeños, en el mapa del continente).
     Pasa el ratón para ver las misiones de cada punto; clic izquierdo pone la flecha, clic derecho abre el diario.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D, K, UI = ns.P, ns.D, ns.K, ns.UI
local M = { pool = {}, usados = 0 }
ns.Mapa = M
local MEDIA = UI.MEDIA

local capa
local function Capa()
	if capa then return capa end
	capa = CreateFrame("Frame", "PathwatchQuesterCapaMapa", WorldMapButton)
	capa:SetAllPoints(WorldMapDetailFrame)
	capa:SetFrameLevel(WorldMapButton:GetFrameLevel() + 6)
	return capa
end

-------------------------------------------------------------------------------
-- Texto del tooltip de un punto (lo comparten mapa, minimapa y flecha)
-------------------------------------------------------------------------------
local function Color(q)
	local c = GetQuestDifficultyColor(ns.L.NivelReal(q))
	return ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255)
end
M.Color = Color
function M.Lineas(p)
	local l = {}
	local ent = p.ent and D.Ent(p.ent:sub(1, 1), tonumber(p.ent:sub(2)))
	local titulo = ent and ent.nombre or (p.ent and p.ent:sub(1, 3) == "poi" and "Zona del objetivo") or (p.ent and p.ent:sub(1, 1) == "e" and "Lugar que explorar") or "Pathwatch Quester"
	if ent and ent.sub then titulo = titulo .. " |cff8c99a8<" .. ent.sub .. ">|r" end
	if p.inst then titulo = titulo .. "\n|cffffbd42Dentro de " .. (D.Instancia(p.inst) or "la instancia") .. "|r" end
	local vistos = {}
	for _, e in ipairs(p.entradas) do
		local clave = e.tipo .. e.q .. (e.k or "")
		if not vistos[clave] then
			vistos[clave] = true
			local q = D.Mision(e.q)
			if q then
				local nom = Color(q) .. "[" .. (q.nivel > 0 and q.nivel or "?") .. "] " .. q.nombre .. "|r"
				if K.ES_DISP[e.tipo] then
					local extra = e.tipo == "bajo" and (" |cffff6666(nivel " .. q.min .. ")|r") or (q.evento and " |cffff78cd(evento)|r") or (q.jcj and " |cffeb463c(JcJ)|r")
						or (q.diaria and " |cff5aafff(diaria)|r") or (e.tipo == "pista" and " |cffffcc47(te lleva a otra misión)|r") or (q.grupal and " |cffffbd42(grupo)|r") or ""
					l[#l + 1] = "|cffffcc47!|r " .. nom .. extra
				elseif K.ES_ENTREGA[e.tipo] then
					l[#l + 1] = "|cffffcc47?|r " .. nom .. " |cff5cdb75— entregar|r"
				elseif e.tipo == "entregarAntes" then
					l[#l + 1] = "|cff8c99a8? " .. q.nombre .. " — se entrega aquí|r"
				else
					local lq = ns.E.log[e.q]
					local lo = lq and lq.obj[e.k]
					local txt = lo and lo.texto or ""
					if e.ch then txt = txt .. (" |cff8c99a8(%s%%)|r"):format(e.ch >= 10 and math.floor(e.ch + 0.5) or e.ch) end
					if e.vende then txt = txt .. " |cff8c99a8(se compra aquí)|r" end
					if e.tipo == "h" then txt = txt .. " |cff78c8ff(habla con él o úsalo)|r" end
					l[#l + 1] = nom
					if txt ~= "" then l[#l + 1] = "   |cffebeff5" .. txt .. "|r" end
				end
			end
		end
	end
	return titulo, l
end

local function Tip(self)
	local tt = WorldMapTooltip or GameTooltip
	tt:SetOwner(self, "ANCHOR_RIGHT")
	local titulo, l = M.Lineas(self.p)
	tt:AddLine(titulo, 1, 1, 1)
	for _, s in ipairs(l) do tt:AddLine(s, 1, 1, 1, true) end
	tt:AddLine("|cff5c6675Clic: flecha hasta aquí · Clic derecho: abrir en el diario|r")
	tt:Show()
end

local function Boton()
	local b = CreateFrame("Button", nil, Capa())
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints()
	b:SetScript("OnEnter", Tip)
	b:SetScript("OnLeave", function() (WorldMapTooltip or GameTooltip):Hide() end)
	b:SetScript("OnClick", function(self, boton)
		local e = self.p.entradas[1]
		if boton == "RightButton" then
			ns.W:Show("zona"); ns.W:Detalle("q", e.q)
		else
			local titulo = M.Lineas(self.p)
			ns.F:Fijar({ zona = self.zona, x = self.p.x, y = self.p.y, titulo = (titulo:gsub("\n.*", "")), q = e.q })
		end
	end)
	return b
end

function M:Pintar()
	if not P.listo then return end
	local c = Capa()
	for i = 1, self.usados do self.pool[i]:Hide() end
	self.usados = 0
	if not P.db.mapa.activo or not WorldMapFrame:IsShown() then self:PintarExtras(nil); return end
	local clave = ns.Pos.ClaveMapa()
	local z = D.Zona(clave)
	local w, h = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
	local esc = P.db.mapa.escala or 1
	local function poner(p, x, y, tam, zona)
		self.usados = self.usados + 1
		local b = self.pool[self.usados]
		if not b then b = Boton(); self.pool[self.usados] = b end
		b.p, b.zona = p, zona
		b:SetSize(tam, tam)
		b.tex:SetTexture(MEDIA .. (K.ICONO[p.tipo] or "Disponible"))
		b:ClearAllPoints(); b:SetPoint("CENTER", c, "TOPLEFT", x * w, -y * h)
		b:SetFrameLevel(c:GetFrameLevel() + 10 - (p.prio or 9))
		b:Show()
	end
	local function lista(t, zona, conv, tam)
		if not t then return end
		for _, p in ipairs(t) do
			local x, y = p.x, p.y
			if conv then x, y = conv(x, y) end
			if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then poner(p, x, y, tam * (p.tipo == "poi" and 1.3 or 1) * ((p.prio or 9) >= 5 and 0.8 or 1), zona) end
		end
	end
	local cont = GetCurrentMapContinent and GetCurrentMapContinent() or 0
	if z and z.ancho ~= 0 and cont > 0 and (GetCurrentMapZone and GetCurrentMapZone() or 0) == 0 then
		-- continente: los puntos de tus misiones en todas sus zonas, pequeños
		self:PintarExtras(nil)
		if not P.db.mapa.continente then return end
		for _, zona in ipairs(D.ZonasDeMapa(z.map)) do
			if zona ~= clave then
				local conv = function(x, y) local wx, wy = D.Mundo(zona, x, y); if wx then return D.Pct(clave, wx, wy) end end
				lista(K.act[zona], zona, conv, 13 * esc)
			end
		end
		return
	end
	self:PintarExtras(clave, w, h)
	lista(K.disp[clave], clave, nil, 20 * esc)
	lista(K.act[clave], clave, nil, 20 * esc)
end

-------------------------------------------------------------------------------
-- Extras: cementerios, maestros de armas, hierbas, minerales y bancos de peces
-------------------------------------------------------------------------------
local NOMBRE_EXTRA = { cementerio = "Cementerio", maestro = "Maestro de armas", hierba = "Hierba", mineral = "Mineral", pesca = "Banco de peces" }
M.NOMBRE_EXTRA = NOMBRE_EXTRA
function M.LineasExtra(e)
	local l = {}
	if e.tipo == "hierba" or e.tipo == "mineral" then
		local nivel = math.max(1, tonumber(e.det) or 0)
		local mio = ns.Oficio and ns.Oficio(e.tipo) or 0
		l[#l + 1] = (nivel > mio and "|cffff6666" or "|cff5cdb75") .. "Necesita " .. nivel .. " en " .. (e.tipo == "hierba" and "Herboristería" or "Minería") .. " (tienes " .. mio .. ")|r"
	elseif e.tipo == "maestro" then
		l[#l + 1] = "|cff8c99a8Enseña a usar armas nuevas|r"
	end
	return (e.tipo == "cementerio" and "Cementerio" or e.nombre) .. (e.tipo == "maestro" and (" |cff8c99a8<" .. (e.det or "") .. ">|r") or ""), l
end
--- ¿se enseña este tipo de extra? (ajuste y, para hierbas y minerales, tener el oficio)
function M.VerExtra(tipo, e)
	local x = P.db.mapa.extras or {}
	if not x[tipo] then return false end
	if tipo == "hierba" or tipo == "mineral" then return (ns.Oficio and ns.Oficio(tipo) or 0) > 0 or x.sinOficio end
	if (tipo == "cementerio" or tipo == "maestro") and e and e.fac and e.fac ~= "" and e.fac ~= "AH" then return e.fac:upper():find(ns.L.faccion or "A", 1, true) ~= nil end
	return true
end

-- nivel de Herboristería / Minería del personaje (0 si no la tiene)
do
	local cache, cuando = {}, 0
	local nombres
	function ns.Oficio(tipo)
		if not nombres then nombres = { hierba = GetSpellInfo(2366), mineral = GetSpellInfo(2575) } end
		if GetTime() - cuando > 5 then
			wipe(cache); cuando = GetTime()
			for i = 1, GetNumSkillLines() do
				local nom, cab, _, rango = GetSkillLineInfo(i)
				if not cab and nom then
					for k, n in pairs(nombres) do if n and nom == n then cache[k] = rango end end
				end
			end
		end
		return cache[tipo] or 0
	end
end

local function TipExtra(self)
	local tt = WorldMapTooltip or GameTooltip
	tt:SetOwner(self, "ANCHOR_RIGHT")
	local titulo, l = M.LineasExtra(self.e)
	tt:AddLine(titulo, 1, 1, 1)
	for _, s in ipairs(l) do tt:AddLine(s, 1, 1, 1, true) end
	tt:AddLine("|cff5c6675Clic: flecha hasta aquí|r")
	tt:Show()
end
M.poolX, M.usadosX = {}, 0
function M:PintarExtras(clave, w, h)
	for i = 1, self.usadosX do self.poolX[i]:Hide() end
	self.usadosX = 0
	if not clave or not P.db.mapa.activo then return end
	local lista = D.Extras(clave)
	if not lista then return end
	local tam = 14 * (P.db.mapa.escala or 1)
	for _, p in ipairs(lista) do
		if M.VerExtra(p.e.tipo, p.e) then
			self.usadosX = self.usadosX + 1
			local b = self.poolX[self.usadosX]
			if not b then
				b = CreateFrame("Button", nil, Capa())
				b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints()
				b:SetScript("OnEnter", TipExtra)
				b:SetScript("OnLeave", function() (WorldMapTooltip or GameTooltip):Hide() end)
				b:SetScript("OnClick", function(self) ns.F:Fijar({ zona = self.zona, x = self.p.x, y = self.p.y, titulo = (M.LineasExtra(self.e)) }) end)
				self.poolX[self.usadosX] = b
			end
			b.p, b.e, b.zona = p, p.e, clave
			b:SetSize(tam, tam)
			b.tex:SetTexture(MEDIA .. K.ICONO[p.e.tipo])
			b:ClearAllPoints(); b:SetPoint("CENTER", Capa(), "TOPLEFT", p.x * w, -p.y * h)
			b:SetFrameLevel(Capa():GetFrameLevel() + 1)
			b:Show()
		end
	end
end

P.Escuchar("entrar", function()
	P.On("WORLD_MAP_UPDATE", function() P.Pedir("mapa", 0.05, function() M:Pintar() end) end)
	WorldMapFrame:HookScript("OnShow", function() M:Pintar() end)
end)
P.Escuchar("marcas", function() if WorldMapFrame:IsShown() then P.Pedir("mapa", 0.05, function() M:Pintar() end) end end)
