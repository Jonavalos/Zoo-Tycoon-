--!strict
-- Reglas de colocación. El cliente las usa para la vista previa y el servidor para decidir.

local Config = require(script.Parent.Config)

export type Placed = { x: number, z: number, size: number }

local Rules = {}

function Rules.snap(value: number): number
	return math.round(value / Config.Grid) * Config.Grid
end

-- x, z: centro del hábitat en coordenadas de la parcela (la entrada está en -Z)
function Rules.canPlace(x: number, z: number, size: number, placed: { Placed }): (boolean, string?)
	local half = Config.PlotSize / 2
	local reach = size / 2
	local limit = half - Config.EdgeMargin - reach

	-- Escrito en positivo para que NaN también falle
	local inside = math.abs(x) <= limit and z <= limit and z >= -half + Config.EntranceDepth + reach
	if not inside then
		return false, "Tiene que caber dentro de tu parcela"
	end
	if x % Config.Grid ~= 0 or z % Config.Grid ~= 0 then
		return false, "Posición no válida"
	end

	for _, other in placed do
		local minimum = reach + other.size / 2 + Config.HabitatGap
		if math.abs(x - other.x) < minimum and math.abs(z - other.z) < minimum then
			return false, "Demasiado cerca de otro hábitat"
		end
	end
	return true, nil
end

return Rules
