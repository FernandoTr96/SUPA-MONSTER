# Testing

## Phase 0

| # | Test | Expected result |
|---|---|---|
| 1 | Run `rojo build -o build/test.rbxlx` (create `build/` first) | The build finishes without errors |
| 2 | Run `rojo serve`, then press **Connect** in the Rojo plugin | `Shared`, `Server` and `Client` appear in the Explorer |
| 3 | Press **Play** and open **Output** | One `[GILLAH] Server started` line and one `[GILLAH] Client started` line, with no errors |
| 4 | Change `Version` in `GameConfig.luau` while connected | The module changes in Studio |

A server size warning in test 3 means the experience's player limit is outside 8 to 12.
