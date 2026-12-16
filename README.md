# UI Fit

See whether your Roblox UI fits on phones, tablets and desktops, without opening a single emulator.

![ui-fit demo](images/demo.svg)

Real output in Studio, for a small test HUD.

UI Fit lays your screens out at six sizes and tells you what doesn't fit:

```
off-screen: Hud.Shop (completely outside the screen) on small phone, Android phone, notch phone, tablet, laptop
under-jump: Hud.Run (overlaps the jump button) on small phone, Android phone, notch phone, tablet
small-button: Hud.Close (24 x 24 px) on small phone, Android phone, notch phone, tablet
3 thing(s) to fix
```

It finds:

- buttons and text that run off the screen, the notch and top bar included
- buttons that overlap, also when they are in different ScreenGuis
- buttons under Roblox's jump button
- buttons too small for a finger
- text that is cut off or too small to read

It measures copies, so your UI is never changed.

## Use the plugin

1. Download `UiFit.rbxmx` from the Releases page, or build it with `python scripts/build_plugin.py`.
2. In Studio, open the **Plugins** tab and click **Plugins Folder**.
3. Put the file in that folder and restart Studio.
4. Click **Check UI** and read the Output window.

The button checks every ScreenGui in StarterGui that is enabled. Hidden menus are skipped, so make a menu visible to check it.

## Check a running game

If scripts build your UI, check it while the game runs. Copy `src/UiFit.luau` into a ModuleScript in ReplicatedStorage and run this in a LocalScript, with the menu you want to check open:

```lua
local UiFit = require(game.ReplicatedStorage.UiFit)

local guis = {}
for _, gui in game.Players.LocalPlayer.PlayerGui:GetChildren() do
	if gui:IsA("ScreenGui") then
		table.insert(guis, gui)
	end
end
print(UiFit.report(UiFit.check(guis)))
```

`UiFit.check` returns a list of `{ screen, path, problem, detail }`, so you can use it in tests.

## Options

`UiFit.check(guis, { minTap = 44 })`

| Option | Default | Meaning |
| --- | --- | --- |
| `screens` | `UiFit.SCREENS` | Your own list: `{ name = "phone", width = 667, height = 375, touch = true, notch = 0 }` |
| `minTap` | 40 | Smallest button on a touch screen, in pixels |
| `minText` | 9 | Smallest text size |
| `jumpButton` | `true` | Set to `false` if your game hides the jump button |
| `topInset` | measured | Height of Roblox's top bar |

## Good to know

- If a script moves or resizes your UI for phones, UI Fit can't know. Run it in Studio's phone emulator, where that script does its work.
- Backdrops that cover the screen, buttons inside buttons, and panels parked off-screen on every size are left out on purpose.
- Content of scrolling lists may be out of view.
- The jump button is where Roblox's standard controls put it. With avatar abilities turned on, it moves.
- Keep the Studio window visible while it runs, because hidden windows don't lay out UI.
- It finds what doesn't fit, not what looks bad. Still look at your game on a real phone.

## Tests

`python scripts/make_test_place.py --client` builds `dist/TestPlace.rbxlx`. Open it in Studio, press Play and read the Output window.

Bug reports are welcome, see [CONTRIBUTING.md](CONTRIBUTING.md). Built with help from AI coding tools. Not made by or connected to Roblox. [MIT licence](LICENSE).
