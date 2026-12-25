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

## Parallel work with `/worktree`

In Claude Code, `/worktree <prompt>` creates a git worktree in `.trees/{name}` on a new branch `feature/{name}`, then runs the prompt there in a background agent. Claude picks `{name}` from the prompt. Send several `/worktree` commands to run tasks in parallel. The skill is in `.claude/skills/worktree/SKILL.md`.

- A worktree starts from the last commit. Uncommitted changes in the main folder are not in it, so commit first.
- Agents do not commit. Review with `git -C .trees/{name} diff`, then commit on the branch and merge it into `main`.
- Clean up with `git worktree remove .trees/{name}` and `git branch -d feature/{name}`.
- Tasks that edit the same files will conflict when merged. Give each task a separate system.
- Run `rojo serve` from one folder at a time: every worktree uses the same port.
- `.trees/` is in `.gitignore`. OneDrive still syncs it.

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
