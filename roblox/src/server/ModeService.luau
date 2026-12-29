-- Режимы игры: таймер, объявления, победители и автосмена.
-- Новый режим — новый модуль в папке Modes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent.Data)
local Map = require(script.Parent.Map)
local Remotes = require(script.Parent.Remotes)

export type Round = {
	Running: boolean,
	Players: () -> { Player }, -- участники, которые ещё в игре
	remove: (Player) -> (),
	connect: (any, (...any) -> ()) -> (),
	add: (Instance) -> any, -- удалится в конце режима
	score: (string) -> (), -- строка под таймером
	finish: ({ Player }) -> (),
}

export type Mode = {
	Name: string,
	Title: string,
	Help: string,
	Map: string,
	MinPlayers: number,
	Duration: number,
	Start: (Round) -> (),
	TimeUp: (Round) -> { Player }, -- победители, если время вышло
}

local ModeService = {}
ModeService.List = {} :: { [string]: Mode }
ModeService.Auto = false

local current: { round: Round, mode: Mode, cleanup: () -> () }? = nil

local function status(title: string?, endsAt: number?, score: string?)
	ReplicatedStorage:SetAttribute("ModeTitle", title)
	ReplicatedStorage:SetAttribute("ModeEnds", endsAt)
	ReplicatedStorage:SetAttribute("ModeScore", score)
end

function ModeService.stop()
	local active = current
	if active then
		current = nil
		active.round.Running = false
		status(nil)
		active.cleanup()
	end
end

function ModeService.isRunning(): boolean
	return current ~= nil
end

local function addWin(player: Player)
	local profile = Data.get(player)
	profile.wins += 1
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Победы")
	if value and value:IsA("IntValue") then
		value.Value = profile.wins
	end
	task.spawn(Data.save, player)
end

function ModeService.start(name: string): string?
	local mode = ModeService.List[name]
	if not mode then
		return "Нет такого режима"
	end
	local participants = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			table.insert(participants, player)
		end
	end
	if #participants < mode.MinPlayers then
		return `Для режима «{mode.Title}» нужно игроков: {mode.MinPlayers}`
	end

	ModeService.stop()
	local returnTo = Map.Current
	local connections: { RBXScriptConnection } = {}
	local things: { Instance } = {}

	local round = { Running = true } :: Round
	function round.Players(): { Player }
		return table.clone(participants)
	end
	function round.remove(player: Player)
		local index = table.find(participants, player)
		if index then
			table.remove(participants, index)
		end
	end
	function round.connect(signal: any, callback: (...any) -> ())
		table.insert(connections, signal:Connect(callback))
	end
	function round.add(item: Instance): any
		table.insert(things, item)
		return item
	end
	function round.score(text: string)
		if round.Running then
			ReplicatedStorage:SetAttribute("ModeScore", text)
		end
	end
	function round.finish(winners: { Player })
		if not round.Running then
			return
		end
		local names = {}
		for _, player in winners do
			if player.Parent == Players then
				addWin(player)
				table.insert(names, player.DisplayName)
			end
		end
		Remotes.announce(if #names > 0 then `Победа: {table.concat(names, ", ")}!` else "Победителей нет")
		ModeService.stop()
	end

	current = {
		round = round,
		mode = mode,
		cleanup = function()
			for _, connection in connections do
				connection:Disconnect()
			end
			for _, item in things do
				item:Destroy()
			end
			if Map.Current ~= returnTo then
				Map.load(returnTo)
			end
		end,
	}

	Map.load(mode.Map)
	status(mode.Title, workspace:GetServerTimeNow() + mode.Duration)
	Remotes.announce(`{mode.Title}: {mode.Help}`)
	round.connect(Players.PlayerRemoving, round.remove)
	local ok, err = pcall(mode.Start, round)
	if not ok then
		warn("[Режим]", err)
		ModeService.stop()
		return "Режим не запустился: " .. tostring(err)
	end
	task.delay(mode.Duration, function()
		if round.Running then
			round.finish(mode.TimeUp(round))
		end
	end)
	return nil
end

function ModeService.init(folder: Instance)
	for _, module in folder:GetChildren() do
		if module:IsA("ModuleScript") then
			local mode = (require :: any)(module) :: Mode
			ModeService.List[mode.Name] = mode
		end
	end
	task.spawn(function()
		while true do
			task.wait(20)
			if ModeService.Auto and not current then
				local fits = {}
				for name, mode in ModeService.List do
					if #Players:GetPlayers() >= mode.MinPlayers then
						table.insert(fits, name)
					end
				end
				if #fits > 0 then
					ModeService.start(fits[math.random(#fits)])
				end
			end
		end
	end)
end

return ModeService
