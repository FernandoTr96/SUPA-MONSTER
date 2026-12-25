# Systems

## Existing

| System | File | Responsibility |
|---|---|---|
| GameConfig | `src/Shared/Config/GameConfig.luau` | Game name, version and supported server size |
| Server entry point | `src/Server/Main.server.luau` | Starts the server; warns if the server size is outside 8 to 12 |
| MovementConfig | `src/Shared/Config/MovementConfig.luau` | Tunable movement values |
| Simulation | `src/Shared/Simulation/init.luau` | Runs gameplay on client and server under Server Authority, and gives each player their input actions |
| PlayerMovement | `src/Shared/Simulation/PlayerMovement.luau` | Player movement mechanics. Sprint (Left Shift, gamepad L3), dash (Q, gamepad Y), wall climb (hold jump), acceleration, braking and air control |
| Client entry point | `src/Client/Main.client.luau` | Starts the client |

## Not in use

These files are left over from the first dash, which used the movement library's custom abilities. `default.project.json` keeps them out of the game. They can be deleted:

- `src/Shared/Abilities/Dash.luau`
- `src/Server/Services/MovementService.luau`
- `src/AbilityManagerCharacterConfig.luau`

## Planned

Not created yet. Each is added in the phase that needs it:

GameManager, PlayerService, MovementService, MonsterService, MonsterAIService, CombatService, CaptureService, RagdollService, AudioService, MapService, RoundService, DataService, InventoryService, ProgressionService, MissionService, CosmeticShopService, PurchaseService, AnalyticsService.
