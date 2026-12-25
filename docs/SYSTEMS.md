# Systems

## Existing

| System | File | Responsibility |
|---|---|---|
| GameConfig | `src/Shared/Config/GameConfig.luau` | Game name, version and supported server size |
| Server entry point | `src/Server/Main.server.luau` | Starts the server; warns if the server size is outside 8 to 12 |
| Client entry point | `src/Client/Main.client.luau` | Starts the client |

## Planned

Not created yet. Each is added in the phase that needs it:

GameManager, PlayerService, MovementService, MonsterService, MonsterAIService, CombatService, CaptureService, RagdollService, AudioService, MapService, RoundService, DataService, InventoryService, ProgressionService, MissionService, CosmeticShopService, PurchaseService, AnalyticsService.
