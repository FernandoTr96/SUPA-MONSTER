--!strict
-- Tunable values for the drag sound of the slide (client-only, cosmetic). Times are in seconds
-- and distances in studs.

return table.freeze({
	-- Asset of assets/audio/slide-drag.wav, as "rbxassetid://<id>". README.md explains how to
	-- upload it. While this is empty, slides keep the normal footsteps.
	SoundId = "rbxassetid://71569442370541",
	Volume = 0.6, -- Roblox's footsteps play at 0.65
	-- Playback speed, which also changes the pitch. It follows the horizontal speed, from
	-- MovementConfig.Slide.EndSpeed (Min) to MovementConfig.Momentum.MaxSpeed (Max).
	MinPlaybackSpeed = 0.85,
	MaxPlaybackSpeed = 1.15,
	-- Each slide shifts the playback speed by up to this fraction, so slides do not all sound the
	-- same.
	PlaybackSpeedVariation = 0.06,
	FadeInTime = 0, -- 0 starts at full volume: the sound has its own soft start
	-- Footsteps come back when this fade ends. 0 stops the drag at once.
	FadeOutTime = 0.2,
	-- Same as Roblox's footsteps, so a slide is heard from as far as a run.
	RollOffMinDistance = 5,
	RollOffMaxDistance = 150,
})
