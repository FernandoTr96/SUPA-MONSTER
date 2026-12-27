# Roadmap

Phases run in this order. Each ends with a working, tested result, and the next one starts only with Fernando's OK.

| Phase | Goal | Status |
|---|---|---|
| 0 | Technical foundations and Rojo setup | Done |
| 1 | Character and movement | Done |
| 2 | Multiplayer and roles: several players in one server, survivor and monster roles, the monster moving with its own values | In progress: lobby, rooms, map vote and timed matches, roles and developer test matches with bots built; testing under way |
| 3 | Monster abilities, one monster first: slower climbing, breaking obstacles, grab and kill | Not started |
| 4 | Captures and ragdoll | Not started |
| 5 | Round system | Not started |
| 6 | First map | Not started |
| 7 | Audio and interface | Not started |
| 8 | Progression and saving | Not started |
| 9 | Second map and monetization | Not started |
| 10 | QA and publishing | Not started |

Phase 1 does not end until basic movement is fun in a test scene.

Phase 2 starts with the base multiplayer (Fernando's decision, 2026-12-26). It brings forward part of phase 5, the wait, vote, play and results loop, and part of phase 6, three empty maps. Winning, losing and role changes per round stay in phase 5; map content stays in phase 6.

Grabbing and releasing survivors was brought forward from phase 3 at Fernando's request (2026-12-26). It is built but not yet tested in Studio. Throwing the held survivor, with deadly impacts, was added the same day, also at Fernando's request and also untested. Killing in the hand stays in phase 3.

The monster is played by a player, not by AI (Fernando's decision, 2026-12-25). It reuses the player movement simulation with its own values: faster than a sprinting survivor on open ground, slower at turning and climbing. It climbs walls, breaks obstacles instead of going around them, and grabs survivors in its hands, then kills them with a button press. Survivors escape with walls, slides and the dash. The monster is picked at random among the players when a match starts, and everyone is told who it is (Fernando's decision, 2026-12-26). Still open: bots when too few players join, and whether a grabbed survivor can break free.

Why this order: because the monster is a player, the core loop (a player monster chasing and catching player survivors) needs multiplayer and roles first. The chase, the abilities and the capture are made fun before the round system wraps them, following the priorities: gameplay, movement, chases, monsters, capture feel.

## MVP

- Matches of up to 12 players, and a walkable lobby for up to 30
- One main mode: survivors against a monster played by another player, with a complete round system
- Two maps and three monsters with different abilities
- Dynamic movement and chases between players
- Captures, ragdoll and stylized dismemberment
- Original sounds and a working interface
- Basic XP and coins, with saved data

Platforms, in order: PC, mobile, gamepad. VR comes after the MVP.
