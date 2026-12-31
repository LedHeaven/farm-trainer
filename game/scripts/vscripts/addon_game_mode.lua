-- Generated from template

local TOWER_RADIUS = 1200 -- Радиус пропущеных крипов от тавера 
local T_R_PLAYER_LANE = 3000 -- Tower Radius for Player Lane увеличенная дальность от тавера, для линии на которой стоит игрок
local PLAYER_RADIUS = 4200 -- Расстояние игрока до крипа на линии, ведь крипов на своей линии добивать нужнее, чем идти на другую
local NEAR_RADIUS = 1000 -- Расстояние при котором игрок обязан добить крипа возле него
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

function CAddonTemplateGameMode:FinishWave(number) -- Подводит итоги по волне
	local plan = math.min( (self.waves[number].size / 3), self.waves[number].available ) -- plan это сколько крипов мы должны были добить
	plan = math.floor( plan + 0.5 ) -- Округление, на всякий случай, так как до десятой минуты прибавляем 1/3
	local missed = math.max(0, plan - self.waves[number].farmed) -- Сколько крипов мы не зафармили, хотя могли

	print("Wave " .. number .. " finished! Available: " .. self.waves[number].available .. " Farmed: " .. self.waves[number].farmed .. " Missed: " .. missed )
	self.waves[number].plan = plan -- plan это план на волну, если волна не успеет закончится, то plan будет nil
	self.waves[number].missed = missed -- missed это пропущенные крипы
	self.totalLHlanes = self.totalLHlanes + self.waves[number].farmed
	self.totalPlanLanes = self.totalPlanLanes + plan
	self.totalMissedLanes = self.totalMissedLanes + missed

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
	ListenToGameEvent( "entity_killed", Dynamic_Wrap( CAddonTemplateGameMode, "OnEntityKilled" ), self ) -- ListenToGameEvent значит когда что-то происходит 
	-- entity_killed это событие "энтити умер" от самой доты. Dynamic_Wrap( CAddonTemplateGameMode, "OnEntityKilled" ) какую функцию вызвать. self у какого объекта вызвать
	-- Dynamic_Wrap: ищет функцию по имени при каждом вызове, чтобы не запоминать старую версию, поэтому script_reload подхватывает новую версию
	ListenToGameEvent( "npc_spawned", Dynamic_Wrap( CAddonTemplateGameMode, "OnNpcSpawned" ), self ) -- Когда появляется сущность

	self.creepWave = {} -- Бирка для крипа (Номер волны)
	self.waves = {} -- Карточка волны, в ней будет хранится сколько в волне крипов и сколько мёртвых

	self.totalLHlanes = 0 -- total Last Hit lanes Все крипы добитые с линии
	self.totalPlanLanes = 0 -- Сколько крипов мы должны были добить
	self.totalMissedLanes = 0 -- Сколько пропустили из тех, которых должны были добить
	
	gameMode:SetFreeCourierModeEnabled( true ) -- Включили курьера
	gameMode:SetUseDefaultDOTARuneSpawnLogic( true ) -- Включили обычные правила для рун
end

function ClosestTower ( entity ) -- Функция для поиска ближайшей башни
	local towers = Entities:FindAllByClassname("npc_dota_tower") -- Массив с башнями
	local shortestDistance = math.huge -- Самая короткая дистанция
	local myTeam = PlayerResource:GetTeam(PLAYER_ID) -- Команда игрока
	for i, tower in pairs( towers ) do -- Цикл для каждой башни
		if tower:GetTeamNumber() == myTeam and tower:IsAlive() then -- Только для своих живых башен
			local distance = ( entity:GetAbsOrigin() - tower:GetAbsOrigin() ):Length2D() -- GetAbsOrigin даёт позицию энтити. Length2D не учитывет высоту
			if distance < shortestDistance then -- Если нашли ближе
				shortestDistance = distance
			end
		end
	end
	return shortestDistance -- Возвращаем ближайший
end

function PlayerDistance ( entity ) -- Расстояние от игрока до крипа
	local player = PlayerResource:GetSelectedHeroEntity(PLAYER_ID)
	local distance = ( entity:GetAbsOrigin() - player:GetAbsOrigin() ):Length2D()
	return distance
end

function CAddonTemplateGameMode:OnEntityKilled( event ) -- Функция, которая вызывается когда кто-то умирает. event это таблица с подробностями
	
	local number = self.creepWave[event.entindex_killed] -- Номер волны крипа (Из какой волны умерший крип)
	local killed = EntIndexToHScript( event.entindex_killed ) -- В event всё в индексах, поэтому нам нужно достать из индекса нормальные данные

	local myTeam = PlayerResource:GetTeam(PLAYER_ID) -- Команда игрока
	-- Выписываем только смерти вражеских лейновых крипов
	if ((killed:GetClassname() == "npc_dota_creep_lane" or killed:GetClassname() == "npc_dota_creep_siege") and killed:GetTeamNumber() ~= myTeam) then
		local attacker = EntIndexToHScript( event.entindex_attacker ) -- Получаем того, кто добил
		local time = GameRules:GetDOTATime( false, false )
		-- print( attacker:GetUnitName() )
		print( "Distance: " .. ClosestTower( killed ) )
		print( "Wave: " .. number ) 

		local creepPos = killed:GetAbsOrigin()
		local heroPos = PlayerResource:GetSelectedHeroEntity( PLAYER_ID ):GetAbsOrigin()

		self.waves[number].dead = self.waves[number].dead + 1 -- Увеличиваем количество умерших на 1
		print(self.waves[number].dead .. "/" .. self.waves[number].size)

		print("Player Distance: " .. PlayerDistance( killed ))

		local towerDistance = ClosestTower( killed )
		local playerDistance = PlayerDistance( killed )

		local availableFlag = false
		local status

		if time <= 600 then
			self.waves[number].available = self.waves[number].available + 1/3 -- Если время меньше 10 минуты, то считаем только одну линию
			availableFlag = true
		elseif towerDistance <= TOWER_RADIUS or (playerDistance <= PLAYER_RADIUS and towerDistance <= T_R_PLAYER_LANE) or playerDistance <= NEAR_RADIUS then -- Если крипы близко к таверу или игрок близко к относительно близким крипам или если игрок сам прям возле крипов
			self.waves[number].available = self.waves[number].available + 1 -- Возможный крип + 1
			availableFlag = true
		end
		if (attacker:GetPlayerOwnerID() == PLAYER_ID) then -- Проверяем был ли это игрок или принадлежащие ему существа
			print( "Farmed!" )
			self.waves[number].farmed = self.waves[number].farmed + 1
			status = "Farmed"
		else
			print( "Not Farmed!" )
			if(availableFlag == true) then
				status = "Missed"
			else
				status = "Other"
			end
		end
			table.insert(self.waves[number].creeps, {
				status = status, 
				x = creepPos.x, y = creepPos.y,
				heroX = heroPos.x, heroY = heroPos.y,
    			time = math.floor( time )
			} )
		if (self.waves[number].dead == self.waves[number].size) then -- Вывод если все крипы с одной волны умерли, т.е. волна закончилась полностью
			self:FinishWave( number )
		end
	end
end

function CAddonTemplateGameMode:OnNpcSpawned( event ) -- Функция, которая вызывается когда кто-то спавнятся
	local time = GameRules:GetDOTATime( false, false )
	local number -- Номер волны

	local spawned = EntIndexToHScript( event.entindex ) -- Достаём данные крипа
	
	local myTeam = PlayerResource:GetTeam(PLAYER_ID) -- Команда игрока
	if ((spawned:GetClassname() == "npc_dota_creep_lane" or spawned:GetClassname() == "npc_dota_creep_siege") and spawned:GetTeamNumber() ~= myTeam) then
		--print( GameRules:GetDOTATime( false, false ) )
		--print( spawned:GetUnitName() )

		if (time < 1) then -- Первые крипы спавнятся без гримёрки
			number = 1
		else
			number = math.floor(time / 30) + 2 -- Считаем какая волна. +2 потому, что волну считаем с 1, это +1 и крипы у нас спавняться заранее к следующей волне это ещё +1
		end
		self.creepWave[event.entindex] = number 
		if(self.waves[number] == nil) then -- Если карточки для волны с таким номером ещё нет, то создаём
			self.waves[number] = {size = 0, dead = 0, farmed = 0, available = 0, creeps = {}} -- size это количество крипов в волне, dead сколько из них умрёт, farmed сколько добьём
			-- available сколько доступно, чтобы добить
		end
		self.waves[number].size = self.waves[number].size + 1 -- Увеличиваем количество на 1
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
			networth = PlayerResource:GetNetWorth(PLAYER_ID)
			print(" Time is out " .. (CHECKPOINTS[i] / 60)) -- Вывод минуты
			print(" Net Worth: " .. networth) -- Вывод нетворса
			local lastHits = PlayerResource:GetLastHits( PLAYER_ID )
			local denies = PlayerResource:GetDenies( PLAYER_ID )
			CustomGameEventManager:Send_ServerToAllClients( "farm_checkpoint", { minute = (CHECKPOINTS[i] / 60), networth = networth, lastHits = lastHits, denies = denies})
			-- CustomGameEventManager — «почтовая служба» Доты. Send_ServerToAllClients — «отправить с сервера всем игрокам» первый аргумент — название записки
			-- Второй — таблица с данными. В Lua таблицу с именованными полями пишут так: { имя = значение, имя = значение }. Это как словарь в Python
			i = i + 1 --Следующий чекпоинт
		end
		if i > LENGTH then -- Проверка конец ли
			PauseGame( true )
			GameRules:GetGameModeEntity():SetPauseEnabled( false ) -- Паузим игру после конца
			for number, wave in pairs( self.waves ) do
				if wave.plan == nil and wave.dead > 0 then
					self:FinishWave( number )
				end
			end
			CustomGameEventManager:Send_ServerToAllClients( "total_lane_farm", { lanesFarmed = self.totalLHlanes, lanesPlan = self.totalPlanLanes, lanesMissed = self.totalMissedLanes, waves = self.waves })
			return nil -- Завершение если точки закончились
		end
	elseif GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
		return nil -- игра закончилась преждевременно
	end
	return 0.2 -- Будильник снова срабатывает через 0.2 секунды (Меньше задержка)
end

function CAddonTemplateGameMode:NetWorthATM() -- Нетворс в прямом эфире. Networth at the moment 
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		-- print(" Net Worth: " .. PlayerResource:GetNetWorth(PLAYER_ID)) -- Вывод нетворса в консоль
		local networth = PlayerResource:GetNetWorth(PLAYER_ID)
		local heroPos = PlayerResource:GetSelectedHeroEntity( PLAYER_ID ):GetAbsOrigin()
		local lastHits = PlayerResource:GetLastHits( PLAYER_ID )
		local denies = PlayerResource:GetDenies( PLAYER_ID ) 
		CustomGameEventManager:Send_ServerToAllClients( "networth", { networth = networth, x = heroPos.x, y = heroPos.y, lastHits = lastHits, denies = denies } )
		-- CustomGameEventManager — «почтовая служба» Доты. Send_ServerToAllClients — «отправить с сервера всем игрокам» первый аргумент — название записки
		-- Второй — таблица с данными. В Lua таблицу с именованными полями пишут так: { имя = значение, имя = значение }. Это как словарь в Python
	elseif GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
		return nil -- игра закончилась
	end
	return 1 -- Будильник снова срабатывает через 1 секунду
end
			