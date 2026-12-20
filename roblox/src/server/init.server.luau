--!strict
-- Point d'entrée du serveur. En deux temps : init() de tous les systèmes (ils se branchent les
-- uns aux autres), puis start() (ils commencent à travailler).

local Systems = script:WaitForChild("Systems")

local loaded: { [string]: any } = {}
for _, child in Systems:GetChildren() do
	if child:IsA("ModuleScript") then
		loaded[child.Name] = require(child) :: any
	end
end

for _, system in loaded do
	if typeof(system.init) == "function" then
		system.init()
	end
end

for _, system in loaded do
	if typeof(system.start) == "function" then
		task.spawn(system.start)
	end
end

print("[Atelier] serveur prêt")
