--[[ Pathwatch Quester - Tooltips.lua
     Añade a los tooltips de PNJ, objetos y cosas del mundo para qué misiones te sirven y cómo vas,
     qué misiones da un PNJ (que puedas coger) y el progreso de tus compañeros de grupo.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D = ns.P, ns.D
local T = {}
ns.T = T

local function NPCdeGUID(guid)
	if not guid then return end
	local tipo = tonumber(guid:sub(5, 5), 16)
	if not tipo then return end
	tipo = tipo % 8
	if tipo == 3 or tipo == 5 then return tonumber(guid:sub(7, 12), 16) end
end
T.NPCdeGUID = NPCdeGUID

local function Progreso(lq, ref)
	for _, lo in ipairs(lq.obj) do if lo.ref == ref then return lo end end
end

--- líneas para una entidad (t = "n" | "o" | "i", id)
function T.Lineas(t, id)
	local IX = D.Indices()
	local l, vistos = {}, {}
	local E = ns.E
	-- objetivo de misiones del diario
	local lista = (t == "n" and IX.objN[id]) or (t == "o" and IX.objO[id]) or (t == "i" and IX.objI[id]) or {}
	for _, qid in ipairs(lista) do
		local lq = E.log[qid]
		if lq and lq.bd and not vistos[qid] then
			vistos[qid] = true
			for _, o in ipairs(lq.bd.obj) do
				local es = (t == "n" and o.t == "m" and tContains(o.ids, id)) or (t == "o" and o.t == "o" and o.id == id) or (t == "i" and o.t == "i" and o.id == id)
				if es then
					local lo = Progreso(lq, o)
					local hecho = lo and lo.hecho
					l[#l + 1] = (hecho and "|cff5cdb75" or "|cffffcc47") .. lq.nombre .. "|r"
					if lo then l[#l + 1] = "   " .. (hecho and "|cff5cdb75" or "|cffebeff5") .. lo.texto .. "|r" end
					for _, s in ipairs(ns.G and ns.G:Lineas(qid, lo and lo.nombre) or {}) do l[#l + 1] = "   " .. s end
				end
			end
		end
	end
	-- objetos de misión que suelta este PNJ u objeto del mundo
	if t ~= "i" then
		for qid, lq in pairs(E.log) do
			if lq.bd and not lq.listo then
				for _, lo in ipairs(lq.obj) do
					local o = lo.ref
					if o and o.t == "i" and not lo.hecho then
						local it = D.Item(o.id)
						if it then
							for _, f in ipairs(t == "n" and it.pnj or it.obj) do
								if f.id == id then
									l[#l + 1] = "|cffffcc47" .. lq.nombre .. "|r"
									l[#l + 1] = "   |cffebeff5" .. lo.texto .. "|r" .. (f.ch and (" |cff8c99a8(%s%%)|r"):format(f.ch >= 10 and math.floor(f.ch + 0.5) or f.ch) or "")
									break
								end
							end
						end
					end
				end
			end
		end
	end
	-- misiones que da / recibe
	local clave = t .. id
	for _, qid in ipairs(IX.da[clave] or {}) do
		local estado = ns.L:Estado(qid)
		if estado == "disponible" or (estado == "gris" and P.db.mapa.grises) then
			local q = D.Mision(qid)
			l[#l + 1] = "|cffffcc47!|r " .. ns.Mapa.Color(q) .. "[" .. (q.nivel > 0 and q.nivel or "?") .. "] " .. q.nombre .. "|r"
		end
	end
	for _, qid in ipairs(IX.recibe[clave] or {}) do
		local lq = E.log[qid]
		if lq then l[#l + 1] = (lq.listo and "|cffffcc47?|r " or "|cff8c99a8? ") .. lq.nombre .. (lq.listo and " |cff5cdb75— entregar aquí|r" or " — se entrega aquí|r") end
	end
	if t == "i" then
		local it = D.Item(id)
		if it and it.mision > 0 then
			local q = D.Mision(it.mision)
			local estado = ns.L:Estado(it.mision)
			if q and estado ~= "hecha" then l[#l + 1] = "|cffffcc47!|r Empieza la misión: " .. q.nombre end
		end
	end
	return l
end

local function Anadir(tt, l)
	if #l == 0 then return end
	tt:AddLine(" ")
	tt:AddLine("|cffffcc47Pathwatch Quester|r")
	for _, s in ipairs(l) do tt:AddLine(s, 1, 1, 1, true) end
	tt:Show()
end

local function Unidad(tt)
	if not P.listo or not P.db.tooltips then return end
	local _, unit = tt:GetUnit()
	if not unit then return end
	local id = NPCdeGUID(UnitGUID(unit))
	if id then Anadir(tt, T.Lineas("n", id)) end
end
local function Item(tt)
	if not P.listo or not P.db.tooltips then return end
	local _, link = tt:GetItem()
	local id = link and tonumber(link:match("item:(%d+)"))
	if id then Anadir(tt, T.Lineas("i", id)) end
end

-- cosas del mundo: el tooltip solo trae el nombre; se busca entre los objetos que te sirven ahora
local nombresObj
local function IndiceObjetos()
	nombresObj = {}
	local E = ns.E
	local function add(id) local o = D.Objeto(id); if o then nombresObj[D.Normal(o.nombre)] = id end end
	for _, lq in pairs(E.log) do
		local q = lq.bd
		if q then
			for _, o in ipairs(q.obj) do
				if o.t == "o" then add(o.id)
				elseif o.t == "i" then local it = D.Item(o.id); if it then for _, f in ipairs(it.obj) do add(f.id) end end end
			end
			for _, e in ipairs(q.fin) do if e.t == "o" then add(e.id) end end
		end
	end
	for _, zl in pairs(ns.K.disp) do for _, p in ipairs(zl) do if p.ent and p.ent:sub(1, 1) == "o" then add(tonumber(p.ent:sub(2))) end end end
end
local function Mundo(tt)
	if not P.listo or not P.db.tooltips then return end
	if tt:GetUnit() or tt:GetItem() then return end
	if tt:GetOwner() ~= UIParent then return end
	local txt = _G[tt:GetName() .. "TextLeft1"]
	local nom = txt and txt:GetText()
	if not nom or tt.pwq == nom then return end
	if not nombresObj then IndiceObjetos() end
	local id = nombresObj[D.Normal(nom)]
	if id then tt.pwq = nom; Anadir(tt, T.Lineas("o", id)) end
end

P.Escuchar("entrar", function()
	GameTooltip:HookScript("OnTooltipSetUnit", Unidad)
	GameTooltip:HookScript("OnTooltipSetItem", Item)
	ItemRefTooltip:HookScript("OnTooltipSetItem", Item)
	GameTooltip:HookScript("OnShow", Mundo)
	GameTooltip:HookScript("OnHide", function(tt) tt.pwq = nil end)
end)
P.Escuchar("marcas", function() nombresObj = nil end)
