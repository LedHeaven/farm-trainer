-- Generated from template

local CHECKPOINTS = { 600, 1200, 1500 }
local LENGTH = #CHECKPOINTS -- Длина CHECKPOINTS
local PLAYER_ID = 0

if CAddonTemplateGameMode == nil then -- nil значит если такого класса ещё нет
	CAddonTemplateGameMode = class({}) --Создаём класс
end -- В Луа вместо двоиточия пишут then, а закрывают блок end

function Precache( context ) -- Загрузка моделей и звуков
	--[[
		Precache things we know we'll use.  Possible file types include (but not limited to):
			PrecacheResource( "model", "*.vmdl", context )
			PrecacheResource( "soundfile", "*.vsndevts", context )
			PrecacheResource( "particle", "*.vpcf", context )
			PrecacheResource( "particle_folder", "particles/folder", context )
	]]
end

-- Create the game mode when we activate : Начало
function Activate()
	GameRules.AddonTemplate = CAddonTemplateGameMode() -- Создаём объект нашего класса и запоминаем его
	GameRules.AddonTemplate:InitGameMode() -- Вызываем у него метод InitGameMode
end

function CAddonTemplateGameMode:InitGameMode() -- Подготовка перед началом
	print( "Farm trainer zapushchen!" ) -- print пишет текст в консоль разработчика
	local gameMode = GameRules:GetGameModeEntity() -- Присваиваем переменной
	gameMode:SetThink( "OnThink", self, "GlobalThink", 2 ) -- "Будильник" через 2 секунды вызови метод OnThink. gameMode: к кому прикрепить будильник
	gameMode:SetThink( "TimeOver", self, "ThinkTime", 2 ) -- Чекпоинты с нетворсами
	gameMode:SetThink( "NetWorthATM", self, "ThinkAlways", 2) -- Нетворс на протяжении игры
	gameMode:SetThink( "EndWave", self, "ThinkWave", 2 ) -- Лейновые крипы
	ListenToGameEvent( "entity_killed", Dynamic_Wrap( CAddonTemplateGameMode, "OnEntityKilled" ), self ) -- ListenToGameEvent значит когда что-то происходит 
	-- entity_killed это событие "энтити умер" от самой доты. Dynamic_Wrap( CAddonTemplateGameMode, "OnEntityKilled" ) какую функцию вызвать. self у какого объекта вызвать
	-- Dynamic_Wrap: ищет функцию по имени при каждом вызове, чтобы не запоминать старую версию, поэтому script_reload подхватывает новую версию
	ListenToGameEvent( "npc_spawned", Dynamic_Wrap( CAddonTemplateGameMode, "OnNpcSpawned" ), self ) -- Когда появляется сущность

	self.waveFact = 0 -- Добитые лейновые крипы за один вейв
	self.totalWaveFact = 0 -- Добитые лейновые крипы за игру
	self.nextWave = 30 -- Когда начинается новый вейв

	self.dressingRoom = 0 -- Гримёрка. Крипы спавнятся не сразу, а постепенно за картой и только потом появляются вместе. Это переменная сколько крипов в гримёрке
	self.stage = 0 -- Сцена. Количество крипов, которые уже реально показались и идут

	gameMode:SetFreeCourierModeEnabled( true ) -- Включили курьера
end

function CAddonTemplateGameMode:OnEntityKilled( event ) -- Функция, которая вызывается когда кто-то умирает. event это таблица с подробностями
	
	local killed = EntIndexToHScript( event.entindex_killed ) -- В event всё в индексах, поэтому нам нужно достать из индекса нормальные данные

	local myTeam = PlayerResource:GetTeam(PLAYER_ID) -- Команда игрока
	-- Выписываем только смерти вражеских лейновых крипов
	if ((killed:GetClassname() == "npc_dota_creep_lane" or killed:GetClassname() == "npc_dota_creep_siege") and killed:GetTeamNumber() ~= myTeam) then
		local attacker = EntIndexToHScript( event.entindex_attacker ) -- Получаем того, кто добил
		-- print( attacker:GetUnitName() )
		if (attacker:GetPlayerOwnerID() == PLAYER_ID) then -- Проверяем был ли это игрок или принадлежащие ему существа
			print( "Farmed!" )
			self.waveFact = self.waveFact + 1 -- Счётчик + 1
		else
			print( "Not Farmed!" )
		end
	end
end

function CAddonTemplateGameMode:OnNpcSpawned( event ) -- Функция, которая вызывается когда кто-то спавнятся

	local spawned = EntIndexToHScript( event.entindex ) -- Достаём данные крипа

	local myTeam = PlayerResource:GetTeam(PLAYER_ID) -- Команда игрока
	if ((spawned:GetClassname() == "npc_dota_creep_lane" or spawned:GetClassname() == "npc_dota_creep_siege") and spawned:GetTeamNumber() ~= myTeam) then
		--print( GameRules:GetDOTATime( false, false ) )
		--print( spawned:GetUnitName() )
		if (GameRules:GetDOTATime( false, false ) < 1) then -- Первые крипы спавнятся без гримёрки
			self.stage = self.stage + 1
			if (self.stage == 12) then
				print("Spawned creeps on lane: " .. (self.stage / 3))
			end
		else
			self.dressingRoom = self.dressingRoom + 1
		end
	end
end

-- Evaluate the state of the game
function CAddonTemplateGameMode:OnThink() -- Проверка каждую секунду
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		-- игра идёт: здесь будет код
		-- print( "Template addon script is running." )
	elseif GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
		return nil -- игра закончилась
	end
	return 1 -- Будильник снова срабатывает через 1 секунду
end

local i = 1 -- Итератор для CHECKPOINTS

function CAddonTemplateGameMode:TimeOver()
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		local time = GameRules:GetDOTATime( false, false ) -- Два false значат «не учитывать преигру и отрицательное время».
		if time >= CHECKPOINTS[i] then -- Проверка времени
			print(" Time is out " .. (CHECKPOINTS[i] / 60)) -- Вывод минуты
			print(" Net Worth: " .. PlayerResource:GetNetWorth(PLAYER_ID)) -- Вывод нетворса
			CustomGameEventManager:Send_ServerToAllClients( "farm_checkpoint", { minute = (CHECKPOINTS[i] / 60), networth = PlayerResource:GetNetWorth(PLAYER_ID)})
			-- CustomGameEventManager — «почтовая служба» Доты. Send_ServerToAllClients — «отправить с сервера всем игрокам» первый аргумент — название записки
			-- Второй — таблица с данными. В Lua таблицу с именованными полями пишут так: { имя = значение, имя = значение }. Это как словарь в Python
			i = i + 1 --Следующий чекпоинт
		end
		if i > LENGTH then -- Проверка конец ли
			return nil -- Завершение если точки закончились
		end
	elseif GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
		return nil -- игра закончилась
	end
	return 0.2 -- Будильник снова срабатывает через 0.2 секунды (Меньше задержка)
end

function CAddonTemplateGameMode:NetWorthATM() -- Нетворс в прямом эфире. Networth at the moment 
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		-- print(" Net Worth: " .. PlayerResource:GetNetWorth(PLAYER_ID)) -- Вывод нетворса в консоль
		local networth = PlayerResource:GetNetWorth(PLAYER_ID)
		CustomGameEventManager:Send_ServerToAllClients( "networth", {networth = PlayerResource:GetNetWorth(PLAYER_ID)})
		-- CustomGameEventManager — «почтовая служба» Доты. Send_ServerToAllClients — «отправить с сервера всем игрокам» первый аргумент — название записки
		-- Второй — таблица с данными. В Lua таблицу с именованными полями пишут так: { имя = значение, имя = значение }. Это как словарь в Python
	elseif GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
		return nil -- игра закончилась
	end
	return 0.2 -- Будильник снова срабатывает через 0.2 секунды (Меньше задержка)
end

function CAddonTemplateGameMode:EndWave() -- Один вейв крипов
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		local time = GameRules:GetDOTATime( false, false )
		if (time > self.nextWave)  then -- Если время больше чем следующая волна, то выполняем
			self.nextWave = self.nextWave + 30
			self.totalWaveFact = self.totalWaveFact + self.waveFact -- Записываем количество добитых крипов за одну линию в общее количество
			print( "Total: " .. self.totalWaveFact .. " Previous Wave: " .. self.waveFact )
			self.waveFact = 0 -- Сбрасываем количество крипов за линию

			self.stage = 0 + self.dressingRoom -- Выводим из гримёрки на сцену
			print("Spawned creeps on lane: " .. (self.stage / 3))
			self.dressingRoom = 0 -- Освободили гримёрку
		end
	elseif GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
		return nil -- игра закончилась
	end
	return 0 -- Пока так, чтобы задержки вообще небыло, возможно стоит поставить больше
end
			