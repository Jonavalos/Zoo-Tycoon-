--!strict
-- Pantalla para elegir partida. Se ve siempre que no se está jugando ninguna.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.ZooShared.Config)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer

local Menu = {}

local MESSAGES: { [string]: string } = {
	loading = "Cargando tus partidas...",
	locked = "Tus partidas siguen abiertas en otro servidor. Espera un momento y reintenta.",
	error = "No se pudieron cargar tus partidas. Las guardadas no se han tocado.",
	off = "Modo sin guardar: lo que hagas se perderá al salir.",
	ready = "Elige una partida",
}

function Menu.start(remote: RemoteFunction)
	local gui = Ui.make("ScreenGui", { Name = "ZooMenu", ResetOnSpawn = false, DisplayOrder = 10, Enabled = false }, nil)

	local window = Ui.make("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(680, 380),
		BackgroundColor3 = Ui.DARK,
		BackgroundTransparency = 0.05,
	}, gui)
	Ui.round(window, 16)
	Ui.make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 40),
		Position = UDim2.fromOffset(0, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 28,
		Text = "Zoo Tycoon",
	}, window)
	local message = Ui.make("TextLabel", {
		Name = "Message",
		Size = UDim2.new(1, -40, 0, 40),
		Position = UDim2.fromOffset(20, 54),
		BackgroundTransparency = 1,
		TextWrapped = true,
		Text = "",
	}, window)

	local cards = Ui.make("Frame", {
		Name = "Cards",
		Size = UDim2.new(1, 0, 0, 250),
		Position = UDim2.fromOffset(0, 106),
		BackgroundTransparency = 1,
	}, window)
	local problem = Ui.make("Frame", {
		Name = "Problem",
		Size = UDim2.new(1, 0, 0, 60),
		Position = UDim2.fromOffset(0, 180),
		BackgroundTransparency = 1,
		Visible = false,
	}, window)
	for _, frame in { cards, problem } do
		Ui.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 14),
		}, frame)
	end

	local refresh: () -> ()
	local busy = false
	local function call(...: any): any
		if busy then
			return nil
		end
		busy = true
		local ok, result = pcall(remote.InvokeServer, remote, ...)
		busy = false
		if not ok then
			message.Text = "No se pudo conectar con el servidor. Inténtalo otra vez."
			return nil
		end
		return result
	end

	Ui.button(problem, "Reintentar", UDim2.fromOffset(180, 48), Ui.GREEN, function()
		call("Retry")
	end)
	local unsaved = Ui.button(problem, "Jugar sin guardar", UDim2.fromOffset(180, 48), Ui.RED, function()
		call("PlayWithoutSaving")
	end)

	local function buildCard(slot: number, info: any)
		local card = Ui.make("Frame", {
			Name = "Slot" .. slot,
			Size = UDim2.fromOffset(200, 240),
			BackgroundColor3 = Color3.fromRGB(48, 62, 52),
			LayoutOrder = slot,
		}, cards)
		Ui.round(card, 12)
		Ui.make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.fromOffset(0, 10),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 18,
			Text = "Partida " .. slot,
		}, card)
		local details = "Vacía"
		if info then
			local when = DateTime.fromUnixTimestamp(info.savedAt):FormatLocalTime("D MMM, HH:mm", "es-es")
			details = `💰 ${info.money}\nHábitats: {info.habitats}\nAnimales: {info.animals}\n{when}`
		end
		Ui.make("TextLabel", {
			Name = "Details",
			Size = UDim2.new(1, -16, 0, 96),
			Position = UDim2.fromOffset(8, 42),
			BackgroundTransparency = 1,
			Text = details,
		}, card)
		local play = Ui.button(card, if info then "Continuar" else "Nueva partida", UDim2.new(1, -24, 0, 42), Ui.GREEN, function()
			call("Choose", slot)
		end)
		play.Name = "Play"
		play.Position = UDim2.fromOffset(12, 144)
		if info then
			local armed = false
			local delete
			delete = Ui.button(card, "Borrar", UDim2.new(1, -24, 0, 34), Ui.RED, function()
				if not armed then
					armed = true
					delete.Text = "¿Borrar para siempre?"
					task.delay(3, function()
						armed = false
						delete.Text = "Borrar"
					end)
					return
				end
				call("Delete", slot)
				refresh()
			end)
			delete.Name = "Delete"
			delete.TextSize = 14
			delete.Position = UDim2.fromOffset(12, 194)
		end
	end

	refresh = function()
		local visible = player:GetAttribute("Playing") == 0
		gui.Enabled = visible
		if not visible then
			return
		end
		local status = player:GetAttribute("SaveStatus") :: string? or "loading"
		message.Text = MESSAGES[status] or ""
		problem.Visible = status == "locked" or status == "error"
		unsaved.Visible = status == "error"
		local usable = status == "ready" or status == "off"
		cards.Visible = usable
		if not usable then
			return
		end
		local slots = call("List")
		if not slots then
			return
		end
		for _, child in cards:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for slot = 1, Config.SlotCount do
			buildCard(slot, slots[slot])
		end
	end

	player:GetAttributeChangedSignal("Playing"):Connect(refresh)
	player:GetAttributeChangedSignal("SaveStatus"):Connect(refresh)
	Ui.autoScale(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	refresh()
end

return Menu
