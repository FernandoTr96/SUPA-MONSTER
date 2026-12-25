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

### First person only
`StarterPlayer.CameraMode` is `LockFirstPerson`, set in `default.project.json`.
