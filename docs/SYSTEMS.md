# Systems

## Existing

| System | File | Responsibility |
|---|---|---|
| GameConfig | `src/Shared/Config/GameConfig.luau` | Game name, version and supported server size |
| Server entry point | `src/Server/Main.server.luau` | Starts the server; warns if the server size is outside 8 to 12 |
| CharacterService | `src/Server/Services/CharacterService.luau` | Sets the jump takeoff speed and puts player characters in the `PlayerCharacters` collision group. Registers the `PlayerPassThrough` group for props players walk through |
| MovementConfig | `src/Shared/Config/MovementConfig.luau` | Tunable movement values |
| Simulation | `src/Shared/Simulation/init.luau` | Runs gameplay on client and server under Server Authority, and gives each player their input actions |
| PlayerMovement | `src/Shared/Simulation/PlayerMovement.luau` | Player movement mechanics. Sprint (Left Shift, gamepad L3), dash (Q, gamepad Y), wall climb (hold jump), acceleration, braking, air control and the player's lighter gravity |
| Client entry point | `src/Client/Main.client.luau` | Starts the client |
| CameraSmoothingController | `src/Client/Controllers/CameraSmoothingController.luau` | Eases the first-person camera over sudden jumps of the local character, such as network corrections. Visual only |
| CameraConfig | `src/Shared/Config/CameraConfig.luau` | Tunable camera and cursor values |
| CursorController | `src/Client/Controllers/CursorController.luau` | Hides the mouse cursor in first person; shows it outside first person and while the Roblox menu is open |
| FirstPersonArmsConfig | `src/Shared/Config/FirstPersonArmsConfig.luau` | Tunable values for the first-person arms: look, rig, poses, gait, reactions |
| FirstPersonArmsController | `src/Client/Controllers/FirstPersonArmsController.luau` | Client-only, cosmetic. Draws procedural monkey arms in front of the camera that knuckle-walk with the character's ground speed, rise in the air, reach up the wall when climbing, slam on landing and reach forward on a dash. Reads movement state and never writes it |

## Not in use

These files are left over from the first dash, which used the movement library's custom abilities. `default.project.json` keeps them out of the game. They can be deleted:

- `src/Shared/Abilities/Dash.luau`
- `src/Server/Services/MovementService.luau`
- `src/AbilityManagerCharacterConfig.luau`

## Planned

Not created yet. Each is added in the phase that needs it:

GameManager, PlayerService, MovementService, MonsterService, MonsterAIService, CombatService, CaptureService, RagdollService, AudioService, MapService, RoundService, DataService, InventoryService, ProgressionService, MissionService, CosmeticShopService, PurchaseService, AnalyticsService.
