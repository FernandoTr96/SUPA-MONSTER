---
name: worktree
description: Create a git worktree in .trees/{name} on branch feature/{name} and run the given prompt there in a background subagent, so several tasks run in parallel.
argument-hint: <prompt>
disable-model-invocation: true
---

# /worktree

Run the prompt below in its own git worktree, in parallel with other work.

Prompt: $ARGUMENTS

Follow these steps in order.

1. **Check the prompt.** If the prompt is empty, ask Fernando for one and stop.

2. **Find the repo root.** Run `git rev-parse --show-toplevel`. Call the result `<root>`.
   The repo lives under OneDrive in a path with spaces: quote every path in every command.

3. **Choose `{name}`.** Derive a 2-4 word kebab-case English slug from the prompt.
   Use only `[a-z0-9-]`, at most 40 characters. Example: `fix-sprint-stamina`.
   If `<root>/.trees/{name}` exists, or branch `feature/{name}` exists (`git branch --list "feature/{name}"`), append `-2`, then `-3`, and so on, until both are free.

4. **Warn about uncommitted work.** Run `git status --porcelain`.
   If it prints anything, tell Fernando in one line: the worktree starts from the last commit and does not include uncommitted changes. Continue anyway.

5. **Create the worktree.** Run:

   ```
   git worktree add -b "feature/{name}" "<root>/.trees/{name}" HEAD
   ```

   If it fails, show the exact error line and stop. Do not retry with other flags.

6. **Launch the background agent.** Call the Agent tool with:
   - `subagent_type`: `general-purpose`
   - `run_in_background`: `true`
   - `description`: `worktree {name}`
   - `prompt`: the text below, with the placeholders filled in.

   ```
   You work in a git worktree of the SUPA MONSTER Roblox project.

   Worktree path: <root>/.trees/{name}
   Branch: feature/{name}

   Rules:
   - Read, edit and run commands only inside the worktree path. Always use absolute paths that start with the worktree path. Never touch <root> itself or any other folder in <root>/.trees.
   - Before you start, read CLAUDE.md and the relevant files in docs/ inside the worktree, and follow them.
   - Do not commit, push, merge, rebase, reset or run any other git command that changes history or discards work. Leave your changes uncommitted on the branch.
   - Do not delete files unless the task clearly needs it; list every deleted file in your report.
   - If the task is unclear or needs an architecture decision, do the safe part and list the open questions in your report.

   Task from Fernando:
   <the prompt, verbatim>

   When you finish, report:
   - the changed files,
   - how it works and how to test it in Roblox Studio,
   - known limitations and open questions.
   ```

7. **Reply right away.** Do not wait for the agent. Give one short block: name, branch, path, and that the agent is running.

8. **When the agent finishes,** relay its report to Fernando. Then suggest the next steps, and run none of them without Fernando's OK:
   - review: `git -C ".trees/{name}" diff` and `git -C ".trees/{name}" status`
   - commit on the branch, then merge `feature/{name}` into `main`
   - clean up: `git worktree remove ".trees/{name}"` and `git branch -d "feature/{name}"`
