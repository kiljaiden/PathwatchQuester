--[[ Pathwatch Quester - Flecha.lua
     Flecha de navegación: apunta al objetivo más cercano de la misión en foco (o a un punto que elijas en el mapa),
     con la distancia y, al llegar, salta sola al siguiente objetivo.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D, K, UI = ns.P, ns.D, ns.K, ns.UI
local C = UI.C
local F = {}
ns.F = F

-- gira una textura cuadrada (con margen transparente) alrededor de su centro
local function Girar(t, a)
	local c, s = math.cos(a) * 0.5, math.sin(a) * 0.5
	t:SetTexCoord(0.5 - c + s, 0.5 - s - c, 0.5 - c - s, 0.5 - s + c, 0.5 + c + s, 0.5 + s - c, 0.5 + c - s, 0.5 + s + c)
end

function F:Crear()
	if self.f then return self.f end
	local f = CreateFrame("Button", "PathwatchQuesterFlecha", UIParent)
	self.f = f
	f:SetSize(150, 104)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
	f:RegisterForClicks("RightButtonUp")
	f:SetScript("OnDragStart", function(s) if not IsShiftKeyDown() and P.db.flecha.bloqueada then return end; s:StartMoving() end)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local p, _, rp, x, y = s:GetPoint(1)
		P.db.flecha.pos = { p, rp, x, y }
	end)
	f.arrow = f:CreateTexture(nil, "ARTWORK"); f.arrow:SetSize(64, 64); f.arrow:SetPoint("TOP", 0, 0)
	f.arrow:SetTexture(UI.MEDIA .. "Flecha")
	f.dist = UI.Text(f, 13, C.text); f.dist:SetPoint("TOP", f.arrow, "BOTTOM", 0, 2)
	f.nombre = UI.Text(f, 11, C.accent); f.nombre:SetPoint("TOP", f.dist, "BOTTOM", 0, -2); f.nombre:SetWidth(220)
	f.nombre:SetJustifyH("CENTER")
	f.sub = UI.Text(f, 10, C.dim); f.sub:SetPoint("TOP", f.nombre, "BOTTOM", 0, -1); f.sub:SetWidth(220); f.sub:SetJustifyH("CENTER")
	f:SetScript("OnClick", function(s)
		UI.Menu(s, {
			{ text = "Flecha", title = true },
			{ text = "Siguiente objetivo más cercano", func = function() F.saltar = (F.saltar or 0) + 1; F:Elegir(true) end },
			{ text = "Abrir la misión en el diario", disabled = not F.q, func = function() ns.W:Show("zona"); ns.W:Detalle("q", F.q) end },
			{ text = "Quitar el foco", func = function() F:Quitar() end },
			{ text = P.db.flecha.bloqueada and "Desbloquear (mover)" or "Bloquear", func = function() P.db.flecha.bloqueada = not P.db.flecha.bloqueada end },
			{ text = "Ocultar la flecha", func = function() P.db.flecha.activo = false; F:Actualizar() end },
		}, 200)
	end)
	f:SetScript("OnEnter", function(s)
		GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(F.titulo or "Pathwatch Quester", 1, 0.8, 0.28)
		if F.obj then GameTooltip:AddLine(F.obj, 1, 1, 1, true) end
		GameTooltip:AddLine("|cff5c6675Arrastra para moverla · Clic derecho: opciones|r")
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local acc = 0
	f:SetScript("OnUpdate", function(_, el)
		acc = acc + el
		if acc < 0.033 then return end
		acc = 0
		F:Tick()
	end)
	ns.Letra:Add(f, { escala = true })
	self:Colocar()
	f:Hide()
	return f
end

function F:Colocar()
	local f = self.f
	if not f then return end
	f:ClearAllPoints()
	local p = P.db.flecha.pos
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -120) end
	f:SetScale(P.db.flecha.escala or 1)
end

--- objetivo fijo: { zona, x, y, titulo, q }
function F:Fijar(t)
	self.manual = t
	self.q = t.q
	if t.q and ns.E.log[t.q] then P.pj.foco = t.q end
	self:Actualizar()
	PlaySound("igMainMenuOptionCheckBoxOn")
end
--- seguir una misión (el objetivo más cercano)
function F:Foco(q)
	self.manual = nil
	self.q = q
	P.pj.foco = q
	self.saltar = 0
	self:Elegir(true)
	self:Actualizar()
	P.Avisar("foco", q)
end
function F:Quitar()
	self.manual, self.q, self.destino = nil, nil, nil
	P.pj.foco = nil
	self:Actualizar()
	P.Avisar("foco", nil)
end
function F:Alternar()
	P.db.flecha.activo = not P.db.flecha.activo
	self:Actualizar()
	P.Print(P.db.flecha.activo and "flecha activada." or "flecha oculta.")
end

--- elige el punto más cercano de la misión en foco
function F:Elegir(forzar)
	if self.manual then self.destino = self.manual; return end
	local q = self.q
	if not q or not ns.E.log[q] then self.destino = nil; return end
	local pts = K.porMision[q] or {}
	local Pos = ns.Pos
	local lista = {}
	for _, p in ipairs(pts) do
		if p.tipo ~= "entregarAntes" and not p.inst then
			local d = Pos:Hacia(p.zona, p.x, p.y)
			lista[#lista + 1] = { p = p, d = d or 1e9 }
		end
	end
	if #lista == 0 then for _, p in ipairs(pts) do lista[#lista + 1] = { p = p, d = Pos:Hacia(p.zona, p.x, p.y) or 1e9 } end end
	table.sort(lista, function(a, b) return a.d < b.d end)
	local elegido = lista[1 + ((self.saltar or 0) % math.max(1, #lista))]
	if not elegido then self.destino = nil; return end
	local p = elegido.p
	local lq = ns.E.log[q]
	local lo = p.k and p.k > 0 and lq and lq.obj[p.k]
	local ent = p.ent and D.Ent(p.ent:sub(1, 1), tonumber(p.ent:sub(2)))
	self.destino = { zona = p.zona, x = p.x, y = p.y, titulo = lq and lq.nombre or "", obj = lo and lo.texto or (p.tipo == "entregar" and "Entregar") or nil,
		ent = ent and ent.nombre }
end

function F:Tick()
	local f, d = self.f, self.destino
	if not d then return end
	local Pos = ns.Pos
	local dist, ang = Pos:Hacia(d.zona, d.x, d.y)
	self.titulo, self.obj = d.titulo, d.obj
	f.nombre:SetText(d.ent or d.titulo or "")
	f.sub:SetText(d.ent and (d.obj or d.titulo) or (d.obj or ""))
	if not dist then
		f.arrow:SetTexture(UI.MEDIA .. "Flecha"); f.arrow:SetVertexColor(0.5, 0.5, 0.5); Girar(f.arrow, 0)
		f.dist:SetText("En " .. D.NombreZona(d.zona))
		return
	end
	if dist < 10 then
		f.arrow:SetTexture(UI.MEDIA .. "Llegada"); f.arrow:SetVertexColor(1, 1, 1); f.arrow:SetTexCoord(0, 1, 0, 1)
		f.dist:SetText("¡Has llegado!")
		if P.db.flecha.auto and not self.manual and not self.llego then
			self.llego = GetTime()
		elseif self.llego and GetTime() - self.llego > 4 then
			self.llego = nil; self.saltar = (self.saltar or 0) + 1; self:Elegir(true)
		end
		return
	end
	self.llego = nil
	local rel = ang - (GetPlayerFacing() or 0)
	f.arrow:SetTexture(UI.MEDIA .. "Flecha")
	-- color: de rojo (de espaldas) a verde (de frente)
	local frente = (math.cos(rel) + 1) / 2
	f.arrow:SetVertexColor(1 - frente * 0.6, 0.55 + frente * 0.45, 0.35 + frente * 0.1)
	Girar(f.arrow, rel)
	local m = dist * 0.9144
	f.dist:SetText(m >= 1000 and ("%.1f km"):format(m / 1000) or ("%d m"):format(m))
end

function F:Actualizar()
	local f = self:Crear()
	if not P.db.flecha.activo or (not self.manual and not self.q) then f:Hide(); return end
	if not self.manual then self:Elegir() else self.destino = self.manual end
	if self.destino then f:Show() else f:Hide() end
end

P.Escuchar("entrar", function()
	F:Crear()
	if P.pj.foco then F.q = P.pj.foco end
	P.Every(1, function() if F.q and not F.manual then F:Elegir() end end)
	F:Actualizar()
end)
P.Escuchar("marcas", function() if F.q then F:Elegir(); F:Actualizar() end end)
P.Escuchar("log", function(cambios)
	for _, c in ipairs(cambios or {}) do
		if (c.tipo == "entrega" or c.tipo == "abandona") and (c.id == F.q) then F:Quitar() end
		if c.tipo == "acepta" and P.db.flecha.auto and not F.q then F:Foco(c.id) end
	end
end)
