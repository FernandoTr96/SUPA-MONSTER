# Architecture

## Layers

- **Shared** (`src/Shared`): settings, types and pure code. Requires nothing from Server or Client. Clients can read all of it.
- **Server** (`src/Server`): all authoritative logic. `Main.server.luau` is the entry point, and systems live in `Services/`.
- **Client** (`src/Client`): controls, camera, UI and local effects. `Main.client.luau` is the entry point, and systems live in `Controllers/`.

## Conventions

- One service or controller per responsibility. Create it in the phase that needs it.
- Entry points start systems explicitly, in dependency order. They hold no game logic.
- Dependencies go one way. If two systems need each other, move the common part to a third module or use an event.
- Clients send requests, never results. The server validates and decides.

## Decisions

### Files are the source of truth for scripts
Rojo syncs `src/` to Studio. Maps and models stay in the place, because they are built visually. Rojo only manages the paths in `default.project.json`.

### No framework or packages
Plain modules cover the current needs. A dependency is added only when it solves a problem we have.

### Server Authority is on
`Workspace.AuthorityMode` is `Server` in the place. The server decides the game state and each client predicts its own character. Gameplay simulation code must follow Roblox's Server Authority rules: https://create.roblox.com/docs/projects/server-authority

### Movement: Roblox's controller plus our own simulation
The Character Controller Library (**Classic Movement** in Avatar Settings) handles walking, jumping and climbing. It is released for published games, but its **custom abilities** are in beta: they only run in Studio unless Roblox grants the experience access. Custom moves therefore live in `src/Shared/Simulation`, built on Server Authority and the Input Action System.

Read movement state from the character's `ControllerManager`. The library does not keep `Humanoid.MoveDirection` or `Humanoid.FloorMaterial` up to date.

Simulation state must be identical on client and server, or the client rolls back and the camera shakes. Timers count down by the step's `deltaTime` in attributes (`ClimbTimeLeft`, `WallJumpGraceLeft`, `WallJumpSteerLockLeft`, `DashCooldownLeft`, `JumpBufferLeft`, `AirTime`, `GroundedTime`); they never store a clock time. Values that depend on the previous step, such as the momentum target `MoveSpeed`, also live in attributes, never only in `Humanoid` properties. Other per-character state is kept the same way (`IsClimbing`, `ClimbWallNormal`, `WallJumpsLeft`, `IsDashing`, `DashWasHeld`, `AirDashUsed`). Client controllers (`FirstPersonArmsController`, `DashCooldownController`, `DashSpeedLinesController`, `SpeedFovController`, `DashFootstepsController`, `DashJumpSoundController`) only read these attributes. Effects that mark the start of a move, such as the dash pose, the dash speed lines, the dash field of view kick and the jump sound of a dash or slide, are triggered on the client from these attributes (`DashStartDetector` for dashes, `IsSliding` for slides), never from inside the simulation, so rollbacks and resimulation never replay them.

### Movement state lives on the Humanoid
Those attributes are on the character's `Humanoid`, read and written only through `src/Shared/Simulation/MovementState.luau`. Roblox's `Animate` script keeps its own state on the `HumanoidRootPart`, and an instance holds at most 1024 bytes of attributes. Do not add movement state to the root part.

### Player gravity is per character
`Workspace.Gravity` stays at its default, so monsters and props are not affected. In the air, `JumpControl` gives back part of it to the player, so the player feels `MovementConfig.Jump.RiseGravity` going up, `ApexGravity` near the top of the jump and `FallGravity` coming down, up to `MaxFallSpeed`. `JumpPhysics` works out the takeoff speed that peaks at `Jump.Height` under that curve, and `CharacterService` sets it as `StarterPlayer.CharacterJumpPower`.

### Momentum through WalkSpeed
The library starts ground jumps and takes the controllers' target speed from `Humanoid.WalkSpeed`. `Momentum` rewrites `WalkSpeed` every step from the `MoveSpeed` attribute, so a fast landing is not braked to sprint speed at once and air steering does not slow the player. Speed is never created by steering: the target is capped by the measured speed and by `Momentum.MaxSpeed`.

### Collision groups
Player characters are in `PlayerCharacters` and do not collide with each other, because bumping into another player, whom the client does not predict, causes corrections. Parts in `PlayerPassThrough` do not collide with players. Climbing rays use the player group, so they ignore the same parts. Monsters will need their own group in phase 2 or later.

### One place, two kinds of server
Normal servers are the lobby. Reserved servers run one match, public or private. Both use the same place and code; `ServerKindService` tells them apart by `game.PrivateServerId`, which only the server can trust. Studio never sets that id as a real server does, so one Studio server acts as the lobby and then the match (`LocalStudio`), and real teleports can only be tested in the published game.

Teleports use `TeleportOptions.ReservedServerId`. `ReserveServer`, `ReserveServerAsync` and access codes are deprecated.

### Rooms live in MemoryStore
Rooms, codes and seats are stored in MemoryStore and always expire. A seat is claimed atomically before the teleport, and the match server renews its entry with a heartbeat, so a crashed server disappears by itself. The list of public matches is only a hint; the room entry is the truth. Nothing trusted travels in TeleportData, which clients can see.

### Match state is replicated attributes
`MatchService` writes `ReplicatedStorage.MatchState`, except for the monster, which `MonsterService` writes. Clients read it and send requests through `MatchRemotes`. Dependencies go `MatchService`, `MatchmakingService`, `RoomRegistryService`, never back.

### Roles
`RoleService` writes the `Role` attribute on the Player. The simulation picks that role's values from `RoleConfig` each step, so there is one movement code for both roles. The role changes only together with a respawn. The monster shares the players' collision group: characters pass through each other, and touching will be decided on the server in phase 3.

### Grabbing: the server decides, the simulation holds, each client draws
The grab key is an `InputAction` of the simulation (`GrabAction`), not a RemoteEvent, so a client cannot send a target or any other argument. `GrabService` reads it on the server, picks the survivor (role, alive, phase, distance, angle, no wall in between, rate) and decides every release. It checks both characters after every simulation step, so a death, respawn, disconnect, role change, new monster or the end of play always lets go. It decides in `PostSimulation`, where all properties can be read, and writes the state in the next simulation step.

The rules of who is within reach are in `GrabTargeting`, shared so that `GrabPromptController` can show the grab key exactly when a press should work. That is only a hint: the server runs the same check on its own positions and never hears about the prompt.

`Carry`, in the simulation, puts the held body in front of the monster on every step, from the attributes `HeldBy`, `HeldFrom` and `HeldTime` on the held Humanoid. `PlayerMovement` runs no move meanwhile. The two characters are not welded: they would become one assembly with two movement controllers. Another player's movement cannot be predicted exactly, so some corrections on the held player's client are expected; their camera does not follow the predicted body, so they should not show.

What each player sees is separate. `GrabViewController` hides the real shapes on that client and draws copies (`HeldBody`): in the first-person hand for the monster's player, smaller and closer so it looks its real size next to the small first-person arms; at the end of the monster's real arm for everyone else; and for the held player, with the camera in the copy's head.

### Throwing: a flight in the simulation, impacts on the server
The monster holds **F** or gamepad **R1** to charge and lets go to throw. The key is an `InputAction` like the grab. The server cannot see a client's camera, so the look direction is a second action, `ThrowAimAction`: the server creates it with a `Scriptable` binding and `ThrowController` fires it. `ThrowService` accepts only a unit vector, counts the charge itself, and throws straight ahead if no valid direction arrives.

`Thrown`, in the simulation, flies the body from the attributes `ThrownTimeLeft` and `ThrownVelocity`. `PlayerMovement` runs no move meanwhile. Sweeps at the height of the head, the middle and the hips find walls and ground, because a standing character hovers and never touches the floor, and an unexplained loss of speed also counts as a hit. Teleports do not. Characters do not collide with each other, so `ThrowService` checks the path of the body against the other survivors on the server; a survivor that is hit is launched too.

Each impact is reported once, to `MonkeyImpact.Apply(victim, position, velocity, attacker)`. It is the only place where a throw becomes damage. It uses plain Humanoid health.

What it looks and sounds like is up to each client. `ThrowFlightController` draws a tumbling copy, because turning the real body would disturb its movement. The server sends each impact in the `ThrowImpact` RemoteEvent, and `ThrowImpactController` adds sounds, dust, a shake and, above a strength, blood. The stains are made on each client, so their exact places differ between players.

### Dead bodies
Roblox removes a character when its player respawns, so a dead monkey's body is a separate model. `MonkeyBodyService` moves the skin's shapes to a few jointed boxes that keep the character's speed, in the players' collision group: they collide with the map and pass through characters. At rest they are anchored. They stay until the match ends, up to `MonkeyBodyConfig.MaxCount`. The server alone moves them; clients do not predict them. Hard hits of a body use the same `ThrowImpact` event as a throw.

### Survivor skin
Every survivor wears the same monkey body instead of their avatar, so they all have the same size and silhouette. `SkinService` applies a plain R15 body, hides it and welds massless shapes without collision to it; the hidden body still moves, collides and animates. The shapes are original and come from `MonkeySkinConfig`, with no uploaded assets. The server picks a random fur color when a player joins and writes it to the Player's `FurColor` attribute, which the first-person arms read. It lasts while the player is in that server, so in the published game it changes between the lobby and a match.

### Monster skin
The monster is built the same way, by the same `SkinBuilder`, from `MonsterSkinConfig`: an original pale creature with very long arms that ends in a torn waist. `RoleService` applies a plain R15 body at the size in `RoleConfig.MonsterBody`, and the shapes scale with it. Nothing comes from the player's avatar, so every monster looks the same. Its first-person arms use the skin's colors.

Faces change at random between neutral, fear and confusion; fear is much more likely while a monster is close. `FaceService` picks the expression on the server, in the skin's `Expression` attribute, so everyone sees the same face. `FaceController` animates it on each client through the `SpecialMesh` of the face shapes only, never their parts or welds, so it cannot disturb the simulation.

### Squirrel voice
Voices in voice chat are pitched up, only for players who agree. `default.project.json` turns on `VoiceChatService.UseAudioApi`, so Roblox represents each voice with an `AudioDeviceInput` wired to an `AudioEmitter` in the character. `VoiceService` moves that wire on the server so it passes through an `AudioPitchShifter`; Roblox still decides who has voice and who hears whom.

`VoiceConsentController` asks each player with voice chat once per visit, and the server keeps the answer in the Player's `VoiceEffect` attribute. The answer travels between the lobby and matches as a client teleport setting; a client can only change it for its own voice. Without a yes, the voice is neither distorted nor measured.

The mouth follows the volume, which each client measures by itself with an `AudioAnalyzer` (`VoiceLevel`), because the server processes no audio. The volume is never stored or sent. `FaceController` adds the opening to the current expression.

### Who is the monster
When a match opens its map, `MonsterService` picks one player at random, all with the same chance, and publishes the name. Clients announce it and keep it in the match HUD. If the monster leaves, another player is picked. With fewer than two candidates there is no monster. In test matches the bots are candidates too, or the developer fixes the role.

### Developer test matches
Only the account that owns the game can use them, or anyone in Studio. `DevService` decides that on the server; the DEV TEST spot is built by the developer's own client. A test match is a normal room with a `Dev` setup: it skips the wait and first vote, is never listed, and has bots. Bots do not run the movement simulation, so they are for testing features, not balance.

### The lobby and maps are far from the saved scene
The lobby loads at (-5000, 0, 0) and match maps at (5000, 0, 0), so neither the scene saved in the place nor each other can be seen. `LobbyService` turns off every other `SpawnLocation`. Both can be built in Studio, in `ServerStorage.Lobby` and `ServerStorage.Maps`; the headers of `LobbyService` and `MapService` say what they need. While a match is open, `MapService` brings any living character outside the map to its spawn, so the start, late arrivals and respawns share one path. It keeps one spawn for the monster and gives survivors spawns at least `MatchConfig.MonsterSpawnDistance` from it; a monster that appears later gets the spawn farthest from where the survivors are.

### First person only
`StarterPlayer.CameraMode` is `LockFirstPerson`, set in `default.project.json`. `CursorController` hides the mouse cursor while the camera is in first person. Menus call `CursorController.SetMenuOpen`; while one is open, an invisible `Modal` button frees the mouse. The private room panel blocks movement with its own client-only `InputContext`, never by changing the replicated `GameplayContext`.

### Order of camera render steps
`GrabViewController` (`Camera + 1`) places the held player's camera before the three below, and `CameraSmoothingController` does nothing while the player is held.

Three controllers run after Roblox's camera scripts, in this order: `CursorController` (`Camera + 1`) reads the camera before it is offset, `CameraSmoothingController` (`Camera + 2`) moves it, and `FirstPersonArmsController` (`Camera + 3`) draws the arms at its final position.
