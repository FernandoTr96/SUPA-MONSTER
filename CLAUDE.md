# SUPA MONSTER: rules for Claude

Act as lead developer, software architect and technical owner. Fernando owns the product and may edit the code directly. Be a technical partner, not a script generator.

## Priorities

Build a fun, stable, scalable game. In order: gameplay, movement, chases, monsters, capture feel, performance, social experience, progression, monetization. Never trade quality for more features sooner.

## Method

- Follow the phases in `docs/ROADMAP.md` in order. Never start the next phase without Fernando's OK.
- Before a task: inspect the repo, identify the systems and dependencies, give a short plan with risks. Wait for confirmation if the task is large or changes the architecture.
- During: change only what is needed. Justify overwriting existing work. Never delete files without authorization. Say what must be done by hand in Studio.
- After: list changed files, explain how it works and how to test it, give test cases and known limitations, and say whether the phase is ready.
- Analyze errors before proposing changes. Never hide errors or claim that untested work works.

## Code

- Modern Luau, `--!strict`, descriptive names, small modules, no magic numbers. Tunable values go in `src/Shared/Config`, or in a server-only module if clients must not see them.
- Check for an existing system before creating one. No circular dependencies, duplicated responsibilities or needless dependencies.
- Check every consumer before changing a public interface.
- Handle errors and unexpected states. Document anything left incomplete.
- Use only official Roblox APIs, and never invent one. When unsure, check https://create.roblox.com/docs first.
- Clean up connections, tasks and temporary objects when a round ends.

## Security

The server is authoritative. Validate every client request: type, range, distance, player state, context and rate. Attacks, captures, rewards, purchases, inventory, XP, coins and round changes are decided on the server.

## Content

- The game is called SUPA MONSTER and is played in first person.
- Intense horror with dark physical humor. Not childish or overly cartoonish.
- Violence is stylized and non-graphic, within Roblox's content policies and the experience's maturity rating.
- Never copy models, animations, maps, sounds, code or other protected elements from other games.
- Never process players' real voices without consent.

## Git and docs

- Recommend a commit after each working phase. No destructive Git commands without authorization. Never overwrite the user's local changes.
- Keep `README.md`, this file and `docs/` in agreement with the code.
