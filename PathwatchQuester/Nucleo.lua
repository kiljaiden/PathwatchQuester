--[[ Pathwatch Quester - Nucleo.lua
     Ajustes, eventos, temporizadores, avisos entre módulos y órdenes de chat.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local P = { VERSION = GetAddOnMetadata(ADDON, "Version") or "1.0.0" }
ns.P = P

P.DEFAULTS = {
	mapa = { activo = true, disponibles = true, grises = false, proximas = 0, objetivos = true, entregas = true, entregaAntes = true,
		diarias = true, eventos = false, escala = 1, continente = true, zonas = true,
		extras = { cementerio = false, maestro = true, hierba = true, mineral = true, pesca = false, sinOficio = false } },
	minimapa = { activo = true, escala = 1, disponibles = true, objetivos = true, max = 60, extras = true },
	rastreador = { activo = true, sustituir = true, orden = "zona", distancia = true, bloqueado = false, escala = 1, max = 15,
		soloSeguidas = false, plegado = false, plegadas = {}, ancho = 250 },
	flecha = { activo = true, auto = true, escala = 1 },
	tooltips = true,
	auto = { aceptar = false, entregar = false, dialogo = false, saltarDiarias = false, saltarGrises = true },
	grupo = { compartir = true },
	avisos = { progreso = true, sonido = true },
	letra = {},
	ocultas = {},
	aprender = true,
	aprendido = { q = {}, n = {}, o = {} },
}
P.DEFAULTS_PJ = { completas = {}, diarias = {}, viaje = {}, foco = nil, marcadas = {} }

local function Mezclar(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			Mezclar(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end

function P.Print(...)
	local t = {}
	for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
	DEFAULT_CHAT_FRAME:AddMessage("|cffffcc47Pathwatch Quester:|r " .. table.concat(t, " "))
end

-------------------------------------------------------------------------------
-- Eventos y avisos entre módulos
-------------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers, oyentes = {}, {}
function P.On(ev, fn)
	if not handlers[ev] then handlers[ev] = {}; frame:RegisterEvent(ev) end
	tinsert(handlers[ev], fn)
end
frame:SetScript("OnEvent", function(_, ev, ...)
	for _, fn in ipairs(handlers[ev]) do
		local ok, err = pcall(fn, ...)
		if not ok then geterrorhandler()(err) end
	end
end)
function P.Escuchar(nombre, fn) oyentes[nombre] = oyentes[nombre] or {}; tinsert(oyentes[nombre], fn) end
function P.Avisar(nombre, ...)
	for _, fn in ipairs(oyentes[nombre] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then geterrorhandler()(err) end
	end
end

-------------------------------------------------------------------------------
-- Temporizadores: After (una vez), Every (repetido), Pedir (agrupa llamadas seguidas)
-------------------------------------------------------------------------------
local timers, pedidos = {}, {}
local reloj = CreateFrame("Frame")
reloj:SetScript("OnUpdate", function(_, el)
	local now = GetTime()
	for i = #timers, 1, -1 do
		local t = timers[i]
		if now >= t.at then
			if t.every then t.at = now + t.every else tremove(timers, i) end
			local ok, err = pcall(t.fn)
			if not ok then geterrorhandler()(err) end
		end
	end
	-- primero se apartan los que tocan y después se ejecutan: una tarea puede pedir otra (nueva clave en la tabla)
	-- y añadir claves mientras se recorre con pairs rompe el recorrido («invalid key to 'next'»)
	local listos
	for k, t in pairs(pedidos) do
		if now >= t.at then listos = listos or {}; listos[#listos + 1] = k end
	end
	if not listos then return end
	for _, k in ipairs(listos) do
		local t = pedidos[k]
		pedidos[k] = nil
		if t then
			local ok, err = pcall(t.fn)
			if not ok then geterrorhandler()(err) end
		end
	end
end)
function P.After(s, fn) tinsert(timers, { at = GetTime() + s, fn = fn }) end
function P.Every(s, fn) local t = { at = GetTime() + s, every = s, fn = fn }; tinsert(timers, t); return t end
function P.Pedir(clave, s, fn) if not pedidos[clave] then pedidos[clave] = { at = GetTime() + s, fn = fn } end end

-------------------------------------------------------------------------------
-- Arranque
-------------------------------------------------------------------------------
P.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	PathwatchQuesterDB = Mezclar(type(PathwatchQuesterDB) == "table" and PathwatchQuesterDB or {}, P.DEFAULTS)
	PathwatchQuesterCharDB = Mezclar(type(PathwatchQuesterCharDB) == "table" and PathwatchQuesterCharDB or {}, P.DEFAULTS_PJ)
	P.db, P.pj = PathwatchQuesterDB, PathwatchQuesterCharDB
	ns.Letra:Init(function() return P.db.letra end)
	if not PathwatchQuesterDatos then
		P.Print("|cffff6666falta la base de datos (PathwatchQuester_Datos). Actívala en la lista de accesorios.|r")
		return
	end
	P.Avisar("cargado")
end)

P.On("PLAYER_LOGIN", function()
	if not P.db or not PathwatchQuesterDatos then return end
	P.listo = true
	P.tLogin = GetTime()
	P.Avisar("entrar")
	if IsAddOnLoaded("Questie") or IsAddOnLoaded("Questie-335") then
		P.Print("|cffffbd42Questie también está activo: verás los iconos dos veces. Desactiva uno de los dos.|r")
	end
end)

-------------------------------------------------------------------------------
-- Órdenes
-------------------------------------------------------------------------------
local AYUDA = {
	"|cffffcc47/pwq|r abre el diario de misiones",
	"|cffffcc47/pwq buscar <texto>|r busca misiones, PNJ y objetos",
	"|cffffcc47/pwq flecha|r enseña u oculta la flecha  ·  |cffffcc47/pwq rastreador|r el rastreador",
	"|cffffcc47/pwq ajustes|r  ·  |cffffcc47/pwq viaje|r  ·  |cffffcc47/pwq recolocar|r (rastreador y flecha a su sitio)",
	"|cffffcc47/pwq hecha <id>|r marca una misión como hecha (si el servidor no lo dice)",
	"|cffffcc47/pwq aprendido|r lo que ha aprendido jugando (misiones propias del servidor)  ·  |cffffcc47/pwq olvidar|r lo borra",
}
SLASH_PATHWATCHQUESTER1, SLASH_PATHWATCHQUESTER2, SLASH_PATHWATCHQUESTER3 = "/pwq", "/quester", "/pathwatchquester"
SlashCmdList.PATHWATCHQUESTER = function(msg)
	if not P.listo then return end
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	if cmd == "" then ns.W:Toggle()
	elseif cmd == "buscar" then ns.W:Show("buscar"); ns.W.pages.buscar:Buscar(rest)
	elseif cmd == "ajustes" or cmd == "opciones" then ns.W:Show("ajustes")
	elseif cmd == "viaje" then ns.W:Show("viaje")
	elseif cmd == "zona" then ns.W:Show("zona")
	elseif cmd == "flecha" then ns.F:Alternar()
	elseif cmd == "rastreador" then P.db.rastreador.activo = not P.db.rastreador.activo; ns.R:Refrescar()
	elseif cmd == "recolocar" then P.db.rastreador.pos = nil; P.db.flecha.pos = nil; ns.R:Colocar(); ns.F:Colocar(); P.Print("rastreador y flecha en su sitio.")
	elseif cmd == "hecha" and tonumber(rest) then P.pj.marcadas[tonumber(rest)] = true; ns.E:Cambio("completas"); P.Print("misión", rest, "marcada como hecha.")
	elseif cmd == "aprendido" then
		local q, n, o = ns.A:Resumen()
		P.Print(("aprendido jugando: %d misiones, %d PNJ y %d objetos del mundo que la base de datos no sabía."):format(q, n, o))
	elseif cmd == "olvidar" then
		P.db.aprendido = { q = {}, n = {}, o = {} }; ns.D.Olvidar(); ns.E:Cambio("aprendido"); P.Print("lo aprendido jugando se ha borrado.")
	elseif cmd == "ayuda" or cmd == "help" then for _, l in ipairs(AYUDA) do DEFAULT_CHAT_FRAME:AddMessage(l) end
	else for _, l in ipairs(AYUDA) do DEFAULT_CHAT_FRAME:AddMessage(l) end end
end

-- Lanzador para barras de datos (LibDataBroker) si hay alguna
P.Escuchar("entrar", function()
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	if not LDB then return end
	LDB:NewDataObject("PathwatchQuester", {
		type = "launcher", text = "Quester", icon = "Interface\\AddOns\\PathwatchQuester\\Media\\Emblema",
		OnClick = function(_, b) if b == "RightButton" then ns.W:Show("ajustes") else ns.W:Toggle() end end,
		OnTooltipShow = function(tt)
			tt:AddLine("Pathwatch Quester " .. P.VERSION, 1, 0.8, 0.28)
			tt:AddLine("Clic: diario de misiones · Clic derecho: ajustes", 0.8, 0.8, 0.8)
		end,
	})
end)
