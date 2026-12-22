# Warcraft III - UI: Raid Frames

Party and raid frames for WoW 1.12 (Turtle WoW, RavenCraft) that look like Warcraft III's unit selection. Made for Esix, to go with [WIIIUI](https://github.com/medarrow/WIIIUI).

![A 40-player raid with the Night Elf theme](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/raid-40.jpg)

*The pictures here are mockups: the addon's own layout drawn over a WIIIUI screenshot.*

- Class icons with health and mana bars, one row per raid group, from 5 to 40 players
- The border follows your WIIIUI theme: Night Elf, Human, Orc or Undead
- Three sizes, plus a vine border or no border at all
- Extra prompts for hunters: Trueshot Aura and Feign Death

> **New addon:** so far it has only been tested in a simulated client. If something looks wrong in game, please [open an issue](https://github.com/medarrow/WIIIUI_RaidFrames/issues).

## Install
1. Download `WIIIUI_RaidFrames.zip` from the [latest release](https://github.com/medarrow/WIIIUI_RaidFrames/releases/latest).
2. Unzip it into `Interface\AddOns`, so you have `Interface\AddOns\WIIIUI_RaidFrames`.
3. Restart the game.

If you use the green **Code** button instead, rename the folder from `WIIIUI_RaidFrames-main` to `WIIIUI_RaidFrames`.

Everything else is optional:

| Addon or mod | What it adds |
|---|---|
| [WIIIUI](https://github.com/medarrow/WIIIUI) | The theme art. Without it you get a plain panel or the vines. |
| [ClassicAPI](https://github.com/brues-code/ClassicAPI) | Fades members at 40 yards instead of 28. |
| SuperWoW or Nampower | Mouseover macros work on the frames. |

If you use another addon's raid frames, or Turtle's own, turn those off so you don't see two sets.

## Mouse
- Click: target. Alt-click: target what they're targeting (assist). Right-click: menu.
- Shift-drag the top beam (or top edge) to move the panel.

## What it shows
- Green background: your target. Flashing red frame: an enemy is attacking them.
- Faded: more than 40 yards away (28 without ClassicAPI).
- Trueshot icon on you: your aura is off. On someone in your group: they're too far away to get it.
- Feign Death icon on you: something is attacking you and Feign Death is ready.
- Also raid marks, the first debuff, and Dead / Off (offline) / Feign.

## Options
Type `/wc3rf`, or right-click the panel's top edge, to open the options window:
- **Size:** Normal, Compact (no names), or Super compact (icons and health bars only; D = dead, O = offline, F = feigning). Hover a member to see their name.
- **Border:** Theme art (needs WIIIUI), Vines, or None. Each size remembers its own choice.
- **Dark background**, **Show in 5-man groups** and **Scale**
- **Preview** with 5, 10, 25 or 40 pretend members. Closing the window ends it.

![The options window](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/options.jpg)

Every size with vines (top) and theme art (bottom):

![Normal, compact and super compact, each with both borders](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/sizes-and-borders.jpg)

Border off, with and without the dark background:

![The panel with no border art](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/no-art.jpg)

## Commands
Everything in the window also has a command:
- `/wc3rf compact`, `/wc3rf super`: switch to that size; same again for normal
- `/wc3rf border`: next border, or name one: `/wc3rf border none`
- `/wc3rf background`, `/wc3rf party`: on or off
- `/wc3rf scale 1.2`: 0.5 to 2
- `/wc3rf test 20`: preview; `/wc3rf test` to stop
- `/wc3rf reset`: default position and scale
- `/wc3rf help`: list the commands

## Credits
- [WIIIUI](https://github.com/Fiurs-Hearth/WIIIUI) by Fiur: the UI this goes with, its theme art, and the screenshot behind the mockups. Its art is loaded from your own copy of WIIIUI and isn't included here.
- Warcraft and its icons belong to Blizzard Entertainment.

## License
[MIT](LICENSE)
