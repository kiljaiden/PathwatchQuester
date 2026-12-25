--[[ Pathwatch Quester - Minimapa.lua
     Los mismos puntos en el minimapa, con su radio según el zum, interior o exterior, y el minimapa girado o no.
     Solo los más cercanos (máximo configurable) para no llenarlo.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D, K, UI = ns.P, ns.D, ns.K, ns.UI
local MM = { pool = {}, usados = 0 }
ns.MM = MM

-- diámetro en yardas del minimapa en cada zum (3.3.5)
local FUERA = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local DENTRO = { [0] = 300, 240, 180, 120, 80, 50 }

local function Boton()
	local b = CreateFrame("Button", nil, Minimap)
	b:SetFrameStrata(Minimap:GetFrameStrata())
	b:SetFrameLevel(Minimap:GetFrameLevel() + 5)
	b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints()
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		local titulo, l
		if self.p.extra then titulo, l = ns.Mapa.LineasExtra(self.p.extra) else titulo, l = ns.Mapa.Lineas(self.p) end
		GameTooltip:AddLine(titulo, 1, 1, 1)
		for _, s in ipairs(l) do GameTooltip:AddLine(s, 1, 1, 1, true) end
		if self.dist then GameTooltip:AddLine(("|cff8c99a8a %d m|r"):format(self.dist * 0.9144)) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnClick", function(self)
		if self.p.extra then ns.F:Fijar({ zona = self.zona, x = self.p.x, y = self.p.y, titulo = (ns.Mapa.LineasExtra(self.p.extra)) }); return end
		local e = self.p.entradas[1]
		local titulo = ns.Mapa.Lineas(self.p)
		ns.F:Fijar({ zona = self.zona, x = self.p.x, y = self.p.y, titulo = (titulo:gsub("\n.*", "")), q = e.q })
	end)
	return b
end

local cand = {}
function MM:Actualizar()
	local db = P.db.minimapa
	local Pos = ns.Pos
	if not P.listo or not db.activo or not Pos.ok or not Minimap:IsVisible() then
		for i = 1, self.usados do self.pool[i]:Hide() end
		self.usados = 0
		return
	end
	local zoom = Minimap:GetZoom() or 0
	local dentro = IsIndoors and IsIndoors()
	local diam = (dentro and DENTRO or FUERA)[zoom] or 466
	local radio = diam / 2
	local escala = Minimap:GetWidth() / diam
	local girar = GetCVar("rotateMinimap") == "1"
	local f = girar and GetPlayerFacing() or 0
	local cs, sn = math.cos(f), math.sin(f)
	local cuadrado = GetMinimapShape and GetMinimapShape() == "SQUARE"
	wipe(cand)
	local function mirar(t, zona)
		if not t then return end
		for _, p in ipairs(t) do
			local esDisp = K.ES_DISP[p.tipo]
			if (esDisp and db.disponibles) or (not esDisp and db.objetivos) then
				if p.wx == nil then p.wx, p.wy, p.map = D.Mundo(zona, p.x, p.y); p.wx = p.wx or false end
				if p.wx and p.map == Pos.map and not p.inst then
					local dn, dw = p.wx - Pos.wx, p.wy - Pos.wy
					local d2 = dn * dn + dw * dw
					if d2 < (radio * 1.5) ^ 2 then cand[#cand + 1] = { p = p, zona = zona, dn = dn, dw = dw, d = math.sqrt(d2) } end
				end
			end
		end
	end
	local z = Pos.clave
	mirar(K.disp[z], z); mirar(K.act[z], z)
	-- nodos de recolección y bancos de peces en el minimapa (si están encendidos)
	if db.extras then
		for _, p in ipairs(D.Extras(z) or {}) do
			local t = p.e.tipo
			if (t == "hierba" or t == "mineral" or t == "pesca") and ns.Mapa.VerExtra(t, p.e) then
				if p.wx == nil then p.wx, p.wy, p.map = D.Mundo(z, p.x, p.y); p.wx = p.wx or false end
				if p.wx and p.map == Pos.map then
					local dn, dw = p.wx - Pos.wx, p.wy - Pos.wy
					local d2 = dn * dn + dw * dw
					if d2 < (radio * 1.5) ^ 2 then cand[#cand + 1] = { p = { tipo = t, x = p.x, y = p.y, extra = p.e, prio = 7 }, zona = z, dn = dn, dw = dw, d = math.sqrt(d2) } end
				end
			end
		end
	end
	table.sort(cand, function(a, b) return a.d < b.d end)
	local n = 0
	for _, c in ipairs(cand) do
		if n >= (db.max or 60) then break end
		local e, nn = -c.dw, c.dn          -- este, norte
		local sx, sy = e, nn
		if girar then sx = e * cs + nn * sn; sy = -e * sn + nn * cs end
		local fuera = cuadrado and (math.abs(sx) > radio or math.abs(sy) > radio) or (not cuadrado and c.d > radio)
		if not fuera then
			n = n + 1
			local b = self.pool[n]
			if not b then b = Boton(); self.pool[n] = b end
			local tam = 14 * (db.escala or 1) * ((c.p.prio or 9) >= 5 and 0.8 or 1)
			b.p, b.zona, b.dist = c.p, c.zona, c.d
			b:SetSize(tam, tam)
			b.tex:SetTexture(UI.MEDIA .. (K.ICONO[c.p.tipo] or "Disponible"))
			b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", sx * escala, sy * escala)
			b:Show()
		end
	end
	for i = n + 1, self.usados do self.pool[i]:Hide() end
	self.usados = n
end

P.Escuchar("entrar", function() P.Every(0.1, function() MM:Actualizar() end) end)
