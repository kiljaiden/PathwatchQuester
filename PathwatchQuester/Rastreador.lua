--[[ Pathwatch Quester - Rastreador.lua
     Rastreador de misiones propio: agrupado por zona (o por distancia o nivel), con la distancia al objetivo más cercano,
     el botón del objeto de misión, la misión en foco marcada y quién recibe las que ya están listas.
     Clic: foco (flecha) · Mayús+clic: enlazar en el chat · Ctrl+clic: diario de Blizzard · Clic derecho: opciones.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D, K, UI = ns.P, ns.D, ns.K, ns.UI
local C, HEX = UI.C, UI.HEX
local R = { lineas = {}, items = {} }
ns.R = R

local oculto = CreateFrame("Frame"); oculto:Hide()
local function Blizzard()
	if InCombatLockdown() then R.pendienteBlizz = true; return end
	R.pendienteBlizz = nil
	if not WatchFrame then return end
	if P.db.rastreador.activo and P.db.rastreador.sustituir then
		WatchFrame:SetParent(oculto)
	elseif WatchFrame:GetParent() == oculto then
		WatchFrame:SetParent(UIParent)
	end
end

local function Linea(i)
	local l = R.lineas[i]
	if l then return l end
	l = CreateFrame("Button", nil, R.body)
	l:SetHeight(15)
	l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	l.hl = UI.Tex(l, "BACKGROUND", C.accent, 0.08); l.hl:SetAllPoints(); l.hl:Hide()
	l.txt = UI.Text(l, 11); l.txt:SetPoint("LEFT", 0, 0); l.txt:SetJustifyH("LEFT"); if l.txt.SetWordWrap then l.txt:SetWordWrap(false) end
	l.der = UI.Text(l, 10, C.faint); l.der:SetPoint("RIGHT", -2, 0); l.der:SetJustifyH("RIGHT")
	l.txt:SetPoint("RIGHT", l.der, "LEFT", -4, 0)
	l:SetScript("OnEnter", function(s) if s.q then s.hl:Show(); R:Tip(s) end end)
	l:SetScript("OnLeave", function(s) s.hl:Hide(); GameTooltip:Hide() end)
	l:SetScript("OnClick", function(s, b) R:Clic(s, b) end)
	R.lineas[i] = l
	return l
end

function R:Tip(l)
	local lq = ns.E.log[l.q]
	if not lq then return end
	GameTooltip:SetOwner(l, "ANCHOR_LEFT")
	GameTooltip:AddLine(lq.nombre, 1, 0.82, 0)
	local q = lq.bd
	if q then
		local xp = D.XP(q, UnitLevel("player"))
		if xp > 0 then GameTooltip:AddLine(("%d PX"):format(xp), 0.6, 0.6, 1) end
		for _, e in ipairs(q.fin) do
			local ent = D.Ent(e.t, e.id)
			if ent then GameTooltip:AddLine("Se entrega a: " .. ent.nombre, 0.8, 0.8, 0.8) end
		end
	end
	for _, o in ipairs(lq.obj) do GameTooltip:AddLine((o.hecho and "|cff5cdb75" or "|cffebeff5") .. o.texto .. "|r") end
	local g = ns.G and ns.G:Lineas(l.q)
	if g then for _, s in ipairs(g) do GameTooltip:AddLine(s) end end
	GameTooltip:AddLine("|cff5c6675Clic: flecha · Mayús+clic: al chat · Ctrl+clic: diario · Clic derecho: más|r")
	GameTooltip:Show()
end

function R:Clic(l, b)
	local lq = ns.E.log[l.q]
	if not lq then return end
	if b == "RightButton" then
		UI.Menu(l, {
			{ text = lq.nombre, title = true },
			{ text = ns.F.q == l.q and "Quitar el foco" or "Poner en foco (flecha)", func = function() if ns.F.q == l.q then ns.F:Quitar() else ns.F:Foco(l.q) end end },
			{ text = "Abrir en el diario de Quester", func = function() ns.W:Show("zona"); ns.W:Detalle("q", l.q) end },
			{ text = "Abrir en el diario del juego", func = function() R:AbrirBlizzard(lq) end },
			{ text = P.db.rastreador.plegadas[l.q] and "Desplegar" or "Plegar", func = function() P.db.rastreador.plegadas[l.q] = not P.db.rastreador.plegadas[l.q] or nil; R:Refrescar() end },
			{ text = "Compartir con el grupo", disabled = GetNumPartyMembers() == 0, func = function() SelectQuestLogEntry(lq.indice); QuestLogPushQuest() end },
			{ text = "Abandonar...", color = C.bad, func = function() SelectQuestLogEntry(lq.indice); SetAbandonQuest(); StaticPopup_Show("ABANDON_QUEST", GetAbandonQuestName()) end },
		}, 220)
	elseif IsShiftKeyDown() then
		local link = GetQuestLink(lq.indice)
		if link then ChatEdit_InsertLink(link) end
	elseif IsControlKeyDown() then
		R:AbrirBlizzard(lq)
	else
		if ns.F.q == l.q then ns.F:Quitar() else ns.F:Foco(l.q) end
	end
end

function R:AbrirBlizzard(lq)
	ShowUIPanel(QuestLogFrame)
	QuestLog_SetSelection(lq.indice)
	QuestLog_Update()
end

-------------------------------------------------------------------------------
-- Marco
-------------------------------------------------------------------------------
function R:Crear()
	if self.f then return end
	local db = P.db.rastreador
	local f = CreateFrame("Frame", "PathwatchQuesterRastreador", UIParent)
	self.f = f
	f:SetWidth(db.ancho or 250)
	f:SetFrameStrata("LOW")
	f:SetClampedToScreen(true); f:SetMovable(true)
	local head = CreateFrame("Button", nil, f)
	head:SetHeight(20); head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT")
	head:RegisterForDrag("LeftButton"); head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	head:SetScript("OnDragStart", function() if not P.db.rastreador.bloqueado then f:StartMoving() end end)
	head:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		local p, _, rp, x, y = f:GetPoint(1)
		P.db.rastreador.pos = { p, rp, x, y }
	end)
	head.bg = UI.Tex(head, "BACKGROUND", C.bg, 0.55); head.bg:SetAllPoints()
	head.line = UI.Tex(head, "BORDER", C.accent, 0.6); head.line:SetPoint("BOTTOMLEFT"); head.line:SetPoint("BOTTOMRIGHT"); head.line:SetHeight(1)
	head.logo = head:CreateTexture(nil, "ARTWORK"); head.logo:SetTexture(UI.MEDIA .. "Logo"); head.logo:SetSize(16, 16); head.logo:SetPoint("LEFT", 2, 0)
	head.txt = UI.Text(head, 11, C.accent); head.txt:SetPoint("LEFT", head.logo, "RIGHT", 4, 0)
	local mas = UI.Link(head, "-", 14, C.dim); mas:SetPoint("RIGHT", -4, 0)
	mas:SetScript("OnClick", function() P.db.rastreador.plegado = not P.db.rastreador.plegado; R:Refrescar() end)
	head.mas = mas
	local libro = UI.Link(head, "Diario", 10, C.dim); libro:SetPoint("RIGHT", mas, "LEFT", -8, 0)
	libro:SetScript("OnClick", function() ns.W:Toggle() end)
	head:SetScript("OnClick", function(s, b)
		if b ~= "RightButton" then return end
		local db = P.db.rastreador
		UI.Menu(s, {
			{ text = "Rastreador", title = true },
			{ text = "Ordenar por zona", checked = db.orden == "zona", func = function() db.orden = "zona"; R:Refrescar() end },
			{ text = "Ordenar por distancia", checked = db.orden == "distancia", func = function() db.orden = "distancia"; R:Refrescar() end },
			{ text = "Ordenar por nivel", checked = db.orden == "nivel", func = function() db.orden = "nivel"; R:Refrescar() end },
			{ text = "Solo las que sigues (Mayús+clic en el diario)", checked = db.soloSeguidas, func = function() db.soloSeguidas = not db.soloSeguidas; R:Refrescar() end },
			{ text = db.bloqueado and "Desbloquear (mover)" or "Bloquear", func = function() db.bloqueado = not db.bloqueado end },
			{ text = "Ajustes...", func = function() ns.W:Show("ajustes") end },
		}, 220)
	end)
	self.head = head
	self.body = CreateFrame("Frame", nil, f)
	self.body:SetPoint("TOPLEFT", 0, -22); self.body:SetPoint("TOPRIGHT", 0, -22); self.body:SetHeight(10)
	ns.Letra:Add(f, { escala = true })
	self:Colocar()
end

function R:Colocar()
	local f = self.f
	if not f then return end
	f:ClearAllPoints()
	local p = P.db.rastreador.pos
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -70, -230) end
	f:SetScale(P.db.rastreador.escala or 1)
	f:SetWidth(P.db.rastreador.ancho or 250)
end

-------------------------------------------------------------------------------
-- Botones de objeto de misión (seguros: solo se colocan fuera de combate)
-------------------------------------------------------------------------------
local function ItemBoton(i)
	local b = R.items[i]
	if b then return b end
	b = CreateFrame("Button", "PathwatchQuesterItem" .. i, UIParent, "SecureActionButtonTemplate")
	b:SetSize(22, 22)
	b:RegisterForClicks("AnyUp")
	b:SetAttribute("type", "item")
	b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.edge = UI.Border(b, C.accentDim)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints()
	b:SetScript("OnEnter", function(s) if s.link then GameTooltip:SetOwner(s, "ANCHOR_LEFT"); GameTooltip:SetHyperlink(s.link); GameTooltip:Show() end end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	R.items[i] = b
	return b
end

-------------------------------------------------------------------------------
-- Contenido
-------------------------------------------------------------------------------
local function Distancia(id)
	local best
	for _, p in ipairs(K.porMision[id] or {}) do
		if p.tipo ~= "entregarAntes" then
			local d = ns.Pos:Hacia(p.zona, p.x, p.y)
			if d and (not best or d < best) then best = d end
		end
	end
	return best
end
local function Metros(d)
	if not d then return "" end
	local m = d * 0.9144
	return m >= 1000 and ("%.1f km"):format(m / 1000) or ("%d m"):format(m)
end

function R:Refrescar()
	if not P.listo then return end
	self:Crear()
	Blizzard()
	local db = P.db.rastreador
	local f = self.f
	if not db.activo then f:Hide(); self:Items({}); return end
	f:Show()
	local _, num = GetNumQuestLogEntries()
	self.head.txt:SetText(("Misiones %d/%d"):format(num or 0, MAX_QUESTLOG_QUESTS or 25))
	self.head.mas.txt:SetText(db.plegado and "+" or "-")
	local lista = {}
	for id, lq in pairs(ns.E.log) do
		if not db.soloSeguidas or IsQuestWatched(lq.indice) then
			lq._dist = Distancia(id)
			lista[#lista + 1] = lq
		end
	end
	local zonaActual = GetRealZoneText()
	if db.orden == "distancia" then
		table.sort(lista, function(a, b) return (a._dist or 1e9) < (b._dist or 1e9) end)
	elseif db.orden == "nivel" then
		table.sort(lista, function(a, b) return a.nivel < b.nivel or (a.nivel == b.nivel and a.indice < b.indice) end)
	else
		table.sort(lista, function(a, b)
			local za, zb = a.cabecera == zonaActual, b.cabecera == zonaActual
			if za ~= zb then return za end
			return a.indice < b.indice
		end)
	end
	-- la misión en foco, siempre la primera
	for i, lq in ipairs(lista) do if lq.id == ns.F.q and i > 1 then tremove(lista, i); tinsert(lista, 1, lq); break end end
	local n, y = 0, 0
	local items = {}
	local function linea(texto, der, q, sangria, color)
		n = n + 1
		local l = Linea(n)
		l.q = q
		l:ClearAllPoints(); l:SetPoint("TOPLEFT", self.body, "TOPLEFT", sangria or 0, -y); l:SetPoint("RIGHT", self.body, "RIGHT", 0, 0)
		l.txt:SetText(texto); l.der:SetText(der or "")
		if color then UI.Color(l.txt, color) else UI.Color(l.txt, C.text) end
		l:Show()
		y = y + 15
		return l
	end
	if not db.plegado then
		local cab
		local mostradas = 0
		for _, lq in ipairs(lista) do
			if mostradas >= (db.max or 15) then
				linea(HEX.faint .. ("y %d más en el diario..."):format(#lista - mostradas) .. "|r", nil, nil, 4)
				break
			end
			mostradas = mostradas + 1
			if db.orden == "zona" and lq.cabecera ~= cab and lq.id ~= ns.F.q then
				cab = lq.cabecera
				y = y + 3
				linea(HEX.accent .. (cab or "") .. "|r", nil, nil, 0)
			end
			local q = lq.bd
			local col = ns.Mapa.Color({ nivel = lq.nivel })
			local foco = lq.id == ns.F.q and "|cffffcc47»|r " or ""
			local estado = lq.fallida and " |cffff6666(fallida)|r" or (lq.listo and " |cff5cdb75(lista)|r" or "")
			local tags = (lq.diaria and " |cff5aafff(diaria)|r") or ""
			local l = linea(foco .. col .. "[" .. lq.nivel .. (lq.tag and lq.tag ~= "" and "+" or "") .. "] " .. lq.nombre .. "|r" .. estado .. tags,
				db.distancia and Metros(lq._dist) or "", lq.id, 2)
			-- objeto de misión
			if GetQuestLogSpecialItemInfo then
				local link, icon = GetQuestLogSpecialItemInfo(lq.indice)
				if link then items[#items + 1] = { link = link, icon = icon, linea = l, indice = lq.indice } end
			end
			if not db.plegadas[lq.id] then
				if lq.listo then
					local quien
					if q then for _, e in ipairs(q.fin) do local ent = D.Ent(e.t, e.id); if ent then quien = ent.nombre; break end end end
					linea(HEX.good .. "· Entregar" .. (quien and (" a " .. quien) or "") .. "|r", nil, lq.id, 12)
				else
					for k, o in ipairs(lq.obj) do
						local c = o.hecho and C.good or (o.n > 0 and C.text or C.dim)
						linea("· " .. o.texto, nil, lq.id, 12, c)
					end
					if #lq.obj == 0 and q then
						linea(HEX.dim .. "· Habla con quien la recibe|r", nil, lq.id, 12)
					end
				end
			end
		end
		if #lista == 0 then linea(HEX.faint .. "No tienes misiones. Abre el mapa: los ! dorados son misiones que puedes coger.|r", nil, nil, 4) end
	end
	for i = n + 1, #self.lineas do self.lineas[i]:Hide() end
	self.body:SetHeight(math.max(1, y))
	f:SetHeight(22 + y)
	self:Items(items)
end

function R:Items(items)
	if InCombatLockdown() then self.pendienteItems = items; return end
	self.pendienteItems = nil
	for i, it in ipairs(items) do
		local b = ItemBoton(i)
		b.link = it.link
		b:SetAttribute("item", it.link)
		b.icon:SetTexture(it.icon)
		b:ClearAllPoints(); b:SetPoint("RIGHT", it.linea, "LEFT", -4, 0)
		b:SetScale(self.f:GetEffectiveScale() / UIParent:GetEffectiveScale())
		b:Show()
		local start, dur                                 -- sin «a and f()»: solo dejaría pasar el primer valor y dur sería nil
		if GetQuestLogSpecialItemCooldown then start, dur = GetQuestLogSpecialItemCooldown(it.indice) end
		if start and dur and b.cd.SetCooldown then b.cd:SetCooldown(start, dur) end
	end
	for i = #items + 1, #self.items do self.items[i]:Hide(); self.items[i]:ClearAllPoints() end
end

P.Escuchar("entrar", function()
	R:Refrescar()
	P.Every(1, function() if P.db.rastreador.activo and not P.db.rastreador.plegado then R:Refrescar() end end)
end)
P.Escuchar("log", function() P.Pedir("rastreador", 0.1, function() R:Refrescar() end) end)
P.Escuchar("foco", function() R:Refrescar() end)
P.Escuchar("ajustes", function() R:Colocar(); R:Refrescar() end)
P.On("PLAYER_REGEN_ENABLED", function()
	if R.pendienteBlizz then Blizzard() end
	if R.pendienteItems then R:Items(R.pendienteItems) end
end)

-- Sitios de las ventanas flotantes: JaidenUI+ los lee y los reparte para que nada se pise.
-- Cada uno: { id, nombre, ctx = "siempre"|"banda"|"jcj"|"mundo", w, h, marco(), esc(), leer(), poner(pos) }; pos = { punto, relativo, x, y } o nil (de serie)
do
	local E = _G.WargamesEstilo or {}; _G.WargamesEstilo = E; E.sitios = E.sitios or {}
	E.sitios.PathwatchQuester = function()
		if not P.db then return {} end
		local r, f = P.db.rastreador, P.db.flecha
		return {
			{ id = "rastreador", nombre = "Rastreador de misiones", ctx = "siempre", w = r.ancho or 250, h = 300, marco = function() return R.f end, esc = function() return r.escala or 1 end,
				leer = function() return r.pos end, poner = function(p) r.pos = p; R:Colocar() end },
			{ id = "flecha", nombre = "Flecha de misión", ctx = "mundo", w = 220, h = 110, marco = function() return ns.F and ns.F.f end, esc = function() return f.escala or 1 end,
				leer = function() return f.pos end, poner = function(p) f.pos = p; if ns.F then ns.F:Colocar() end end },
		}
	end
end
