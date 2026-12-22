-- Qustāh · Loader

-- this file: queued after every teleport, so the next place opens its own script
local selfLink = "https://qustah.xyz/loader.lua"
-- the scripts themselves live in their own repo (the file is named after the game entry below)
local scriptsLink = "https://raw.githubusercontent.com/79650/jewvjs-s-savhas-sh-sahsvsjebebs-wneve/refs/heads/main/%s.lua"
local games = {
	{ Name = "Shindo Life", GameIds = { 1511883870 }, Script = "QustahShindo" },
	-- (Minigames carries Target Assist: in its place it runs that)
	{ Name = "Minigames", PlaceIds = { 277751860, 12946369250 }, Script = "QustahMinigames" },
}

local StarterGui = game:GetService("StarterGui")
local function notice(text)
	pcall(function() StarterGui:SetCore("SendNotification", { Title = "Qustāh", Text = text, Duration = 8 }) end)
	warn("[Qustāh] " .. text)
end

-- jsDelivr copy of a raw GitHub file: used when raw fails (some connections get raw requests reset)
local function mirrorOf(url)
	return (url:gsub("^https://raw%.githubusercontent%.com/([^/]+)/([^/]+)/refs/heads/([^/]+)/", "https://cdn.jsdelivr.net/gh/%1/%2@%3/"))
end

local function gameHere()
	for _, entry in ipairs(games) do
		if table.find(entry.GameIds or {}, game.GameId) or table.find(entry.PlaceIds or {}, game.PlaceId) then return entry end
	end
	return nil
end

-- after every teleport the loader runs again (queued once per server, the moment a teleport starts, as Infinite
-- Yield's keepiy does: a queue made long before can be pushed out by scripts queued after it on some executors), so
-- the next place opens its own script; the scripts' own "re-execute after teleport" stays out of it while this is on
-- (env.QustahLoaderQueued holds the JobId of the server it was set in: a value left over from an earlier server must
-- not stop the loader from hooking the next teleport)
local env = (getgenv and getgenv()) or _G
local queue = (syn and syn.queue_on_teleport) or queue_on_teleport or (fluxus and fluxus.queue_on_teleport)
if queue and env.QustahLoaderQueued ~= game.JobId then
	-- (no "?t=" here: qustah.xyz/loader.lua is routed to the Worker only without a query string, and the Worker never caches)
	local code = ('local function say(text) pcall(function() game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Qustāh", Text = text, Duration = 8 }) end) end\n'
		.. 'if not game:IsLoaded() then game.Loaded:Wait() end\n'
		.. 'warn("[Qustāh] reloading after the teleport")\n'
		.. 'local ok, source = pcall(function() return game:HttpGet(%q, true) end)\n'
		.. 'local run = loadstring(ok and type(source) == "string" and source or "")\n'
		.. 'if run then run() else say("Couldn\'t reload after the teleport: " .. tostring(ok and "not a script" or source)) end'):format(selfLink)
	env.QustahLoaderQueued = game.JobId
	local queued = false
	game:GetService("Players").LocalPlayer.OnTeleport:Connect(function(state)
		if queued or not (state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress) then return end
		queued = pcall(queue, code)
	end)
end

local entry = gameHere()
if not entry then
	notice("This game isn't supported.")
	return
end
-- qustah.xyz first (the Worker fetches it from GitHub, so logs show qustah.xyz, not the repo), jsDelivr when it fails
local source, problem
for _, url in ipairs({ "https://qustah.xyz/q/hub/" .. entry.Script .. ".lua", mirrorOf(scriptsLink:format(entry.Script)) }) do
	local ok, text = pcall(function() return game:HttpGet(url .. "?t=" .. os.time(), true) end)
	if ok and type(text) == "string" and #text > 0 then
		source = text
		break
	end
	problem = ok and "empty answer" or tostring(text)
end
if not source then
	notice(entry.Name .. ": couldn't load the script (" .. tostring(problem) .. ")")
	return
end
local chunk, compileError = loadstring(source, "=" .. entry.Name)
if not chunk then
	notice(entry.Name .. ": the script failed to compile (" .. tostring(compileError) .. ")")
	return
end
local ran, runError = pcall(chunk)
if not ran then notice(entry.Name .. ": the script stopped with an error (" .. tostring(runError) .. ")") end
