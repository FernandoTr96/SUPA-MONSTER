# Touch controls: hiding the default jump button

Research only, phase 1, 2026-12-25. Nothing in the game changed.

## Problem

On a phone, Roblox's default touch jump button makes the character jump. Climbing needs the `ClimbAction` InputAction held (`src/Shared/Simulation/PlayerMovement.luau`), and `ClimbAction` is bound only to `Space` and `ButtonA`. Tapping the default jump button never sets `ClimbAction`, so a phone player cannot climb, wall jump, short hop or use the jump buffer. The question was whether Roblox has an official, supported way to hide **only** the default touch jump button and keep the default thumbstick and camera touch controls.

## Answer

**No.** The create.roblox.com docs have no supported way to hide only the default touch jump button. Every documented switch hides more than that, and the community workarounds depend on undocumented internals. No controller was added, because the task asked for one only if a safe, documented approach existed.

## What the docs say

| API or setting | What the docs say | Hides only jump? |
|---|---|---|
| `GuiService.TouchControlsEnabled` | "Used to enable and disable touch controls and touch control display UI. Defaults to `true`." [GuiService](https://create.roblox.com/docs/reference/engine/classes/GuiService) | No. Hides all touch controls, thumbstick included. Camera drag is not documented either way |
| `UserInputService.ModalEnabled` | Hides character controls on touch devices. Deprecated: "superseded by GuiService.TouchControlsEnabled". [UserInputService](https://create.roblox.com/docs/reference/engine/classes/UserInputService) | No, and deprecated |
| `StarterPlayer.DevTouchMovementMode = Scriptable` | "The player's character will not respond to default controls; any character movement must be defined in custom scripts." [DevTouchMovementMode](https://create.roblox.com/docs/reference/engine/enums/DevTouchMovementMode) | No. Removes the thumbstick too |
| `DevTouchMovementMode = DynamicThumbstick` | "Jumping is controlled with a separate button." Same page | Says the button exists, gives no way to hide it |
| `StarterPlayer.CreateDefaultPlayerModule` | Only visible when `Workspace.PlayerScriptsUseInputActionSystem` is enabled. "When set to false, the default camera and control scripts will not be added to the place." [StarterPlayer](https://create.roblox.com/docs/reference/engine/classes/StarterPlayer) | No. Removes all default camera and control scripts |
| `StarterPlayer.CharacterJumpPower` / `CharacterJumpHeight` | Starting jump values of the Humanoid. Same page | The docs do not say the button hides at 0. Our ground jump uses `CharacterJumpPower` (`CharacterService`), so it cannot be 0 anyway |
| `Workspace.PlayerScriptsUseInputActionSystem` | Type `Enum.RolloutState`, no description. [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace), [RolloutState](https://create.roblox.com/docs/reference/engine/enums/RolloutState). When enabled, the Input Action Manager shows contexts and actions "from Roblox's built-in player and camera scripts". [Input Action System](https://create.roblox.com/docs/input/input-action-system) | No. The defaults can be seen, not changed (next row) |
| Input Action Manager, default PlayerScripts actions | "Default input actions from Roblox-provided PlayerScripts (e.g., Move, Jump)" appear in the manager. "These are read-only currently." Adding instances under PlayerScripts contexts is listed as a known issue that "will be removed". [Input Action Manager release, DevForum, Roblox staff, 2026-10-29](https://devforum.roblox.com/t/full-release-input-action-manager/4965021/1) | No. Read-only for now |
| Character Controller Library action slots | "On mobile devices, slots 1-7 populate to buttons on the screen". Slot 1 is Jump (Space, ButtonA, touch button ①). The Input Action Manager "will allow you to reconfigure default input bindings for action slots" in the future. Abilities such as Jumping can be unchecked in Avatar Settings. [Character Controller Library](https://create.roblox.com/docs/characters/character-controller-library), [Custom abilities](https://create.roblox.com/docs/characters/character-controller-library/custom-abilities) | No. Unchecking Jumping removes the jump itself, which we still need for ground jumps |
| `InputBinding.UIButton` | Bind an InputAction to your own `GuiButton` by setting the binding's `UIButton`, or by clicking the action's touch cell in the Input Action Manager and picking the button. [Input Action System](https://create.roblox.com/docs/input/input-action-system) | Not a hiding tool, but the documented way to give a touch player a climb button |

Not on create.roblox.com: the `PlayerModule`, `ControlModule` and `TouchJump` internals, and the names of the default touch GUI objects. Hiding the jump button by finding it by name (`TouchGui`, `JumpButton`) is not endorsed by the docs and was rejected.

## Community workarounds (not official, not recommended)

- **Fork the PlayerModule.** Set `CreateDefaultPlayerModule` to false and put an edited copy at `StarterPlayer.PlayerModule`. [Migration guide, DevForum, community author, 2026-06-14](https://devforum.roblox.com/t/new-playermodule-migration-guide-for-playerscripts-useinputactionsystem/4681909). The same guide warns: "we recommend avoiding direct dependencies on internal PlayerModule components." The fork stops getting Roblox's fixes, including the recent move of the thumbsticks to the Input Action System.
- **Set JumpPower to 0, delete the jump GUI, or toggle the ControlModule.** Older DevForum threads, for example [How to hide/disable Roblox's default jump button](https://devforum.roblox.com/t/how-to-hidedisable-robloxs-default-jump-button/3236639) and [ControlModule:Disable() does not disable jump button](https://devforum.roblox.com/t/controlmodule-bug-disable-does-not-disable-jump-button/231192). They rely on undocumented behavior, and people report the button coming back.

## Recommended approach

1. **Do not hide the default jump button for now.** Give touch players our own climb button instead. This uses only documented API: an `InputBinding` with `UIButton` on `ClimbAction`, pointing at our own `GuiButton`. Because `JumpControl` reads `ClimbAction` as the jump key, this button would also drive coyote jumps, buffered landing jumps and wall jumps. It would **not** start a jump from standing: on a grounded press `JumpControl` assumes the movement library starts the jump (true for `Space`, not for a touch binding) and clears the buffer. Making our button jump from the ground needs a small change to `JumpControl`, which is gameplay code and out of scope here. Until then, a phone player would jump with the default button and climb with ours. The same method later covers `SprintAction`, `DashAction` and `SlideAction`, which have no touch input either.
2. **Place our button over or next to the default jump button**, sized so it is the obvious one to press. The default button stays, and still does a plain library jump.
3. **Check again when the Input Action Manager lets games edit the default actions or action slots.** Both are described as coming ("read-only currently", "will allow you to reconfigure"). Rebinding or disabling the default Jump touch input would then be the supported fix, and the flag-controlled controller from the task can be written at that point.
4. If the default button turns out to be unacceptable before then, the only fully documented fallback is `GuiService.TouchControlsEnabled = false` plus our own thumbstick feeding movement. That is a phase 7 (interface) sized job, not a phase 1 fix.

## Risks of the recommended approach

- **Two jump-like buttons on screen.** Players may press the default one and wonder why it does not climb. Mitigation: placement, size, an icon that says "climb".
- **The binding needs a client `GuiButton`.** `ClimbAction` is created by the server under each Player (`src/Shared/Simulation/init.luau`), while the button lives in the client's `PlayerGui`. Whether a client can set `UIButton` on a binding inside a server-created context, and whether that input still reaches the server under Server Authority, is not documented. Possible ways: a client-created binding, a server-created binding pointing at a button the server puts in `PlayerGui`, or a context made in Studio with the Input Action Manager. Each needs testing in a live server before it is relied on.
- **No ground jump from our button** without the `JumpControl` change described in step 1. If that change is made, it must not double the library's jump when both `Space` and `ClimbAction` are pressed on a keyboard.
- **Undocumented behavior can change.** Roblox is still moving the default PlayerScripts to the Input Action System (`PlayerScriptsUseInputActionSystem` is a rollout setting). What the default jump button does and where it comes from may change; check after Roblox updates.

## Open questions

- Is the touch jump button in our place drawn by the PlayerModule (`TouchJump`) or by the Character Controller Library as action slot 1? The docs describe both, and they do not say which one wins when both are present. Check in Studio with the device emulator and the Input Action Manager's PlayerScripts filter.
- What is `Workspace.PlayerScriptsUseInputActionSystem` set to in our place? It is not in `default.project.json`, so it is whatever the place file holds.
- Does camera drag survive `GuiService.TouchControlsEnabled = false`? Not documented. Only matters for the fallback in step 4.
