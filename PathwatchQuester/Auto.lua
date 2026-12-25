--[[ Pathwatch Quester - Auto.lua
     Aceptar y entregar misiones solas (si lo activas). Con Mayús pulsada no hace nada, para leer con calma.
     Nunca elige recompensa por ti: si hay que elegir, se queda esperando.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, D = ns.P, ns.D

local function Pausa() return IsShiftKeyDown() end
local function NivelOK(nivel) return not (P.db.auto.saltarGrises and nivel and ns.L.Verde and UnitLevel("player") - nivel > ns.L.Verde()) end

P.On("GOSSIP_SHOW", function()
	local a = P.db.auto
	if Pausa() or not (a.aceptar or a.entregar) then return end
	if a.entregar then
		local act = { GetGossipActiveQuests() }
		for i = 1, #act / 4 do
			if act[(i - 1) * 4 + 4] then SelectGossipActiveQuest(i); return end
		end
	end
	if a.aceptar then
		local disp = { GetGossipAvailableQuests() }
		for i = 1, #disp / 5 do
			local nivel, diaria = disp[(i - 1) * 5 + 2], disp[(i - 1) * 5 + 4]
			if NivelOK(nivel) and not (diaria and a.saltarDiarias) then SelectGossipAvailableQuest(i); return end
		end
	end
	if a.dialogo and GetNumGossipOptions() == 1 and GetNumGossipAvailableQuests() == 0 and GetNumGossipActiveQuests() == 0 then
		local _, tipo = GetGossipOptions()
		if tipo == "gossip" then SelectGossipOption(1) end
	end
end)

P.On("QUEST_GREETING", function()
	local a = P.db.auto
	if Pausa() then return end
	if a.entregar then for i = 1, GetNumActiveQuests() do SelectActiveQuest(i); return end end
	if a.aceptar then for i = 1, GetNumAvailableQuests() do SelectAvailableQuest(i); return end end
end)

P.On("QUEST_DETAIL", function()
	if Pausa() or not P.db.auto.aceptar then return end
	AcceptQuest()
end)

P.On("QUEST_PROGRESS", function()
	if Pausa() or not P.db.auto.entregar then return end
	if IsQuestCompletable() then CompleteQuest() end
end)

P.On("QUEST_COMPLETE", function()
	if Pausa() or not P.db.auto.entregar then return end
	if GetNumQuestChoices() <= 1 then GetQuestReward(1) end
end)

-- misiones de escolta que empieza otro del grupo
P.On("QUEST_ACCEPT_CONFIRM", function()
	if P.db.auto.aceptar and not Pausa() then ConfirmAcceptQuest(); StaticPopup_Hide("QUEST_ACCEPT") end
end)
