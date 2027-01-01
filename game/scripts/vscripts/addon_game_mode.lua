-- Generated from template

local TOWER_RADIUS = 1200 -- Радиус пропущеных крипов от тавера 
local T_R_PLAYER_LANE = 3000 -- Tower Radius for Player Lane увеличенная дальность от тавера, для линии на которой стоит игрок
local PLAYER_RADIUS = 4200 -- Расстояние игрока до крипа на линии, ведь крипов на своей линии добивать нужнее, чем идти на другую
local NEAR_RADIUS = 1000 -- Расстояние при котором игрок обязан добить крипа возле него
local CHECKPOINTS = { 600, 1200, 1500 }
local LENGTH = #CHECKPOINTS -- Длина CHECKPOINTS
local PLAYER_ID = 0
local CAMP_RADIUS = 600 -- Насколько близко к кемпу приказ считается походом в этот кемп
local LANE_ORDER_TIME = 3 -- Раз в сколько секунд повторять союзнику приказ идти на линию
local CORE_CAMP_RADIUS = 7500 -- Союзным корам нельзя в кемпы ближе этого расстояния от игрока
local BOT_TP_WINDOW = 30 -- Сколько секунд боту можно жать ТП после смерти
local BOT_TP_FREE = 300 -- С этой секунды ТП у ботов работает как обычно
local BOT_TP_STEP = 20 -- ТП открывается ботам по очереди, с такой разницей, чтобы не улетели все разом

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

	self.botsAdded = false
	self.botSpawnTime = {} -- Когда каждый бот последний раз появился
	self.botRoles = {} -- Роль каждого бота по имени героя
	self.botLanes = {} -- Линия каждого бота по имени героя
	self.nextLaneOrder = {} -- Когда союзнику снова можно дать приказ идти на линию
	self.botTpFree = {} -- С какой секунды каждому боту снова можно ТП
	gameMode:SetExecuteOrderFilter( Dynamic_Wrap( CAddonTemplateGameMode, "OrderFilter" ), self )
	gameMode:SetModifyGoldFilter( Dynamic_Wrap( CAddonTemplateGameMode, "GoldFilter" ), self )
	gameMode:SetModifyExperienceFilter( Dynamic_Wrap( CAddonTemplateGameMode, "ExperienceFilter" ), self )
	gameMode:SetDamageFilter( Dynamic_Wrap( CAddonTemplateGameMode, "DamageFilter" ), self )
	self.playerRole = "carry" -- Роль игрока, пока он не выбрал другую
	CustomGameEventManager:RegisterListener( "lane_choice", function( _, event ) self:OnLaneChoice( event ) end )
	GameRules:EnableCustomGameSetupAutoLaunch( true ) -- Экран выбора команды запускает игру сам
	GameRules:SetCustomGameSetupAutoLaunchDelay( 0 ) -- и делает это сразу
	GameRules:SetPreGameTime( 90 ) -- Время до рога: полторы минуты. Меньше нельзя, ТП у ботов откатывается 100 секунд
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

		local creepPos = killed:GetAbsOrigin()
		local heroPos = PlayerResource:GetSelectedHeroEntity( PLAYER_ID ):GetAbsOrigin()

		self.waves[number].dead = self.waves[number].dead + 1 -- Увеличиваем количество умерших на 1


		local towerDistance = ClosestTower( killed )
		local playerDistance = PlayerDistance( killed )

		local availableFlag = false
		local status

		if time <= 600 then
			self.waves[number].available = self.waves[number].available + 1/3 -- Если время меньше 10 минуты, то считаем только одну линию
			availableFlag = true
			elseif not IsAllyBot( attacker ) and ( towerDistance <= TOWER_RADIUS or (playerDistance <= PLAYER_RADIUS and towerDistance <= T_R_PLAYER_LANE) or playerDistance <= NEAR_RADIUS ) then -- Крип доступен: возле тавера, на линии игрока или прямо возле него. Добитых союзником не считаем
			self.waves[number].available = self.waves[number].available + 1 -- Возможный крип + 1
			availableFlag = true
		end
		if (attacker:GetPlayerOwnerID() == PLAYER_ID) then -- Проверяем был ли это игрок или принадлежащие ему существа
			self.waves[number].farmed = self.waves[number].farmed + 1
			status = "Farmed"
		else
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

	if spawned:IsRealHero() and PlayerResource:IsFakeClient( spawned:GetPlayerOwnerID() ) then
		spawned:SetBotDifficulty( 4 ) -- 4 это нечестная сложность
		self.botSpawnTime[event.entindex] = GameRules:GetGameTime()
		local scroll = spawned:GetItemInSlot( DOTA_ITEM_TP_SCROLL )
		if scroll and time > 0 then -- Бот возродился после смерти: ТП сразу готов
			scroll:EndCooldown()
		end
	end
	
	local myTeam = PlayerResource:GetTeam(PLAYER_ID) -- Команда игрока
	if ((spawned:GetClassname() == "npc_dota_creep_lane" or spawned:GetClassname() == "npc_dota_creep_siege") and spawned:GetTeamNumber() ~= myTeam) then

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
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_PRE_GAME and not self.botsAdded then
		self.botsAdded = true
		Convars:SetBool( "dota_bot_mode", true ) -- Разрешаем ботов без читов, иначе в мастерской Дота падает

		local used = { [ PlayerResource:GetSelectedHeroName( PLAYER_ID ) ] = true } -- Занятые герои, сначала только игрока
		local isRadiant = PlayerResource:GetTeam( PLAYER_ID ) == DOTA_TEAM_GOODGUYS
		self.botQueue = {} -- Список ботов, заходят все вместе
		AddTeam( isRadiant, self.playerRole, used, self.botQueue ) -- Союзники без роли игрока
		AddTeam( not isRadiant, nil, used, self.botQueue ) -- Враги, все пятеро

		local gameMode = GameRules:GetGameModeEntity()
		gameMode:SetBotsInLateGame( false )
		gameMode:SetBotsMaxPushTier( 2 ) -- Боты пушат Т1 и Т2, Т3 не трогают
		self:AddBots()
	end
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		self:HoldBotTeleports()
	elseif GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
		return nil -- игра закончилась
	end
	return 1 -- Будильник снова срабатывает через 1 секунду
end

function CAddonTemplateGameMode:OrderFilter( order ) -- Каждый приказ проходит через нас
	if order.issuer_player_id_const == PLAYER_ID and order.units["0"] then -- Приказ отдал игрок, а не сам бот
		local unit = EntIndexToHScript( order.units["0"] )
		if unit and PlayerResource:IsFakeClient( unit:GetPlayerOwnerID() ) then
			return false -- Ботами командовать нельзя, ни своими, ни чужими
		end
	elseif order.units["0"] then
		return self:KeepOutOfJungle( order )
	end
	return true -- true значит «разрешаем»
end

function CAddonTemplateGameMode:KeepOutOfJungle( order ) -- Союзник собрался в лес игрока: разворачиваем его на линию. false значит «приказ отменить»
	local isAttack = order.order_type == DOTA_UNIT_ORDER_ATTACK_TARGET
	local isMove = order.order_type == DOTA_UNIT_ORDER_MOVE_TO_POSITION or order.order_type == DOTA_UNIT_ORDER_ATTACK_MOVE
	if not isAttack and not isMove then
		return true
	end
	local unit = EntIndexToHScript( order.units["0"] )
	if unit == nil or not IsAllyBot( unit ) then
		return true -- Врагов и игрока не трогаем
	end

	local camp -- Место кемпа, в который идёт союзник
	if isAttack then
		local target = EntIndexToHScript( order.entindex_target )
		if target and target:GetClassname() == "npc_dota_creep_neutral" then
			camp = target:GetAbsOrigin()
		end
	else
		camp = ClosestCamp( Vector( order.position_x, order.position_y, 0 ) )
	end
	if camp == nil then
		return true -- Приказ не про лес
	end

	local role = self.botRoles[ PlayerResource:GetSelectedHeroName( unit:GetPlayerOwnerID() ) ]
	local hero = PlayerResource:GetSelectedHeroEntity( PLAYER_ID )
	local isSupport = role == "hard" or role == "soft"
	if not isSupport and ( hero == nil or ( camp - hero:GetAbsOrigin() ):Length2D() > CORE_CAMP_RADIUS ) then
		return true -- Корам можно в дальние кемпы
	end

	local now = GameRules:GetGameTime()
	local index = unit:entindex()
	local victim = unit:IsAttacking() and unit:GetAttackTarget()
	local hitsCamp = victim and victim:GetClassname() == "npc_dota_creep_neutral" -- Уже бьёт лесного крипа
	local isWaiting = self.nextLaneOrder[index] and now < self.nextLaneOrder[index]
	if not hitsCamp and ( victim or isWaiting ) then
		return false -- Он уже идёт на линию или бьёт, новым приказом только собьём замах
	end

	local lane = self:LaneForAlly( unit )
	if lane == nil then
		return true
	end
	self.nextLaneOrder[index] = now + LANE_ORDER_TIME
	order.order_type = DOTA_UNIT_ORDER_ATTACK_MOVE -- Меняем приказ: вместо кемпа идти с атакой на линию
	if hitsCamp then
		order.order_type = DOTA_UNIT_ORDER_MOVE_TO_POSITION -- От кемпа уходит без атаки, иначе зацепится за него снова
	end
	order.entindex_target = 0
	order.position_x = lane.x
	order.position_y = lane.y
	order.position_z = lane.z
	return true
end

function ClosestCamp( position ) -- Кемп рядом с этой точкой или nil
	for _, spawner in pairs( Entities:FindAllByClassname( "npc_dota_neutral_spawner" ) ) do
		if ( spawner:GetAbsOrigin() - position ):Length2D() <= CAMP_RADIUS then
			return spawner:GetAbsOrigin()
		end
	end
	return nil
end

function LaneAt( position ) -- На какой линии эта точка. Мид идёт по диагонали, где x и y почти равны
	local difference = position.x - position.y
	if difference > 4000 then
		return "bot"
	elseif difference < -4000 then
		return "top"
	end
	return "mid"
end

function CAddonTemplateGameMode:LaneForAlly( unit ) -- Куда отправить союзника вместо леса
	local hero = PlayerResource:GetSelectedHeroEntity( PLAYER_ID )
	local myLane = self.botLanes[ PlayerResource:GetSelectedHeroName( unit:GetPlayerOwnerID() ) ]
	local isLaning = GameRules:GetDOTATime( false, false ) < 600 -- До десятой минуты стоит на своей линии

	local position
	local shortestDistance = math.huge
	local function Check( entity ) -- Запоминает точку, если она подходит и ближе прошлой
		if not entity:IsAlive() or entity:GetTeamNumber() ~= unit:GetTeamNumber() then
			return
		end
		local isGood
		if isLaning then
			isGood = LaneAt( entity:GetAbsOrigin() ) == myLane
		else
			isGood = hero == nil or PlayerDistance( entity ) > PLAYER_RADIUS -- Потом любая линия, но не там, где игрок
		end
		local distance = ( entity:GetAbsOrigin() - unit:GetAbsOrigin() ):Length2D()
		if isGood and distance < shortestDistance then
			shortestDistance = distance
			position = entity:GetAbsOrigin()
		end
	end

	for _, creep in pairs( Entities:FindAllByClassname( "npc_dota_creep_lane" ) ) do
		Check( creep )
	end
	if position == nil then -- Крипов там сейчас нет, идём к своей башне
		for _, tower in pairs( Entities:FindAllByClassname( "npc_dota_tower" ) ) do
			Check( tower )
		end
	end
	return position
end

function CAddonTemplateGameMode:GoldFilter( event ) -- Любое золото проходит через нас
	if event.player_id_const == PLAYER_ID and event.reason_const == DOTA_ModifyGold_HeroKill then
		event.gold = 0 -- За убийства и ассисты игрок ничего не получает
	end
	return true
end

function CAddonTemplateGameMode:ExperienceFilter( event ) -- То же самое, только для опыта
	if event.player_id_const == PLAYER_ID and event.reason_const == DOTA_ModifyXP_HeroKill then
		event.experience = 0
	end
	return true
end

function IsAllyBot( unit ) -- Это союзный бот (или его существо), а не игрок?
	local ownerID = unit:GetPlayerOwnerID()
	return ownerID >= 0 and ownerID ~= PLAYER_ID and unit:GetTeamNumber() == PlayerResource:GetTeam( PLAYER_ID )
end

function CAddonTemplateGameMode:DamageFilter( event ) -- Любой урон проходит через нас
	if event.entindex_attacker_const == nil or event.entindex_victim_const == nil then
		return true
	end

	local attacker = EntIndexToHScript( event.entindex_attacker_const )
	local victim = EntIndexToHScript( event.entindex_victim_const )
	local hero = PlayerResource:GetSelectedHeroEntity( PLAYER_ID )
	if attacker == nil or victim == nil or hero == nil or not hero:IsAlive() then
		return true -- Пока игрок мёртв, союзники могут добивать
	end

	local class = victim:GetClassname()
	local isCreep = class == "npc_dota_creep_lane" or class == "npc_dota_creep_siege" or class == "npc_dota_creep_neutral"

	if isCreep and victim:GetTeamNumber() ~= hero:GetTeamNumber() and IsAllyBot( attacker ) then
		if event.damage >= victim:GetHealth() and PlayerDistance( victim ) <= (NEAR_RADIUS * 2) then
			return false -- Этот удар добил бы крипа, поэтому отменяем его
		end
	end
	return true
end


local HERO_ROLES = { -- Кого можно взять на каждую роль
	carry = { "sven", "juggernaut", "phantom_assassin", "skeleton_king", "chaos_knight", "bloodseeker", "drow_ranger" },
	mid = { "sniper", "nevermore", "zuus", "lina", "death_prophet", "dragon_knight" },
	off = { "viper", "razor", "necrolyte", "kunkka" },
	hard = { "crystal_maiden", "dazzle", "lich", "warlock", "jakiro", "witch_doctor" }, 
	soft = { "lion", "vengefulspirit", "skywrath_mage", "witch_doctor", "windrunner" } 
}

function TakeHero( role, used ) -- Случайный герой на роль, которого ещё нет в игре
	local free = {}
	for _, name in pairs( HERO_ROLES[role] ) do
		local hero = "npc_dota_hero_" .. name
		if not used[hero] then
			table.insert( free, hero )
		end
	end
	local hero = free[ RandomInt( 1, #free ) ]
	used[hero] = true -- Запоминаем, чтобы не взять его второй раз
	return hero
end

function AddTeam( isRadiant, skipRole, used, queue ) -- skipRole это роль игрока, на неё бот не нужен
	local safeLane = isRadiant and "bot" or "top" -- У Света лёгкая линия снизу, у Тьмы сверху
	local offLane = isRadiant and "top" or "bot"
	local team = {
		{ role = "carry", lane = safeLane },
		{ role = "hard", lane = safeLane },
		{ role = "mid", lane = "mid" },
		{ role = "off", lane = offLane },
		{ role = "soft", lane = offLane }
	}
	for _, slot in ipairs( team ) do
		if slot.role ~= skipRole then
			table.insert( queue, { hero = TakeHero( slot.role, used ), role = slot.role, lane = slot.lane, isRadiant = isRadiant } )
		end
	end
end

function CAddonTemplateGameMode:AddBots() -- Грузим всех девятерых, а потом добавляем разом
	local loaded = 0
	for _, bot in ipairs( self.botQueue ) do
		PrecacheUnitByNameAsync( bot.hero, function() -- Сработает, когда модели и звуки героя загрузятся
			loaded = loaded + 1
			if loaded == #self.botQueue then -- Загрузился последний
				for _, ready in ipairs( self.botQueue ) do
					print( "Bot: " .. ready.hero .. " " .. ready.role .. " " .. ready.lane )
					self.botRoles[ready.hero] = ready.role
					self.botLanes[ready.hero] = ready.lane
					Tutorial:AddBot( ready.hero, ready.lane, "unfair", ready.isRadiant )
				end
				GameRules:GetGameModeEntity():SetBotThinkingEnabled( true ) -- Включаем им мозги
			end
		end )
	end
end

function CAddonTemplateGameMode:HoldBotTeleports() -- Раз в секунду держим ТП ботов на откате
	local time = GameRules:GetDOTATime( false, false )
	for _, hero in pairs( HeroList:GetAllHeroes() ) do
		local index = hero:entindex()
		local spawnTime = self.botSpawnTime[index]
		if spawnTime then -- Есть время появления, значит это бот
			if self.botTpFree[index] == nil then
				self.botTpFree[index] = BOT_TP_FREE + hero:GetPlayerOwnerID() * BOT_TP_STEP
			end
			if time < self.botTpFree[index] and GameRules:GetGameTime() - spawnTime > BOT_TP_WINDOW then
				local scroll = hero:GetItemInSlot( DOTA_ITEM_TP_SCROLL )
				if scroll and scroll:GetCooldownTimeRemaining() < 3 then
					scroll:StartCooldown( 10 ) -- Вот-вот откатится, поэтому продлеваем
				end
			end
		end
	end
end

function CAddonTemplateGameMode:OnLaneChoice( event ) -- Игрок нажал кнопку линии во время пика
	if event.role == "carry" or event.role == "mid" or event.role == "off" then
		self.playerRole = event.role
	end
end

local i = 1 -- Итератор для CHECKPOINTS

function CAddonTemplateGameMode:TimeOver()
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		local time = GameRules:GetDOTATime( false, false ) -- Два false значат «не учитывать преигру и отрицательное время».
		if time >= CHECKPOINTS[i] then -- Проверка времени
			networth = PlayerResource:GetNetWorth(PLAYER_ID)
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
			