# Testing

## Phase 0

| # | Test | Expected result |
|---|---|---|
| 1 | Run `rojo build -o build/test.rbxlx` (create `build/` first) | The build finishes without errors |
| 2 | Run `rojo serve`, then press **Connect** in the Rojo plugin | `Shared`, `Server` and `Client` appear in the Explorer |
| 3 | Press **Play** and open **Output** | One `[SUPA MONSTER] Server started` line and one `[SUPA MONSTER] Client started` line, with no errors |
| 4 | Change `Version` in `GameConfig.luau` while connected | The module changes in Studio |

A server size warning in test 3 means the experience's player limit is outside 8 to 12.

## Phase 1

`Workspace.MovementTestArea` is saved in the place, not in this repository. Zones: a track with a line every 20 studs, ramps of 15, 30 and 45 degrees, gaps of 6 to 26 studs, climbing walls of 8 to 32 studs, blocks to vault, low ceilings, and a chase corridor.

| # | Test | Expected result |
|---|---|---|
| 1 | Press **Play** | The camera is in first person and cannot zoom out |
| 2 | Run forward and press **Q** | A short burst forward, then normal speed |
| 3 | Move sideways and press **Q** | A burst sideways |
| 4 | Stand still and press **Q** | A burst forward |
| 5 | Press **Q** twice within a second | Only the first press dashes |
| 6 | Jump and press **Q** in the air | No dash |
| 7 | Run forward, then let go | Speed builds up and drops over about a quarter of a second |
| 8 | Hold **Left Shift** while running | Speed rises from 16 to 24 |
| 9 | Jump while sprinting and let go of the keys | The jump keeps its speed until landing |
| 10 | Jump, then press the opposite direction in the air | Speed changes gradually, not at once |
| 11 | Run at the 8 and 16 walls and hold **Space** | The player climbs and goes over the top |
| 12 | Same at the 24 and 32 walls | Climbing runs out before the top and the player falls |
| 13 | Tap **Space** next to a wall | A normal jump, no climb |
| 14 | Run at the 5-stud vault and tap **Space** | The player clears it |

Tests 2 to 14 passed in Studio with one player on keyboard, except the 32 wall in test 12, which was not tried. Tests 2, 4 and 7 to 14 were run with the library's beta feature off. For test 1, the first-person view was confirmed but zooming out was not tried. Fernando reported on 2026-12-25 that it works, after being asked to check the dash online. Pending: gamepad. Touch has no sprint, dash or climb button yet.
