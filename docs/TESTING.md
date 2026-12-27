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
| 5 | Press **Q** twice within half a second | Only the first press dashes |
| 6 | Jump and press **Q** in the air | A jump-dash: a push in the move direction with a short hop (see tests D3 to D6) |
| 7 | Run forward, then let go | Speed builds up in about 0.12 seconds and drops in about 0.15 seconds |
| 8 | Hold **Left Shift** while running | Speed rises from 28 to 40 |
| 9 | Jump while sprinting and let go of the keys | The jump keeps its speed until landing |
| 10 | Jump, then press the opposite direction in the air | Speed changes gradually, not at once |
| 11 | Run at the 8, 16 and 24 walls and hold **Space** | The player climbs and goes over the top |
| 12 | Same at the 32 wall | Climbing slows down, runs out before the top and the player falls |
| 13 | Tap **Space** next to a wall | A normal jump, no climb |
| 14 | Run at the 5-stud vault and tap **Space** | The player clears it |

Tests 15 to 26 cover the smooth movement change. They have not been run yet.

| # | Test | Expected result |
|---|---|---|
| 15 | Walk, sprint and jump along the track for 30 seconds, watching the camera | No shaking or sudden jumps of the camera |
| 16 | Same with **Ctrl+Shift+F6** open (Server Authority visualizer) | Prediction success rate stays high; it does not drop while dashing or climbing |
| 17 | Count the lines crossed in 5 seconds of walking, then of sprinting | About 28 and 40 studs per second (7 lines walking, 10 sprinting) |
| 18 | Jump in place and hold **Space** | A jump of about 14 studs with a short hang at the top and a quicker fall |
| 19 | Sprint and jump across the gaps | The 26 gap is possible with a sprint jump |
| 20 | Walk off a high ledge | The fall is a bit slower than a normal Roblox fall, not moon-like, and stops speeding up after a long drop |
| 21 | Repeat tests 5, 11 and 12 | Same results as before: the dash cooldown and climbing still work |
| 22 | Climb a wall and slide off its side, or let go of **W** while climbing | The player falls; no push forward or upward. Turning fully away with **W** and **Space** held is a backward wall jump (W12) |
| 23 | Climb a thin wall (1 stud thick) to the top | The player is pushed over the top |
| 24 | Put an unanchored part in the `PlayerPassThrough` collision group and walk into it | The player walks through it and the camera does not shake |
| 25 | Start a **Local Server** test with 2 players and walk into each other | They pass through each other |
| 26 | In **Studio Settings > Network**, add incoming replication lag of 0.2 s and repeat test 15 | Corrections are eased instead of snapping the camera |

Tests 2 to 14 passed in Studio with one player on keyboard, except the 32 wall in test 12, which was not tried. Tests 2, 4 and 7 to 14 were run with the library's beta feature off. For test 1, the first-person view was confirmed but zooming out was not tried. Fernando reported on 2026-12-25 that it works, after being asked to check the dash online. Pending: gamepad. Touch has only the spike DASH button (see Touch DASH button below); no sprint, slide or climb button yet; see [TOUCH_CONTROLS.md](TOUCH_CONTROLS.md) for why the default jump button cannot climb and the plan.

Tests 27 to 40 cover the fluid movement change (momentum, jump assists, gravity curve, faster climbing, speed field of view). They have not been run yet. That change also changed the expected results of tests 7, 8, 11, 12 and 17 to 20, so tests 2 to 26 must be run again.

| # | Test | Expected result |
|---|---|---|
| 27 | Tap **Space** in place, then hold it | The tap gives a short hop of about a third of the height; holding gives the full jump |
| 28 | Walk off a ledge and press **Space** right after leaving it | The player still jumps |
| 29 | Walk off a ledge and press **Space** half a second later | No jump |
| 30 | Jump, then press **Space** just before landing and let go | The player jumps again on landing (a short hop, since the key was let go) |
| 31 | Same, but hold **Space** through the landing | One full jump on landing, never a doubled one |
| 32 | Mash **Space** while running on flat ground | Normal jumps only; never a second boost in the air |
| 33 | Sprint, jump and land while still holding forward | No sudden slowdown on landing |
| 34 | Press **Q** and jump right after it, while the burst lasts | A long jump; after landing the extra speed fades over about a second instead of stopping at once |
| 35 | Sprint-jump and steer left and right in the air | The direction changes without losing speed |
| 36 | Jump in place and hold forward in the air | The player drifts forward at walk speed, never faster |
| 37 | Dash-jump into a wall, then land and run | Speed is back to normal; the speed lost against the wall does not come back |
| 38 | Climb the 24 wall and watch the speed | The climb starts fast and slows down near the end of the climbing time, then the player goes over the top |
| 39 | Sprint, then dash-jump, watching the screen edges | The field of view widens a little when sprinting, more when faster, and eases back when slowing down |
| 40 | Reset the character while sprinting | The field of view is back to normal after respawn |

Tests 41 to 46 cover the higher jump and ground steering. They have not been run yet. The higher jump changes test 18 and may make the gap tests (19) and the 8 wall in test 11 possible without climbing.

| # | Test | Expected result |
|---|---|---|
| 41 | Jump in place next to the 8 and 16 walls, holding **Space** | The top of the jump is level with about 14 studs: above the 8 wall, below the 16 wall |
| 42 | Sprint down the chase corridor and turn 90 degrees at a corner | The player turns sharply without drifting wide, and keeps most of the speed |
| 43 | Sprint and weave left and right (S-curves) | The direction follows the keys and camera closely, with no sliding |
| 44 | Sprint, then press the opposite direction | The player brakes and turns back with some weight, not instantly |
| 45 | Dash-jump, land, and turn a corner right away | The turn is sharp, not a wide arc; a little speed is lost in the turn |
| 46 | Repeat test 42 with **Ctrl+Shift+F6** open, then with 0.2 s incoming replication lag | No drop in prediction success and no camera snaps while turning |

Tests 47 to 56 cover the faster walk and the slide. They have not been run yet. Walking is now 28 and sprinting 40 (tests 8 and 17 updated).

| # | Test | Expected result |
|---|---|---|
| 47 | Sprint and press **V** | The player slides forward with a burst of speed, the camera lowers and tilts a little, and the slide slows down and ends after about 0.8 seconds |
| 48 | Walk without sprinting and press **V** | No slide |
| 49 | Stand still, hold **Left Shift** and press **V** | No slide: sprinting needs speed first |
| 50 | Slide and press a side key | The slide curves only slightly |
| 51 | Slide and let go of every key | The slide carries on to its end |
| 52 | Slide, then jump during the slide | A long, fast jump; the slide ends in the air and speed fades after landing |
| 53 | Press **V** again right after a slide ends | No new slide for about 0.6 seconds |
| 54 | Slide into a wall | The slide stops; no speed comes back after it |
| 55 | Slide and press **Q** | No dash during the slide |
| 56 | With a gamepad, sprint (L3) and press **B** | Same slide as test 47 |

Tests 57 to 61 cover the dash burst. The dash used to be a single push that the ground controller braked away within a few frames, so it was barely visible. They have not been run yet.

| # | Test | Expected result |
|---|---|---|
| 57 | Walk forward and press **Q** | A clear burst of about 15 studs in a fifth of a second, the field of view widens, then the player carries on at about sprint speed and slows back to walk speed |
| 58 | Stand still and press **Q** | A burst forward of about the same length |
| 59 | Press **Q**, then jump during the burst | A long, fast jump |
| 60 | Press **Q** facing a wall up close | The dash stops at the wall; no speed comes back after it |
| 61 | Press **Q** and **V** together while sprinting | Only one of the two moves happens |

### Jump-dash, shorter cooldown and cooldown indicator

Not yet run in Studio. Values: `MovementConfig.Dash` (`Cooldown` 0.8 s, was 1.2 s, shared by ground and air dashes; `AirImpulse` 40; `AirLift` 14). The ground dash is the burst from tests 57 to 61.

| # | Test | Expected result |
|---|---|---|
| D1 | Run and press **Q** | The same burst as test 57 |
| D2 | Press **Q** about once per second | Every press dashes; a press less than 0.8 s after the last one does nothing |
| D3 | Jump, then press **Q** in the air | A push in the move direction (forward when no key is held) with a short hop, then a normal fall |
| D4 | Jump and press **Q** twice in the same jump, more than 0.8 s apart (e.g. off a high ledge) | Only the first press dashes; the second does nothing until landing |
| D5 | Sprint, jump and jump-dash across the gaps | Wider gaps are possible than with a plain sprint jump |
| D6 | Climb a wall and press **Q** while climbing | No dash; climbing goes on |
| D7 | Watch the bar at the bottom center while dashing | `DASH` and a bone-white bar when ready; after a dash the bar empties, turns dark red and fills back over 0.8 s, then flashes. After a jump-dash it stays grey until landing |
| D8 | Reset the character | The bar hides while dead and comes back on respawn, full |
| D9 | Same with **Ctrl+Shift+F6** open | Prediction success rate stays high during jump-dashes |
| D10 | Repeat A7 and A21 | Each dash, on the ground or in the air, plays the dash pose once |

### Dash speed effect

Not yet run in Studio. Values: `ScreenEffectsConfig.DashSpeedLines` and `ScreenEffectsConfig.DashFovKick`.

| # | Test | Expected result |
|---|---|---|
| E1 | Run and press **Q** | Pale streaks appear around the edges of the screen, shoot outward and fade in about 0.4 s; the view widens for a moment, then settles back to the speed-based field of view |
| E2 | Jump and press **Q** in the air | Same effect for the jump-dash |
| E3 | Press **Q** during the cooldown, while climbing, and a second time in the same jump | No effect when no dash happens |
| E4 | Dash ten times in a row | Each dash plays the effect once; the streaks are laid out differently each time; the center of the view stays clear |
| E5 | With incoming replication lag of 0.2 s (see test 26), dash and jump-dash repeatedly | Exactly one effect per dash; never doubled by corrections |
| E6 | Reset the character, including in the middle of a dash, then dash again | No effect on respawn; the next dash plays it normally |
| E7 | Resize the Studio window, or test a phone size in the Device emulator, and dash | The streaks reach the edges and corners at every screen size |
| E8 | Set `DashSpeedLines.Enabled` and `DashFovKick.Enabled` to `false`, press **Play** and dash | No streaks and no kick; the speed-based field of view still works; no errors |
| E9 | Run and press **Q** on the ground | No footsteps during the burst; they come back right after it, while running on |
| E10 | Dash ten times in a row while running | Footsteps never stay silent after a dash and never come back louder or quieter than before |
| E11 | **Local Server** test with 2 players: one dashes near the other | The other player hears no footsteps from the dashing character during the burst |
| E12 | Reset the character in the middle of a dash, then run | Footsteps play normally after respawn |
| E13 | Jump with **Space** several times, then press **Q** on the ground, then jump and press **Q** in the air | Jumps are silent; each dash plays the jump sound once, the jump-dash included |
| E13b | Press **Q**, then jump right away | The dash plays the jump sound; the jump right after it stays silent |
| E14 | Press **Q** during the cooldown, while climbing, and a second time in the same jump | No jump sound when no dash happens |
| E15 | With incoming replication lag of 0.2 s, dash repeatedly; then reset the character | One jump sound per dash, never doubled; nothing plays on respawn |
| E16 | **Local Server** test with 2 players: one dashes near the other | The other player hears the jump sound from the dashing character |

### Backward wall jump

Not yet run in Studio. The faster climb (`Climb.Speed` 20) and higher jump from tests 27 to 46 were not tuned together with the wall jump: check that `WallJump.UpSpeed` 50 still feels right.

| # | Test | Expected result |
|---|---|---|
| W1 | Run at the 16 wall holding **W** and **Space**. While climbing, let go of **Space** and press it again at once, still holding **W** | The player jumps up and backward, away from the wall, without being pulled straight back |
| W2 | Same, but let go of **W** or press **S** during the jump | The player travels farther back |
| W3 | Climb at an angle to the wall, or while looking to the side, and jump off | The jump goes straight away from the wall, not away from the camera |
| W4 | On the 24 wall, climb until time runs out, then let go and press **Space** right away | The player still jumps off the wall |
| W5 | On the 24 wall, climb, let go of **Space** but keep holding **W**, wait about half a second and press **Space** again before landing | The player jumps off the wall instead of climbing again |
| W6 | Between two close walls, jump off one, climb the other and press **Space** again | Only one backward jump until the player lands |
| W7 | Hold **Space** all the way up the 8 and 16 walls, and press it again just after going over the top | The player goes over the top as before and is not thrown back |
| W8 | Tap **Space** repeatedly on the ground, away from walls | Normal jumps only |
| W9 | Jump off the wall and land, then repeat tests 9 and 10 | Air control is back to normal |
| W10 | Repeat W1 with incoming replication lag of 0.2 s and the Server Authority visualizer open | No pull back to the wall; prediction success rate stays high |
| W11 | Repeat W1 with a gamepad, using **A** | Same result |
| W12 | While climbing, keep **Space** held and switch from **W** to **S** | The player jumps up and backward at once |
| W13 | While climbing, keep **Space** held and switch from **W** to **A** or **D** | The player drops off the wall, with no backward jump |

### Slide sound

Not yet run in Studio. A slide plays the same sound as the dash. Values: `CharacterSoundsConfig.JumpSound` and `SlideSoundConfig`.

| # | Test | Expected result |
|---|---|---|
| S1 | Sprint and press **V**, then keep running | The dash sound plays once as the slide starts, with no cloth drag and no steps during the slide; right after it, steps return at their normal volume |
| S2 | Slide and jump during the slide | One sound, at the start of the slide; the jump is silent |
| S3 | Slide into a wall | One sound; steps are normal afterwards |
| S4 | Slide ten times in a row, as often as the cooldown allows | Exactly one sound per slide, and steps are still at normal volume |
| S5 | Reset the character in the middle of a slide | Nothing plays on respawn; steps and slides then sound normal |
| S6 | Start a **Local Server** test with 2 players. Each slides near the other, then farther away | Each hears the other's dash sound instead of steps, and it fades with distance |
| S7 | In the same test, one player leaves in the middle of a slide | No errors in the other player's Output |
| S8 | Dash with **Q**, then slide with **V** | The same sound at the same volume for both |
| S9 | Repeat S1 with incoming replication lag of 0.2 s (see test 26) | One sound per slide, never doubled |
| S10 | Press **V** while walking, standing still and during the cooldown | No sound when no slide happens |
| S11 | Set `JumpSound.PlayOnSlide` to `false`, press **Play** and slide | A silent slide without steps; the dash still sounds |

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
| A2 | Walk forward | The same gallop as sprinting, shorter and lower: both hands land in view at the bottom almost together, slide back out of view as if pushing the ground, then swing forward in an arc |
| A3 | Walk faster and slower, then stop | The hands keep pace with the ground at every speed and settle back to rest when stopped |
| A4 | Hold **Left Shift** while running | The gallop gets longer, wider and higher, at a calm pace, never frantic |
| A5 | Jump | The arms rise up and out while in the air |
| A6 | Fall from a high ledge | On landing the hands slam down, then recover |
| A7 | Hold **W** and press **Q** | A pounce: both hands snap up high and wide into the middle of the view, thrust forward, hold for the burst, then ease back to the gallop |
| A8 | Climb a wall | The hands take turns reaching up the wall and pulling down |
| A9 | Turn the camera quickly | The arms lag slightly behind the turn |
| A10 | Look down, then up | Looking down shows more of the arms; looking up hides them |
| A11 | Reset the character, including once in the middle of a dash | The arms hide while dead and come back on respawn, with no leftover pounce pose |
| A12 | With two players, watch the other player | No arms float in front of the other player: they exist only on each player's own client |
| A13 | With incoming replication lag of 0.2 s (see test 26), run, jump and dash | The arms do not blink out during corrections, and each dash plays one reach |
| A14 | Sprint and press **V** | The right hand goes forward, the left hand drops to the side and judders as it drags; the walking motion stops |
| A15 | Dash, then slide-jump | The arms keep a steady pace, never faster than while sprinting |
| A16 | Sprint at full speed, dash, and slide, watching the arms | The arms stay fully visible the whole time: no flicker or blinking out |
| A17 | Hold **S** and press **Q** | A guard: both hands pulled up close in front of the face, with a thrust toward the camera |
| A18 | Hold **D** and press **Q**, then **A** and **Q** | Dashing right flings the right arm out to the right while the left arm sweeps across after it; dashing left is the mirror image |
| A19 | Hold **W** and **D** and press **Q** | A mix of the pounce and the right-dash pose |
| A20 | Sprint and dash ten times in a row, on the ground and with jump-dashes | The arms never blink out during the dash or the pose |
| A21 | Jump, hold **D** and press **Q** in the air, then the same holding **W** | The right-dash pose, then the pounce, shows over the air pose for about 0.2 s, then eases back to the air pose |

### Touch DASH button (spike)

Not yet run in Studio. Throwaway test of how a touch button can drive `DashAction` under Server Authority. Code: `TouchInputSpikeController`; switch in `TouchInputSpikeConfig.Mode`. Only the dash has a touch button; sprint, slide and climb do not.

Setup:

1. In `TouchInputSpikeConfig`, set `Mode = "UIButtonBinding"` (approach A) for the first run.
2. In Studio, open the **Test** tab and click **Device** (Device Emulator). Pick a phone such as **iPhone 14** or **Samsung Galaxy S20**, in landscape. The emulator makes `UserInputService.TouchEnabled` true, and mouse clicks count as touches.
3. Start with **Play** (one player), and open **Output**. Repeat T1 to T7 later with **Test > Clients and Servers > Local Server** and 1 player, which runs a real separate server.
4. Press **Ctrl+Shift+F6** to open the Server Authority visualizer.

| # | Test | Expected result |
|---|---|---|
| T1 | Press **Play** with the emulator on | Output shows `[TouchInputSpike] Mode A: added an InputBinding with UIButton under DashAction`; a round `DASH` button, the same size as the jump button, sits in the same row just left of it; no warnings |
| T2 | Walk with the on-screen thumbstick and tap **DASH** | The button turns dark red while held. Output shows `DashAction state on client: true`, then `false` on release. The character dashes forward (same burst as test 57), the speed lines and field of view kick play, and the bottom-center bar empties and refills over 0.8 s |
| T3 | Watch the visualizer during T2, and repeat the dash ten times | Prediction success stays high, and the character is never pulled back to where it started the dash. A pull back means the server did not see the press (the client predicted a dash the server never ran) |
| T4 | Tap **DASH** twice within half a second | Only the first tap dashes |
| T5 | Jump with the jump button and tap **DASH** in the air | A jump-dash; the bar greys out until landing |
| T6 | Press **DASH**, slide the finger off the button, then lift it | Output shows `false` once the finger lifts; the dash does not repeat |
| T7 | Reset the character and tap **DASH** after respawn | The button still works |
| T8 | Turn the emulator off (desktop) and press **Play** | No DASH button and no `[TouchInputSpike]` lines; **Q** still dashes |
| T9 | Set `Mode = "ScriptableFire"` (approach B) and repeat T1 to T7 | T1 shows `Mode B: added a Scriptable InputBinding under DashAction`. Same results otherwise. A `Fire(...) failed` warning means approach B does not work |
| T10 | With each mode, add incoming replication lag of 0.2 s (see test 26) and repeat T2 and T3 | The dash still happens once per tap, with no rollback |
| T11 | Look at the two buttons on a small phone, a large phone and a tablet, in landscape and portrait | DASH is the same size as the jump button, in the same row, just left of it with a clear gap (they never touch); neither covers the center of the view or the thumbstick; rotating the device moves DASH with the jump button |

Write down for each mode: does the client log the state change (T2), does the character dash (T2), and is there a rollback (T3). Client state changes plus a rollback mean the client-side binding is not sent to the server; then use the fallback: an `InputContext` built in edit mode under `ReplicatedStorage` with Touch bindings pointing at a button in `StarterGui` (as in Roblox's Input Action System guide), cloned under each Player by the server. Check then that the binding follows the button's copy in `PlayerGui`, not the `StarterGui` original.

## Phase 2: lobby and matches

Not yet run in Studio. In Studio, one player is enough to start and a match lasts 60 seconds (`MatchConfig.Studio`). Players now spawn in the lobby, so `Workspace.MovementTestArea` cannot be reached on foot. To run the phase 1 tests, start a test match on **Test area** from the DEV TEST spot, with 0 bots.

| # | Test | Expected result |
|---|---|---|
| L1 | Press **Play** | You spawn in a closed room with two signs. The test area is not visible, and you can move, dash and climb |
| L2 | Walk to **PUBLIC MATCH** and press **E** | A short message at the top, then "Match starts in" 10 s |
| L3 | Let the vote open and vote | The mouse is free. The map loads about 3 s after everyone has voted |
| L4 | Reset the character during the match | You return to the map |
| L5 | Let the 60 s run out | Results, then back in the lobby. The spots work again |
| L6 | Walk to **PRIVATE ROOM**, press **E**, then **CREATE PRIVATE ROOM** | A room code appears. After the match, a new vote starts |
| L7 | Press **M**, then **Leave** and confirm | Back in the lobby |
| L8 | In the private panel, join with a code that does not exist | "No room has that code" |
| L9 | With the private panel open, press W, Space and Q, then close it. Repeat with W held while it opens and closes | The character stays still, moves again after closing, and no key sticks. Note whether Output shows `Unknown action nil`: it points to `LobbyMenuInputBlocker`, whose actions exist only on the client |
| L10 | Run, dash, slide and climb for a minute, and watch Output | No `Attribute total payload exceeds 1024 bytes`. Movement feels as before |
| L11 | From the client command bar, far from the spots, run `game.ReplicatedStorage.MatchRemotes.RequestPublicMatch:FireServer()` | "You are too far away". No match starts |
| L12 | Local Server with 3 players: tie the vote, leave during it, reset during play | Live counts, a random map among the tied ones, the vote of whoever left removed, a different spawn each |
| L13 | Repeat L2, L6 and L7 with the Device Emulator and a gamepad | Prompts, panel and match menu work. Check that gamepad A does not jump while voting |

Developer test matches and roles, not yet run in Studio:

| # | Test | Expected result |
|---|---|---|
| D1 | In the lobby, look at the wall on the right | A **DEV TEST** sign with a red block. **E** opens its panel |
| D2 | Start with Test area, survivor and 3 bots | You go straight to the movement test area, standing on solid ground. One large dark bot chases you, two wander and run from it |
| D3 | Let the monster bot reach you | It grabs you, carries you for 5 seconds and throws you (see G9 and H9) |
| D4 | Press **M** and choose **Be monster** | You respawn larger and dark. All bots become survivors and run from you |
| D5 | As the monster, run, turn and climb. Press Q and V | Faster than a survivor, wider turns, slower climbing. No dash or slide, and no dash bar. No camera shake, and the feet do not sink or float. You are about 13 studs tall and see from head height |
| D5b | As a survivor, let the monster bot come close, then get away from it | Breathing starts faint at about 90 studs, gets louder and faster as it approaches, and fades as you escape. You hear no footsteps from the monster |
| D5c | As a survivor, keep getting closer to the monster bot, then escape | From about 45 studs a slow, steady heartbeat joins the breathing. Its rhythm stays the same and its volume rises. It stops when you escape |
| D5d | Let the monster bot come next to you, take a few steps away, then escape for real | Breathing and heartbeat are loudest at about 28 studs and silent by about 18. A few steps away they stay silent. They come back only when the monster is about 40 studs away |
| D5e | As the monster, stay far from every monkey, then walk toward one | You always hear your own breathing: calm while alone, louder and faster from about 60 studs. From about 45 studs your heartbeat joins it. Neither seems to come from one side, also while you turn |
| D5f | As the monster, go right next to a monkey, take a few steps away, then leave it for real | Both fade from about 28 studs and are silent by about 18. A few steps away they stay silent. They come back only when every monkey you got next to is about 40 studs away, or dead |
| D5g | As the monster, reset the character | The breathing stops when you die and starts again once after respawn, never doubled |
| D5h | As the monster, walk, run, stop, jump and climb | Soft, heavy steps, faster and slightly louder when running, never two exactly alike. None while standing, in the air or on a wall |
| D5i | **Local Server** with 2 players, one the monster. The monster runs next to the survivor, then becomes a survivor | Only the monster hears its steps. As a survivor it has the normal footsteps again |
| D6 | Reset the character as the monster | Still the monster after respawn |
| D7 | Add and remove bots, then **End match** | The number changes. Results show, then a vote (private) or the lobby (public) |
| D8 | Back in the lobby, or in the next round without the tools | You are a survivor of normal size and there are no bots |
| D9 | Published game, with a second account | The second account sees no DEV TEST sign |

Random monster, not yet run in Studio:

| # | Test | Expected result |
|---|---|---|
| R1 | **DEV TEST** with **Monster: random** and 3 bots | A large text says who the monster is, you or a bot, for 6 seconds. The name stays under the clock |
| R2 | Press **M** and **Random monster** about 10 times | A new text each time, also if the same one is picked again. Sometimes you, sometimes each bot. Only one monster at a time, and it matches the name |
| R3 | While a bot is the monster, remove bots until that one is gone | Another monster is picked and announced |
| R4 | Choose **Be monster**, then **Be survivor** | You are announced as the monster, then Bot 1 |
| R5 | **Local Server** with 3 players, a normal public match | All three see the same name; the chosen one sees **YOU ARE THE MONSTER** and is the only large one |
| R6 | Same, and the monster closes its window during play | One of the other two is picked and announced |
| R7 | Private room with 2 players, several rounds | A new pick each round. Nobody is a monster during the vote |
| R8 | A normal match with one player (Studio) | No monster and no text: it takes two |
| R9 | **DEV TEST** on Map 1 with 8 bots, several times, as survivor and as monster | The monster appears at least 80 studs from every survivor. Survivors may share a spawn |
| R10 | Walk around for a while, then press **Random monster** | The new monster appears far from where the survivors are now |
| R11 | Reset the character as the monster, and as a survivor | It appears away from the other side again |

Still bot, not yet run in Studio:

| # | Test | Expected result |
|---|---|---|
| B1 | Start a **DEV TEST** match, also with 0 bots. Press **M** and **Bring still bot** | A monkey named **Still bot** stands about 8 studs in front of you, facing you, on the ground |
| B2 | Walk around it, and bring it next to a wall and up on a block | It never walks. It does not end up inside the wall |
| B3 | Have a bot as the monster | It ignores the still bot and chases the others |
| B4 | In the server view, set the `Health` of `Workspace.StillBot.Humanoid` to 0 | It falls apart and comes back to the same place a few seconds later |
| B5 | **End match** | The still bot is gone in the lobby and during the vote. In a private room it is back in the next round |

Grab and release, not yet run in Studio. **E** or gamepad **X**, only as the monster:

| # | Test | Expected result |
|---|---|---|
| G1 | **DEV TEST** as the monster. **M**, **Bring still bot**, close the menu and press **E** | The monkey flies into your right hand in about 0.2 seconds. You see your arm, the closed hand around it, and its face looking at you, to the right of the view |
| G2 | Look up and down, turn, walk, sprint, jump and climb while holding it | It stays in the hand, faces you and flails its arms. Its real body never shows behind it, and it does not cover the middle of the view |
| G3 | Press **E** again | It drops in front of you, lands upright and stays there. The hand goes back to normal |
| G4 | Press **E** more than 12 studs away, with your back to it, and with a wall in between | Nothing |
| G5 | Press **E** many times quickly. Press again right after a release | One grab or release per press, at most about 3 per second. The same monkey cannot be grabbed again for 1 second |
| G6 | Chase a survivor bot at a sprint and press **E** as you reach it | You grab it without slowing down. After the release it runs away again |
| G7 | Hold it and walk against a wall, then release | It is not released inside or behind the wall |
| G8 | Press **E** as a survivor | Nothing |
| G9 | **DEV TEST** as a survivor with a bot as the monster, and let it reach you | Your view turns to the monster's face, close up. You can look around, up to 80 degrees to each side, and turn with it. Looking down you see its hand around you. No camera shake. After 5 seconds it throws you; once you land you can move and dash, if you survived. Set `DevConfig.Bot.Grab.Throws` to false to be dropped instead |
| G10 | While held, press every movement key, and keep **Space** and **Q** held at the release | You cannot move while held. The held keys do nothing until pressed again |
| G11 | **Local Server** with 3 players: one grabs, one is held, one watches | The one watching sees the monster's right arm stretched out, its hand closed around the monkey, and the monkey facing the monster. All three agree on who is held and when |
| G12 | Same, with 0.1 s of incoming replication lag and **Ctrl+Shift+F6** open, on the held player's window | The view stays smooth. Some corrections are expected while held; they stop after the release |
| G13 | While holding: reset the held player, then the monster. Close the held player's window, then the monster's | The other one is free each time, with a normal body, arms and camera |
| G14 | While holding: **M** and **Be survivor**, **Random monster**, **Remove bot** until the held one is gone, **End match** | Nobody stays in the hand, and nothing is left floating |
| G15 | As the monster, walk up to the still bot, then back away, turn your back and put a wall in between | **E** and "Grab" appear below the middle of the screen only while a press would grab it. With a gamepad in use it shows **X** (Square on PlayStation) |
| G16 | Grab it, hold it near another monkey, then release | The key disappears on the grab and stays hidden while you hold it. It comes back about 1 second after the release |
| G17 | Stand next to other monkeys as a survivor, in the lobby and in a match. As the monster, stand next to one during the results | The key never appears |
| G18 | Watch the server and client Output during all of the above | No errors, in particular none about access inside the simulation |

Throw, not yet run in Studio. Hold **F** or gamepad **R1** while holding a monkey, let go to throw:

| # | Test | Expected result |
|---|---|---|
| H1 | **DEV TEST** as the monster, **Bring still bot**, grab it, look at a far wall and tap **F** | A short throw toward where you look. It loses some health, stands up and stays there |
| H2 | Same, holding **F** for over a second | The hand pulls back and trembles. On release the monkey flies far and fast and dies on the wall or floor. Its body stays there, and a new still bot comes a few seconds later |
| H3 | Throw up, down, to a side while running, and right next to a wall | It goes where the view points, never through a wall or the floor. **If it always flies straight ahead of the body, ignoring up and down, the aim does not reach the server** |
| H4 | In the server view, set the `Health` of `Workspace.StillBot.Humanoid` to 10, grab it and tap **F** | It dies from the weak throw |
| H5 | Throw a monkey at another one, at full charge and at about half | Full: the one that is hit dies. Half: it is knocked away and hurt. The thrown one is hurt too and flies on, slower |
| H6 | Throw at a group of bots, and at a bot behind a thin wall | Each bot is hit at most once per throw. The one behind the wall is not hit |
| H7 | Start charging and press **E**. Hold **F** first and then grab | It drops without a throw. Nothing is charged until **F** is pressed again |
| H8 | Press **F** as a survivor, and as the monster with an empty hand | Nothing |
| H9 | As a survivor, let the monster bot throw you, several times | You fly in first person, cannot steer, and can move after landing. Hard throws kill you. No bounce back to the hand |
| H10 | **Local Server** with 3 players, with 0.1 s of incoming replication lag: throw one player at the other | All three agree on who was hit and who died. One small correction is expected for each of the two |
| H11 | **End match**, reset or close a window while someone is in the air | Nobody stays limp or unable to move, and there are no errors |
| H12 | Throw a monkey out of the map | It comes back to a spawn without dying from the return |
| H13 | Grab a monkey, then hold **F**, let go, and grab again and drop it with **E** | **F** "Hold to throw" shows only while you hold it. While charging it says "Release to throw" and a crosshair appears in the middle, closing until it turns red at full charge. Both go away on the throw or the drop. With a gamepad in use it shows **R1** |
| H14 | Aim the crosshair at a spot on a wall about 40 studs away, at full charge, then at a nearby one with a tap | The monkey hits close to that spot |
| H15 | Throw at full charge against a wall, a low crate, the edge of a ceiling and the floor, so that it dies | A loose body flies off what it hit, tumbles and bounces, then lies still. No part goes through the wall or the floor, except hands and arms a little |
| H16 | Tap **F** at a low crate and at a wall | It is sent flying back once, lands and gets up. It never passes through. It only loses health on the first hit |
| H17 | Throw at full charge at a wall, from close and from about 60 studs | The arm snaps forward and the view kicks as it leaves. The monkey tumbles with a trail and makes no sound until it hits. On each hard hit: a heavy thud, dust, a violet burst and flat stains. The view shakes more from close |
| H18 | Tap **F** at a nearby wall | A soft thud and a little dust. No blood |
| H19 | Watch the stains for 25 seconds, and throw about 10 times in a row | They fade out after about 20 seconds. There are never more than 40 |
| H20 | As a survivor, be thrown by the monster bot, and also reset or be caught in the air | Your view shakes on the hit. Your body is visible again to others afterward, never invisible or doubled |
| H21 | Charge, let go, and watch the view and the crosshair on the next throw | The shake never leaves the view turned or tilted |
| H22 | Kill about 10 monkeys, players and bots, by throws and by resetting, and wait a minute | Every body stays where it came to rest. You walk through them. No body in the lobby |
| H23 | End the match, and start another | All the bodies are gone, and there are no errors |
| H24 | Throw a monkey into a corner, along a floor and at a ceiling | At most 3 ricochets, then it lands. It never sticks, shakes or gains speed |

Survivor skin, not yet run in Studio:

| # | Test | Expected result |
|---|---|---|
| K1 | **Local Server** with 3 players, look at each other in the lobby | Each one is a monkey with long arms, a bare face and chest, and no legs. No avatar, clothes, accessories or default face show. Colors are random and the same on every screen |
| K2 | Look at your own arms | Same fur color as your body on the other screens, with darker hands. The body never blocks the view |
| K3 | Watch another player walk, sprint, jump, climb, dash and slide | The shapes follow the body with no gaps at the shoulders or elbows |
| K4 | Sprint, dash and climb with **Ctrl+Shift+F6** open | Moves as before the skin: no camera shake, and the prediction success rate stays high |
| K5 | Reset the character several times | The same color each time |
| K6 | **DEV TEST** with 3 bots | Survivor bots are monkeys, each with its own color |
| K7 | **Be monster**, then **Be survivor** | The monster has its own skin (see N1) and pale arms with bloody hands. Then the monkey and its color come back |
| K8 | **Local Server** with 3 players, watch one face for a minute | Every 3 to 8 seconds it changes smoothly between neutral, fear (wide eyes, open shivering mouth) and confusion (one brow up, crooked mouth) |
| K9 | Watch the same player from two windows, and then several monkeys at once | Both windows show the same expression. The monkeys do not change at the same time |
| K10 | **DEV TEST** with bots, one of them the monster. Reset the character | Survivor bots change faces too, the monster does not, and faces keep changing after a respawn |
| K11 | **DEV TEST** as survivor with several bots, one of them the monster. Watch a survivor bot as the monster arrives, stays and leaves | From about 60 studs its face reacts at once, usually with fear, and stays afraid most of the time. Once the monster is beyond about 75 studs, faces go back to the normal mix |

Squirrel voice and talking mouth, not yet run. V1 and V2 work in Studio. V1b to V1d need voice chat but only one account. The rest need voice chat: use the published game, with two accounts that have it and can hear each other.

| # | Test | Expected result |
|---|---|---|
| V1 | **DEV TEST** on Test area with bots. **M**, **Bring still bot**, **Bots talk: on**, close the menu | Survivor mouths open and close slightly, in every expression, without leaving the muzzle |
| V1b | Same place, with voice chat on, the microphone unmuted and headphones. **M**, **My voice: on**, close the menu and talk | You hear your own voice as a squirrel. The still bot's mouth follows your words and closes when you stop. The volume shows in the panel |
| V1c | After answering yes to the voice panel, look at **Others hear** in the dev tools | It says **squirrel**. If it says **normal**, the server could not distort the voice |
| V1d | End the match with either test on | You stop hearing yourself, and both tests are off in the next match |
| V2 | In Studio, select `VoiceChatService` after connecting Rojo | `UseAudioApi` is **Enabled**. In Play, Output shows **Server started** and no red lines |
| V3 | Join with voice chat on | A panel asks about the voice. The mouse is free until it is answered |
| V4 | Answer yes and talk near the other player | They hear a high, squirrel-like voice, only once, coming from your character. Your mouth follows your words and closes when you stop or mute |
| V5 | Answer no and talk | They hear your normal voice and your mouth does not move |
| V6 | After a yes, reset the character, and change between survivor and monster | The voice stays distorted |
| V7 | After answering, enter a match and return to the lobby | It does not ask again and the answer still applies |
| V8 | Join with an account without voice chat | No panel |

Monster skin, not yet run in Studio:

| # | Test | Expected result |
|---|---|---|
| N1 | **DEV TEST** with bots and a bot as the monster | About 13 studs tall, pale and gaunt, with a round bald head, empty black eye sockets, a huge curved grin full of teeth, very long arms bloody up to the elbows, and a torn waist with no legs. No avatar parts show |
| N2 | Watch it stand, run and jump | The shapes follow the body with no gaps at the neck, shoulders or elbows. The claws do not sink far into the ground |
| N3 | **Be monster** and look around, up and down | Pale arms with bloody hands. The camera is at head height and the skin never blocks the view |
| N4 | As the monster, sprint, turn and climb with **Ctrl+Shift+F6** open | Moves as before the skin, and the prediction success rate stays high |
| N5 | **Local Server**: two players with different avatars take turns as the monster | It looks the same with both |
| N6 | As a survivor, look at the monster's face up close | Breathing and heartbeat go silent as before |

In the published game, with at least two accounts:

| # | Test | Expected result |
|---|---|---|
| P1 | Two players search for a public match at the same time | Both land in the same match |
| P2 | One creates a private room and the other joins with the code | Both are in the same room |
| P3 | A player with a seat loads in after the vote | They enter the map |
| P4 | A public match ends | Everyone returns to a lobby |
| P5 | Everyone leaves a private room, and one rejoins with the code within 2 minutes | The room is still there |
| P6 | Text chat, and voice if it is on in the experience settings | Players in the lobby can talk |
