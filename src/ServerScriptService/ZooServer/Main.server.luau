--!strict
-- El servidor manda: dinero, compras, colocación, bienestar y visitantes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.ZooShared.Config)
local Rules = require(ReplicatedStorage.ZooShared.Rules)
local Builder = require(script.Parent.Builder)
local Paths = require(script.Parent.Paths)
local Saves = require(script.Parent.Saves)

type Animal = {
	species: Config.Species,
	model: Model,
	position: Vector3,
	arriveAt: number,
	nextMove: number,
	satiety: number,
	hydration: number,
	welfare: number,
}
type Habitat = {
	id: number,
	def: Config.Habitat,
	x: number,
	z: number,
	size: number,
	cframe: CFrame,
	model: Model,
	food: number,
	water: number,
	animals: { Animal },
	removed: boolean,
}
type Plot = { cframe: CFrame, model: Model, label: TextLabel, owner: Player? }
type Zoo = {
	player: Player,
	plot: Plot,
	money: IntValue,
	habitats: { Habitat },
	visitors: number,
	active: boolean,
	folder: Folder,
	lastAction: number,
	nextId: number,
}
-- Un jugador con parcela. Tiene zoo solo mientras juega una partida.
type Session = {
	player: Player,
	plot: Plot,
	money: IntValue,
	save: Saves.Session,
	slot: number?,
	finished: boolean,
}

local world = Instance.new("Folder")
world.Name = "ZooWorld"
world.Parent = Workspace

local remote = Instance.new("RemoteFunction")
remote.Name = "ZooAction"
remote.Parent = ReplicatedStorage

local slotRemote = Instance.new("RemoteFunction")
slotRemote.Name = "ZooSlots"
slotRemote.Parent = ReplicatedStorage

local plots: { Plot } = {}
local zoos: { [Player]: Zoo } = {}
local sessions: { [Player]: Session } = {}

Builder.road(world)
local columns = Config.PlotCount / 2
for index = 1, Config.PlotCount do
	local column = (index - 1) // 2
	local x = (column - (columns - 1) / 2) * Config.PlotSpacing
	local z = Config.RoadWidth / 2 + Config.PlotSize / 2
	local cframe = if index % 2 == 1 then CFrame.new(x, 0, z) else CFrame.new(x, 0, -z) * CFrame.Angles(0, math.pi, 0)
	local model, label = Builder.plot(world, index, cframe)
	plots[index] = { cframe = cframe, model = model, label = label, owner = nil }
end

local function moveTo(model: Model, from: Vector3, to: Vector3, speed: number): number
	model:SetAttribute("MoveFrom", from)
	model:SetAttribute("MoveTo", to)
	model:SetAttribute("MoveSpeed", speed)
	model:SetAttribute("MoveStart", Workspace:GetServerTimeNow())
	return (to - from).Magnitude / speed
end

-- Bienestar -----------------------------------------------------------------

local function spaceScore(habitat: Habitat): number
	local needed = 0
	for _, animal in habitat.animals do
		needed += animal.species.space
	end
	if needed == 0 then
		return 1
	end
	return math.min(1, habitat.size * habitat.size / needed)
end

local function publishHabitat(habitat: Habitat)
	local space = spaceScore(habitat)
	local total = 0
	for _, animal in habitat.animals do
		animal.welfare = (animal.satiety + animal.hydration) / 2 * space
		total += animal.welfare
		animal.model:SetAttribute("Satiety", math.round(animal.satiety))
		animal.model:SetAttribute("Hydration", math.round(animal.hydration))
		animal.model:SetAttribute("Welfare", math.round(animal.welfare))
	end
	local model = habitat.model
	model:SetAttribute("Food", math.round(habitat.food))
	model:SetAttribute("Water", math.round(habitat.water))
	model:SetAttribute("Space", math.round(space * 100))
	model:SetAttribute("Animals", #habitat.animals)
	model:SetAttribute("Welfare", if #habitat.animals > 0 then math.round(total / #habitat.animals) else 0)
	local food, water = model:FindFirstChild("Food") :: BasePart?, model:FindFirstChild("Water") :: BasePart?
	if food and water then
		food.Transparency = if habitat.food > 0 then 0 else 1
		water.Transparency = if habitat.water > 0 then 0 else 1
	end
end

local function publishZoo(zoo: Zoo)
	local total, count = 0, 0
	for _, habitat in zoo.habitats do
		for _, animal in habitat.animals do
			total += animal.welfare
			count += 1
		end
	end
	zoo.player:SetAttribute("ZooWelfare", if count > 0 then math.round(total / count) else 0)
	zoo.player:SetAttribute("ZooAnimals", count)
	zoo.player:SetAttribute("ZooVisitors", zoo.visitors)
end

-- Lo que vale ver un hábitat según el bienestar de cada animal
local function habitatValue(habitat: Habitat): number
	local value = 0
	for _, animal in habitat.animals do
		if animal.welfare >= Config.MinWelfareToPay then
			value += animal.species.appeal * animal.welfare / 100
		end
	end
	return value
end

-- Animales ------------------------------------------------------------------

local function inHabitat(habitat: Habitat, x: number, z: number): Vector3
	return (habitat.cframe * CFrame.new(x, 0.4, z)).Position
end

local function sendAnimal(animal: Animal, to: Vector3)
	local now = os.clock()
	if now < animal.arriveAt then
		return
	end
	animal.arriveAt = now + moveTo(animal.model, animal.position, to, animal.species.speed)
	animal.position = to
	animal.nextMove = animal.arriveAt + math.random(2, 6)
end

local function stepAnimal(habitat: Habitat, animal: Animal)
	animal.satiety = math.max(0, animal.satiety - Config.NeedDecay)
	animal.hydration = math.max(0, animal.hydration - Config.NeedDecay)

	local meal = animal.species.mealSize
	local trough = habitat.size / 2 - 8
	if animal.satiety < Config.EatBelow and habitat.food > 0 then
		local eaten = math.min(meal, habitat.food)
		habitat.food -= eaten
		animal.satiety = math.min(100, animal.satiety + Config.MealGain * eaten / meal)
		sendAnimal(animal, inHabitat(habitat, -5, trough))
	elseif animal.hydration < Config.EatBelow and habitat.water > 0 then
		local drunk = math.min(meal, habitat.water)
		habitat.water -= drunk
		animal.hydration = math.min(100, animal.hydration + Config.MealGain * drunk / meal)
		sendAnimal(animal, inHabitat(habitat, 5, trough))
	elseif os.clock() >= animal.nextMove then
		local reach = habitat.size / 2 - 6
		sendAnimal(animal, inHabitat(habitat, (math.random() * 2 - 1) * reach, (math.random() * 2 - 1) * reach))
	end
end

-- Visitantes ----------------------------------------------------------------

local function runVisitor(zoo: Zoo)
	local plotCFrame = zoo.plot.cframe
	local gate = Vector3.new(2, 0, -Config.PlotSize / 2 + 2)
	local outside = Vector3.new(2, 0, -Config.PlotSize / 2 - 12)
	local function toWorld(v: Vector3): Vector3
		return (plotCFrame * CFrame.new(v + Vector3.new(0, 0.2, 0))).Position
	end

	local model, label = Builder.visitor(toWorld(outside))
	model.Parent = zoo.folder
	local position = outside

	local function walk(to: Vector3)
		task.wait(moveTo(model, toWorld(position), toWorld(to), Config.VisitorSpeed))
		position = to
	end
	local function walkPath(to: Vector3): boolean
		local points = Paths.find(position, to, zoo.habitats :: any)
		if not points then
			return false
		end
		for _, point in points do
			if not zoo.active then
				return false
			end
			walk(point)
		end
		return true
	end

	walk(gate)

	local targets: { Habitat } = {}
	for _, habitat in zoo.habitats do
		if #habitat.animals > 0 then
			table.insert(targets, math.random(#targets + 1), habitat)
		end
	end
	for index = 1, math.min(3, #targets) do
		local habitat = targets[index]
		if not zoo.active then
			break
		end
		if not habitat.removed and walkPath(Paths.viewpoint(habitat)) and not habitat.removed and zoo.active then
			task.wait(2)
			local pay = math.round(habitatValue(habitat) * Config.PayPerAppeal)
			if habitat.removed or not zoo.active then
				label.Text = ""
			elseif pay > 0 then
				zoo.money.Value += pay
				label.Text = `😊 +${pay}`
			else
				label.Text = "😢"
			end
			task.wait(1.5)
			label.Text = ""
		end
	end

	if zoo.active then
		walkPath(gate)
	end
	if zoo.active then
		walk(outside)
	end
	model:Destroy()
end

local function stepZoo(zoo: Zoo)
	local attraction = 0
	for _, habitat in zoo.habitats do
		for _, animal in habitat.animals do
			stepAnimal(habitat, animal)
		end
		publishHabitat(habitat)
		attraction += habitatValue(habitat)
	end

	if zoo.money.Value < Config.AidBelow then
		zoo.money.Value += Config.AidPerSecond
	end

	if attraction > 0 and zoo.visitors < Config.MaxVisitors then
		if math.random() < math.clamp(attraction / 60, 0.25, 0.6) then
			zoo.visitors += 1
			task.spawn(function()
				local ok, err = pcall(runVisitor, zoo)
				zoo.visitors -= 1
				if not ok then
					warn("Visitante:", err)
				end
			end)
		end
	end
	publishZoo(zoo)
end

-- Acciones del jugador ------------------------------------------------------

local function findHabitat(zoo: Zoo, id: unknown): Habitat?
	for _, habitat in zoo.habitats do
		if habitat.id == id then
			return habitat
		end
	end
	return nil
end

local function charge(zoo: Zoo, cost: number): boolean
	if zoo.money.Value < cost then
		return false
	end
	zoo.money.Value -= cost
	return true
end

-- Lo usan tanto las compras como la carga de una partida
local function addHabitat(zoo: Zoo, def: Config.Habitat, x: number, z: number): Habitat
	local cframe = zoo.plot.cframe * CFrame.new(x, 0, z)
	local model = Builder.habitat(def, cframe)
	local habitat: Habitat = {
		id = zoo.nextId,
		def = def,
		x = x,
		z = z,
		size = def.size,
		cframe = cframe,
		model = model,
		food = 0,
		water = 0,
		animals = {},
		removed = false,
	}
	zoo.nextId += 1
	table.insert(zoo.habitats, habitat)
	model:SetAttribute("HabitatId", habitat.id)
	model:SetAttribute("X", x)
	model:SetAttribute("Z", z)
	model:SetAttribute("Size", def.size)
	model:SetAttribute("DisplayName", def.name)
	publishHabitat(habitat)
	model.Parent = zoo.folder
	return habitat
end

local function addAnimal(habitat: Habitat, species: Config.Species, x: number, z: number, satiety: number, hydration: number)
	local position = inHabitat(habitat, x, z)
	local model = Builder.animal(species, position)
	model:SetAttribute("Species", species.id)
	table.insert(habitat.animals, {
		species = species,
		model = model,
		position = position,
		arriveAt = 0,
		nextMove = os.clock() + 1,
		satiety = satiety,
		hydration = hydration,
		welfare = 0,
	})
	publishHabitat(habitat)
	model.Parent = habitat.model
end

local NO_MONEY = "No tienes suficiente dinero"
local actions: { [string]: (Zoo, unknown, unknown, unknown) -> (boolean, string) } = {}

function actions.PlaceHabitat(zoo, habitatId, x, z)
	local def = Config.getHabitat(habitatId)
	if not def or typeof(x) ~= "number" or typeof(z) ~= "number" then
		return false, "Petición no válida"
	end
	local allowed, reason = Rules.canPlace(x, z, def.size, zoo.habitats :: any)
	if not allowed then
		return false, reason or "No se puede colocar ahí"
	end
	if not charge(zoo, def.cost) then
		return false, NO_MONEY
	end
	local cframe = addHabitat(zoo, def, x, z).cframe

	-- Nadie se queda encerrado dentro de la valla nueva
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			local offset = cframe:PointToObjectSpace(character:GetPivot().Position)
			local reach = def.size / 2 + 2
			if math.abs(offset.X) < reach and math.abs(offset.Z) < reach then
				character:PivotTo(cframe * CFrame.new(0, 4, -def.size / 2 - 5) * CFrame.Angles(0, math.pi, 0))
			end
		end
	end
	return true, `{def.name} construido`
end

function actions.BuyAnimal(zoo, habitatId, speciesId)
	local habitat, species = findHabitat(zoo, habitatId), Config.getSpecies(speciesId)
	if not habitat or not species then
		return false, "Petición no válida"
	end
	if #habitat.animals >= 12 then
		return false, "Este hábitat está lleno"
	end
	if not charge(zoo, species.cost) then
		return false, NO_MONEY
	end
	addAnimal(habitat, species, 0, 0, 70, 70)
	publishZoo(zoo)
	return true, `{species.icon} {species.name} ha llegado a tu zoo`
end

function actions.Refill(zoo, habitatId, kind)
	local habitat = findHabitat(zoo, habitatId)
	if not habitat or (kind ~= "food" and kind ~= "water") then
		return false, "Petición no válida"
	end
	local isFood = kind == "food"
	if (if isFood then habitat.food else habitat.water) >= 95 then
		return false, "Ya está lleno"
	end
	if not charge(zoo, if isFood then Config.FoodCost else Config.WaterCost) then
		return false, NO_MONEY
	end
	if isFood then
		habitat.food = 100
	else
		habitat.water = 100
	end
	publishHabitat(habitat)
	return true, if isFood then "Comedero lleno" else "Bebedero lleno"
end

function actions.SellHabitat(zoo, habitatId)
	local habitat = findHabitat(zoo, habitatId)
	if not habitat then
		return false, "Petición no válida"
	end
	local value = habitat.def.cost
	for _, animal in habitat.animals do
		value += animal.species.cost
	end
	local refund = math.floor(value * Config.SellRefund)
	habitat.removed = true
	table.remove(zoo.habitats, table.find(zoo.habitats, habitat) :: number)
	habitat.model:Destroy()
	zoo.money.Value += refund
	publishZoo(zoo)
	return true, `Vendido por ${refund}`
end

remote.OnServerInvoke = function(player: Player, name: unknown, a: unknown, b: unknown, c: unknown)
	local zoo = zoos[player]
	if not zoo then
		return false, "No tienes parcela"
	end
	local action = if typeof(name) == "string" then actions[name] else nil
	if not action then
		return false, "Petición no válida"
	end
	local now = os.clock()
	if now - zoo.lastAction < 0.15 then
		return false, "Espera un momento"
	end
	zoo.lastAction = now
	return action(zoo, a, b, c)
end

-- Partidas -------------------------------------------------------------------

local function snapshot(zoo: Zoo): Saves.Slot
	local habitats: { Saves.SavedHabitat } = {}
	for _, habitat in zoo.habitats do
		local animals: { Saves.SavedAnimal } = {}
		for _, animal in habitat.animals do
			table.insert(animals, {
				species = animal.species.id,
				satiety = math.round(animal.satiety),
				hydration = math.round(animal.hydration),
			})
		end
		table.insert(habitats, {
			type = habitat.def.id,
			x = habitat.x,
			z = habitat.z,
			food = math.round(habitat.food),
			water = math.round(habitat.water),
			animals = animals,
		})
	end
	return { money = zoo.money.Value, savedAt = os.time(), habitats = habitats }
end

local function toGate(session: Session, character: Model)
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait()
	if character.Parent then
		character:PivotTo(session.plot.cframe * CFrame.new(0, 4, -Config.PlotSize / 2 + 5) * CFrame.Angles(0, math.pi, 0))
	end
end

local function startZoo(session: Session, slot: number)
	local player = session.player
	local saved = session.save.slots[tostring(slot)]

	local folder = Instance.new("Folder")
	folder.Name = "Zoo_" .. player.UserId
	folder.Parent = world

	session.money.Value = if saved then saved.money else Config.StartingMoney
	local zoo: Zoo = {
		player = player,
		plot = session.plot,
		money = session.money,
		habitats = {},
		visitors = 0,
		active = true,
		folder = folder,
		lastAction = 0,
		nextId = 1,
	}
	if saved then
		for _, item in saved.habitats do
			local def = Config.getHabitat(item.type)
			if def then
				local habitat = addHabitat(zoo, def, item.x, item.z)
				habitat.food = item.food
				habitat.water = item.water
				local reach = def.size / 2 - 6
				for _, animal in item.animals do
					local species = Config.getSpecies(animal.species)
					if species then
						local x, z = (math.random() * 2 - 1) * reach, (math.random() * 2 - 1) * reach
						addAnimal(habitat, species, x, z, animal.satiety, animal.hydration)
					end
				end
				publishHabitat(habitat)
			end
		end
	end
	publishZoo(zoo)

	zoos[player] = zoo
	session.slot = slot
	session.save.capture() -- una partida nueva existe desde que se elige
	player:SetAttribute("Playing", slot)
	if player.Character then
		task.spawn(toGate, session, player.Character)
	end
end

-- Pasa el zoo a la memoria de la partida y lo quita del mapa
local function stopZoo(session: Session)
	local zoo = zoos[session.player]
	if not zoo then
		return
	end
	session.save.capture()
	zoos[session.player] = nil
	session.slot = nil
	zoo.active = false
	zoo.folder:Destroy()
	session.player:SetAttribute("Playing", 0)
end

local function saveNow(session: Session): boolean
	local saved = Saves.save(session.save)
	session.player:SetAttribute("NotSaving", not saved)
	return saved
end

local function loadSession(session: Session)
	local player = session.player
	player:SetAttribute("SaveStatus", "loading")
	Saves.load(session.save, function()
		return not session.finished
	end)
	if session.finished then
		Saves.save(session.save, true) -- se fue mientras cargaba: soltar el candado
		return
	end
	player:SetAttribute("SaveStatus", session.save.status)
end

local function listSlots(session: Session): { any }
	local result: { any } = {}
	for slot = 1, Config.SlotCount do
		local saved = session.save.slots[tostring(slot)]
		if saved then
			local animals = 0
			for _, habitat in saved.habitats do
				animals += #habitat.animals
			end
			result[slot] = { money = saved.money, savedAt = saved.savedAt, habitats = #saved.habitats, animals = animals }
		else
			result[slot] = false
		end
	end
	return result
end

slotRemote.OnServerInvoke = function(player: Player, name: unknown, slot: unknown): any
	local session = sessions[player]
	if not session or session.finished then
		return nil
	end
	local status = session.save.status
	local playing = zoos[player] ~= nil

	if name == "List" then
		return listSlots(session)
	elseif name == "Exit" and playing then
		stopZoo(session)
		task.spawn(saveNow, session)
		return true
	elseif playing then
		return false
	elseif name == "Retry" and (status == "locked" or status == "error") then
		task.spawn(loadSession, session)
		return true
	elseif name == "PlayWithoutSaving" and status == "error" then
		session.save.status = "off"
		player:SetAttribute("NotSaving", true)
		player:SetAttribute("SaveStatus", "off")
		return true
	end

	if status ~= "ready" and status ~= "off" then
		return false
	end
	if typeof(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Config.SlotCount then
		return false
	end
	if name == "Choose" then
		startZoo(session, slot)
		return true
	elseif name == "Delete" and session.save.slots[tostring(slot)] then
		session.save.slots[tostring(slot)] = nil
		task.spawn(saveNow, session)
		return true
	end
	return false
end

-- Entrada y salida de jugadores ----------------------------------------------

local function onPlayerAdded(player: Player)
	if sessions[player] then
		return
	end
	local plotIndex: number? = nil
	for index, plot in plots do
		if not plot.owner then
			plotIndex = index
			break
		end
	end
	if not plotIndex then
		player:SetAttribute("PlotIndex", 0) -- solo puede mirar
		return
	end
	local plot = plots[plotIndex]
	plot.owner = player
	plot.label.Text = `Zoo de {player.DisplayName}`

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local money = Instance.new("IntValue")
	money.Name = "Dinero"
	money.Parent = stats
	stats.Parent = player

	local session: Session = {
		player = player,
		plot = plot,
		money = money,
		save = Saves.newSession(player.UserId),
		slot = nil,
		finished = false,
	}
	session.save.capture = function()
		local zoo = zoos[player]
		if zoo and session.slot then
			session.save.slots[tostring(session.slot)] = snapshot(zoo)
		end
	end
	sessions[player] = session
	player:SetAttribute("Playing", 0)
	player:SetAttribute("PlotCFrame", plot.cframe)
	player:SetAttribute("PlotIndex", plotIndex)

	player.CharacterAdded:Connect(function(character)
		toGate(session, character)
	end)
	if player.Character then
		task.spawn(toGate, session, player.Character)
	end

	loadSession(session)

	-- Autoguardado, desfasado al azar para no guardar a todos a la vez
	task.wait(math.random() * Config.AutosaveSeconds)
	while not session.finished do
		if session.save.status == "ready" then
			saveNow(session)
		end
		task.wait(Config.AutosaveSeconds)
	end
end

local pendingSaves = 0
local function finishSession(session: Session)
	if session.finished then
		return
	end
	session.finished = true
	stopZoo(session)
	sessions[session.player] = nil
	session.plot.owner = nil
	session.plot.label.Text = "Parcela libre"
	pendingSaves += 1
	Saves.save(session.save, true)
	pendingSaves -= 1
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	if session then
		finishSession(session)
	end
end)
game:BindToClose(function()
	for _, session in table.clone(sessions) do
		task.spawn(finishSession, session)
	end
	local limit = os.clock() + 25
	while pendingSaves > 0 and os.clock() < limit do
		task.wait(0.1)
	end
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

while true do
	task.wait(1)
	for _, zoo in zoos do
		stepZoo(zoo)
	end
end
