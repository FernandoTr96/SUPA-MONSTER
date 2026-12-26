# SUPA MONSTER

First-person multiplayer horror, chase and survival game for Roblox. Survivors, who are monkey-like characters, try to outlast a monster played by another player.

**Status:** phase 2, multiplayer and roles, in progress. The lobby, match loop, roles and developer test matches are built; testing is under way. See [docs/ROADMAP.md](docs/ROADMAP.md).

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
- `.trees/` is in `.gitignore`. OneDrive still syncs it.

### Grouping worktrees with `/worktree-group`

`/worktree-group [branch-name]` commits the uncommitted work in each worktree in `.trees/` on its own branch. It then creates a new branch from the current branch (default name `feature/group-YYYY-MM-DD`) and merges every worktree branch into it. Claude resolves conflicts and asks when one needs a design decision. After all merges succeed, it removes the worktrees and deletes their branches. The skill is in `.claude/skills/worktree-group/SKILL.md`.

- The main folder must have no uncommitted changes. The group branch is checked out there.
- Stop Rojo in the worktrees first. Windows cannot remove a folder with open files.
- Cleanup uses only `git worktree remove` and `git branch -d`, never forced, so unmerged or uncommitted work is never deleted.
- The group branch is not merged into `main`. Test it in Studio, then merge it yourself.

### One commit from all worktrees with `/worktree-commit`

`/worktree-commit [message]` merges the work of every worktree in `.trees/` on a temporary branch, the same way as `/worktree-group`. It then adds the result to the current branch as one single commit, and removes the worktrees, their branches and the temporary branch. Without a message, Claude writes one that lists each worktree. The skill is in `.claude/skills/worktree-commit/SKILL.md`.

- The commit goes on the branch that is checked out in the main folder. On `main` it lands on `main` directly. Switch branch first if you do not want that.
- The main folder must have no uncommitted changes. Stop Rojo in the worktrees first.
- The worktree branches are squashed, so they are deleted with `git branch -D`. The command does this only after checking that each branch's work is in the new commit. The report lists each branch's last commit so you can restore it.
- Nothing is pushed.

### Testing a branch in Studio

Studio connects to one Rojo server at a time. Run one server, always on the default port (34872), from the folder you want to test. Test one branch at a time.

1. Stop any running Rojo server, in PowerShell:

   ```powershell
   Stop-Process -Name rojo
   ```

   Or press `Ctrl+C` in the terminal that runs it.
2. Check that none are left. No output means no server is running:

   ```powershell
   Get-Process rojo -ErrorAction SilentlyContinue
   ```

3. Start Rojo in the worktree you want to test:

   ```powershell
   cd "C:\Users\Ferna\OneDrive\Documentos\roblox studio\GILLAH\.trees\{name}"
   rojo serve
   ```

4. In Studio, open the **Rojo** plugin, keep port 34872, and press **Connect**.
5. To go back to `main`, repeat steps 1 to 4 from the main folder.

To check which branch Studio has, search the Explorer for a file that only exists on that branch.

## Structure

| Folder | In Studio | Contents |
|---|---|---|
| `src/Shared` | `ReplicatedStorage.Shared` | Code and settings used by both sides |
| `src/Server` | `ServerScriptService.Server` | Authoritative game logic |
| `src/Client` | `StarterPlayer.StarterPlayerScripts.Client` | Controls, camera, UI, local effects |
| `assets/audio` | Not synced; uploaded by hand | Original sound files |
| `tools` | Not synced | Scripts that generate assets |

## Unused slide drag sound

Slides play the same sound as the dash, so nothing has to be uploaded. The earlier drag sound, `assets/audio/slide-drag.wav`, and its generator, `tools/generate_slide_drag.py`, are kept but no code uses them. It was uploaded as `rbxassetid://71569442370541`.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/ROADMAP.md)
- [Game design](docs/GAME_DESIGN.md)
- [Systems](docs/SYSTEMS.md)
- [Testing](docs/TESTING.md)
- [Touch controls](docs/TOUCH_CONTROLS.md)
