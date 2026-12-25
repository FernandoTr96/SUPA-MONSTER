--!strict
-- Tunable camera and cursor values. Distances are in studs.

return table.freeze({
	-- The camera counts as first person while it is closer than this to its focus (the head).
	-- Roblox's own camera scripts use the same 1 stud limit.
	FirstPersonMaxDistance = 1,
})
