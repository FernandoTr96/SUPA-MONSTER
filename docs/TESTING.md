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
| 8 | Hold **Left Shift** while running | Speed rises from 18 to 28 |
| 9 | Jump while sprinting and let go of the keys | The jump keeps its speed until landing |
| 10 | Jump, then press the opposite direction in the air | Speed changes gradually, not at once |
| 11 | Run at the 8 and 16 walls and hold **Space** | The player climbs and goes over the top |
| 12 | Same at the 24 and 32 walls | Climbing runs out before the top and the player falls |
| 13 | Tap **Space** next to a wall | A normal jump, no climb |
| 14 | Run at the 5-stud vault and tap **Space** | The player clears it |

Tests 15 to 26 cover the smooth movement change. They have not been run yet.

| # | Test | Expected result |
|---|---|---|
| 15 | Walk, sprint and jump along the track for 30 seconds, watching the camera | No shaking or sudden jumps of the camera |
| 16 | Same with **Ctrl+Shift+F6** open (Server Authority visualizer) | Prediction success rate stays high; it does not drop while dashing or climbing |
| 17 | Count the lines crossed in 5 seconds of walking, then of sprinting | About 18 and 28 studs per second (4 to 5 lines walking, 7 sprinting) |
| 18 | Jump in place | A slightly floaty jump of about 7.5 studs: the top of the jump lasts longer than before and the fall is a bit quicker than the rise |
| 19 | Sprint and jump across the gaps | Longer jumps than before; the 26 gap may now be possible |
| 20 | Walk off a high ledge | The fall is a bit slower than a normal Roblox fall, not moon-like |
| 21 | Repeat tests 5, 11 and 12 | Same results as before: the dash cooldown and climbing still work |
| 22 | Climb a wall and slide off its side, or turn away from it while climbing | The player falls; no push forward or upward |
| 23 | Climb a thin wall (1 stud thick) to the top | The player is pushed over the top |
| 24 | Put an unanchored part in the `PlayerPassThrough` collision group and walk into it | The player walks through it and the camera does not shake |
| 25 | Start a **Local Server** test with 2 players and walk into each other | They pass through each other |
| 26 | In **Studio Settings > Network**, add incoming replication lag of 0.2 s and repeat test 15 | Corrections are eased instead of snapping the camera |

Tests 2 to 14 passed in Studio with one player on keyboard, except the 32 wall in test 12, which was not tried. Tests 2, 4 and 7 to 14 were run with the library's beta feature off. For test 1, the first-person view was confirmed but zooming out was not tried. Fernando reported on 2026-12-25 that it works, after being asked to check the dash online. Pending: gamepad. Touch has no sprint, dash or climb button yet.

### Mouse cursor

Not yet run in Studio.

| # | Test | Expected result |
|---|---|---|
| C1 | Press **Play** and move the mouse | No cursor is visible; the camera still turns |
| C2 | Press **Esc**, then close the menu | The cursor shows in the menu and hides again after closing it |

### First-person arms

Not yet run in Studio.

| # | Test | Expected result |
|---|---|---|
| A1 | Press **Play** and stand still | Two dark arms rest on their knuckles at the bottom of the screen, with a slow breathing bob. Output shows no errors |
| A2 | Walk forward | The hands alternate: each one lands in view at the bottom, slides back out of view as if pushing the ground, then swings forward in an arc |
| A3 | Walk faster and slower, then stop | The hands keep pace with the ground at every speed and settle back to rest when stopped |
| A4 | Hold **Left Shift** while running | Longer, wider, higher strides |
| A5 | Jump | The arms rise up and out while in the air |
| A6 | Fall from a high ledge | On landing the hands slam down, then recover |
| A7 | Press **Q** | Both hands shoot forward for a moment |
| A8 | Climb a wall | The hands take turns reaching up the wall and pulling down |
| A9 | Turn the camera quickly | The arms lag slightly behind the turn |
| A10 | Look down, then up | Looking down shows more of the arms; looking up hides them |
| A11 | Reset the character | The arms hide while dead and come back on respawn |
| A12 | With two players, watch the other player | No arms float in front of the other player: they exist only on each player's own client |
| A13 | With incoming replication lag of 0.2 s (see test 26), run, jump and dash | The arms do not blink out during corrections, and each dash plays one reach |
