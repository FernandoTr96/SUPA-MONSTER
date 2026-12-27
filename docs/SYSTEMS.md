# Systems

## Existing

| System | File | Responsibility |
|---|---|---|
| GameConfig | `src/Shared/Config/GameConfig.luau` | Game name, version and supported server size |
| LobbyConfig | `src/Shared/Config/LobbyConfig.luau` | Tunable lobby values: position, spots, simple room |
| MatchConfig | `src/Shared/Config/MatchConfig.luau` | Tunable match values: players, times, maps, room codes, Studio overrides |
| UiTheme | `src/Shared/Config/UiTheme.luau` | Colors, fonts and sizes shared by the menus and match HUD |
| RoleConfig | `src/Shared/Config/RoleConfig.luau` | Movement values of each role, the monster's size, and how to read a player's role |
| SkinShape | `src/Shared/Config/SkinShape.luau` | Type of the shapes that skins are made of |
| MonsterSkinConfig | `src/Shared/Config/MonsterSkinConfig.luau` | The monster's body: shapes, colors and materials |
| MonkeySkinConfig | `src/Shared/Config/MonkeySkinConfig.luau` | The survivors' monkey body: shapes, materials, range of random fur colors, and how to read a player's color |
| MonkeyFaceConfig | `src/Shared/Config/MonkeyFaceConfig.luau` | The monkeys' expressions (neutral, fear, confused): how each changes the face, how long it lasts and how likely it is |
| GrabConfig | `src/Shared/Config/GrabConfig.luau` | Values of the grab: keys, reach, times, where the body is held, what each player sees, and the shapes of the closed hand |
| ThrowConfig | `src/Shared/Config/ThrowConfig.luau` | Values of the throw: keys, charge, speeds, flight, impacts, hitting other survivors, and provisional damage |
| MonkeyBodyConfig | `src/Shared/Config/MonkeyBodyConfig.luau` | Pieces, joints and limits of the bodies that dead monkeys leave |
| ThrowEffectsConfig | `src/Shared/Config/ThrowEffectsConfig.luau` | Look and sound of a throw: tumbling, trail, impact sounds, dust, blood and camera shake |
| VoiceConfig | `src/Shared/Config/VoiceConfig.luau` | The squirrel voice: on/off, pitch of each role, and the text of the question asked first |
| DevConfig | `src/Shared/Config/DevConfig.luau` | Values of the developer tools and bots |
| Remotes | `src/Shared/Network/Remotes.luau` | Creates and finds the lobby and match RemoteEvents |
| MatchState | `src/Shared/Match/MatchState.luau` | Phase, time left, votes, map, room code and monster as replicated attributes |
| GrabTargeting | `src/Shared/Match/GrabTargeting.luau` | Which survivor a monster can reach: role, alive, distance, angle, no wall in between. GrabService decides with it; GrabPromptController uses it to show the key |
| SkinBuilder | `src/Server/Utility/SkinBuilder.luau` | Hides an R15 body and welds a skin's shapes to it, at any body size |
| RequestGuard | `src/Server/Utility/RequestGuard.luau` | Rate limit and type checks for client requests |
| ServerKindService | `src/Server/Services/ServerKindService.luau` | Says whether this server is a lobby, a match or a local Studio test |
| LobbyService | `src/Server/Services/LobbyService.luau` | Loads the lobby, owns the spawns and the two spots, and checks that a player is at a spot |
| MatchmakingService | `src/Server/Services/MatchmakingService.luau` | Answers lobby requests, tells MatchService about rooms and returns players to the lobby |
| MatchmakingSearch | `src/Server/Services/MatchmakingSearch.luau` | Finds or creates a room and claims a seat |
| MatchmakingTeleporter | `src/Server/Services/MatchmakingTeleporter.luau` | Teleports with limited retries |
| MatchmakingHeartbeat | `src/Server/Services/MatchmakingHeartbeat.luau` | Publishes a match server's players and whether it takes more |
| RoomRegistryService | `src/Server/Services/RoomRegistryService.luau` | Rooms, codes, seats and the public match list in MemoryStore |
| RoleService | `src/Server/Services/RoleService.luau` | Sets a player's role, respawns them and gives the monster its body |
| SkinService | `src/Server/Services/SkinService.luau` | Gives survivors, players and bots, the monkey body in a random color. Writes the `FurColor` attribute on the Player |
| FaceService | `src/Server/Services/FaceService.luau` | Changes each monkey's expression at random every few seconds, mostly to fear while a monster is close. Writes the `Expression` attribute on the skin model |
| VoiceService | `src/Server/Services/VoiceService.luau` | Puts a pitch shifter in the voice chat of players who agreed. Validates `SetVoiceEffect` and writes the `VoiceEffect` attribute on the Player |
| MonsterService | `src/Server/Services/MonsterService.luau` | Picks the monster at random when a match starts, replaces it if it leaves, and publishes who it is |
| GrabService | `src/Server/Services/GrabService.luau` | Decides every grab and release (E or gamepad X, only the monster) and lets go when either side dies, respawns, leaves or changes role, or play ends. Writes the `Held` tag |
| ThrowService | `src/Server/Services/ThrowService.luau` | Decides every throw (hold F or gamepad R1, let go), counts the charge, finds the survivors that the body hits and reports each impact once |
| MonkeyBodyService | `src/Server/Services/MonkeyBodyService.luau` | Leaves a loose body for each monkey that dies during a match, player or bot, until the match ends |
| MonkeyImpact | `src/Server/Utility/MonkeyImpact.luau` | The one place where an impact becomes damage. Humanoid health until the damage system is connected |
| DevService | `src/Server/Services/DevService.luau` | Decides who is a developer and checks every request of the test tools |
| BotService | `src/Server/Services/BotService.luau` | Bots for test matches: survivors that flee, a monster that chases, grabs, carries for 5 seconds and throws (`DevConfig.Bot.Grab`). Roblox pathfinding |
| StillBotService | `src/Server/Services/StillBotService.luau` | One bot that stands still in test matches, to try things on |
| MatchService | `src/Server/Services/MatchService.luau` | Runs waiting, vote, play and results. Validates votes. Writes MatchState, except for the monster |
| MapService | `src/Server/Services/MapService.luau` | Loads one map, or an empty walled one, and places players and bots in it, the monster away from the survivors |
| LobbyMenuController | `src/Client/Controllers/LobbyMenuController.luau` | Reacts to the lobby spots, sends lobby requests and shows their progress |
| LobbyMenuView | `src/Client/Controllers/LobbyMenuView.luau` | Builds the private room panel and the status message |
| LobbyMenuInputBlocker | `src/Client/Controllers/LobbyMenuInputBlocker.luau` | Keeps the character still while the private room panel is open |
| MapVoteController | `src/Client/Controllers/MapVoteController.luau` | Map vote screen with live counts |
| MatchHudController | `src/Client/Controllers/MatchHudController.luau` | Phase, time, room code and the match menu with Leave (M, D-pad up or on-screen button) |
| MonsterBreathController | `src/Client/Controllers/MonsterBreathController.luau` | Breathing of every monster, player or bot, louder and faster as it gets closer, silent right next to it. The monster hears its own by the same rules, from the nearest monkey, and never too faint to hear while alone. Silences its footsteps. Values in `MonsterBreathConfig` |
| MonsterFootstepsController | `src/Client/Controllers/MonsterFootstepsController.luau` | Subtle, heavy footsteps that only the monster's own player hears, by distance covered on the ground. Values in `MonsterFootstepsConfig` |
| MonsterRevealController | `src/Client/Controllers/MonsterRevealController.luau` | Announces who the monster is when it is chosen |
| MonsterProximity | `src/Client/Utility/MonsterProximity.luau` | Silences the breathing and the heartbeat while the monster and a monkey are next to each other, until they are apart again. Values in `MonsterProximityConfig` |
| MonkeyProximity | `src/Client/Utility/MonkeyProximity.luau` | For the player who is the monster: distance to the nearest living monkey, player or bot, and whether one is close enough for silence |
| HeartbeatController | `src/Client/Controllers/HeartbeatController.luau` | The player's own heartbeat, for a survivor while a monster is close and for the monster while a monkey is close: steady rhythm, volume by distance, silent right next to it. Values in `HeartbeatConfig` |
| VoiceConsentController | `src/Client/Controllers/VoiceConsentController.luau` | Asks players with voice chat, once per visit, whether their voice may be distorted and measured |
| VoiceLevel | `src/Client/Utility/VoiceLevel.luau` | How loud a player who agreed is talking, measured on this client. Used by FaceController |
| VoiceTest | `src/Client/Utility/VoiceTest.luau` | Dev tools only: plays the developer's own distorted voice back to them, with its volume and what others hear |
| DevToolsController | `src/Client/Controllers/DevToolsController.luau` | For developers only: the DEV TEST spot, its panel, and the tools next to the match menu |
| MatchUi | `src/Client/Controllers/MatchUi.luau` | UI building blocks for the three above |
| Server entry point | `src/Server/Main.server.luau` | Starts the server; warns if the server size is outside 12 to 30 |
| CharacterService | `src/Server/Services/CharacterService.luau` | Sets the jump takeoff speed and puts player characters in the `PlayerCharacters` collision group. Registers the `PlayerPassThrough` group for props players walk through |
| MovementConfig | `src/Shared/Config/MovementConfig.luau` | Tunable movement values |
| Simulation | `src/Shared/Simulation/init.luau` | Runs gameplay on client and server under Server Authority, and gives each player their input actions |
| PlayerMovement | `src/Shared/Simulation/PlayerMovement.luau` | Player movement mechanics. Sprint (Left Shift, gamepad L3), dash (Q, gamepad Y) on the ground plus one jump-dash per jump in the air, slide (V or gamepad B while sprinting), wall climb (hold jump, slows as climbing time runs out), backward wall jump (while climbing, press jump again, or hold it and move back), acceleration, braking and air control. Calls Momentum, Slide, Steering, JumpControl and Dash |
| Carry | `src/Shared/Simulation/Carry.luau` | Keeps a held survivor in front of the monster, closer if there is a wall. Declares the grab key |
| Thrown | `src/Shared/Simulation/Thrown.luau` | Flight of a thrown survivor until it hits the map. Declares the throw key and the aim |
| MovementState | `src/Shared/Simulation/MovementState.luau` | Reads and writes the movement state, kept as attributes on the Humanoid |
| Momentum | `src/Shared/Simulation/Momentum.luau` | Speed the controllers aim for. Keeps speed on landing and lets it bleed off, and steers in the air without braking. Writes `Humanoid.WalkSpeed` from the `MoveSpeed` attribute |
| Steering | `src/Shared/Simulation/Steering.luau` | Sharp cornering on the ground: turns the velocity toward the pressed direction and keeps most of the speed. Sharp reversals brake through the ground controller |
| Dash | `src/Shared/Simulation/Dash.luau` | Dash burst: about 0.2 s at 75 studs/s in the direction of movement, then back to sprint speed. Leaving the ground keeps the speed (dash jump). In the air, one jump-dash per jump: a single push with a short hop, given back on landing. Both share a 0.8 s cooldown. Writes `IsDashing`, `DashCooldownLeft` and `AirDashUsed` |
| Slide | `src/Shared/Simulation/Slide.luau` | Slide while sprinting: a speed boost in the direction of travel that bleeds off through friction, with slight steering. Ends on slowing down, after a time limit or on leaving the ground (a slide jump keeps its speed). Writes the `IsSliding` attribute |
| JumpControl | `src/Shared/Simulation/JumpControl.luau` | Coyote time, jump buffer, short hops on early release, and the player's gravity curve (rise, hang at the top, quicker fall, top fall speed) |
| JumpPhysics | `src/Shared/Simulation/JumpPhysics.luau` | Pure jump math: gravity at a vertical speed and the takeoff speed for `Jump.Height`. Used by JumpControl and CharacterService |
| Client entry point | `src/Client/Main.client.luau` | Starts the client |
| CameraSmoothingController | `src/Client/Controllers/CameraSmoothingController.luau` | Eases the first-person camera over sudden jumps of the local character, such as network corrections. Visual only |
| SlideCameraController | `src/Client/Controllers/SlideCameraController.luau` | Lowers and slightly tilts the first-person camera while sliding. Visual only |
| SlideSoundConfig | `src/Shared/Config/SlideSoundConfig.luau` | Tunable value for the footsteps during a slide: how long they stay silent after it ends |
| SlideSoundController | `src/Client/Controllers/SlideSoundController.luau` | Client-only, cosmetic. Silences footsteps while any player's character slides (`IsSliding`), plus a short tail, through `CharacterSoundMuter` (reason `Slide`). The sound at the start of a slide comes from DashJumpSoundController. Reads movement state and never writes it |
| Slide drag audio | `assets/audio/slide-drag.wav`, `tools/generate_slide_drag.py` | Not used: slides play the dash sound. Earlier original slide sound and the script that makes it |
| SpeedFovController | `src/Client/Controllers/SpeedFovController.luau` | Widens the field of view with horizontal speed so speed is felt in first person, plus a short kick when a dash starts (`ScreenEffectsConfig.DashFovKick`). The only writer of `FieldOfView`. Visual only |
| CameraConfig | `src/Shared/Config/CameraConfig.luau` | Tunable camera and cursor values |
| CursorController | `src/Client/Controllers/CursorController.luau` | Hides the mouse cursor in first person; shows it outside first person, while the Roblox menu is open and while a game menu is open. Frees the mouse for game menus |
| HudConfig | `src/Shared/Config/HudConfig.luau` | Tunable values for the on-screen HUD: monster announcement, grab key prompt, and dash indicator size, position and colors |
| DashCooldownController | `src/Client/Controllers/DashCooldownController.luau` | Client-only, visual. Small bar at the bottom center that fills while the dash recharges and greys out in the air once the jump-dash is spent. Reads movement state and never writes it |
| DashStartDetector | `src/Client/Utility/DashStartDetector.luau` | Client-only helper. Sees a new dash when `DashCooldownLeft` jumps up by more than half the cooldown, and ignores prediction corrections. Used by FirstPersonArmsController, SpeedFovController, DashSpeedLinesController and DashJumpSoundController |
| Envelope | `src/Client/Utility/Envelope.luau` | Client-only helper. Attack-hold-release strength curve for short visual effects |
| ScreenEffectsConfig | `src/Shared/Config/ScreenEffectsConfig.luau` | Tunable values for full-screen effects: dash speed lines and dash field of view kick |
| CharacterSoundsConfig | `src/Shared/Config/CharacterSoundsConfig.luau` | Tunable values for character sounds: footsteps silenced during a dash; normal jumps silent and the jump sound played on a dash or slide |
| CharacterSoundMuter | `src/Client/Utility/CharacterSoundMuter.luau` | Client-only helper. Mutes one of a character's built-in sounds from Roblox's `RbxCharacterSounds` (`Running` footsteps, `Jumping`, ...) through its volume, per reason; restores the volume when the last reason ends. Any system that silences a character sound must use it, so two never fight over the volume |
| DashFootstepsController | `src/Client/Controllers/DashFootstepsController.luau` | Client-only, cosmetic. Silences footsteps while any player's character dashes (`IsDashing`), plus a short tail. Reads movement state and never writes it |
| DashJumpSoundController | `src/Client/Controllers/DashJumpSoundController.luau` | Client-only, cosmetic. Keeps normal jumps silent and plays the character's own jump sound (the `Jumping` sound from Roblox's `RbxCharacterSounds`) when a dash, jump-dash or slide starts, for every player's character. No new asset. Reads movement state and never writes it |
| DashSpeedLinesController | `src/Client/Controllers/DashSpeedLinesController.luau` | Client-only, visual. When a dash or jump-dash starts in first person, thin pale streaks around the screen edges shoot outward and fade. Plain Frames, no image asset. Reads movement state and never writes it |
| FirstPersonArmsConfig | `src/Shared/Config/FirstPersonArmsConfig.luau` | Tunable values for the first-person arms: look, rig, poses, gait, reactions |
| FirstPersonArmsController | `src/Client/Controllers/FirstPersonArmsController.luau` | Client-only, cosmetic. Draws procedural monkey arms in front of the camera that knuckle-walk with the character's ground speed (a gallop, longer when sprinting, with a capped pace), drag one hand while sliding, rise in the air, reach up the wall when climbing, slam on landing and take a pose that depends on the dash direction during a dash (pounce forward, guard backward, arm flung out sideways), also for a jump-dash. Reads movement state and never writes it |
| GrabViewController | `src/Client/Controllers/GrabViewController.luau` | Client-only, visual. Shows the held survivor to the monster's player, to the held player (camera) and to everyone else |
| GrabPromptController | `src/Client/Controllers/GrabPromptController.luau` | Client-only, visual. Shows the monster's player the grab key while a survivor can be grabbed, and hides it while they hold one. Nothing on touch, which cannot grab yet |
| ThrowController | `src/Client/Controllers/ThrowController.luau` | Client-only. Sends where the monster looks while it holds a survivor, and gives the charge to GrabViewController, which pulls the hand back |
| ThrowHudController | `src/Client/Controllers/ThrowHudController.luau` | Client-only, visual. Shows the monster's player the throw key while they hold a survivor, and a crosshair that closes as the throw charges. Look in `HudConfig`. Nothing on touch, which cannot throw yet |
| ThrowFlightController | `src/Client/Controllers/ThrowFlightController.luau` | Client-only, cosmetic. Draws a thrown survivor tumbling, with a trail, in place of the real body, which flies upright |
| MonkeyBodyController | `src/Client/Controllers/MonkeyBodyController.luau` | Client-only. Turns off prediction of the dead bodies |
| ThrowImpactController | `src/Client/Controllers/ThrowImpactController.luau` | Client-only, cosmetic. Answers each `ThrowImpact` of the server with a thud, dust and a shake, and with blood when it is hard |
| CameraShakeController | `src/Client/Controllers/CameraShakeController.luau` | Client-only, visual. Shakes the camera without turning it, so it never moves the aim |
| KeyText | `src/Client/Utility/KeyText.luau` | Client-only helper. Name of a key as printed on the keyboard or gamepad in use |
| HeldBody | `src/Client/Utility/HeldBody.luau` | Copy of a held survivor with the closed hand and the monster's arm, for GrabViewController |
| ArmSolver | `src/Client/Utility/ArmSolver.luau` | Two-bone arm math, for the first-person arms and the monster's arm |
| FaceController | `src/Client/Controllers/FaceController.luau` | Client-only, cosmetic. Blends the other monkeys' faces to their current expression; a frightened face shivers. Opens the mouth with the volume of the player's voice (`MonkeyFaceConfig.Talk`) |
| TouchInputSpikeConfig | `src/Shared/Config/TouchInputSpikeConfig.luau` | Throwaway phase 1 spike. On/off flag, `Mode` (`UIButtonBinding` or `ScriptableFire`) and look of the touch DASH button |
| TouchInputSpikeController | `src/Client/Controllers/TouchInputSpikeController.luau` | Throwaway phase 1 spike, started only when `UserInputService.TouchEnabled`. Shows one round DASH button and adds a client-side `InputBinding` (named `TouchSpikeBinding`) under the replicated `Player.GameplayContext.DashAction`: with `UIButton` set to the button (mode A) or as a Scriptable binding it fires on press and release (mode B). Never changes the server's bindings, the context or the simulation. Logs the action state to Output |

## Not in use

These files are left over from the first dash, which used the movement library's custom abilities. `default.project.json` keeps them out of the game. They can be deleted:

- `src/Shared/Abilities/Dash.luau`
- `src/Server/Services/MovementService.luau`
- `src/AbilityManagerCharacterConfig.luau`

## Planned

Not created yet. Each is added in the phase that needs it:

PlayerService, MonsterService, CombatService, CaptureService, RagdollService, AudioService, DataService, InventoryService, ProgressionService, MissionService, CosmeticShopService, PurchaseService, AnalyticsService.
