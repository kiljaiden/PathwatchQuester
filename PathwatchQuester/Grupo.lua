--[[ Pathwatch Quester - Grupo.lua
     Comparte el progreso de tus misiones con el grupo (mensajes de accesorio, prefijo PWQ) y guarda el de los demás
     para enseñarlo en los tooltips y en el rastreador: «Ana: 3/8».
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P = ns.P
local G = { datos = {} }
ns.G = G
local PREFIJO = "PWQ"

local function Canal()
	if GetNumRaidMembers() > 0 then return "RAID" end
	if GetNumPartyMembers() > 0 then return "PARTY" end
end

local function Codificar(lq)
	local t = {}
	for k, o in ipairs(lq.obj) do t[k] = o.n .. "/" .. o.max .. (o.hecho and "!" or "") end
	return lq.id .. ":" .. table.concat(t, ",")
end

function G:Enviar(lista)
	if not P.db.grupo.compartir then return end
	local canal = Canal()
	if not canal then return end
	local msg = ""
	for _, lq in ipairs(lista) do
		local s = Codificar(lq)
		if #msg + #s + 1 > 240 then SendAddonMessage(PREFIJO, "P" .. msg, canal); msg = "" end
		msg = msg .. ";" .. s
	end
	if msg ~= "" then SendAddonMessage(PREFIJO, "P" .. msg, canal) end
end
function G:Todo()
	local l = {}
	for _, lq in pairs(ns.E.log) do l[#l + 1] = lq end
	SendAddonMessage(PREFIJO, "C", Canal() or "PARTY")
	self:Enviar(l)
end

P.On("CHAT_MSG_ADDON", function(prefijo, msg, canal, autor)
	if prefijo ~= PREFIJO or not autor or autor == UnitName("player") then return end
	local d = G.datos[autor] or {}
	G.datos[autor] = d
	local tipo = msg:sub(1, 1)
	if tipo == "C" then wipe(d)
	elseif tipo == "Q" then G:Todo()
	elseif tipo == "R" then d[tonumber(msg:sub(2)) or 0] = nil
	elseif tipo == "P" then
		for parte in msg:sub(2):gmatch("[^;]+") do
			local id, objs = parte:match("^(%d+):(.*)$")
			if id then
				local o = {}
				for n, m, h in objs:gmatch("(%d+)/(%d+)(!?)") do o[#o + 1] = { n = tonumber(n), max = tonumber(m), hecho = h == "!" } end
				d[tonumber(id)] = o
			end
		end
	end
end)

--- líneas «Nombre: 3/8» de los compañeros que llevan la misión
function G:Lineas(qid, nombreObj)
	local l
	for autor, d in pairs(self.datos) do
		local o = d[qid]
		if o and (UnitInParty(autor) or UnitInRaid(autor)) then
			local partes = {}
			for _, x in ipairs(o) do partes[#partes + 1] = (x.hecho and "|cff5cdb75" or "|cffebeff5") .. x.n .. "/" .. x.max .. "|r" end
			l = l or {}
			l[#l + 1] = "|cff947aff" .. autor .. "|r: " .. (#partes > 0 and table.concat(partes, "  ") or "|cff5cdb75lista|r")
		end
	end
	return l
end

P.Escuchar("log", function(cambios)
	local l = {}
	for _, c in ipairs(cambios or {}) do
		local lq = ns.E.log[c.id]
		if lq and (c.tipo == "progreso" or c.tipo == "acepta" or c.tipo == "lista") then l[#l + 1] = lq
		elseif (c.tipo == "entrega" or c.tipo == "abandona") and Canal() and P.db.grupo.compartir then SendAddonMessage(PREFIJO, "R" .. c.id, Canal()) end
	end
	if #l > 0 then G:Enviar(l) end
end)
P.On("PARTY_MEMBERS_CHANGED", function()
	if not P.listo or not Canal() then return end
	P.Pedir("grupo", 3, function() if Canal() then G:Todo(); SendAddonMessage(PREFIJO, "Q", Canal()) end end)
end)
P.Escuchar("entrar", function() if Canal() then P.After(5, function() G:Todo(); SendAddonMessage(PREFIJO, "Q", Canal()) end) end end)
