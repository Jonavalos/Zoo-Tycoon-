--!strict
-- Dibuja el movimiento de animales y visitantes a partir de lo que dice el servidor.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Movers = {}

function Movers.start()
	local settled: { [Model]: number } = {} -- último viaje ya terminado de dibujar

	CollectionService:GetInstanceRemovedSignal("ZooMover"):Connect(function(model)
		settled[model :: Model] = nil
	end)

	RunService.PreRender:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for _, instance in CollectionService:GetTagged("ZooMover") do
			local model = instance :: Model
			local start = model:GetAttribute("MoveStart") :: number?
			local from = model:GetAttribute("MoveFrom") :: Vector3?
			local to = model:GetAttribute("MoveTo") :: Vector3?
			if not start or not from or not to or settled[model] == start then
				continue
			end
			local offset = to - from
			local distance = offset.Magnitude
			if distance < 0.05 then
				settled[model] = start
				continue
			end
			local speed = model:GetAttribute("MoveSpeed") :: number
			local alpha = math.clamp((now - start) * speed / distance, 0, 1)
			local hop = if alpha < 1 then math.abs(math.sin((now - start) * 9)) * 0.25 else 0
			local position = from + offset * alpha
			model:PivotTo(CFrame.lookAlong(position + Vector3.new(0, hop, 0), offset))
			if alpha >= 1 then
				settled[model] = start
			end
		end
	end)
end

return Movers
