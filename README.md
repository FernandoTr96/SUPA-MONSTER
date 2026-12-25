# SUPA MONSTER

First-person multiplayer horror, chase and survival game for Roblox. Survivors, who are monkey-like characters, try to outlast a monster.

**Status:** phase 1, character and movement, in progress. See [docs/ROADMAP.md](docs/ROADMAP.md).

## Requirements

- Roblox Studio, with the Rojo plugin
- [Rojo](https://github.com/rojo-rbx/rojo) 7.8.1
- Git

## Working on the game

1. In a terminal in this folder, run:

   ```powershell
   rojo serve
   ```

2. Open the SUPA MONSTER place in Studio.
3. In the **Plugins** tab, open **Rojo** and press **Connect**.

Edit scripts in `src/`, not in Studio: while Rojo is connected, the files overwrite the scripts it manages. Build maps, models and lighting in Studio and save them there. They are not in this repository.

`default.project.json` only allows syncing to the SUPA MONSTER place, so code cannot be synced to another place by accident.

## Structure

| Folder | In Studio | Contents |
|---|---|---|
| `src/Shared` | `ReplicatedStorage.Shared` | Code and settings used by both sides |
| `src/Server` | `ServerScriptService.Server` | Authoritative game logic |
| `src/Client` | `StarterPlayer.StarterPlayerScripts.Client` | Controls, camera, UI, local effects |

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/ROADMAP.md)
- [Game design](docs/GAME_DESIGN.md)
- [Systems](docs/SYSTEMS.md)
- [Testing](docs/TESTING.md)
