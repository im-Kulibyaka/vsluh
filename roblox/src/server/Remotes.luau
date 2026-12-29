-- Связь с клиентом.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = Instance.new("Folder")
folder.Name = "Remotes"

local function make(class: string, name: string): any
	local remote = Instance.new(class)
	remote.Name = name
	remote.Parent = folder
	return remote
end

local Remotes = {
	Run = make("RemoteEvent", "Run") :: RemoteEvent,
	Input = make("RemoteEvent", "Input") :: RemoteEvent,
	Camera = make("RemoteEvent", "Camera") :: RemoteEvent,
	Notify = make("RemoteEvent", "Notify") :: RemoteEvent,
	GetPanel = make("RemoteFunction", "GetPanel") :: RemoteFunction,
}
folder.Parent = ReplicatedStorage

function Remotes.toast(player: Player?, text: string, isError: boolean?)
	if player then
		Remotes.Notify:FireClient(player, "toast", text, isError == true)
	else
		print("[Команда]", text)
	end
end

function Remotes.announce(text: string)
	Remotes.Notify:FireAllClients("announce", text)
end

return Remotes
