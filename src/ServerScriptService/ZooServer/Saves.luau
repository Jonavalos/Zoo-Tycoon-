--!strict
-- Guarda las partidas de cada jugador en una sola clave, "User_<id>".
-- Un candado evita que dos servidores escriban a la vez y se pierda progreso.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

export type SavedAnimal = { species: string, satiety: number, hydration: number }
export type SavedHabitat = {
	type: string,
	x: number,
	z: number,
	food: number,
	water: number,
	animals: { SavedAnimal },
}
export type Slot = { money: number, savedAt: number, habitats: { SavedHabitat } }

-- loading: cargando | ready: se guarda | locked: abierta en otro servidor
-- error: no se pudo cargar | off: jugando sin guardar | lost: otro servidor tomó el candado
export type Session = {
	userId: number,
	lockId: string,
	status: string,
	slots: { [string]: Slot },
	busy: boolean,
	released: boolean,
	capture: () -> (), -- copia el zoo en juego a su partida justo antes de guardar
}

local Saves = {}

local STORE_NAME = "ZooSaves"
local LOCK_SECONDS = 300
local MAX_ERRORS = 4

local function getStore(): DataStore
	return DataStoreService:GetDataStore(STORE_NAME)
end

function Saves.newSession(userId: number): Session
	return {
		userId = userId,
		lockId = HttpService:GenerateGUID(false),
		status = "loading",
		slots = {},
		busy = false,
		released = false,
		capture = function() end,
	}
end

-- Espera a que termine. El resultado queda en session.status.
function Saves.load(session: Session, stillHere: () -> boolean)
	session.status = "loading"
	local errors, waits = 0, 0
	while stillHere() do
		local blocked = false
		local ok, result = pcall(function()
			return getStore():UpdateAsync("User_" .. session.userId, function(old: any)
				blocked = false
				local data = old or { version = 1, slots = {} }
				local lock = data.lock
				if lock and lock.id ~= session.lockId and os.time() - lock.time < LOCK_SECONDS then
					blocked = true
					return nil
				end
				data.lock = { id = session.lockId, time = os.time() }
				return data, { session.userId }
			end)
		end)
		if ok and not blocked and result then
			session.slots = (result :: any).slots or {}
			session.status = "ready"
			return
		elseif ok then
			waits += 1
			if waits >= 6 then
				session.status = "locked"
				return
			end
			task.wait(5)
		else
			errors += 1
			warn("No se pudo cargar la partida:", result)
			if errors >= MAX_ERRORS then
				session.status = "error"
				return
			end
			task.wait(2 ^ (errors - 1) * (0.5 + math.random()))
		end
	end
end

-- release: último guardado, suelta el candado. Devuelve si quedó guardado.
function Saves.save(session: Session, release: boolean?): boolean
	-- De uno en uno, para que un guardado viejo nunca pise a uno nuevo
	while session.busy do
		task.wait(0.1)
	end
	if session.status ~= "ready" or session.released then
		return false
	end
	session.busy = true
	session.capture()

	local saved = false
	for attempt = 1, MAX_ERRORS do
		local lost = false
		local ok, err = pcall(function()
			getStore():UpdateAsync("User_" .. session.userId, function(old: any)
				lost = false
				local data = old or { version = 1 }
				if not data.lock or data.lock.id ~= session.lockId then
					lost = true
					return nil
				end
				data.slots = session.slots
				data.lock = if release then nil else { id = session.lockId, time = os.time() }
				return data, { session.userId }
			end)
		end)
		if ok then
			if lost then
				session.status = "lost"
			end
			saved = not lost
			break
		end
		warn("No se pudo guardar la partida:", err)
		if attempt < MAX_ERRORS then
			task.wait(2 ^ (attempt - 1) * (0.5 + math.random()))
		end
	end

	if saved and release then
		session.released = true
	end
	session.busy = false
	return saved
end

return Saves
