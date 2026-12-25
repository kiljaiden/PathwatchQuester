--[[ Pathwatch Quester - Posicion.lua
     Dónde está el jugador en coordenadas del mundo (yardas), para la flecha, el minimapa y las distancias.
     Usa el mapa de la zona actual sin tocar el mapa que estés mirando: si el mapa del mundo está abierto en otra
     zona, se queda con la última posición buena.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D = ns.P, ns.D
local Pos = {}
ns.Pos = Pos

function Pos.ClaveMapa()
	local id = GetCurrentMapAreaID and GetCurrentMapAreaID() or 0
	local lvl = GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel() or 0
	if lvl and lvl > 0 and D.Zona(id * 100 + lvl) then return id * 100 + lvl end
	return id
end

local function MapaAbierto() return WorldMapFrame and WorldMapFrame:IsShown() end

function Pos:Zona()
	if not MapaAbierto() then
		SetMapToCurrentZone()
		self.clave = Pos.ClaveMapa()
	end
	return self.clave
end

function Pos:Actualizar()
	if MapaAbierto() then
		-- con el mapa abierto solo vale si está en la zona del jugador
		if Pos.ClaveMapa() ~= self.clave then return self.ok end
	else
		local c = Pos.ClaveMapa()
		if c ~= self.clave then self.clave = c end
	end
	local x, y = GetPlayerMapPosition("player")
	if not x or (x == 0 and y == 0) then self.ok = false; return false end
	local wx, wy, map = D.Mundo(self.clave, x, y)
	if not wx then self.ok = false; return false end
	self.x, self.y, self.zx, self.zy, self.wx, self.wy, self.map, self.ok = x, y, x, y, wx, wy, map, true
	return true
end

--- Distancia (yardas) y ángulo (desde el norte, hacia el oeste) a un punto de una zona; nil si es otro mapa del juego
function Pos:Hacia(zona, x, y)
	if not self.ok then return end
	local wx, wy, map = D.Mundo(zona, x, y)
	if not wx or map ~= self.map then return end
	local dx, dy = wx - self.wx, wy - self.wy
	return math.sqrt(dx * dx + dy * dy), math.atan2(dy, dx), dx, dy
end

local function Recolocar() if not MapaAbierto() then SetMapToCurrentZone(); Pos.clave = Pos.ClaveMapa() end end
for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }) do
	P.On(ev, function() Recolocar(); P.Avisar("zona") end)
end
P.Escuchar("entrar", function()
	Recolocar()
	WorldMapFrame:HookScript("OnHide", function() Recolocar() end)
	P.Every(0.1, function() Pos:Actualizar() end)
	P.Every(5, function() Recolocar() end)
end)
