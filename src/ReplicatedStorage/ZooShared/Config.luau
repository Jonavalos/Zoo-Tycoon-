--!strict
-- Todos los números del juego están aquí. Cambia precios y ritmos en este archivo.

export type Habitat = { id: string, name: string, size: number, cost: number }
export type Species = {
	id: string,
	name: string,
	icon: string,
	cost: number,
	space: number, -- superficie que necesita cada animal
	appeal: number, -- cuánto atrae visitantes y cuánto pagan por verlo
	mealSize: number, -- comida y agua que gasta en cada toma
	speed: number,
}

local Config = {}

Config.StartingMoney = 1000
Config.SellRefund = 0.5

-- Ayuda para que nadie se quede sin dinero y sin poder jugar
Config.AidBelow = 300
Config.AidPerSecond = 2

Config.SlotCount = 3 -- partidas por jugador
Config.AutosaveSeconds = 60

Config.PlotSize = 160
Config.PlotCount = 8
Config.PlotSpacing = 176
Config.RoadWidth = 32

Config.Grid = 4
Config.HabitatGap = 8 -- pasillo mínimo entre hábitats
Config.EdgeMargin = 8
Config.EntranceDepth = 16 -- franja libre junto a la entrada

Config.FoodCost = 20
Config.WaterCost = 10

Config.NeedDecay = 1 -- puntos de hambre y sed por segundo
Config.EatBelow = 60 -- el animal come o bebe por debajo de este nivel
Config.MealGain = 40

Config.MaxVisitors = 12
Config.VisitorSpeed = 11
Config.PayPerAppeal = 1.5
Config.MinWelfareToPay = 40 -- con menos bienestar, el visitante no paga

Config.Habitats = {
	{ id = "small", name = "Hábitat pequeño", size = 24, cost = 200 },
	{ id = "medium", name = "Hábitat mediano", size = 32, cost = 400 },
	{ id = "large", name = "Hábitat grande", size = 48, cost = 800 },
} :: { Habitat }

Config.Species = {
	{ id = "rabbit", name = "Conejo", icon = "🐰", cost = 100, space = 100, appeal = 4, mealSize = 4, speed = 9 },
	{ id = "zebra", name = "Cebra", icon = "🦓", cost = 300, space = 340, appeal = 10, mealSize = 10, speed = 7 },
	{ id = "lion", name = "León", icon = "🦁", cost = 800, space = 750, appeal = 25, mealSize = 16, speed = 6 },
} :: { Species }

function Config.getHabitat(id: unknown): Habitat?
	for _, habitat in Config.Habitats do
		if habitat.id == id then
			return habitat
		end
	end
	return nil
end

function Config.getSpecies(id: unknown): Species?
	for _, species in Config.Species do
		if species.id == id then
			return species
		end
	end
	return nil
end

return Config
