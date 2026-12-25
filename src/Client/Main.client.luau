--!strict
-- Client entry point. Starts controllers in an explicit order; holds no game logic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- The client can run before ReplicatedStorage has finished replicating.
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig")) :: any

print(string.format("[%s] Client started (v%s)", GameConfig.Name, GameConfig.Version))
