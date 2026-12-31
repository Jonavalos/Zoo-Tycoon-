--!strict
-- Rutas de los visitantes sobre la cuadrícula de la parcela, rodeando los hábitats.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.ZooShared.Config)
local Rules = require(ReplicatedStorage.ZooShared.Rules)

local Paths = {}

local GRID = Config.Grid
local COUNT = Config.PlotSize / GRID
local HALF = Config.PlotSize / 2
local STEPS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function toCell(v: number): number
	return math.clamp(math.floor((v + HALF) / GRID) + 1, 1, COUNT)
end

local function toLocal(cell: number): number
	return -HALF + (cell - 0.5) * GRID
end

local function key(i: number, j: number): number
	return (j - 1) * COUNT + i
end

-- Devuelve los puntos de giro en coordenadas de la parcela, o nil si no hay camino
function Paths.find(from: Vector3, to: Vector3, placed: { Rules.Placed }): { Vector3 }?
	local blocked: { [number]: boolean } = {}
	for _, habitat in placed do
		local reach = habitat.size / 2
		for i = toCell(habitat.x - reach + 1), toCell(habitat.x + reach - 1) do
			for j = toCell(habitat.z - reach + 1), toCell(habitat.z + reach - 1) do
				blocked[key(i, j)] = true
			end
		end
	end

	local si, sj = toCell(from.X), toCell(from.Z)
	local gi, gj = toCell(to.X), toCell(to.Z)

	-- Se busca desde el destino para poder recorrer el camino hacia delante
	local distance: { [number]: number } = { [key(gi, gj)] = 0 }
	local queue = { { gi, gj } }
	local head = 1
	while queue[head] do
		local i, j = queue[head][1], queue[head][2]
		head += 1
		if i == si and j == sj then
			break
		end
		for _, step in STEPS do
			local ni, nj = i + step[1], j + step[2]
			if ni >= 1 and ni <= COUNT and nj >= 1 and nj <= COUNT then
				local k = key(ni, nj)
				local isStart = ni == si and nj == sj
				if distance[k] == nil and (isStart or not blocked[k]) then
					distance[k] = distance[key(i, j)] + 1
					table.insert(queue, { ni, nj })
				end
			end
		end
	end
	if distance[key(si, sj)] == nil then
		return nil
	end

	-- Mantener la dirección mientras acerque al destino evita el zigzag
	local points: { Vector3 } = {}
	local i, j = si, sj
	local current: { number }? = nil
	while not (i == gi and j == gj) do
		local here = distance[key(i, j)]
		local function closer(step: { number }): boolean
			local ni, nj = i + step[1], j + step[2]
			return ni >= 1 and ni <= COUNT and nj >= 1 and nj <= COUNT and distance[key(ni, nj)] == here - 1
		end
		if not (current and closer(current)) then
			if current then
				table.insert(points, Vector3.new(toLocal(i), 0, toLocal(j)))
			end
			for _, step in STEPS do
				if closer(step) then
					current = step
					break
				end
			end
		end
		local step = current :: { number }
		i += step[1]
		j += step[2]
	end
	table.insert(points, Vector3.new(toLocal(gi), 0, toLocal(gj)))
	return points
end

-- Un punto junto a la valla desde el que mirar el hábitat
function Paths.viewpoint(habitat: Rules.Placed): Vector3
	local out = habitat.size / 2 + GRID / 2
	local along = (math.random(habitat.size / GRID) - 0.5) * GRID - habitat.size / 2
	local side = math.random(4)
	if side == 1 then
		return Vector3.new(habitat.x + along, 0, habitat.z - out)
	elseif side == 2 then
		return Vector3.new(habitat.x + along, 0, habitat.z + out)
	elseif side == 3 then
		return Vector3.new(habitat.x - out, 0, habitat.z + along)
	end
	return Vector3.new(habitat.x + out, 0, habitat.z + along)
end

return Paths
