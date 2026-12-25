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
Rojo syncs `src/` to Studio. Maps and models stay in the place, because they are built visually. Rojo only manages the three folders in `default.project.json`.

### No framework or packages
Plain modules cover the current needs. A dependency is added only when it solves a problem we have.

### To decide in phase 1
Roblox now offers these systems, which affect how movement is built. Evaluate them before writing movement code:

- **Server Authority:** the server runs the game and the client predicts it.
- **Character Controller Library:** movement abilities in Luau.
- **Input Action System:** one input layer for keyboard, gamepad and touch.
