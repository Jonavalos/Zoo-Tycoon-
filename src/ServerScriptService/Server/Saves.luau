-- Loads and saves player progress under "User_<id>".
-- Each session puts a lock on the key, so a new session cannot load
-- until the previous one has written its final save.
local HttpService = game:GetService("HttpService")

local Saves = {}
Saves.__index = Saves

-- options are only meant for tests
function Saves.new(store, options)
	options = options or {}
	return setmetatable({
		store = store,
		lockSeconds = options.lockSeconds or 300,            -- a lock not renewed for this long is ignored (crashed server)
		lockWaits = options.lockWaits or { 1, 2, 4, 8, 15 }, -- seconds between tries while another session holds the lock
		maxAttempts = options.maxAttempts or 4,
		retryDelay = options.retryDelay or 1,
	}, Saves)
end

function Saves:_backoff(attempt)
	task.wait(self.retryDelay * 2 ^ (attempt - 1) * (0.5 + math.random()))
end

-- Yields. Returns data (nil for a new player) and a session. session.status is:
--   ready: progress is saved   | locked: still open in another session
--   error: could not be loaded | off: no data store | left: the player is gone
--   lost (set by save): another server took the lock
function Saves:load(userId, stillHere, onWait)
	local session = { key = "User_" .. userId, userId = userId, lockId = HttpService:GenerateGUID(false), status = "left", busy = false }
	if not self.store then
		session.status = "off"
		return nil, session
	end
	local errors, waits = 0, 0
	while stillHere() do
		local blocked, isNew = false, false
		local ok, result = pcall(function()
			return self.store:UpdateAsync(session.key, function(old)
				blocked, isNew = false, old == nil
				local data = old or {}
				local lock = data.lock
				if lock and lock.id ~= session.lockId and os.time() - lock.time < self.lockSeconds then
					blocked = true
					return nil -- cancels the write
				end
				data.lock = { id = session.lockId, time = os.time() }
				return data, { userId }
			end)
		end)
		if ok and not blocked then
			session.status = "ready"
			return if isNew then nil else result, session
		elseif ok then
			waits += 1
			if waits > #self.lockWaits then
				session.status = "locked"
				return nil, session
			end
			if waits == 1 and onWait then onWait() end
			task.wait(self.lockWaits[waits])
		else
			errors += 1
			warn("Load failed (attempt " .. errors .. "): " .. tostring(result))
			if errors >= self.maxAttempts then
				session.status = "error"
				return nil, session
			end
			self:_backoff(errors)
		end
	end
	return nil, session
end

-- Yields. capture() returns the data to write; without it the stored data is kept.
-- release = true is the final save and frees the lock. Returns whether it was saved.
function Saves:save(session, capture, release)
	-- one at a time, so an older save can never land on top of a newer one
	while session.busy do task.wait() end
	if session.status ~= "ready" then return false end
	session.busy = true
	local saved = false
	for attempt = 1, self.maxAttempts do
		local lost = false
		local ok, err = pcall(function()
			self.store:UpdateAsync(session.key, function(old)
				lost = not (old and old.lock and old.lock.id == session.lockId)
				if lost then return nil end
				local data = if capture then capture() else old
				data.lock = if release then nil else { id = session.lockId, time = os.time() }
				return data, { session.userId }
			end)
		end)
		if ok then
			saved = not lost
			if lost then session.status = "lost" end
			break
		end
		warn("Save failed (attempt " .. attempt .. "): " .. tostring(err))
		if attempt < self.maxAttempts then self:_backoff(attempt) end
	end
	if saved and release then session.status = "released" end
	session.busy = false
	return saved
end

return Saves
