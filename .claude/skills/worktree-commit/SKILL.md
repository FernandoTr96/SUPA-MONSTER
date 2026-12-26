---
name: worktree-commit
description: Combine the work of every git worktree in .trees/ into one single commit on the current branch, then remove those worktrees and delete their branches.
argument-hint: "[commit message]"
disable-model-invocation: true
---

# /worktree-commit

Squash the work of every worktree in `.trees/` into one commit on the current branch, then clean the worktrees up.

Requested commit message: $ARGUMENTS

Follow these steps in order. Stop at the first step that fails, show the exact error line, and say what state the repo is in. Never use `--force`, `reset --hard`, `clean`, `checkout -- .` or `stash drop`. Use `git branch -D` only in step 10, after its checks pass. Delete folders only with `rmdir` in step 11.

1. **Find the repo root.** Run `git rev-parse --show-toplevel`. Call the result `<root>`.
   The repo lives under OneDrive in a path with spaces: quote every path in every command.
   Run everything from `<root>` and reach the worktrees with `git -C "<path>"`. Never `cd` into `.trees/`: on Windows a shell inside a folder stops it from being deleted.

2. **List the worktrees.** Run `git worktree list --porcelain`.
   Keep only the entries whose path is inside `<root>/.trees/`. For each, note the path and the branch (`refs/heads/...`).
   - Skip and report an entry that is detached (no branch), `locked` or `prunable`. Do not delete it.
   - If no entry is left, say so and stop.

3. **Check the main folder.** Run `git status --porcelain` in `<root>`.
   If it prints anything, stop: the main folder must be clean. Tell Fernando to commit or stash first.
   Note the current branch (`git branch --show-current`) and its commit (`git rev-parse HEAD`). Call them `<base>` and `<base-sha>`.
   If there is no current branch (detached HEAD), stop.

4. **Commit each worktree on its own branch.** For each worktree from step 2:
   - Run `git -C "<path>" status --porcelain`. If it prints nothing, go on.
   - Otherwise run `git -C "<path>" add -A`, then `git -C "<path>" commit -m "wip: <worktree name> (for /worktree-commit)"`.
   - Run `git -C "<path>" log --oneline "<base>..HEAD"`. If it prints nothing, the worktree has no work: note it as empty.
   - Note each branch's commit (`git -C "<path>" rev-parse HEAD`). These are the recovery points for the report.

5. **Create a temporary branch.** Pick a free name `tmp/worktree-commit` (append `-2`, `-3`, ... if `git branch --list` shows it exists). Call it `<tmp>`.
   In `<root>` run `git switch -c "<tmp>" "<base>"`.

6. **Merge each branch into `<tmp>`.** For each non-empty branch, one at a time, run `git merge --no-ff "<branch>" -m "Merge <branch>"`.
   If the merge conflicts:
   - Read every conflicted file (`git diff --name-only --diff-filter=U`). Read both sides and what each feature is for.
   - Resolve so that both features keep working. Keep both changes where they are independent. In docs, keep the text of both features.
   - If a conflict needs a design decision (two features change the same value or behavior in incompatible ways), stop. Leave the merge in progress on `<tmp>`, list the files and the choice, and ask Fernando. Continue from here only after he answers.
   - When resolved, `git add` the files and run `git commit --no-edit`.

7. **Check the result on `<tmp>`.** Run `git status --porcelain` (must be empty) and `git diff --check "<base>" "<tmp>"`.
   Search the changed files for leftover markers: `<<<<<<<`, `=======` at line start, `>>>>>>>`.
   For every module that two branches both changed, read the merged file once and check that `require` paths, function names and config keys still match.
   If a check fails, fix it with a new commit on `<tmp>`, or stop and report.

8. **Write the commit message.** Use `$ARGUMENTS` if given. Otherwise write one: a short summary line (`feat: ...`), a blank line, then one bullet per worktree saying what it adds, then the conflicts resolved, if any.
   End it with a blank line and the commit attribution line from the system reminder, if one is present.

9. **Make the single commit on `<base>`.** In `<root>`:
   - `git switch "<base>"`
   - `git rev-parse HEAD` must still equal `<base-sha>`. If not, stop.
   - Create one commit with the exact tree of `<tmp>` and `<base>` as its only parent, then fast-forward to it:

     ```
     git commit-tree "<tmp>^{tree}" -p "<base>" -F "<message file>"
     git merge --ff-only <new commit sha>
     ```

     Write the message to a file in the scratchpad directory first; do not put it in the repo.
   - Check: `git diff --quiet "<tmp>" "<base>"` must exit 0 (same content), and `git log --oneline -2` must show the new commit on top of `<base-sha>`.

10. **Clean up.** Only when steps 4-9 all succeeded for every branch.
    The worktree branches are not ancestors of `<base>`, because their work was squashed, so `git branch -d` refuses them. Delete each only after this check:
    - `git merge-base --is-ancestor "<branch>" "<tmp>"` exits 0 (its work is in `<tmp>`), and step 9's `git diff --quiet "<tmp>" "<base>"` passed (`<tmp>` equals `<base>`).

    Then, for each worktree from step 2:
    - `git worktree remove "<path>"` (no `--force`). It fails if the folder still has uncommitted or untracked files, which protects work. On Windows it also fails if a program holds a file open: tell Fernando to stop Rojo in that worktree (`Stop-Process -Name rojo`) and close editors there, then retry once. If the worktree is no longer in `git worktree list` and its folder is empty, go on: step 11 removes the folder.
    - `git branch -D "<branch>"`.

    Then delete `<tmp>` with `git branch -D "<tmp>"`, run `git worktree prune`, and `git worktree list` to confirm.
    Skipped entries from step 2 stay as they are.

11. **Remove the `.trees` folder.** Only after the cleanup above succeeded. Use `rmdir`, which deletes only empty folders, so it can never delete work:
    - For each worktree path from step 2 that still exists (git can unregister a worktree and empty its folder but fail to delete it), run `rmdir "<path>"`.
    - Then run `rmdir "<root>/.trees"`.
    - If `rmdir` says a folder is busy or permission is denied, something holds it open, often only for a moment. Retry every 5 seconds for up to 1 minute. If it still fails, tell Fernando to stop Rojo (`Stop-Process -Name rojo`) and close terminals, editors and Claude sessions in that folder, and retry when he says it is done.
    - If `rmdir` says a folder is not empty, stop: keep it and list what is inside. Never delete its contents. This is expected when step 2 skipped a worktree, which lives inside `.trees`.
    - Confirm with `ls "<root>"` that `.trees` is gone, or report why it stays.

12. **Report.** One short block:
    - the new commit (sha and summary line) on `<base>`,
    - each worktree branch with its last commit sha. Say that a deleted branch can be restored with `git branch "<branch>" <sha>` while git keeps the object (at least 2 weeks by default),
    - conflicts resolved (file and how),
    - removed worktrees and deleted branches, and anything skipped,
    - whether `.trees` was removed, or what kept it,
    - next steps, none run without Fernando's OK: test in Studio with `rojo serve` from `<root>`, then push.
