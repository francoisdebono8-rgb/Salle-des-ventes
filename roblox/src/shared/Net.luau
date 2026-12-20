--!strict
-- Les deux canaux entre le joueur et le serveur. Le serveur les crée ; le client les attend.
--   Action (client → serveur) : { type = "buy_lot", i = 2 } — le serveur vérifie tout.
--   Update (serveur → client) : (événements, état visible ou nil).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

local FOLDER = "Net"

local function folder(): Folder
	if RunService:IsServer() then
		local f = ReplicatedStorage:FindFirstChild(FOLDER)
		if f == nil then
			f = Instance.new("Folder")
			f.Name = FOLDER
			for _, name in { "Action", "Update" } do
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = f
			end
			f.Parent = ReplicatedStorage
		end
		return f :: Folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER) :: Folder
end

function Net.action(): RemoteEvent
	return folder():WaitForChild("Action") :: RemoteEvent
end

function Net.update(): RemoteEvent
	return folder():WaitForChild("Update") :: RemoteEvent
end

return Net
