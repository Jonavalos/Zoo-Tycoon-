-- Draws the visitors of every island. The server sends each walk once, with its
-- start time, so all players see the same visitor in the same place.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = game:GetService("Players").LocalPlayer
local folder = game:GetService("ReplicatedStorage"):WaitForChild("Visitors")
local VIEW_DISTANCE = 230 -- visitors farther than this from the camera are not drawn
local GROUND = 0.2        -- height of the paths

local models = Instance.new("Folder") models.Name = "VisitorModels" models.Parent = workspace
local skins = { Color3.fromRGB(245, 205, 170), Color3.fromRGB(225, 175, 130), Color3.fromRGB(170, 115, 80), Color3.fromRGB(110, 75, 55) }
local hairs = { Color3.fromRGB(60, 40, 30), Color3.fromRGB(120, 75, 40), Color3.fromRGB(225, 180, 90), Color3.fromRGB(190, 80, 50), Color3.fromRGB(170, 170, 175) }
local shirts = {
	Color3.fromRGB(235, 85, 85), Color3.fromRGB(80, 150, 240), Color3.fromRGB(255, 200, 70), Color3.fromRGB(110, 200, 120),
	Color3.fromRGB(190, 120, 235), Color3.fromRGB(255, 145, 90), Color3.fromRGB(90, 205, 200), Color3.fromRGB(255, 150, 195),
}
local trousers = { Color3.fromRGB(60, 75, 115), Color3.fromRGB(95, 80, 65), Color3.fromRGB(70, 70, 80), Color3.fromRGB(150, 130, 95) }

-- Parts with their offset from the feet. "swing" parts turn around "joint" while walking.
local function build(seed)
	local rng = Random.new(seed)
	local function pick(list) return list[rng:NextInteger(1, #list)] end
	local scale = if rng:NextNumber() < 0.25 then 0.65 else rng:NextNumber(0.88, 1.05) -- some are children
	local skin, hair, shirt, pants = pick(skins), pick(hairs), pick(shirts), pick(trousers)
	local model, limbs = Instance.new("Model"), {}
	model.Name = "Visitor"
	local function add(size, position, color, swing, joint)
		local part = Instance.new("Part") part.Size = size * scale part.Color = color
		part.Material = Enum.Material.SmoothPlastic part.Anchored = true part.CastShadow = false
		part.CanCollide = false part.CanQuery = false part.CanTouch = false part.Parent = model
		table.insert(limbs, {
			part = part, swing = swing or 0, joint = CFrame.new(Vector3.new(position.X, joint or 0, position.Z) * scale),
			offset = CFrame.new(Vector3.new(0, position.Y - (joint or 0), 0) * scale),
		})
	end
	local head = Vector3.new(0, 4.05, 0)
	add(Vector3.new(1.6, 1.6, 0.9), Vector3.new(0, 2.5, 0), shirt)
	add(Vector3.new(1.15, 1.1, 1.1), head, skin)
	for side = -1, 1, 2 do
		add(Vector3.new(0.7, 1.7, 0.75), Vector3.new(side * 0.42, 0.85, 0), pants, side * 0.6, 1.7)
		add(Vector3.new(0.55, 1.5, 0.6), Vector3.new(side * 1.1, 2.5, 0), skin, side * -0.5, 3.2)
		add(Vector3.new(0.16, 0.26, 0.06), head + Vector3.new(side * 0.26, 0.1, -0.56), Color3.fromRGB(35, 30, 35))
	end
	local style = rng:NextInteger(1, 3)
	if style == 1 then -- cap
		local cap = pick(shirts)
		add(Vector3.new(1.25, 0.4, 1.2), head + Vector3.new(0, 0.65, 0), cap)
		add(Vector3.new(1, 0.14, 0.6), head + Vector3.new(0, 0.5, -0.8), cap)
	else
		add(Vector3.new(1.25, 0.4, 1.2), head + Vector3.new(0, 0.6, 0.03), hair)
		add(Vector3.new(1.25, if style == 2 then 0.7 else 1.5, 0.3), head + Vector3.new(0, if style == 2 then 0.2 else -0.2, 0.5), hair)
	end
	if rng:NextNumber() < 0.4 then add(Vector3.new(1.1, 1.2, 0.5), Vector3.new(0, 2.6, 0.7), pick(shirts)) end -- backpack
	return model, limbs, scale
end

local visitors = {}
local function add(item)
	local seed = item:GetAttribute("Seed")
	local model, limbs, scale = build(seed)
	visitors[item] = {
		model = model, limbs = limbs, scale = scale, index = 1, angle = nil,
		mine = item:GetAttribute("OwnerId") == player.UserId, origin = item:GetAttribute("Origin"),
		start = item:GetAttribute("Start"), points = HttpService:JSONDecode(item:GetAttribute("Path")),
	}
end
folder.ChildAdded:Connect(add)
for _, item in folder:GetChildren() do add(item) end
folder.ChildRemoved:Connect(function(item)
	if visitors[item] then visitors[item].model:Destroy() end
	visitors[item] = nil
end)

local function showPayment(visitor, amount)
	local sign = Instance.new("BillboardGui") sign.Size = UDim2.fromScale(4, 1.6) sign.StudsOffsetWorldSpace = Vector3.new(0, 1.8, 0)
	sign.MaxDistance = 120 sign.Adornee = visitor.limbs[2].part sign.Parent = visitor.model
	local label = Instance.new("TextLabel") label.Size = UDim2.fromScale(1, 1) label.BackgroundTransparency = 1 label.TextScaled = true
	label.Font = Enum.Font.FredokaOne label.TextColor3 = Color3.fromRGB(255, 170, 210) label.TextStrokeTransparency = 0.3
	label.Text = "+" .. amount .. " 🎟️" label.Parent = sign
	TweenService:Create(sign, TweenInfo.new(1.4), { StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0) }):Play()
	task.delay(1.4, sign.Destroy, sign)
end

RunService.PreRender:Connect(function(delta)
	local now, eye = workspace:GetServerTimeNow(), workspace.CurrentCamera.CFrame.Position
	local parts, frames = {}, {}
	for _, visitor in visitors do
		local time, points = now - visitor.start, visitor.points
		local paid = 0
		while visitor.index < #points and time >= points[visitor.index][4] do
			paid = points[visitor.index][5]
			visitor.index += 1
		end
		local to = points[visitor.index]
		local from = points[math.max(1, visitor.index - 1)]
		-- x and z on the island; waiting = looking at a habitat
		local waiting = time >= to[3]
		local way = if waiting then 1 else math.clamp((time - from[4]) / math.max(0.01, to[3] - from[4]), 0, 1)
		local position = visitor.origin * Vector3.new(from[1] + (to[1] - from[1]) * way, GROUND, from[2] + (to[2] - from[2]) * way)
		if (position - eye).Magnitude > VIEW_DISTANCE then
			visitor.model.Parent = nil
			continue
		end
		local dx, dz = to[1] - from[1], to[2] - from[2]
		if dx ~= 0 or dz ~= 0 then
			local goal = math.atan2(-dx, -dz)
			local turn = (goal - (visitor.angle or goal) + math.pi) % (2 * math.pi) - math.pi
			visitor.angle = (visitor.angle or goal) + turn * math.min(1, delta * 8)
		end
		local step = if waiting then 0 else math.sin(time * 8 / visitor.scale)
		local hop = if waiting then math.abs(math.sin(time * 4)) * 0.12 else math.abs(step) * 0.1
		local root = visitor.origin.Rotation * CFrame.Angles(0, visitor.angle or 0, 0) + position + Vector3.new(0, hop, 0)
		for _, limb in visitor.limbs do
			table.insert(parts, limb.part)
			table.insert(frames, root * limb.joint * CFrame.Angles(step * limb.swing, 0, 0) * limb.offset)
		end
		visitor.model.Parent = models
		if paid > 0 and visitor.mine then showPayment(visitor, if player:GetAttribute("PassTickets") then paid * 2 else paid) end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)
