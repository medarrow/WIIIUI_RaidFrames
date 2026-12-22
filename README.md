# Warcraft III - UI: Raid Frames

Party and raid frames for WoW 1.12 (Turtle WoW, RavenCraft) that look like Warcraft III's unit selection. Made for Esix, to go with [WIIIUI](https://github.com/medarrow/WIIIUI).

![A 40-player raid with the Night Elf theme](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/raid-40.jpg)

*The pictures here are mockups: the addon's own layout drawn over a WIIIUI screenshot.*

- Class icons with health and mana bars, one row per raid group, from 5 to 40 players
- Fits every WIIIUI race: Night Elf, Human, Orc or Undead, plus eight player-made themes. It matches your WIIIUI theme by itself, or you can pick one
- Class icons, 2D portraits or live 3D portraits
- Pets next to their owner, as a ninth raid group, or in their own window
- Three sizes, plus a thin border for each race or no border at all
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
| [WIIIUI](https://github.com/medarrow/WIIIUI) | The theme art. It only has to be installed: the art also works while WIIIUI is disabled. Without it, those four races get a plain panel or the thin borders. The player-made themes are included and don't need it. |
| [ClassicAPI](https://github.com/brues-code/ClassicAPI) | Fades members at 40 yards instead of 28. |
| SuperWoW or Nampower | Mouseover macros work on the frames. |

The default party frames and Turtle's own raid frames are hidden while this panel is shown (you can turn that off in the options). If you use another addon's raid frames, turn those off yourself so you don't see two sets.

## Mouse
- Click: target. Alt-click: target what they're targeting (assist). Right-click: menu.
- Shift-drag the top beam (or top edge) to move the panel.

## What it shows
- Green background: your target. Flashing red frame: an enemy is attacking them.
- Faded: more than 40 yards away (28 without ClassicAPI).
- Trueshot icon on you: your aura is off. On someone in your group: they're too far away to get it.
- Feign Death icon on you: a reminder that something is attacking you and Feign Death is ready. It goes away after 5 seconds. (If you *are* feigning, it says "Feign" instead.)
- Also raid marks, the first debuff, and Dead / Off (offline) / Feign.

## Options
Type `/wc3rf`, or right-click the panel's top edge, to open the options window:

**Look**
- **Theme:** Match WIIIUI, Night Elf, Human, Orc or Undead, or a player-made one: High Elf, Blood Elf, Tauren, Gnome, Goblin, Nerubian, Queensland or Void. This only changes the raid frames, not WIIIUI itself.
- **Border:** Theme art, Thin (vines, stone, iron, bones and so on, depending on the theme), None, or Theme art on all sides. For the first four races, the theme art needs WIIIUI to be installed. Each size remembers its own choice.
- **Dark background**, and how dark it is

**Layout**
- **Size:** Normal, Compact (no names), or Super compact (icons and health bars only; D = dead, O = offline, F = feigning). Hover a member to see their name.
- **Scale**, **Show in 5-man groups**, **Group numbers**, **Lock position**
- **Replace the default frames:** hides the default party frames and Turtle's raid frames while this panel is shown. Untick it to see both. Their own settings aren't changed.

**Portraits**
- **Portrait:** Class icon, 2D portrait or 3D portrait. Portraits get a class-coloured frame. Members too far away for the game to show use their class icon, and dead members use the 2D portrait. In a preview, every portrait is your own character.
- **Portrait inset:** how far the pictures sit inside their frames, from 0 to 6 (normally 2). This includes class icons and pets.

**Pets**
- Off, Next to owner, Raid group 9, or Separate window. Pets have their owner's class colour. The window starts under the main panel; shift-drag its top edge to put it anywhere.
- **Pet names** (in Raid group 9 and Separate window, at the normal size):
  - Petname: "Ashpaw"
  - Owner on hover: "Ashpaw", and "Esix" while the mouse is over it
  - Small owner: "Ashpaw", with "Esix" underneath in small, dim letters
  - Petname (Own): "Ashpaw (Esi)", in slightly wider frames
  - Petname (Owner): "Ashpaw", with "(Esix)" underneath
  - Owner's Petname: "Esix's Ashpaw", in wider frames
  - Owner: "Esix"
- **Pet scale:** 50% to 200% of a member's size. Pet names are hidden below 70%.

**Bars and text**
- **Health bars:** By health (green to red) or Class colour
- **Mana bars**, **Names** (normal size only), **Tooltips**

**Alerts**
- **Flash if attacked**, **Debuffs**, **Raid marks**
- **Out of range:** how visible members are when they're too far away

**Hunter**
- **Feign Death:** the prompt can show for the first 5 seconds of an attack, for as long as you're attacked, or never.
- **Trueshot prompt**

**Preview** shows 5, 10, 25 or 40 pretend members. Closing the window ends it.

![The options window](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/options.jpg)

Each race with theme art (left) and the thin border (right):

![Night Elf, Human, Orc and Undead borders](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/races.jpg)

The player-made themes, with theme art on all sides:

![High Elf, Blood Elf, Tauren, Gnome, Goblin, Nerubian, Queensland and Void](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/player-themes.jpg)

2D portraits at each size, shown here with the stock race pictures:

![2D portraits](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/portraits.jpg)

Theme art on all sides, with pets as raid group 9:

![Theme art on all sides for each race](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/all-sides.jpg)

Pets next to their owner or in their own window:

![Pets next to their owner, and in a separate window](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/pets.jpg)

Portrait inset:

![Portrait inset at 0, 2 and 5](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/inset.jpg)

Every size with the thin border (top) and theme art (bottom):

![Normal, compact and super compact, each with both borders](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/sizes-and-borders.jpg)

Pet name styles:

![Six ways to show pet and owner names](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/pet-names.jpg)

Border off, with and without the dark background:

![The panel with no border art](https://raw.githubusercontent.com/medarrow/WIIIUI_RaidFrames/main/docs/no-art.jpg)

## Commands
Everything in the window also has a command:
- `/wc3rf compact`, `/wc3rf super`: switch to that size; same again for normal
- `/wc3rf theme orc`: pick a theme; `/wc3rf theme auto` matches WIIIUI, and `/wc3rf theme` lists them all
- `/wc3rf portrait 3d`: also `2d` or `icon`
- `/wc3rf replace`: replace the default frames, or leave them alone
- `/wc3rf pets owner`: also `group`, `window` or `off`
- `/wc3rf petscale 0.7`: 0.5 to 2
- `/wc3rf petnames inline`: "Esix's Ashpaw"; also `pet`, `hover`, `small`, `short`, `under` or `owner`
- `/wc3rf inset 3`: portrait inset, 0 to 6
- `/wc3rf health class`: class-coloured health bars; `/wc3rf health health` for green to red
- `/wc3rf feign off`: also `brief` (5 seconds) or `always`
- `/wc3rf names`, `mana`, `marks`, `debuffs`, `numbers`, `tooltips`, `flash`, `trueshot`, `lock`: on or off
- `/wc3rf fade 45`, `/wc3rf dark 80`: out-of-range and background strength, 10 to 100
- `/wc3rf border`: next border, or name one: `theme`, `all`, `thin` or `none`
- `/wc3rf background`, `/wc3rf party`: on or off
- `/wc3rf scale 1.2`: 0.5 to 2
- `/wc3rf test 20`: preview; `/wc3rf test` to stop
- `/wc3rf reset`: default position and scale
- `/wc3rf help`: list the commands

## Credits
- [WIIIUI](https://github.com/Fiurs-Hearth/WIIIUI) by Fiur: the UI this goes with, its theme art, and the screenshot behind the mockups. Its art is loaded from your own copy of WIIIUI and isn't included here.
- The player-made themes, from [WIIIUI's list of custom themes](https://github.com/Fiurs-Hearth/WIIIUI#player-made-custom-themes):

  | Theme | Made for WIIIUI by | Based on |
  |---|---|---|
  | [High Elf](https://www.mediafire.com/file/l7npfxg7oaniq2w/HighelfUI.rar/file) | Jirry | Sin'dorei UI by BlackDeath |
  | [Blood Elf](https://www.mediafire.com/file/ibkifm95o6vl1ab/BloodelfUI.rar/file) | Jirry | Sin'dorei UI by BlackDeath |
  | [Tauren](https://www.mediafire.com/file/x8bv3xbspxc6u2l/TaurenUI.rar/file) | Jirry | Lost Tribe UI by Spellbound |
  | [Gnome](https://www.mediafire.com/file/gxixndwtmmxs03l/GnomeUI.rar/file) | Jirry | SPuiBETA_Tile by Solu9 |
  | [Goblin](https://www.mediafire.com/file/m3xh9rulsjp4mza/GoblinUI.rar/file) | Jirry | Goblin UI by MiniMage |
  | [Nerubian](https://github.com/nobrains21/WIIIUI-NerubUI) | nobrains21 | [NerubianUI](https://www.deviantart.com/unwirklich/art/Nerubian-Interface-189419574) by unwirklich |
  | [Queensland](https://github.com/nobrains21/WIIIUI-QueenslandUI) | nobrains21 | QueenslandUI by [i3lackdeath](https://www.hiveworkshop.com/members/i3lackdeath.169700/) |
  | [Void](https://github.com/nobrains21/WIIIUI-VoidUI) | nobrains21 | [Heaven's Fall](https://www.hiveworkshop.com/threads/heavens-fall-melee-gameplay-mod.221137/) UI by [Spellbound](https://www.hiveworkshop.com/members/spellbound.116571/) |

  Only the top beam and side trim of each are included. The thin borders are cut from them. If you made any of this art and want it changed or removed, please [open an issue](https://github.com/medarrow/WIIIUI_RaidFrames/issues).
- Warcraft and its icons belong to Blizzard Entertainment.

## License
The code is [MIT](LICENSE). The player-made theme art isn't covered by it and belongs to its creators.
