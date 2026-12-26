---
name: worktree-group
description: Merge the work of every git worktree in .trees/ into one new branch, then remove those worktrees and delete their branches.
argument-hint: "[branch-name]"
disable-model-invocation: true
---

# /worktree-group

Combine every worktree in `.trees/` into one new branch, then clean the worktrees up.

Requested branch name: $ARGUMENTS

Follow these steps in order. Stop at the first step that fails, show the exact error line, and say what state the repo is in. Never use `--force`, `-D`, `reset --hard`, `clean`, `checkout -- .` or `stash drop`. Delete folders only with `rmdir` in step 10.

1. **Find the repo root.** Run `git rev-parse --show-toplevel`. Call the result `<root>`.
   The repo lives under OneDrive in a path with spaces: quote every path in every command.
   Run everything from `<root>` and reach the worktrees with `git -C "<path>"`. Never `cd` into `.trees/`: on Windows a shell inside a folder stops it from being deleted.

2. **List the worktrees.** Run `git worktree list --porcelain`.
   Keep only the entries whose path is inside `<root>/.trees/`. For each, note the path and the branch (`refs/heads/...`).
   - Skip and report an entry that is detached (no branch), `locked` or `prunable`. Do not delete it.
   - If no entry is left, say so and stop.

3. **Check the main folder.** Run `git status --porcelain` in `<root>`.
   If it prints anything, stop: the main folder must be clean before the group branch is checked out there. Tell Fernando to commit or stash first.
   Note the current branch (`git branch --show-current`). Call it `<base>`. It is usually `main`.

4. **Choose the group branch name.** Use `$ARGUMENTS` if given, else `feature/group-YYYY-MM-DD` with today's date.
   If the branch exists (`git branch --list "<name>"`), append `-2`, then `-3`, and so on, until it is free.

5. **Commit each worktree.** For each worktree from step 2:
   - Run `git -C "<path>" status --porcelain`. If it prints nothing, go on.
   - Otherwise run `git -C "<path>" add -A`, then commit with a message like `feat: <worktree name> (from /worktree)` followed by a blank line and the commit attribution line from the system reminder, if one is present.
   - Then run `git -C "<path>" log --oneline "<base>..HEAD"`. If it prints nothing, the worktree has no work: note it as empty.

6. **Create the group branch.** In `<root>` run `git switch -c "<name>" "<base>"`.

7. **Merge each branch.** For each non-empty branch, one at a time, run `git merge --no-ff "<branch>" -m "Merge <branch> into <name>"`.
   If the merge conflicts:
   - Read every conflicted file (`git diff --name-only --diff-filter=U`). Read both sides and what each feature is for.
   - Resolve so that both features keep working. Keep both changes where they are independent. In docs, keep the text of both features.
   - If a conflict needs a design decision (two features change the same value or behavior in incompatible ways), stop. Leave the merge in progress, list the files and the choice, and ask Fernando. Do not run step 9 until he answers and the merge is done.
   - When resolved, `git add` the files and run `git commit --no-edit`.

8. **Check the result.** Run `git status --porcelain` (must be empty) and `git diff --check "<base>" "<name>"` (no conflict markers or whitespace errors).
   Search the merged files for leftover markers: `<<<<<<<`, `=======` at line start, `>>>>>>>`.
   For every module that two branches both changed, read the merged file once and check that `require` paths, function names and config keys still match.
   If a check fails, fix it with a new commit on `<name>`, or stop and report.

9. **Clean up.** Only when steps 5-8 all succeeded for every branch. For each worktree from step 2:
   - `git worktree remove "<path>"` (no `--force`). It fails if the folder still has uncommitted or untracked files, which protects work. On Windows it also fails if a program holds a file open: tell Fernando to stop Rojo in that worktree (`Stop-Process -Name rojo`) and close editors there, then retry once. If the worktree is no longer in `git worktree list` and its folder is empty, go on: step 10 removes the folder.
   - `git branch -d "<branch>"` (lowercase `-d`). It refuses an unmerged branch, which protects work. If it refuses, stop and report; never switch to `-D`.
   Then run `git worktree prune` and `git worktree list` to confirm.
   Skipped entries from step 2 stay as they are.

10. **Remove the `.trees` folder.** Only after the cleanup above succeeded. Use `rmdir`, which deletes only empty folders, so it can never delete work:
    - For each worktree path from step 2 that still exists (git can unregister a worktree and empty its folder but fail to delete it), run `rmdir "<path>"`.
    - Then run `rmdir "<root>/.trees"`.
    - If `rmdir` says a folder is busy or permission is denied, something holds it open, often only for a moment. Retry every 5 seconds for up to 1 minute. If it still fails, tell Fernando to stop Rojo (`Stop-Process -Name rojo`) and close terminals, editors and Claude sessions in that folder, and retry when he says it is done.
    - If `rmdir` says a folder is not empty, stop: keep it and list what is inside. Never delete its contents. This is expected when step 2 skipped a worktree, which lives inside `.trees`.
    - Confirm with `ls "<root>"` that `.trees` is gone, or report why it stays.

11. **Report.** One short block:
    - the group branch, and that it is checked out in `<root>`,
    - each merged branch with its commit, and the conflicts resolved (file and how),
    - removed worktrees and deleted branches, and anything skipped,
    - whether `.trees` was removed, or what kept it,
    - next steps, none run without Fernando's OK: test in Studio with `rojo serve` from `<root>`, then merge `<name>` into `<base>`.
