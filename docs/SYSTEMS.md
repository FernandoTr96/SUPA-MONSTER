# Systems

## Existing

| System | File | Responsibility |
|---|---|---|
| GameConfig | `src/Shared/Config/GameConfig.luau` | Game name, version and supported server size |
| Server entry point | `src/Server/Main.server.luau` | Starts the server; warns if the server size is outside 8 to 12 |
| CharacterService | `src/Server/Services/CharacterService.luau` | Sets the jump takeoff speed and puts player characters in the `PlayerCharacters` collision group. Registers the `PlayerPassThrough` group for props players walk through |
| MovementConfig | `src/Shared/Config/MovementConfig.luau` | Tunable movement values |
| Simulation | `src/Shared/Simulation/init.luau` | Runs gameplay on client and server under Server Authority, and gives each player their input actions |
| PlayerMovement | `src/Shared/Simulation/PlayerMovement.luau` | Player movement mechanics. Sprint (Left Shift, gamepad L3), dash (Q, gamepad Y) on the ground plus one jump-dash per jump in the air, slide (V or gamepad B while sprinting), wall climb (hold jump, slows as climbing time runs out), backward wall jump (while climbing, press jump again, or hold it and move back), acceleration, braking and air control. Calls Momentum, Slide, Steering, JumpControl and Dash |
| Momentum | `src/Shared/Simulation/Momentum.luau` | Speed the controllers aim for. Keeps speed on landing and lets it bleed off, and steers in the air without braking. Writes `Humanoid.WalkSpeed` from the `MoveSpeed` attribute |
| Steering | `src/Shared/Simulation/Steering.luau` | Sharp cornering on the ground: turns the velocity toward the pressed direction and keeps most of the speed. Sharp reversals brake through the ground controller |
| Dash | `src/Shared/Simulation/Dash.luau` | Dash burst: about 0.2 s at 75 studs/s in the direction of movement, then back to sprint speed. Leaving the ground keeps the speed (dash jump). In the air, one jump-dash per jump: a single push with a short hop, given back on landing. Both share a 0.8 s cooldown. Writes `IsDashing`, `DashCooldownLeft` and `AirDashUsed` |
| Slide | `src/Shared/Simulation/Slide.luau` | Slide while sprinting: a speed boost in the direction of travel that bleeds off through friction, with slight steering. Ends on slowing down, after a time limit or on leaving the ground (a slide jump keeps its speed). Writes the `IsSliding` attribute |
| JumpControl | `src/Shared/Simulation/JumpControl.luau` | Coyote time, jump buffer, short hops on early release, and the player's gravity curve (rise, hang at the top, quicker fall, top fall speed) |
| JumpPhysics | `src/Shared/Simulation/JumpPhysics.luau` | Pure jump math: gravity at a vertical speed and the takeoff speed for `Jump.Height`. Used by JumpControl and CharacterService |
| Client entry point | `src/Client/Main.client.luau` | Starts the client |
| CameraSmoothingController | `src/Client/Controllers/CameraSmoothingController.luau` | Eases the first-person camera over sudden jumps of the local character, such as network corrections. Visual only |
| SlideCameraController | `src/Client/Controllers/SlideCameraController.luau` | Lowers and slightly tilts the first-person camera while sliding. Visual only |
| SpeedFovController | `src/Client/Controllers/SpeedFovController.luau` | Widens the field of view with horizontal speed so speed is felt in first person. Visual only |
| CameraConfig | `src/Shared/Config/CameraConfig.luau` | Tunable camera and cursor values |
| CursorController | `src/Client/Controllers/CursorController.luau` | Hides the mouse cursor in first person; shows it outside first person and while the Roblox menu is open |
| HudConfig | `src/Shared/Config/HudConfig.luau` | Tunable values for the on-screen HUD: dash indicator size, position and colors |
| DashCooldownController | `src/Client/Controllers/DashCooldownController.luau` | Client-only, visual. Small bar at the bottom center that fills while the dash recharges and greys out in the air once the jump-dash is spent. Reads movement state and never writes it |
| FirstPersonArmsConfig | `src/Shared/Config/FirstPersonArmsConfig.luau` | Tunable values for the first-person arms: look, rig, poses, gait, reactions |
| FirstPersonArmsController | `src/Client/Controllers/FirstPersonArmsController.luau` | Client-only, cosmetic. Draws procedural monkey arms in front of the camera that knuckle-walk with the character's ground speed (a gallop, longer when sprinting, with a capped pace), drag one hand while sliding, rise in the air, reach up the wall when climbing, slam on landing and take a pose that depends on the dash direction during a dash (pounce forward, guard backward, arm flung out sideways), also for a jump-dash. Reads movement state and never writes it |

## Not in use

These files are left over from the first dash, which used the movement library's custom abilities. `default.project.json` keeps them out of the game. They can be deleted:

- `src/Shared/Abilities/Dash.luau`
- `src/Server/Services/MovementService.luau`
- `src/AbilityManagerCharacterConfig.luau`

## Planned

Not created yet. Each is added in the phase that needs it:

GameManager, PlayerService, MovementService, MonsterService, MonsterAIService, CombatService, CaptureService, RagdollService, AudioService, MapService, RoundService, DataService, InventoryService, ProgressionService, MissionService, CosmeticShopService, PurchaseService, AnalyticsService.
